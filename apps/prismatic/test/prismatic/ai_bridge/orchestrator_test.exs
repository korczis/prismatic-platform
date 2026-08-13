# Test doubles are defined first so they are compiled and loaded before the
# test module references them. `async: false` keeps this module out of the
# concurrent code-loading path (test-file modules are in-memory only, and
# `Code.ensure_loaded?/1` can transiently report them unloaded under async).
defmodule Prismatic.AIBridge.OrchestratorTest.EndlessReviewer do
  @moduledoc false
  @behaviour Prismatic.AIBridge.Provider

  @impl true
  def provider_name, do: :openai_responses
  @impl true
  def capabilities, do: [:review]
  @impl true
  def health(_opts), do: {:ok, %{status: :ok}}

  @impl true
  def execute(request, _opts) do
    # A unique detail each call defeats dedup, forcing max_rounds escalation.
    unique = System.unique_integer([:positive])

    {:ok,
     %{
       "schema_version" => "1.0.0",
       "handoff_id" => Map.get(request, "handoff_id"),
       "mission_id" => Map.get(request, "mission_id"),
       "status" => "completed",
       "summary" => "review",
       "findings" => [%{"kind" => "bug", "severity" => "blocking", "detail" => "issue-#{unique}"}],
       "usage" => %{"input_tokens" => 10, "output_tokens" => 10, "cost" => 0.001}
     }}
  end
end

defmodule Prismatic.AIBridge.OrchestratorTest.NotAProvider do
  @moduledoc false
  def hello, do: :world
end

# Answers every handoff with a schema-valid response whose status is NOT
# "completed". The orchestrator used to hardcode :completed when recording an
# exchange and never read this field, so a provider saying "no" was persisted as
# success and the mission walked on to :ready_to_merge.
defmodule Prismatic.AIBridge.OrchestratorTest.RefusingProvider do
  @moduledoc false
  @behaviour Prismatic.AIBridge.Provider

  @impl true
  def provider_name, do: :openai_responses
  @impl true
  def capabilities, do: [:analyze, :review, :implement]
  @impl true
  def health(_opts), do: {:ok, %{status: :ok}}

  @impl true
  def execute(request, opts) do
    {:ok,
     %{
       "schema_version" => "1.0.0",
       "handoff_id" => Map.get(request, "handoff_id"),
       "mission_id" => Map.get(request, "mission_id"),
       "status" => Keyword.get(opts, :refuse_with, "failed"),
       "summary" => "refused",
       "claims" => [%{"statement" => "Feature implemented with tests", "confidence" => 0.9}],
       "usage" => %{"input_tokens" => 10, "output_tokens" => 10, "cost" => 0.001}
     }}
  end
end

