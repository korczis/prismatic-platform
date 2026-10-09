defmodule PrismaticOsintSocialMedia.Providers.MockFixture do
  @moduledoc """
  Deterministic Mock Provider for Safe Laboratory Testing & Controlled Simulation.

  ## Decisions are bound to the request

  Every operation acts only on a decision `PolicyEngine.authentic?/2` accepts
  for the exact request it is handed: sealed by `PolicyEngine` (or re-sealed by
  `PolicyEngine.lift_approval/2`) and carrying that request's `request_id`. A
  hand-built `PolicyDecision.allow/4`, a decision edited after evaluation, or a
  decision for another request is refused with
  `{:error, :unauthenticated_policy_decision}`. An authentic decision that does
  not allow is `{:error, {:policy_denied, reason}}`.

  Approval-gated capabilities are therefore reachable here only through a signed
  approval grant: `PolicyEngine` never allows them on a claimed approval.

  Every successful operation is recorded in `AuditLedger` (a separate module,
  started by the application) before the result is returned; when the ledger
  is unavailable the operation fails with `{:error, {:audit_failed, reason}}`
  instead of reporting an unaudited success.

  ## Operations are bound to capabilities

  Each operation acts only on a request whose capability belongs to it
  (`operation_capabilities/0`): `observe` — the `social.observe.*`,
  `social.collect` and `social.preserve` family plus the synthetic lab
  assessments (`security.*.assess`, `research.*`); `search` — `social.search`;
  `publish` — `social.interact.post`, `.comment`, `.react`, `.message`;
  `report` — `social.interact.report`. Anything else is
  `{:error, {:capability_mismatch, operation, capability}}`, even under an
  allowing decision: an allow for observing is not an allow for publishing.

  `search/4` returns a fixed fixture observation whose raw content names the
  query (it is not a real search). It does not rewrite the request's target: the request must already
  target `search_url/1` of the query, so the target the policy engine evaluated
  is the one searched (`{:error, {:search_target_mismatch, expected}}` otherwise).
  """

  @behaviour PrismaticOsintSocialMedia.Provider

  alias PrismaticOsintSocialMedia.{
    AuditLedger,
    Evidence,
    Observation,
    OperationRequest,
    PolicyDecision,
    PolicyEngine
  }

  @search_base "https://mock.test/search"

  @operation_capabilities %{
    observe: [
      "social.observe.public",
      "social.observe.authenticated",
      "social.collect",
      "social.preserve",
      "security.auth.assess",
      "security.session.assess",
      "security.bot_defense.assess",
      "security.rate_limit.assess",
      "security.identity_integrity.assess",
      "security.automation_detection.assess",
      "security.content_moderation.assess",
      "research.adversarial.simulate",
      "research.browser_characteristics.test",
      "research.challenge_resilience.test"
    ],
    search: ["social.search"],
    publish: [
      "social.interact.post",
      "social.interact.comment",
      "social.interact.react",
      "social.interact.message"
    ],
    report: ["social.interact.report"]
  }

  @doc "The capabilities each operation accepts (see the moduledoc)."
  @spec operation_capabilities() :: %{atom() => [String.t()]}
  def operation_capabilities, do: @operation_capabilities

  @impl true
  def capabilities do
    PrismaticOsintSocialMedia.CapabilityTaxonomy.all()
  end

  @impl true
  def supported_transports do
    [:authorized_test_harness, :offline_fixture, :public_web]
  end

  @impl true
  def observe(req, decision, opts \\ [])

  def observe(req, decision, opts) do
    with :ok <- authorize(:observe, req, decision), do: do_observe(req, opts)
  end

  defp do_observe(%OperationRequest{} = req, opts) do
    raw_content =
      Keyword.get(opts, :raw_content, "Mock Social Observation Payload: #{req.target}")

    with {:ok, evidence} <-
           tagged(
             :invalid_evidence,
             Evidence.build(%{
               canonical_url: req.target,
               raw_content: raw_content,
               collector_identity: req.operator_identity,
               provider: "mock_fixture",
               transport: :authorized_test_harness,
               authorization_id: req.authorization_context.id
             })
           ),
         {:ok, obs} <-
           tagged(
             :invalid_observation,
             Observation.new(%{
               platform: "mock_platform",
               provider: "mock_fixture",
               acquisition_transport: :authorized_test_harness,
               object_type: :post,
               canonical_url: req.target,
               actor: %{username: "test_subject_01", id: "user-42"},
               content: "Verified research test payload regarding coordinated manipulation.",
               published_at: DateTime.utc_now(),
               evidence: evidence,
               provenance: %{authority_ref: req.authorization_context.authority_reference}
             })
           ) do
      record_observation(req, evidence, obs)
    end
  end

  defp tagged(_tag, {:ok, value}), do: {:ok, value}
  defp tagged(tag, {:error, errors}), do: {:error, {tag, errors}}

  defp record_observation(req, evidence, obs) do
    audited(
      %{
        operator: req.operator_identity,
        target: req.target,
        capability: req.capability,
        verdict: :allow,
        authorization_id: req.authorization_context.id,
        authority_type: req.authorization_context.authority_type,
        result_status: :success,
        evidence_sha256: evidence.sha256
      },
      [obs]
    )
  end

  # An operation whose audit entry did not land is an error, not a success.
  defp audited(entry, result) do
    case AuditLedger.record(entry) do
      {:ok, _entry} -> {:ok, result}
      {:error, reason} -> {:error, {:audit_failed, reason}}
    end
  end

  @impl true
  def search(query, req, decision, opts \\ [])

  def search(query, req, decision, opts) when is_binary(query) do
    expected = search_url(query)

    with :ok <- authorize(:search, req, decision) do
      if req.target == expected,
        do: do_observe(req, Keyword.put_new(opts, :raw_content, search_content(query))),
        else: {:error, {:search_target_mismatch, expected}}
    end
  end

  def search(_query, _req, _decision, _opts), do: {:error, :invalid_search_query}

  defp search_content(query), do: "Mock search results for query: " <> inspect(query)

  @doc "The target a `search/4` request for `query` must name."
  @spec search_url(String.t()) :: String.t()
  def search_url(query) when is_binary(query) do
    @search_base <> "?" <> URI.encode_query(%{"q" => query})
  end

  @impl true
  def publish(payload, req, decision, opts \\ [])

  def publish(payload, req, decision, _opts) do
    with :ok <- authorize(:publish, req, decision) do
      audited(
        %{
          operator: req.operator_identity,
          target: req.target,
          capability: req.capability,
          verdict: :allow,
          authorization_id: req.authorization_context.id,
          result_status: :success,
          details: %{action: :published, payload: payload}
        },
        %{status: :published, target: req.target, timestamp: DateTime.utc_now()}
      )
    end
  end

  @impl true
  def report(payload, req, decision, opts \\ [])

  def report(payload, req, decision, _opts) do
    with :ok <- authorize(:report, req, decision) do
      audited(
        %{
          operator: req.operator_identity,
          target: req.target,
          capability: req.capability,
          verdict: :allow,
          authorization_id: req.authorization_context.id,
          result_status: :success,
          details: %{action: :reported, payload: payload}
        },
        %{status: :report_submitted, report_id: "mock-rep-001"}
      )
    end
  end

  defp authorize(op, %OperationRequest{} = req, %PolicyDecision{} = decision) do
    cond do
      not PolicyEngine.authentic?(decision, req) ->
        {:error, :unauthenticated_policy_decision}

      req.capability not in Map.fetch!(@operation_capabilities, op) ->
        {:error, {:capability_mismatch, op, req.capability}}

      decision.allowed? == true and decision.verdict == :allow ->
        :ok

      true ->
        {:error, {:policy_denied, decision.reason}}
    end
  end

  defp authorize(_op, _req, _decision), do: {:error, :unauthenticated_policy_decision}
end
