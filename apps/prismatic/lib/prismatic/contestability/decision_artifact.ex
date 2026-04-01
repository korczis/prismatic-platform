defmodule Prismatic.Contestability.DecisionArtifact do
  @moduledoc """
  A structural checkpoint for any decision produced by the Prismatic platform.

  This is NOT a decision engine. It is a minimal, enforceable contract that makes
  bad decisions harder to hide, disagreement structurally unavoidable, and
  responsibility explicit.

  Every decision artifact requires:
  - Explicit uncertainty (not derived, not zero)
  - At least one dissenting position
  - Traceable evidence lineage
  - Named accountability (who/what produced this)
  - Alternative hypotheses (may be empty list, but the field must exist)

  ## Why This Exists

  Prismatic is a complex platform with high perceived legitimacy and strong audit
  infrastructure. These properties make it a MORE dangerous weapon of math
  destruction, not less, because:

  1. Complexity hides responsibility — no single human can audit the full chain
  2. Perceived legitimacy discourages contestation — "the system said so"
  3. Audit infrastructure creates false safety — "we checked, it passed"

  This contract exists to structurally prevent decisions from passing through
  the system without explicit acknowledgment of uncertainty, dissent, and
  accountability.

  ## Examples

      iex> alias Prismatic.Contestability.DecisionArtifact
      iex> {:ok, artifact} = DecisionArtifact.new(%{
      ...>   claim: "Entity is high-risk",
      ...>   confidence: 0.85,
      ...>   uncertainty: "Based on 3 of 8 possible sources; 5 sources unavailable",
      ...>   evidence_lineage: [%{source: "ares", ref: "ICO:12345678", retrieved_at: ~U[2026-03-27 10:00:00Z]}],
      ...>   dissent: [%{position: "Insufficient data for high-risk classification", source: "data_completeness_check"}],
      ...>   alternative_hypotheses: ["Entity is medium-risk with incomplete data"],
      ...>   accountability: %{producer: "risk-intelligence-commander", version: "1.0.0"},
      ...>   decision_context: %{case_id: "case-001", run_id: "run-001"}
      ...> })
      iex> artifact.claim
      "Entity is high-risk"

  """

  @enforce_keys [
    :decision_id,
    :claim,
    :confidence,
    :uncertainty,
    :evidence_lineage,
    :dissent,
    :alternative_hypotheses,
    :accountability,
    :decision_context,
    :timestamp
  ]

  defstruct [
    :decision_id,
    :claim,
    :confidence,
    :uncertainty,
    :evidence_lineage,
    :dissent,
    :alternative_hypotheses,
    :accountability,
    :decision_context,
    :timestamp
  ]

  @type evidence_ref :: %{
          source: String.t(),
          ref: String.t(),
          retrieved_at: DateTime.t()
        }

  @type dissent_entry :: %{
          position: String.t(),
          source: String.t()
        }

  @type accountability_info :: %{
          producer: String.t(),
          version: String.t()
        }

  @type t :: %__MODULE__{
          decision_id: String.t(),
          claim: String.t(),
          confidence: float(),
          uncertainty: String.t(),
          evidence_lineage: [evidence_ref()],
          dissent: [dissent_entry()],
          alternative_hypotheses: [String.t()],
          accountability: accountability_info(),
          decision_context: map(),
          timestamp: DateTime.t()
        }

  @doc """
  Creates a new decision artifact from the given attributes.

  Returns `{:ok, artifact}` on success or `{:error, reason}` if required
  fields are missing or invalid.

  ## Parameters

  - `attrs` - Map with required fields: `:claim`, `:confidence`, `:uncertainty`,
    `:evidence_lineage`, `:dissent`, `:alternative_hypotheses`, `:accountability`,
    `:decision_context`

  Optional:
  - `:decision_id` — auto-generated UUID if not provided
  - `:timestamp` — defaults to `DateTime.utc_now/0`

  ## Examples

      iex> alias Prismatic.Contestability.DecisionArtifact
      iex> {:ok, a} = DecisionArtifact.new(%{
      ...>   claim: "Test claim",
      ...>   confidence: 0.5,
      ...>   uncertainty: "High uncertainty due to limited data",
      ...>   evidence_lineage: [%{source: "test", ref: "ref-1", retrieved_at: ~U[2026-01-01 00:00:00Z]}],
      ...>   dissent: [%{position: "Claim is unfounded", source: "reviewer"}],
      ...>   alternative_hypotheses: ["No conclusion possible"],
      ...>   accountability: %{producer: "test-agent", version: "0.1.0"},
      ...>   decision_context: %{}
      ...> })
      iex> is_binary(a.decision_id)
      true

  """
  @spec new(map()) :: {:ok, t()} | {:error, String.t()}
  def new(attrs) when is_map(attrs) do
    required =
      ~w(claim confidence uncertainty evidence_lineage dissent alternative_hypotheses accountability decision_context)a

    missing = Enum.filter(required, fn key -> not Map.has_key?(attrs, key) end)

    case missing do
      [] ->
        artifact = %__MODULE__{
          decision_id: Map.get(attrs, :decision_id, Ecto.UUID.generate()),
          claim: attrs.claim,
          confidence: attrs.confidence,
          uncertainty: attrs.uncertainty,
          evidence_lineage: attrs.evidence_lineage,
          dissent: attrs.dissent,
          alternative_hypotheses: attrs.alternative_hypotheses,
          accountability: attrs.accountability,
          decision_context: attrs.decision_context,
          timestamp: Map.get(attrs, :timestamp, DateTime.utc_now())
        }

        {:ok, artifact}

      keys ->
        {:error, "Missing required fields: #{Enum.join(keys, ", ")}"}
    end
  end

  def new(_), do: {:error, "Attributes must be a map"}
end