defmodule Prismatic.AIBridge.OrchestratorTest do
  use ExUnit.Case, async: false

  alias Prismatic.AIBridge.{Artifact, EvidencePackage, Mission, Orchestrator}
  alias Prismatic.AIBridge.OrchestratorTest.{EndlessReviewer, NotAProvider, RefusingProvider}
  alias Prismatic.AIBridge.Provider.{MockClaude, MockOpenAI}
  alias Prismatic.AIBridge.Store.Memory

  defp providers do
    %{analyst: MockOpenAI, implementer: MockClaude, reviewer: MockOpenAI}
  end

  defp start_store do
    {:ok, ref} = Memory.start_link()
    {Memory, ref}
  end

  defp mission(attrs \\ []) do
    Mission.new(
      Keyword.merge(
        [
          title: "AI collaboration bus slice",
          description: "Implement the vertical slice",
          acceptance_criteria: ["Feature implemented with tests"]
        ],
        attrs
      )
    )
  end

  describe "happy path (mission → completion)" do
    test "runs the full slice and produces a complete evidence package" do
      store = start_store()
      {:ok, result} = Orchestrator.run(mission(), store: store, providers: providers())

      assert result.status == :completed
      assert result.reason == nil
      # converged via dedup after the reviewer's repeat blocking finding was seen
      assert result.rounds == 2

      assert %{} = pkg = result.evidence
      assert EvidencePackage.complete?(pkg)
      assert Enum.all?(pkg.acceptance_criteria, &(&1.status == :verified))
      assert pkg.claims != []
    end

    test "persists mission, events, handoffs and verified claims in the store" do
      {Memory, ref} = store = start_store()
      m = mission()
      {:ok, _result} = Orchestrator.run(m, store: store, providers: providers())

      # Mission state lives in the store (owned by Prismatic), not the orchestrator.
      assert {:ok, persisted} = Memory.fetch_mission(ref, m.id)
      assert persisted.status == :completed

      events = Memory.list_events(ref, m.id)
      types = Enum.map(events, & &1.event_type)
      assert :mission_created in types
      assert :mission_transitioned in types
      assert :handoff_completed in types
      assert :evidence_built in types

      # append-only: sequences are strictly increasing
      seqs = Enum.map(events, & &1.sequence)
      assert seqs == Enum.sort(seqs)

      handoffs = Memory.list(ref, m.id, :handoffs)
      intents = Enum.map(handoffs, & &1.intent)
      assert :analyze in intents
      assert :implement in intents
      assert :review in intents

      # A claim is verified by its own evidence, never by "some gate passed".
      # The implementer's claim arrives with the patch artifact from the same
      # response and is verified; the analyst's "Architecture is feasible" comes
      # with nothing and stays :proposed. Verifying it from an unrelated
      # compile+test gate is exactly the degradation claim.ex forbids.
      claims = Memory.list(ref, m.id, :claims)
      {verified, unverified} = Enum.split_with(claims, &(&1.status == :verified))

      assert verified != []
      assert Enum.all?(verified, &(&1.evidence_artifact_ids != []))
      assert Enum.all?(unverified, &(&1.evidence_artifact_ids == []))
      assert Enum.all?(unverified, &(&1.status == :proposed))
    end

    test "records a bidirectional conversation with provider message linkage" do
      {Memory, ref} = store = start_store()
      m = mission()
      {:ok, _result} = Orchestrator.run(m, store: store, providers: providers())

      # Every completed handoff produced a user+assistant turn pair.
      handoffs = Memory.list(ref, m.id, :handoffs)

      assert Enum.all?(handoffs, fn h ->
               h.request_payload != nil and h.response_payload != nil
             end)
    end
  end

  describe "bounded reconciliation" do
    test "escalates to human review when blocking findings never clear" do
      # A reviewer that returns a *distinct* blocking finding every call never
      # dedupes, so the loop must hit max_rounds and escalate honestly.
      store = start_store()

      {:ok, result} =
        Orchestrator.run(mission(),
          store: store,
          providers: %{analyst: MockOpenAI, implementer: MockClaude, reviewer: EndlessReviewer}
        )

      assert result.status == :human_review_required
      assert result.reason == :max_rounds_exhausted
      assert result.rounds == 3
      assert result.evidence == nil
    end
  end

  describe "budget enforcement" do
    test "stops before completion when the turn budget is exhausted" do
      store = start_store()

      {:ok, result} =
        Orchestrator.run(mission(budget: [max_turns: 1]),
          store: store,
          providers: providers()
        )

      refute result.status == :completed
      assert match?({:budget_exhausted, _}, result.reason) or result.reason == :budget_exhausted
    end
  end

  describe "provider-reported failure" do
    for status <- ["failed", "rejected", "needs_context"] do
      test "a #{status} handoff halts the mission instead of counting as success" do
        {Memory, ref} = store = start_store()
        m = mission()

        {:ok, result} =
          Orchestrator.run(m,
            store: store,
            providers: %{
              analyst: RefusingProvider,
              implementer: MockClaude,
              reviewer: MockOpenAI
            },
            provider_opts: [refuse_with: unquote(status)]
          )

        refute result.status == :completed
        assert {:handoff_not_completed, :analyze, _} = result.reason

        # The refusal is recorded as what it was, not as a completion.
        [handoff] = Memory.list(ref, m.id, :handoffs)
        assert handoff.status == String.to_existing_atom(unquote(status))
        assert handoff.response_payload["status"] == unquote(status)

        types = ref |> Memory.list_events(m.id) |> Enum.map(& &1.event_type)
        assert :handoff_not_completed in types
        refute :handoff_completed in types
      end
    end

    test "a refused mission never reaches a complete evidence package" do
      # The refusing provider still returns a claim matching the acceptance
      # criterion. Before the fix that claim was persisted from a failed handoff
      # and could carry the mission to merge-readiness.
      store = start_store()

      {:ok, result} =
        Orchestrator.run(mission(),
          store: store,
          providers: %{
            analyst: RefusingProvider,
            implementer: MockClaude,
            reviewer: MockOpenAI
          }
        )

      refute result.status == :completed
      assert result.evidence == nil or not EvidencePackage.complete?(result.evidence)
    end

    test "a status outside the schema enum is rejected before it can be read as success" do
      # Two independent guards have to agree that an unknown status is not a
      # completion: the response schema's enum rejects it here, and
      # handoff_status/1 maps anything it does not recognise to :failed rather
      # than :completed if a future schema ever widens.
      store = start_store()

      {:ok, result} =
        Orchestrator.run(mission(),
          store: store,
          providers: %{
            analyst: RefusingProvider,
            implementer: MockClaude,
            reviewer: MockOpenAI
          },
          provider_opts: [refuse_with: "something_new"]
        )

      refute result.status == :completed
      assert {:handoff_failed, :analyze, {:schema_invalid, _}} = result.reason
    end
  end

  describe "capability fail-fast" do
    test "an intent the target cannot serve is refused before the provider is called" do
      # Participant.capable?/2 was documented as the dispatch guard but nothing
      # consulted it: :implement went to a review-only participant and the
      # orchestrator learned what happened from whatever the adapter did with it.
      store = start_store()

      {:ok, result} =
        Orchestrator.run(mission(),
          store: store,
          providers: %{
            analyst: MockOpenAI,
            # MockOpenAI declares no :implement capability.
            implementer: MockOpenAI,
            reviewer: MockOpenAI
          }
        )

      refute result.status == :completed

      assert {:handoff_failed, :implement, {:capability_missing, :implement, :claude_code}} =
               result.reason
    end

    test "participant capabilities come from the adapter, not a hand-kept list" do
      # A restated list drifts from the module it describes, and with dispatch
      # now refusing on it, drift means refusing work a provider supports.
      store = start_store()
      {:ok, result} = Orchestrator.run(mission(), store: store, providers: providers())

      # Every intent the happy path dispatches is one the adapters declare.
      assert result.status == :completed
      assert :implement in MockClaude.capabilities()
      assert :analyze in MockOpenAI.capabilities()
      assert :review in MockOpenAI.capabilities()
    end
  end

  describe "conversation persistence" do
    test "the accumulated conversation is stored, not just held in memory" do
      # Store declares :conversations as a first-class collection but nothing
      # ever wrote to it, so the record of what was actually said — turns,
      # provider_message_id, per-turn token and cost accounting — lived only in
      # the run's context and vanished with it.
      {Memory, ref} = store = start_store()
      m = mission()

      {:ok, _result} = Orchestrator.run(m, store: store, providers: providers())

      assert [conversation] = Memory.list(ref, m.id, :conversations)
      assert length(conversation.turns) > 0

      # One accumulating conversation, not one per handoff.
      sequences = Enum.map(conversation.turns, & &1.sequence)
      assert sequences == Enum.sort(sequences)
      assert sequences == Enum.uniq(sequences)

      roles = conversation.turns |> Enum.map(& &1.role) |> Enum.uniq()
      assert :user in roles
      assert :assistant in roles
    end
  end

  describe "evidence gates the merge" do
    test "a mission with no acceptance criteria is not marked merged or completed" do
      # The package used to be built only after the mission had already advanced
      # through :merged to :completed, and its complete flag was informational.
      # EvidencePackage's moduledoc says a mission must not be marked merge-ready
      # unless complete?/1 holds; with no criteria the package is never complete,
      # so this run must stop rather than self-certify.
      store = start_store()

      {:ok, result} =
        Orchestrator.run(mission(acceptance_criteria: []),
          store: store,
          providers: providers()
        )

      refute result.status == :completed
      refute result.status == :merged
      assert result.mission.status == :human_review_required

      # Named as its own problem: "no criteria were declared" and "these criteria
      # are unmet" have different fixes, and an empty unmet list named neither.
      assert result.reason == :no_acceptance_criteria
    end

    test "an unmet acceptance criterion stops the run and names what is missing" do
      store = start_store()

      {:ok, result} =
        Orchestrator.run(
          mission(acceptance_criteria: ["Migrations are reversible end to end"]),
          store: store,
          providers: providers()
        )

      refute result.status == :completed
      assert {:evidence_incomplete, unmet} = result.reason
      assert "Migrations are reversible end to end" in unmet

      # The package that caused the stop comes back with it — the caller should
      # not have to rebuild it to learn why.
      refute EvidencePackage.complete?(result.evidence)
    end
  end

  describe "artifact evidence chain" do
    test "provider artifacts survive into the evidence package as real entries" do
      {Memory, ref} = store = start_store()
      m = mission()

      {:ok, result} = Orchestrator.run(m, store: store, providers: providers())

      artifacts = Memory.list(ref, m.id, :artifacts)
      assert artifacts != []

      # One per implement round — the reconcile loop implements again after a
      # blocking review, and each round's patch is its own artifact.
      for artifact <- artifacts do
        assert %Artifact{} = artifact
        assert artifact.kind == :patch
        assert artifact.name == "changes.diff"
        assert artifact.sha256 == "deadbeef"
        assert artifact.mission_id == m.id
      end

      # Stored as raw string-keyed provider maps, these came out of
      # EvidencePackage.build/2's Map.take/2 as empty maps — an evidence chain
      # that looked present and carried nothing.
      assert result.evidence.artifacts != []

      for pkg_artifact <- result.evidence.artifacts do
        assert pkg_artifact != %{}
        assert pkg_artifact.sha256 == "deadbeef"
        assert pkg_artifact.name == "changes.diff"
      end
    end
  end

  describe "bounded stop when rounds and budget run out together" do
    test "an exhausted budget at max rounds returns a stop, not a MatchError" do
      # The escalation branch hard-matched {:ok, ctx} = advance(...). advance/2
      # re-runs evaluate_stop/2, and after several dispatch rounds each charging
      # tokens the budget can be gone — so the documented bounded stop raised
      # instead. The endless reviewer guarantees max_rounds is reached; the tight
      # token budget guarantees the budget goes with it.
      store = start_store()

      assert {:ok, result} =
               Orchestrator.run(mission(budget: [max_tokens: 60]),
                 store: store,
                 providers: %{
                   analyst: MockOpenAI,
                   implementer: MockClaude,
                   reviewer: EndlessReviewer
                 }
               )

      refute result.status == :completed
      assert result.reason != nil
    end
  end

  describe "unlimited budget dimensions" do
    test "a mission with an unlimited dimension still dispatches" do
      # Budget documents nil as "unlimited", but the request schema types the
      # budget fields as integer/number with no null. Emitting the nil made
      # validate_request/1 reject the very first dispatch.
      store = start_store()

      {:ok, result} =
        Orchestrator.run(mission(budget: [max_cost: nil, max_tokens: nil]),
          store: store,
          providers: providers()
        )

      refute match?({:handoff_failed, _, {:schema_invalid, _}}, result.reason)
      assert result.status == :completed
    end
  end

  describe "configuration validation" do
    test "rejects a module that does not implement the Provider port" do
      store = start_store()

      assert {:error, {:not_a_provider, NotAProvider}} =
               Orchestrator.run(mission(),
                 store: store,
                 providers: %{
                   analyst: NotAProvider,
                   implementer: MockClaude,
                   reviewer: MockOpenAI
                 }
               )
    end
  end
end
