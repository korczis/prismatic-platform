defmodule PrismaticOsintSocialMedia.PolicyEngine do
  @moduledoc """
  Canonical Policy Evaluation Engine for Governed Operations.

  Evaluates `%OperationRequest{}` against authority, scope, rules of engagement,
  the capability taxonomy, and safety boundaries, and fails closed.

  ## Order of evaluation

    1. **Shape.** A request that is not a well-formed `OperationRequest` (or a
       map `OperationRequest.new/1` accepts) is denied as malformed.
    2. **Integrity.** The `AuthorizationContext` MAC, and the MAC of an attached
       `RestrictedEngagement`, must verify under the node key. A context or
       engagement edited after construction, or built by hand, is denied with
       `"integrity_check_failed"` before any of its fields is read.
    3. **Boundaries** (one ordered table, `checks/0`). The first boundary crossed
       gives the verdict's reason; `violations` lists every boundary crossed.
       Capability validity, authority type, environment
       (`#{inspect(PrismaticOsintSocialMedia.RequestVocabulary.values(:environment))}`),
       the context's `:revoked` status (the durable `RevocationRegistry` is
       consulted by `RestrictedExecutor`, not here), authorization validity window, attached engagement (id,
       activity window), RoE `time_window`, emergency stop, unenforceable
       constraints, prohibited capabilities (auth context, then engagement
       denials), the permitted whitelist (auth context, then engagement grants),
       target scope (RoE `target_set`, auth `target_scope`, engagement
       `target_scope`), action, and dual-use authority.
    4. **Human approval.** An approval-gated capability, or a `:high`/`:critical`
       expected impact, yields `:require_approval`. Nothing in the request can
       satisfy this gate: neither `metadata` nor `approval_chain` (a provenance
       record, never an approval) is consulted. Only `lift_approval/2` — which
       requires a signed approval grant from `ExecutionGrant.issue_approval/7`,
       approved by someone other than the operator — turns it into `:allow`.

  Allow-lists are allow-lists: an empty `permitted_capabilities` or engagement
  `capability_grants` admits nothing (an empty `target_scope` is already refused
  by the constructors), and `"*"` must be listed explicitly to admit
  everything. Exclusion lists read `"*"` the same way: `"*"` in
  `prohibited_capabilities` or `capability_denials` excludes every capability.

  ## Dependencies outside this module

  `lift_approval/2` verifies grants with `ExecutionGrant` (`verify/7`,
  `approval?/1`); its only caller is `RestrictedExecutor`, which also claims
  the grant for single use. Both modules are separate; nothing here claims,
  consumes or audits a grant.

  ## Unenforceable constraints

  Some declared limits have no request field to be checked against:
  RoE `allowed_data`, `forbidden_data`, `account_scope`, `infrastructure_scope`
  and `retention_days`; the auth context's `geographic_scope` (anything but the
  default `["*"]`); an attached engagement's `approved_identifiers` and
  `approved_infrastructure`. A request under any of them set is denied with
  `"unenforceable_constraint"` instead of the limit being silently ignored.

  ## Sealed decisions

  Every decision from `evaluate/1` carries `request_id` = `request_id/1` of the
  evaluated request (a digest of its canonical fields) and `seal` = a node-key MAC
  over the whole decision. Providers act only on a decision for which
  `authentic?/2` holds for the request they are handed, so a hand-built
  `PolicyDecision.allow/4`, a decision edited after evaluation, or a decision
  evaluated for a different request is refused.

  `:require_escalation` exists on `PolicyDecision` but no check produces it.
  """

  alias PrismaticOsintSocialMedia.{
    Attrs,
    AuthorizationContext,
    CapabilityTaxonomy,
    ExecutionGrant,
    NodeMac,
    OperationRequest,
    PolicyDecision,
    RequestVocabulary,
    RestrictedEngagement,
    RulesOfEngagement
  }

  @environments RequestVocabulary.values(:environment)
  @data_classifications RequestVocabulary.values(:data_classification)
  @impacts RequestVocabulary.values(:expected_impact)
  @seal_domain :policy_decision

  @doc """
  Evaluates an OperationRequest against all governing policies and boundaries.
  """
  @spec evaluate(OperationRequest.t() | map()) ::
          {:allow, PolicyDecision.t()}
          | {:require_approval, PolicyDecision.t()}
          | {:deny, PolicyDecision.t()}
  def evaluate(request) do
    start_time = System.monotonic_time()

    decision =
      case normalize_request(request) do
        {:ok, %OperationRequest{} = req} ->
          run_policy_checks(req)

        {:error, errors} ->
          PolicyDecision.deny("req-invalid", "Malformed operation request", errors)
      end

    emit_telemetry(decision, start_time)
    {decision.verdict, decision}
  end

  @doc "The environments a request may declare."
  @spec environments() :: [atom()]
  def environments, do: @environments

  @doc """
  The id of `req`: `"req-"` followed by the SHA-256 of a deterministic
  encoding of a canonical projection of the request — everything a decision
  depends on, and nothing else:

    * `capability`, `action`, `target`, `purpose`, `environment`,
      `expected_impact`, `data_classification`, `evidence_requirements`,
      `operator_identity`, `engagement_id` and `metadata` (which carries an
      attached approval grant);
    * `requested_at`, in UTC at microsecond precision, so equal instants give
      equal ids whatever their representation;
    * the authorization context by `id` and `integrity_mac`, and an attached
      engagement by `id` and `integrity_mac` (the MACs stand for every other
      field of those records).

  Two requests built from the same values have the same id; changing any of
  these values changes it, so a decision is bound to exactly the request it
  was evaluated for.
  """
  @spec request_id(OperationRequest.t()) :: String.t()
  def request_id(%OperationRequest{} = req) do
    digest =
      req
      |> canonical_request()
      |> :erlang.term_to_binary([:deterministic])
      |> then(&:crypto.hash(:sha256, &1))
      |> Base.encode16(case: :lower)

    "req-" <> digest
  end

  defp canonical_request(%OperationRequest{} = req) do
    {:operation_request_v2, req.capability, req.action, req.target, req.purpose, req.environment,
     req.expected_impact, req.data_classification, req.evidence_requirements,
     req.operator_identity, req.engagement_id, req.metadata,
     Attrs.canonical_datetime(req.requested_at), record_ref(req.authorization_context),
     record_ref(req.engagement)}
  end

  defp record_ref(%{id: id, integrity_mac: mac}), do: {id, mac}
  defp record_ref(other), do: other

  @doc """
  True only for a decision sealed by this engine (or `lift_approval/2`) for
  exactly `req`: its `request_id` is `request_id(req)` and its `seal` verifies.
  """
  @spec authentic?(term(), term()) :: boolean()
  def authentic?(%PolicyDecision{} = decision, %OperationRequest{} = req) do
    decision.request_id == request_id(req) and
      NodeMac.valid?(@seal_domain, seal_fields(decision), decision.seal)
  end

  def authentic?(_decision, _req), do: false

  @doc """
  Turns an authentic `:require_approval` decision for `req` into a sealed
  `:allow` decision, if and only if `req.metadata.execution_grant` is an approval
  grant from `ExecutionGrant.issue_approval/7` that

    * verifies (keyed signature, expiry) against the request's engagement
      (authorization context id), operator, capability, target, and its metadata
      without the grant;
    * carries a signed `approved_by` that is not the requesting operator.

  Single use is not checked here; `RestrictedExecutor` claims the grant.

  Errors: `{:requires_approval, approvers}` without a grant,
  `{:invalid_execution_grant, reason}` for a grant that fails,
  `:unsealed_policy_decision` for a decision `authentic?/2` rejects,
  `:not_an_approval_decision` for any other verdict.
  """
  @spec lift_approval(PolicyDecision.t(), OperationRequest.t()) ::
          {:ok, PolicyDecision.t(), ExecutionGrant.t()} | {:error, term()}
  def lift_approval(
        %PolicyDecision{verdict: :require_approval} = decision,
        %OperationRequest{} = req
      ) do
    with :ok <- ensure_authentic(decision, req),
         {:ok, grant} <- attached_grant(decision, req),
         :ok <- verify_grant(grant, req),
         :ok <- ensure_approval_grant(grant, req),
         {:seal, {:ok, allowed}} <- {:seal, seal(%{decision | verdict: :allow, allowed?: true})} do
      {:ok, allowed, grant}
    else
      # Only the seal step's failure is a missing key; every other step's
      # error passes through with its own cause.
      {:seal, {:error, _message}} ->
        {:error, {:invalid_execution_grant, :grant_signing_key_unavailable}}

      {:error, reason} ->
        {:error, reason}
    end
  end

  def lift_approval(%PolicyDecision{}, _req), do: {:error, :not_an_approval_decision}

  ## Request shape

  defp normalize_request(%OperationRequest{} = req), do: well_formed(req)

  defp normalize_request(%{} = map) do
    case OperationRequest.new(map) do
      {:ok, req} -> well_formed(req)
      {:error, errors} -> {:error, errors}
    end
  end

  defp normalize_request(_other), do: {:error, ["Invalid request type"]}

  # Guards the checks below against a hand-built struct they would crash on.
  defp well_formed(
         %OperationRequest{
           capability: cap,
           action: action,
           target: target,
           requested_at: %DateTime{},
           metadata: %{},
           authorization_context: %AuthorizationContext{
             rules_of_engagement: %RulesOfEngagement{}
           },
           engagement: engagement,
           operator_identity: operator,
           data_classification: classification,
           expected_impact: impact,
           evidence_requirements: evidence
         } = req
       )
       when is_binary(cap) and is_binary(action) and is_binary(target) and
              (is_nil(engagement) or is_struct(engagement, RestrictedEngagement)) and
              is_binary(operator) and operator != "" and
              classification in @data_classifications and impact in @impacts and
              is_list(evidence) do
    # `environment` is a boundary (`invalid_environment`), not shape.
    if known_evidence?(evidence),
      do: {:ok, req},
      else: {:error, ["malformed operation request"]}
  end

  defp well_formed(%OperationRequest{}), do: {:error, ["malformed operation request"]}

  defp known_evidence?([]), do: true

  defp known_evidence?([requirement | rest]) do
    requirement in RequestVocabulary.values(:evidence_requirement) and known_evidence?(rest)
  end

  defp known_evidence?(_improper), do: false

  ## Evaluation

  defp run_policy_checks(%OperationRequest{} = req) do
    req_id = request_id(req)

    decision =
      case integrity_failures(req) do
        [] ->
          evaluate_boundaries(req, req_id)

        failed ->
          PolicyDecision.deny(
            req_id,
            "Integrity verification failed for: #{Enum.join(failed, ", ")}",
            ["integrity_check_failed"]
          )
      end

    case seal(decision) do
      {:ok, sealed} ->
        sealed

      {:error, message} ->
        PolicyDecision.deny(req_id, "Cannot seal policy decision: #{message}", [
          "integrity_check_failed"
        ])
    end
  end

  defp integrity_failures(%OperationRequest{authorization_context: auth, engagement: eng}) do
    [
      {"authorization_context", AuthorizationContext.verify_integrity(auth)},
      {"engagement", if(eng, do: RestrictedEngagement.verify_integrity(eng), else: :ok)}
    ]
    |> Enum.reject(&match?({_subject, :ok}, &1))
    |> Enum.map(&elem(&1, 0))
  end

  defp evaluate_boundaries(req, req_id) do
    auth = req.authorization_context
    ctx = %{req: req, auth: auth, roe: auth.rules_of_engagement, eng: req.engagement}

    case Enum.filter(checks(), fn {_violation, violated?, _message} -> violated?.(ctx) end) do
      [] ->
        approval_or_allow(ctx, req_id)

      [{_first, _violated?, message} | _] = crossed ->
        PolicyDecision.deny(
          req_id,
          message.(ctx),
          crossed |> Enum.map(&elem(&1, 0)) |> Enum.uniq()
        )
    end
  end

  # {violation, violated?(ctx), reason(ctx)} in precedence order. The verdict
  # and the violation report both read this one table, so they cannot disagree.
  defp checks do
    [
      {"unsupported_capability", &(not CapabilityTaxonomy.valid?(&1.req.capability)),
       &"Unknown or invalid capability identifier: #{&1.req.capability}"},
      {"invalid_authority_type",
       &(&1.auth.authority_type not in AuthorizationContext.valid_authority_types()),
       &"Unknown authority type #{inspect(&1.auth.authority_type)}"},
      {"invalid_environment", &(&1.req.environment not in @environments),
       &"Unknown environment #{inspect(&1.req.environment)}; expected one of #{inspect(@environments)}"},
      {"authorization_revoked", &(&1.auth.status == :revoked),
       fn _ctx -> "Authorization context has been revoked" end},
      {"authorization_expired", &authorization_expired?/1,
       fn _ctx -> "Authorization context has expired or is outside valid time window" end},
      {"engagement_mismatch", &engagement_mismatch?/1,
       &"Attached engagement #{&1.eng.id} is not the request's engagement #{&1.req.engagement_id}"},
      {"engagement_inactive",
       &(not is_nil(&1.eng) and not RestrictedEngagement.active_now?(&1.eng, &1.req.requested_at)),
       &"Engagement #{&1.eng.id} is not active at the time of the request"},
      {"outside_time_window",
       &(not RulesOfEngagement.within_time_window?(&1.roe, &1.req.requested_at)),
       fn _ctx -> "Request falls outside the Rules of Engagement time window" end},
      {"emergency_stop_active", &(&1.roe.emergency_stop != false),
       fn _ctx -> "Emergency stop is active for this Rules of Engagement" end},
      {"unenforceable_constraint", &(unenforceable_constraints(&1) != []),
       &"Declared constraints cannot be enforced for this request: #{Enum.join(unenforceable_constraints(&1), ", ")}"},
      {"prohibited_capability", &listed?(&1.auth.prohibited_capabilities, &1.req.capability),
       &"Capability #{&1.req.capability} is explicitly prohibited in authorization scope"},
      {"engagement_capability_denied",
       &(not is_nil(&1.eng) and listed?(&1.eng.capability_denials, &1.req.capability)),
       &"Capability #{&1.req.capability} is denied by engagement #{&1.eng.id}"},
      {"capability_not_permitted",
       &(not listed?(&1.auth.permitted_capabilities, &1.req.capability)),
       &"Capability #{&1.req.capability} is not in permitted capabilities whitelist"},
      {"engagement_capability_not_granted",
       &(not is_nil(&1.eng) and not listed?(&1.eng.capability_grants, &1.req.capability)),
       &"Capability #{&1.req.capability} is not granted by engagement #{&1.eng.id}"},
      {"target_out_of_scope", &(not RulesOfEngagement.target_allowed?(&1.roe, &1.req.target)),
       &"Target '#{&1.req.target}' is outside declared Rules of Engagement scope"},
      {"target_out_of_authorization_scope",
       &(not RulesOfEngagement.target_matches?(&1.auth.target_scope, &1.req.target)),
       &"Target '#{&1.req.target}' is outside the authorization context's target_scope"},
      {"target_out_of_engagement_scope",
       &(not is_nil(&1.eng) and
           not RulesOfEngagement.target_matches?(&1.eng.target_scope, &1.req.target)),
       &"Target '#{&1.req.target}' is outside engagement #{&1.eng.id}'s target_scope"},
      {"action_forbidden", &(not RulesOfEngagement.action_allowed?(&1.roe, &1.req.action)),
       &"Action '#{&1.req.action}' is forbidden or not allowed by Rules of Engagement"},
      {"unauthorized_dual_use",
       &(CapabilityTaxonomy.dual_use?(&1.req.capability) and not valid_dual_use_authority?(&1)),
       fn _ctx ->
         "Dual-use security research capability requires owned asset, explicit pentest, " <>
           "or lab simulation authority (production for owned assets only where the RoE allows it)"
       end}
    ]
  end

  defp authorization_expired?(%{auth: auth, req: req}) do
    auth.status != :revoked and
      (auth.status == :expired or not AuthorizationContext.valid_now?(auth, req.requested_at))
  end

  defp engagement_mismatch?(%{eng: nil}), do: false
  defp engagement_mismatch?(%{req: %{engagement_id: nil}}), do: false
  defp engagement_mismatch?(%{eng: eng, req: req}), do: req.engagement_id != eng.id

  # An allow-list: empty admits nothing, "*" admits every capability.
  defp listed?(allowed, cap), do: "*" in allowed or cap in allowed

  defp unenforceable_constraints(%{roe: roe, auth: auth, eng: eng}) do
    [
      {"rules_of_engagement.allowed_data", roe.allowed_data != []},
      {"rules_of_engagement.forbidden_data", roe.forbidden_data != []},
      {"rules_of_engagement.account_scope", roe.account_scope != []},
      {"rules_of_engagement.infrastructure_scope", roe.infrastructure_scope != []},
      {"rules_of_engagement.retention_days", not is_nil(roe.retention_days)},
      {"authorization_context.geographic_scope", auth.geographic_scope != ["*"]},
      {"engagement.approved_identifiers", not is_nil(eng) and eng.approved_identifiers != []},
      {"engagement.approved_infrastructure",
       not is_nil(eng) and eng.approved_infrastructure != []}
    ]
    |> Enum.filter(&elem(&1, 1))
    |> Enum.map(&elem(&1, 0))
  end

  defp valid_dual_use_authority?(%{auth: auth, req: req, roe: roe}) do
    case {auth.authority_type, req.environment} do
      {:owned_asset, :production} -> roe.allow_production == true
      {:owned_asset, _} -> true
      {:internal_security_test, _} -> true
      {:explicit_pentest_authorization, _} -> true
      {:laboratory_simulation, _} -> true
      {:academic_research_protocol, env} when env in [:lab_fixture, :staging] -> true
      {:government_mandate, _} -> true
      {:incident_response_authority, _} -> true
      _ -> false
    end
  end

  defp approval_or_allow(%{req: req, roe: roe}, req_id) do
    if requires_approval?(req) do
      PolicyDecision.require_approval(
        req_id,
        "Elevated action #{req.capability} against #{req.target} requires explicit human approval",
        required_approvers_for(req)
      )
    else
      PolicyDecision.allow(
        req_id,
        "Operation complies with authority, scope, and rules of engagement",
        %{
          rate_limit: roe.rate_limits,
          evidence_capture: roe.evidence_capture,
          environment: req.environment
        },
        req.evidence_requirements
      )
    end
  end

  defp requires_approval?(%OperationRequest{capability: cap, expected_impact: impact}) do
    CapabilityTaxonomy.requires_approval?(cap) or impact in [:high, :critical]
  end

  defp required_approvers_for(%OperationRequest{capability: cap}) do
    cond do
      String.starts_with?(cap, "social.interact.") ->
        ["engagement_lead", "communications_supervisor"]

      String.starts_with?(cap, "security.") ->
        ["security_lead", "compliance_officer"]

      String.starts_with?(cap, "research.") ->
        ["principal_investigator"]

      true ->
        ["operator_supervisor"]
    end
  end

  ## Approval lift

  defp ensure_authentic(decision, req) do
    if authentic?(decision, req), do: :ok, else: {:error, :unsealed_policy_decision}
  end

  defp attached_grant(decision, %OperationRequest{metadata: metadata}) do
    case Map.get(metadata, :execution_grant) do
      %ExecutionGrant{} = grant -> {:ok, grant}
      _none -> {:error, {:requires_approval, decision.required_approvers}}
    end
  end

  # The grant was issued over the request's parameters, which cannot include the
  # grant itself, so it is verified against the metadata without it.
  defp verify_grant(grant, req) do
    case ExecutionGrant.verify(
           grant,
           req.authorization_context.id,
           req.operator_identity,
           req.capability,
           req.target,
           Map.delete(req.metadata, :execution_grant)
         ) do
      :ok -> :ok
      {:error, reason} -> {:error, {:invalid_execution_grant, reason}}
    end
  end

  defp ensure_approval_grant(%ExecutionGrant{approved_by: approver} = grant, req) do
    cond do
      not ExecutionGrant.approval?(grant) ->
        {:error, {:invalid_execution_grant, :grant_not_approved}}

      approver == req.operator_identity ->
        {:error, {:invalid_execution_grant, :grant_self_approved}}

      true ->
        :ok
    end
  end

  ## Sealing

  defp seal(%PolicyDecision{} = decision) do
    case NodeMac.sign(@seal_domain, seal_fields(decision)) do
      {:ok, mac} -> {:ok, %{decision | seal: mac}}
      {:error, message} -> {:error, message}
    end
  end

  defp seal_fields(%PolicyDecision{} = decision) do
    decision |> Map.from_struct() |> Map.delete(:seal)
  end

  defp emit_telemetry(decision, start_time) do
    duration = System.monotonic_time() - start_time

    :telemetry.execute(
      [:prismatic, :policy, :evaluation],
      %{duration: duration},
      %{
        verdict: decision.verdict,
        reason: decision.reason,
        allowed: decision.allowed?,
        request_id: decision.request_id
      }
    )
  end
end
