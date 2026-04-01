defmodule PrismaticIntelligence.WMD.ContestabilityEnvelope do
  @moduledoc """
  A contestability envelope wraps decision metadata with fields that ensure
  the decision can be inspected, challenged, and re-evaluated.

  This struct does not replace `PrismaticIntelligence.Types.Decision`.
  It is a companion structure that captures contestability-specific metadata
  for any decision artifact.

  ## WMD Failure Modes Addressed

  Each field maps to one or more of the 8 WMD failure modes defined in
  `docs/epistemics/wmd-foundation.md`:

  - `assumptions` → FM-1 (False Neutrality)
  - `target` / `proxy` / `proxy_gap` → FM-2 (Proxy Target Corruption)
  - `uncertainty_range` / `precision_warrant` → FM-3 (Opaque Score Authority)
  - `prior_influence` → FM-4 (Feedback Loop Poisoning)
  - `accountable_party` → FM-5 (Responsibility Dilution)
  - `contestability_path` → FM-6 (Appeal Impossibility)
  - `batch_context` → FM-7 (Scale-Amplified Harm)
  - `challenge_hooks` → FM-8 (Audit Without Contestability)

  ## Examples

      iex> alias PrismaticIntelligence.WMD.ContestabilityEnvelope
      iex> env = ContestabilityEnvelope.new("decision-123", "risk-assessment")
      iex> env.decision_id
      "decision-123"
      iex> env.decision_type
      "risk-assessment"

  """

  @enforce_keys [:decision_id, :decision_type, :created_at]
  defstruct [
    :decision_id,
    :decision_type,
    :created_at,
    assumptions: [],
    target: nil,
    proxy: nil,
    proxy_gap: nil,
    uncertainty_range: nil,
    precision_warrant: nil,
    prior_influence: nil,
    accountable_party: nil,
    contestability_path: nil,
    batch_context: nil,
    challenge_hooks: [],
    dissent_positions: [],
    evidence_lineage: []
  ]

  @type uncertainty :: %{
          low: float(),
          high: float()
        }

  @type prior_influence :: %{
          influenced_by_prior: boolean(),
          prior_decision_ids: [String.t()],
          independence_assessment: String.t()
        }

  @type contestability_path :: %{
          what_can_be_contested: [String.t()],
          how_to_submit_counter_evidence: String.t(),
          re_evaluation_trigger: String.t()
        }

  @type batch_context :: %{
          subjects_affected: non_neg_integer(),
          shared_logic_path: String.t(),
          per_source_error_rates: map(),
          anomaly_detection_active: boolean()
        }

  @type challenge_hook :: %{
          step_id: String.t(),
          challenge_type: :evidence | :reasoning | :assumption | :threshold,
          description: String.t()
        }

  @type dissent_position :: %{
          source: String.t(),
          position: String.t(),
          evidence: [String.t()],
          created_at: DateTime.t()
        }

  @type evidence_link :: %{
          evidence_id: String.t(),
          source: String.t(),
          type: atom(),
          collected_at: DateTime.t()
        }

  @type t :: %__MODULE__{
          decision_id: String.t(),
          decision_type: String.t(),
          created_at: DateTime.t(),
          assumptions: [String.t()],
          target: String.t() | nil,
          proxy: String.t() | nil,
          proxy_gap: String.t() | nil,
          uncertainty_range: uncertainty() | nil,
          precision_warrant: String.t() | nil,
          prior_influence: prior_influence() | nil,
          accountable_party: String.t() | nil,
          contestability_path: contestability_path() | nil,
          batch_context: batch_context() | nil,
          challenge_hooks: [challenge_hook()],
          dissent_positions: [dissent_position()],
          evidence_lineage: [evidence_link()]
        }

  @doc """
  Creates a new empty contestability envelope for a decision.

  ## Examples

      iex> alias PrismaticIntelligence.WMD.ContestabilityEnvelope
      iex> env = ContestabilityEnvelope.new("d-001", "due-diligence")
      iex> env.assumptions
      []
      iex> env.accountable_party
      nil

  """
  @spec new(String.t(), String.t()) :: t()
  def new(decision_id, decision_type)
      when is_binary(decision_id) and is_binary(decision_type) do
    %__MODULE__{
      decision_id: decision_id,
      decision_type: decision_type,
      created_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  @doc """
  Sets the assumptions that shaped this decision.

  Addresses FM-1 (False Neutrality): forces explicit declaration of
  subjective choices embedded in the decision.

  ## Examples

      iex> alias PrismaticIntelligence.WMD.ContestabilityEnvelope
      iex> env = ContestabilityEnvelope.new("d-001", "risk")
      iex> env = ContestabilityEnvelope.with_assumptions(env, ["source weighting favors government registries", "recency bias: newer data weighted 2x"])
      iex> length(env.assumptions)
      2

  """
  @spec with_assumptions(t(), [String.t()]) :: t()
  def with_assumptions(%__MODULE__{} = envelope, assumptions) when is_list(assumptions) do
    %{envelope | assumptions: assumptions}
  end

  @doc """
  Sets the target/proxy distinction and gap assessment.

  Addresses FM-2 (Proxy Target Corruption): forces declaration of what
  the decision aims to measure vs. what it actually measures.

  ## Examples

      iex> alias PrismaticIntelligence.WMD.ContestabilityEnvelope
      iex> env = ContestabilityEnvelope.new("d-001", "risk")
      iex> env = ContestabilityEnvelope.with_proxy_assessment(env, "actual business risk", "number of negative findings", "count of findings does not distinguish severity")
      iex> env.target
      "actual business risk"

  """
  @spec with_proxy_assessment(t(), String.t(), String.t(), String.t()) :: t()
  def with_proxy_assessment(%__MODULE__{} = envelope, target, proxy, proxy_gap)
      when is_binary(target) and is_binary(proxy) and is_binary(proxy_gap) do
    %{envelope | target: target, proxy: proxy, proxy_gap: proxy_gap}
  end

  @doc """
  Sets the uncertainty range and precision warrant.

  Addresses FM-3 (Opaque Score Authority): replaces point estimates
  with honest uncertainty bounds.

  ## Examples

      iex> alias PrismaticIntelligence.WMD.ContestabilityEnvelope
      iex> env = ContestabilityEnvelope.new("d-001", "risk")
      iex> env = ContestabilityEnvelope.with_uncertainty(env, 0.55, 0.85, "3 sources with partial overlap")
      iex> env.uncertainty_range.low
      0.55

  """
  @spec with_uncertainty(t(), float(), float(), String.t()) :: t()
  def with_uncertainty(%__MODULE__{} = envelope, low, high, precision_warrant)
      when is_float(low) and is_float(high) and low <= high and
             is_binary(precision_warrant) do
    %{envelope |
      uncertainty_range: %{low: low, high: high},
      precision_warrant: precision_warrant
    }
  end

  @doc """
  Sets the accountable party for this decision.

  Addresses FM-5 (Responsibility Dilution): ensures every decision
  has an identifiable human or role responsible for its parameters.

  ## Examples

      iex> alias PrismaticIntelligence.WMD.ContestabilityEnvelope
      iex> env = ContestabilityEnvelope.new("d-001", "risk")
      iex> env = ContestabilityEnvelope.with_accountability(env, "analyst:jan.novak@example.com")
      iex> env.accountable_party
      "analyst:jan.novak@example.com"

  """
  @spec with_accountability(t(), String.t()) :: t()
  def with_accountability(%__MODULE__{} = envelope, accountable_party)
      when is_binary(accountable_party) do
    %{envelope | accountable_party: accountable_party}
  end

  @doc """
  Sets the contestability path for this decision.

  Addresses FM-6 (Appeal Impossibility): defines how the decision
  can be challenged and what triggers re-evaluation.

  ## Examples

      iex> alias PrismaticIntelligence.WMD.ContestabilityEnvelope
      iex> path = %{what_can_be_contested: ["risk_score", "source_selection"], how_to_submit_counter_evidence: "Submit via /api/v1/decisions/:id/contest", re_evaluation_trigger: "Any contested field with new evidence"}
      iex> env = ContestabilityEnvelope.new("d-001", "risk")
      iex> env = ContestabilityEnvelope.with_contestability_path(env, path)
      iex> length(env.contestability_path.what_can_be_contested)
      2

  """
  @spec with_contestability_path(t(), contestability_path()) :: t()
  def with_contestability_path(%__MODULE__{} = envelope, path) when is_map(path) do
    %{envelope | contestability_path: path}
  end

  @doc """
  Adds a dissent position to the envelope.

  Dissent positions are counter-arguments or minority hypotheses that
  disagree with the primary decision. Preserving them is essential for
  contestability.

  ## Examples

      iex> alias PrismaticIntelligence.WMD.ContestabilityEnvelope
      iex> env = ContestabilityEnvelope.new("d-001", "risk")
      iex> dissent = %{source: "agent:risk-contrarian", position: "Entity risk is overestimated due to stale breach data", evidence: ["breach-001 is from 2019"], created_at: ~U[2026-03-27 10:00:00Z]}
      iex> env = ContestabilityEnvelope.add_dissent(env, dissent)
      iex> length(env.dissent_positions)
      1

  """
  @spec add_dissent(t(), dissent_position()) :: t()
  def add_dissent(%__MODULE__{} = envelope, dissent) when is_map(dissent) do
    %{envelope | dissent_positions: [dissent | envelope.dissent_positions]}
  end
end
