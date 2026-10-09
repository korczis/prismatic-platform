defmodule PrismaticOsintSocialMedia.PolicyDecision do
  @moduledoc """
  Structured, explainable policy decision resulting from policy evaluation.

  The constructors below build *unsealed* decisions. Only `PolicyEngine`
  produces a decision a provider may act on: it sets `request_id` to the digest
  of the evaluated request (`PolicyEngine.request_id/1`) and `seal` to a node-key
  MAC over the whole decision, and providers check both with
  `PolicyEngine.authentic?/2`. A provider that makes that check (as
  `Providers.MockFixture` does) refuses a hand-built `allow/4` decision, or a
  decision evaluated for a different request; this struct cannot enforce that
  by itself.

  `:require_escalation` exists as a verdict, but `PolicyEngine` never
  produces it.
  """

  @enforce_keys [:verdict, :reason, :request_id]
  defstruct [
    :verdict,
    :reason,
    :request_id,
    allowed?: false,
    violations: [],
    required_approvers: [],
    escalation_tier: nil,
    constraints: %{},
    evaluated_at: nil,
    evidence_obligations: [],
    seal: nil
  ]

  @type verdict :: :allow | :require_approval | :require_escalation | :deny

  @type t :: %__MODULE__{
          verdict: verdict(),
          reason: String.t(),
          request_id: String.t(),
          allowed?: boolean(),
          violations: list(String.t()),
          required_approvers: list(String.t()),
          escalation_tier: atom() | nil,
          constraints: map(),
          evaluated_at: DateTime.t(),
          evidence_obligations: list(atom()),
          seal: String.t() | nil
        }

  @doc """
  Constructs an unsealed ALLOW decision.
  """
  @spec allow(String.t(), String.t(), map(), [atom()]) :: t()
  def allow(request_id, reason, constraints \\ %{}, evidence \\ [:dom_capture, :sha256_hash]) do
    %__MODULE__{
      verdict: :allow,
      allowed?: true,
      reason: reason,
      request_id: request_id,
      violations: [],
      required_approvers: [],
      constraints: constraints,
      evaluated_at: DateTime.utc_now(),
      evidence_obligations: evidence
    }
  end

  @doc """
  Constructs an unsealed REQUIRE_APPROVAL decision.
  """
  @spec require_approval(String.t(), String.t(), [String.t()], map()) :: t()
  def require_approval(request_id, reason, approvers, constraints \\ %{}) do
    %__MODULE__{
      verdict: :require_approval,
      allowed?: false,
      reason: reason,
      request_id: request_id,
      violations: [],
      required_approvers: approvers,
      constraints: constraints,
      evaluated_at: DateTime.utc_now(),
      evidence_obligations: [:full_audit_log, :signed_approval]
    }
  end

  @doc """
  Constructs an unsealed REQUIRE_ESCALATION decision.
  """
  @spec require_escalation(String.t(), String.t(), atom()) :: t()
  def require_escalation(request_id, reason, tier) do
    %__MODULE__{
      verdict: :require_escalation,
      allowed?: false,
      reason: reason,
      request_id: request_id,
      violations: [],
      escalation_tier: tier,
      evaluated_at: DateTime.utc_now()
    }
  end

  @doc """
  Constructs an unsealed DENY decision.
  """
  @spec deny(String.t(), String.t(), [String.t()]) :: t()
  def deny(request_id, reason, violations \\ []) do
    %__MODULE__{
      verdict: :deny,
      allowed?: false,
      reason: reason,
      request_id: request_id,
      violations: violations,
      evaluated_at: DateTime.utc_now()
    }
  end
end
