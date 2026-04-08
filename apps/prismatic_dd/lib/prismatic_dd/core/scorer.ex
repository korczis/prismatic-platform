defmodule PrismaticDd.Core.Scorer do
  @moduledoc """
  Deterministic scoring engine for Decision Core hypotheses.

  Computes confidence, uncertainty, and risk scores for each hypothesis
  based on its signals, assumptions, and the available data context.
  All scoring is explicit, inspectable, and deterministic.

  ## Scoring Model

  ### Confidence Score

      confidence = base_support
                   - contradiction_penalty
                   - missing_data_penalty
                   + calibration_adjustment

  ### Uncertainty Score

      uncertainty = ambiguity_level
                    + incompleteness_level
                    + signal_conflict_level

  ### Risk Score

      risk = downside_severity × downside_plausibility

  ## Decision Score (for selection)

      decision_score = confidence - (risk × 0.4) - (uncertainty × 0.3)

  All scores are clamped to [0.0, 1.0].
  """

  @engine_version "1.0.0"
  @risk_penalty_weight 0.4
  @uncertainty_penalty_weight 0.3

  @doc """
  Returns the current engine version string.

  ## Examples

      iex> engine_version()
      "1.0.0"

  """
  @spec engine_version() :: String.t()
  def engine_version, do: @engine_version

  @doc """
  Evaluates a single hypothesis in the context of a decision input.

  Returns evaluation attributes ready for changeset insertion.

  ## Parameters

  - `hypothesis` - Map with :claim, :assumptions, :supporting_signals, :contradictory_signals
  - `input` - Map with :structured_data, :constraints, :problem_statement
  - `opts` - Options:
    - `:calibration_adjustment` - Float adjustment from calibration history (default: 0.0)

  ## Examples

      iex> evaluate(%{supporting_signals: ["A"], contradictory_signals: [], assumptions: ["X"]}, %{structured_data: %{a: 1}})
      %{confidence_score: 0.65, uncertainty_score: 0.35, risk_score: 0.3, ...}

  """
  @spec evaluate(map(), map(), keyword()) :: map()
  def evaluate(%{} = hypothesis, %{} = input, opts \\ []) do
    calibration_adj = Keyword.get(opts, :calibration_adjustment, 0.0)

    supporting = Map.get(hypothesis, :supporting_signals, []) || []
    contradicting = Map.get(hypothesis, :contradictory_signals, []) || []
    assumptions = Map.get(hypothesis, :assumptions, []) || []
    structured = Map.get(input, :structured_data, %{}) || %{}
    constraints = Map.get(input, :constraints, %{}) || %{}

    support_count = length(supporting)
    contradiction_count = length(contradicting)
    assumption_count = length(assumptions)
    data_field_count = map_size(structured)

    # Confidence: base from support, penalized by contradictions and missing data
    base_support = min(1.0, 0.4 + support_count * 0.1)
    contradiction_penalty = min(0.4, contradiction_count * 0.15)
    missing_data_penalty = if data_field_count < 2, do: 0.15, else: max(0.0, 0.1 - data_field_count * 0.01)
    raw_confidence = base_support - contradiction_penalty - missing_data_penalty + calibration_adj
    confidence = clamp(raw_confidence)

    # Uncertainty: more assumptions + fewer data fields + conflicts = more uncertainty
    ambiguity = min(0.4, assumption_count * 0.08)
    incompleteness = if data_field_count == 0, do: 0.4, else: max(0.05, 0.3 - data_field_count * 0.05)
    conflict_level = if contradiction_count > 0, do: min(0.3, contradiction_count * 0.1), else: 0.0
    uncertainty = clamp(ambiguity + incompleteness + conflict_level)

    # Risk: higher for contrary hypotheses, higher with constraints
    base_risk = if contradiction_count > support_count, do: 0.6, else: 0.3
    constraint_risk = min(0.2, map_size(constraints) * 0.05)
    risk = clamp(base_risk + constraint_risk)

    # Missing data identification
    missing_data = identify_missing_data(structured, constraints)

    # Risk factors
    risk_factors = identify_risk_factors(hypothesis, input)

    # Build trace
    trace = %{
      "support_count" => support_count,
      "contradiction_count" => contradiction_count,
      "assumption_count" => assumption_count,
      "data_field_count" => data_field_count,
      "base_support" => Float.round(base_support, 4),
      "contradiction_penalty" => Float.round(contradiction_penalty, 4),
      "missing_data_penalty" => Float.round(missing_data_penalty, 4),
      "calibration_adjustment" => Float.round(calibration_adj, 4),
      "ambiguity" => Float.round(ambiguity, 4),
      "incompleteness" => Float.round(incompleteness, 4),
      "conflict_level" => Float.round(conflict_level, 4),
      "base_risk" => Float.round(base_risk, 4),
      "constraint_risk" => Float.round(constraint_risk, 4)
    }

    %{
      confidence_score: Float.round(confidence, 4),
      uncertainty_score: Float.round(uncertainty, 4),
      risk_score: Float.round(risk, 4),
      missing_data: missing_data,
      risk_factors: risk_factors,
      evaluator_version: @engine_version,
      evaluation_trace: trace
    }
  end

  @doc """
  Computes the final decision score for selection.

  decision_score = confidence - (risk × 0.4) - (uncertainty × 0.3)

  ## Examples

      iex> decision_score(0.8, 0.3, 0.2)
      0.62

  """
  @spec decision_score(float(), float(), float()) :: float()
  def decision_score(confidence, risk, uncertainty) do
    raw = confidence - risk * @risk_penalty_weight - uncertainty * @uncertainty_penalty_weight
    Float.round(clamp(raw), 4)
  end

  @doc """
  Computes a deterministic fingerprint from input + engine version.

  The fingerprint is a SHA-256 hash of the normalized input data
  concatenated with the engine version, ensuring that identical
  inputs always produce the same fingerprint.

  ## Examples

      iex> fingerprint(%{problem_statement: "test"})
      "a1b2c3..."

  """
  @spec fingerprint(map()) :: String.t()
  def fingerprint(%{} = input) do
    normalized =
      input
      |> Map.take([:title, :problem_statement, :structured_data, :constraints, :source_type])
      |> then(&Jason.encode!/1)

    :crypto.hash(:sha256, normalized <> "|" <> @engine_version)
    |> Base.encode16(case: :lower)
  end

  # -- Private helpers --

  defp clamp(val), do: max(0.0, min(1.0, val))

  defp identify_missing_data(structured, constraints) do
    missing = []

    missing =
      if map_size(structured) == 0,
        do: ["No structured data provided" | missing],
        else: missing

    missing =
      if map_size(constraints) == 0,
        do: ["No constraints defined" | missing],
        else: missing

    missing
  end

  defp identify_risk_factors(hypothesis, input) do
    factors = []

    contradicting = Map.get(hypothesis, :contradictory_signals, []) || []
    assumptions = Map.get(hypothesis, :assumptions, []) || []
    constraints = Map.get(input, :constraints, %{}) || %{}

    factors = if length(contradicting) > 0, do: ["Contradictory signals present" | factors], else: factors
    factors = if length(assumptions) > 2, do: ["High assumption count (#{length(assumptions)})" | factors], else: factors
    factors = if map_size(constraints) > 0, do: ["Active constraints may limit options" | factors], else: factors

    factors
  end
end
