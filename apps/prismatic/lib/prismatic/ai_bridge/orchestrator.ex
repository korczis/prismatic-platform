defmodule Prismatic.AIBridge.Orchestrator do
  @moduledoc """
  Deterministic driver for one AI-collaboration mission — the executable
  vertical slice:

      mission → conversation → analyze (OpenAI) → implement (Claude)
      → gate → adversarial review → reconcile → verify → evidence → completion

  Every step transitions the mission through `Prismatic.AIBridge.StateMachine`,
  charges the `Prismatic.AIBridge.Budget`, validates handoff payloads against the
  committed JSON Schemas, and appends an append-only event to the `Store`. The
  implement→review→reconcile loop is bounded by `Reconciler.max_rounds/0` so
  self-refinement can never run unbounded.

  Providers are injected as a map, so the slice runs entirely on deterministic
  mocks with no network, secrets, or subprocess. Swapping in real
  `Provider` adapters requires no orchestrator change.
  """

  alias Prismatic.AIBridge.{
    Artifact,
    Claim,
    Conversation,
    EvidencePackage,
    Event,
    GateResult,
    Handoff,
    HandoffProtocol,
    Mission,
    Participant,
    Provider,
    Reconciler,
    StateMachine,
    Store,
    Turn
  }

  @type providers :: %{analyst: module(), implementer: module(), reviewer: module()}
  @type store :: {module(), Store.ref()}

  @type result :: %{
          mission: Mission.t(),
          status: Mission.status(),
          evidence: EvidencePackage.t() | nil,
          reason: atom() | nil,
          rounds: non_neg_integer()
        }

  @doc """
  Run a mission to completion (or a bounded, honest stop).

  Options:

    * `:store` — `{module, ref}` implementing `Prismatic.AIBridge.Store` (required)
    * `:providers` — `%{analyst:, implementer:, reviewer:}` modules implementing
      `Prismatic.AIBridge.Provider` (required)
    * `:now` — `DateTime` used for deadline evaluation (optional)
    * `:provider_opts` — keyword passed to every `Provider.execute/2` (optional)

  Returns `{:ok, result}` on completion or bounded stop, or `{:error, reason}`
  for a configuration error (e.g. a provider that does not implement the port).
  """
  @spec run(Mission.t(), keyword()) :: {:ok, result()} | {:error, term()}
  def run(%Mission{} = mission, opts) do
    store = Keyword.fetch!(opts, :store)
    providers = Keyword.fetch!(opts, :providers)
    now = Keyword.get(opts, :now)
    provider_opts = Keyword.get(opts, :provider_opts, [])

    with :ok <- validate_providers(providers) do
      ctx = %{
        mission: mission,
        store: store,
        providers: providers,
        provider_opts: provider_opts,
        now: now,
        participants: build_participants(providers),
        conversation:
          Conversation.new(mission_id: mission.id, title: "mission", purpose: "collaboration"),
        seen: MapSet.new(),
        rounds: 0,
        reason: nil
      }

      {store_mod, ref} = store
      store_mod.put_mission(ref, mission)
      emit(ctx, :mission_created, %{title: mission.title})

      execute_pipeline(ctx)
    end
  end

  # --- Pipeline ------------------------------------------------------------

  defp execute_pipeline(ctx) do
    steps = [
      {:baselining, &step_noop/1},
      {:context_building, &step_noop/1},
      {:dispatching, &step_noop/1},
      {:awaiting_responses, &step_analyze/1},
      {:synthesizing, &step_noop/1}
    ]

    case run_steps(ctx, steps) do
      {:halt, ctx} -> finalize_stopped(ctx)
      {:ok, ctx} -> implement_review_loop(ctx)
    end
  end

  defp run_steps(ctx, steps) do
    Enum.reduce_while(steps, {:ok, ctx}, fn {status, fun}, {:ok, acc} ->
      case advance(acc, status) do
        {:ok, acc} ->
          case fun.(acc) do
            {:ok, acc} -> {:cont, {:ok, acc}}
            {:halt, acc} -> {:halt, {:halt, acc}}
          end

        {:halt, acc} ->
          {:halt, {:halt, acc}}
      end
    end)
  end

  # Bounded implement → validate → review → reconcile loop.
  defp implement_review_loop(ctx) do
    with {:ok, ctx} <- advance(ctx, :implementing),
         {:ok, ctx} <- step_implement(ctx),
         {:ok, ctx} <- advance(ctx, :validating),
         {:ok, ctx} <- step_gate(ctx),
         {:ok, ctx} <- advance(ctx, :adversarial_review),
         {:ok, ctx, findings} <- step_review(ctx),
         {:ok, ctx} <- advance(ctx, :reconciling) do
      {fresh, seen} = Reconciler.dedupe(findings, ctx.seen)
      %{blocking?: blocking?} = Reconciler.reconcile(fresh)
      ctx = %{ctx | seen: seen, rounds: ctx.rounds + 1}

      cond do
        blocking? and ctx.rounds < Reconciler.max_rounds() ->
          emit(ctx, :reconcile_reopen, %{round: ctx.rounds})
          implement_review_loop(ctx)

        blocking? ->
          # Out of rounds with unresolved blocking findings → escalate honestly.
          #
          # advance/2 is not guaranteed to succeed here and must not be hard
          # matched: it re-runs evaluate_stop/2 first, and by this point several
          # dispatch rounds have each charged tokens and cost, so an exhausted
          # budget returning {:halt, ctx} is an ordinary outcome — not a reason
          # to raise MatchError and crash a run that run/2 documents as
          # returning a bounded stop. Either way the mission stops here; the
          # only difference is whether the recorded reason is the escalation or
          # the budget that pre-empted it.
          ctx = %{ctx | reason: :max_rounds_exhausted}

          case advance(ctx, :human_review_required) do
            {:ok, ctx} -> finalize_stopped(ctx)
            {:halt, ctx} -> finalize_stopped(ctx)
          end

        true ->
          proceed_to_merge(ctx)
      end
    else
      {:halt, ctx} -> finalize_stopped(ctx)
    end
  end

  defp proceed_to_merge(ctx) do
    with {:ok, ctx} <- verify_claims(ctx),
         {:ok, ctx, package} <- require_complete_evidence(ctx),
         {:ok, ctx} <- advance(ctx, :ready_to_merge),
         {:ok, ctx} <- advance(ctx, :merging),
         {:ok, ctx} <- advance(ctx, :merged),
         {:ok, ctx} <- advance(ctx, :post_merge_verification),
         {:ok, ctx} <- advance(ctx, :completed) do
      {:ok,
       %{
         mission: ctx.mission,
         status: :completed,
         evidence: package,
         reason: nil,
         rounds: ctx.rounds
       }}
    else
      {:halt, ctx} -> finalize_stopped(ctx)
    end
  end

  # The evidence package is the merge gate, not a receipt printed afterwards.
  #
  # It used to be built only after the mission had already advanced through
  # :merged to :completed, and its `complete` flag was emitted informationally.
  # EvidencePackage's own moduledoc says a mission must not be marked merge-ready
  # unless complete?/1 holds, so a mission with unmet — or zero — acceptance
  # criteria was marked :merged and :completed anyway, which is the one outcome
  # this component exists to prevent. Built here, before :ready_to_merge, and an
  # incomplete package routes to :human_review_required instead.
  @spec require_complete_evidence(map()) :: {:ok, map(), EvidencePackage.t()} | {:halt, map()}
  defp require_complete_evidence(ctx) do
    package = EvidencePackage.build(ctx.mission, ctx.store)
    emit(ctx, :evidence_built, %{complete: package.complete})

    if EvidencePackage.complete?(package) do
      {:ok, ctx, package}
    else
      # "No criteria were declared" and "these criteria are unmet" are different
      # problems with different fixes, and reporting the first as an empty unmet
      # list named neither.
      reason =
        case package.acceptance_criteria do
          [] ->
            :no_acceptance_criteria

          criteria ->
            unmet =
              criteria
              |> Enum.reject(&(&1.status == :verified))
              |> Enum.map(& &1.criterion)

            {:evidence_incomplete, unmet}
        end

      # Map.put, not the update syntax: ctx has no :evidence key until a package
      # exists, and finalize_stopped reads it back out with Map.get.
      ctx = Map.put(%{ctx | reason: reason}, :evidence, package)

      case advance(ctx, :human_review_required) do
        {:ok, ctx} -> {:halt, ctx}
        {:halt, ctx} -> {:halt, ctx}
      end
    end
  end

  # --- Steps ---------------------------------------------------------------

  defp step_noop(ctx), do: {:ok, ctx}

  defp step_analyze(ctx) do
    dispatch(ctx, :analyst, :analyze, fn ctx, response ->
      record_claims_from_response(ctx, response)
    end)
  end

  defp step_implement(ctx) do
    dispatch(ctx, :implementer, :implement, fn ctx, response ->
      # Persist a patch artifact reference and an implementation claim.
      #
      # Normalised through Artifact.from_payload/2 rather than stored as the
      # provider's raw string-keyed maps: EvidencePackage.build/2 reads
      # artifacts with atom keys, so the raw form produced an evidence package
      # whose artifact list was entirely empty maps.
      artifacts =
        response
        |> Map.get("artifacts", [])
        |> Enum.map(&Artifact.from_payload(&1, mission_id: ctx.mission.id))

      store_put(ctx, :artifacts, artifacts)

      # The claims are recorded against the artifacts from the SAME response.
      # That is the only evidence link this layer can honestly assert: the
      # provider produced this claim alongside these artifacts. Anything wider
      # (any gate, any artifact in the mission) is not evidence for this claim.
      record_claims_from_response(ctx, response, Enum.map(artifacts, & &1.id))
    end)
  end

  defp step_gate(ctx) do
    gate =
      GateResult.new("compile+test", :passed,
        mission_id: ctx.mission.id,
        exit_code: 0,
        command: "mix test"
      )

    store_put_one(ctx, :gates, gate)
    emit(ctx, :gate_completed, %{gate: gate.gate, status: gate.status})
    {:ok, ctx}
  end

  defp step_review(ctx) do
    case dispatch(ctx, :reviewer, :review, fn ctx, _response -> ctx end) do
      {:ok, ctx} ->
        response = ctx[:last_response] || %{}
        {:ok, ctx, Map.get(response, "findings", [])}

      {:halt, ctx} ->
        {:halt, ctx}
    end
  end

  # Verify every proposed claim by attaching a gate/test evidence artifact.
  # A claim is verified by ITS OWN evidence, never by "some gate somewhere
  # passed". The previous rule took the first gate in the mission, fell back to
  # the gate's own id when it had no artifact_id (which it always does in this
  # slice — step_gate never sets one), and attached that single id to EVERY
  # claim. A compile+test gate therefore "verified" the analyst's "Architecture
  # is feasible", which is precisely the degradation claim.ex's doctrine exists
  # to prevent: verified must mean evidence-backed, not asserted.
  #
  # Claims arrive from a provider already carrying the artifact ids produced in
  # the same response (see step_implement). Verification confirms that link and
  # requires that no required gate is blocking; a claim with no evidence stays
  # :proposed, and stays out of the evidence package.
  defp verify_claims(ctx) do
    {store_mod, ref} = ctx.store
    claims = store_mod.list(ref, ctx.mission.id, :claims)
    gates = store_mod.list(ref, ctx.mission.id, :gates)

    blocked? = Enum.any?(gates, &GateResult.blocks_merge?/1)

    verified =
      Enum.map(claims, fn claim ->
        with false <- blocked?,
             [_ | _] = evidence <- claim.evidence_artifact_ids,
             {:ok, verified_claim} <- Claim.verify(claim, evidence, nil) do
          verified_claim
        else
          _ -> claim
        end
      end)

    # Overwrite the claims collection with the verified versions.
    replace_collection(ctx, :claims, verified)
    emit(ctx, :claims_verified, %{count: Enum.count(verified, &(&1.status == :verified))})
    {:ok, ctx}
  end

  # --- Dispatch ------------------------------------------------------------

  defp dispatch(ctx, role, intent, on_response) do
    provider = Map.fetch!(ctx.providers, role)
    {from, to} = participants_for(ctx, role)

    handoff =
      Handoff.new(intent,
        mission_id: ctx.mission.id,
        from_participant_id: from.id,
        to_participant_id: to.id
      )

    request = HandoffProtocol.build_request(handoff, ctx.mission, from, to)

    with :ok <- check_capability(to, intent),
         :ok <- HandoffProtocol.validate_request(request),
         {:ok, response} <- provider.execute(request, ctx.provider_opts),
         :ok <- HandoffProtocol.validate_response(response) do
      # A schema-valid response is not necessarily a successful one. `Handoff`
      # models :failed, :rejected and :needs_context as real outcomes and
      # providers emit them — MockClaude returns "failed" for its first attempt
      # under fail_first_attempt. Recording every schema-valid response as
      # :completed let a provider-reported failure through as success: its
      # claims and artifacts were persisted as if valid and the mission walked
      # on toward :ready_to_merge with nothing surfaced.
      status = handoff_status(response)

      # Recorded and charged before the outcome is judged, and deliberately so.
      # The exchange is what an operator needs in order to see WHY a mission
      # stopped, and a refused attempt still consumed provider tokens — dropping
      # either would make a rejected mission look like one that never
      # dispatched, and would under-report spend.
      ctx = record_exchange(ctx, handoff, request, response, status)

      case {status, charge_usage(ctx, response)} do
        {:completed, {:ok, ctx}} ->
          ctx = Map.put(ctx, :last_response, response)
          {:ok, on_response.(ctx, response)}

        {_other, {:ok, ctx}} ->
          {:halt, %{ctx | reason: {:handoff_not_completed, intent, status}}}

        {_any, {:error, {:budget_exceeded, dim}}} ->
          {:halt, %{ctx | reason: {:budget_exhausted, dim}}}
      end
    else
      {:error, {:budget_exceeded, dim}} ->
        {:halt, %{ctx | reason: {:budget_exhausted, dim}}}

      {:error, reason} ->
        {:halt, %{ctx | reason: {:handoff_failed, intent, reason}}}
    end
  end

  # Refuse an intent the target participant does not declare, before any call is
  # made. Participant.capable?/2 existed and was documented as the dispatch
  # guard, but nothing consulted it: the orchestrator would happily send
  # :implement to a review-only participant and find out from whatever the
  # adapter did with it. Capabilities now come from the adapter itself, so this
  # is a real check rather than a restatement of a hand-kept list.
  @spec check_capability(Participant.t(), Handoff.intent()) ::
          :ok | {:error, {:capability_missing, Handoff.intent(), Participant.type()}}
  defp check_capability(%Participant{} = to, intent) do
    if Participant.capable?(to, intent) do
      :ok
    else
      {:error, {:capability_missing, intent, to.type}}
    end
  end

  # Map the provider's reported status onto the Handoff status it represents.
  # An unrecognised value is :failed rather than :completed — an outcome this
  # code does not understand must not be read as success.
  @spec handoff_status(map()) :: Handoff.status()
  defp handoff_status(response) do
    case Map.get(response, "status") do
      "completed" -> :completed
      "failed" -> :failed
      "rejected" -> :rejected
      "needs_context" -> :needs_context
      _other -> :failed
    end
  end

  defp charge_usage(ctx, response) do
    usage = Map.get(response, "usage", %{})
    tokens = Map.get(usage, "input_tokens", 0) + Map.get(usage, "output_tokens", 0)
    cost = Map.get(usage, "cost", 0.0)

    with {:ok, budget} <- Prismatic.AIBridge.Budget.charge(ctx.mission.budget, :turns, 1),
         {:ok, budget} <- Prismatic.AIBridge.Budget.charge(budget, :tokens, tokens),
         {:ok, budget} <- Prismatic.AIBridge.Budget.charge(budget, :cost, cost) do
      {:ok, put_mission(ctx, %{ctx.mission | budget: budget})}
    end
  end

  defp record_exchange(ctx, handoff, request, response, status) do
    handoff = %{
      handoff
      | status: status,
        request_payload: request,
        response_payload: response
    }

    store_put_one(ctx, :handoffs, handoff)

    # The conversation is rebuilt in the store after each exchange rather than
    # only living in ctx. Store declares :conversations as a first-class
    # collection, but nothing ever wrote to it, so the full record of what was
    # said — turns, provider_message_id, per-turn token and cost accounting —
    # existed only in memory and vanished with the run. replace_collection, not
    # append: this is one accumulating conversation, not one per handoff.
    conversation =
      ctx.conversation
      |> Conversation.append(Turn.new(:user, content: Jason.encode!(request)))
      |> Conversation.append(
        Turn.new(:assistant,
          content: Map.get(response, "summary", ""),
          provider_message_id: Map.get(response, "handoff_id"),
          input_tokens: get_in(response, ["usage", "input_tokens"]) || 0,
          output_tokens: get_in(response, ["usage", "output_tokens"]) || 0,
          cost: get_in(response, ["usage", "cost"]) || 0.0
        )
      )

    ctx = %{ctx | conversation: conversation}
    replace_collection(ctx, :conversations, [conversation])

    # Named for what it records — an exchange happened — not for its outcome.
    # The outcome travels in `status`; a `:handoff_completed` event carrying
    # `status: :rejected` would be the same lie the hardcoded status was.
    event = if handoff.status == :completed, do: :handoff_completed, else: :handoff_not_completed
    emit(ctx, event, %{intent: handoff.intent, status: handoff.status})
    ctx
  end

  defp record_claims_from_response(ctx, response, evidence_artifact_ids \\ []) do
    claims =
      response
      |> Map.get("claims", [])
      |> Enum.map(fn c ->
        Claim.new(Map.get(c, "statement", "unspecified"),
          mission_id: ctx.mission.id,
          confidence: Map.get(c, "confidence", 0.5),
          evidence_artifact_ids: evidence_artifact_ids
        )
      end)

    Enum.each(claims, fn claim -> store_put_one(ctx, :claims, claim) end)
    ctx
  end

  # --- Store helpers -------------------------------------------------------

  defp store_put_one(ctx, collection, item) do
    {store_mod, ref} = ctx.store
    store_mod.put(ref, ctx.mission.id, collection, item)
    ctx
  end

  defp store_put(ctx, collection, items) when is_list(items) do
    Enum.each(items, fn item -> store_put_one(ctx, collection, item) end)
    ctx
  end

  # Overwrite a per-mission collection with `items`. Uses the store's optional
  # `replace/4` when available (e.g. `Store.Memory`); otherwise falls back to
  # appending verified copies, which `EvidencePackage` filters to `:verified`.
  defp replace_collection(ctx, collection, items) do
    {store_mod, ref} = ctx.store

    if function_exported?(store_mod, :replace, 4) do
      store_mod.replace(ref, ctx.mission.id, collection, items)
    else
      Enum.each(items, fn item -> store_mod.put(ref, ctx.mission.id, collection, item) end)
    end

    ctx
  end

  # --- Mission transition + events ----------------------------------------

  defp advance(ctx, to) do
    case StateMachine.evaluate_stop(ctx.mission, ctx.now) do
      {:stop, reason} ->
        {:halt, %{ctx | reason: reason}}

      :continue ->
        case StateMachine.transition(ctx.mission, to) do
          {:ok, mission} ->
            ctx = put_mission(ctx, mission)
            emit(ctx, :mission_transitioned, %{to: to})
            {:ok, ctx}

          {:error, reason} ->
            {:halt, %{ctx | reason: reason}}
        end
    end
  end

  defp put_mission(ctx, mission) do
    {store_mod, ref} = ctx.store
    store_mod.put_mission(ref, mission)
    %{ctx | mission: mission}
  end

  defp emit(ctx, event_type, payload) do
    {store_mod, ref} = ctx.store

    event =
      Event.new(event_type, mission_id: ctx.mission.id, payload: payload, actor: "orchestrator")

    store_mod.append_event(ref, event)
    :ok
  end

  defp finalize_stopped(ctx) do
    {:ok,
     %{
       mission: ctx.mission,
       status: ctx.mission.status,
       # A stop caused by incomplete evidence carries that package: it names the
       # unmet criteria, which is the whole reason the run stopped. Returning nil
       # would make the caller re-derive it to find out why.
       evidence: Map.get(ctx, :evidence),
       reason: ctx.reason,
       rounds: ctx.rounds
     }}
  end

  # --- Setup helpers -------------------------------------------------------

  defp validate_providers(%{analyst: a, implementer: i, reviewer: r}) do
    modules = Enum.uniq([a, i, r])

    case Enum.find(modules, fn m -> not Provider.implemented_by?(m) end) do
      nil -> :ok
      bad -> {:error, {:not_a_provider, bad}}
    end
  end

  defp validate_providers(_), do: {:error, :invalid_providers_map}

  # Capabilities are read from the adapter, not restated here. A hand-kept list
  # is a second source of truth that drifts from the module it describes, and
  # since dispatch/5 now refuses an intent the target cannot serve, drift would
  # mean refusing work a provider supports — or dispatching work it does not.
  defp build_participants(providers) do
    # One participant per ROLE, not per provider family. run/2 takes analyst,
    # implementer and reviewer as three independently swappable modules, but a
    # single "openai" participant built from providers.analyst served both the
    # analyze and review steps — so a reviewer configured as a different module
    # was described by the analyst's capabilities and provider name, and the
    # capability check consulted the wrong adapter.
    %{
      "system" => Participant.new(:system, capabilities: [:summarize]),
      "analyst" => role_participant(:openai_responses, providers.analyst),
      "reviewer" => role_participant(:openai_responses, providers.reviewer),
      "implementer" => role_participant(:claude_code, providers.implementer)
    }
  end

  defp role_participant(type, module) do
    Participant.new(type,
      provider: safe_provider_name(module),
      capabilities: provider_capabilities(module)
    )
  end

  defp provider_capabilities(module) do
    if function_exported?(module, :capabilities, 0), do: module.capabilities(), else: []
  end

  # Keyed by role, so a reviewer configured as a different module than the
  # analyst is described — and capability-checked — by its own adapter.
  defp participants_for(ctx, role),
    do: {ctx.participants["system"], Map.fetch!(ctx.participants, Atom.to_string(role))}

  defp safe_provider_name(module) do
    if function_exported?(module, :provider_name, 0), do: module.provider_name(), else: nil
  end
end
