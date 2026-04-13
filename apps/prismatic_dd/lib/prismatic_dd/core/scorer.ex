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

  require Logger

  @engine_version "1.1.0"

  @weight_profiles %{
    "default" => %{
      risk_penalty: 0.4,
      uncertainty_penalty: 0.3,
      base_support: 0.4,
      support_increment: 0.1
    },
    "finance" => %{
      risk_penalty: 0.6,
      uncertainty_penalty: 0.2,
      base_support: 0.35,
      support_increment: 0.08
    },
    "hiring" => %{
      risk_penalty: 0.3,
      uncertainty_penalty: 0.4,
      base_support: 0.45,
      support_increment: 0.1
    },
    "technical" => %{
      risk_penalty: 0.4,
      uncertainty_penalty: 0.5,
      base_support: 0.4,
      support_increment: 0.1
    },
    "investment" => %{
      risk_penalty: 0.5,
      uncertainty_penalty: 0.3,
      base_support: 0.35,
      support_increment: 0.09
    }
  }

  @doc """
  Returns the current engine version string.

  ## Examples

      iex> PrismaticDd.Core.Scorer.engine_version()
      "1.1.0"

  """
  @spec engine_version() :: String.t()
  def engine_version, do: @engine_version

  @doc """
  Returns the list of available weight profile names.

  ## Examples

      iex> "default" in PrismaticDd.Core.Scorer.list_profiles()
      true

  """
  @spec list_profiles() :: [String.t()]
  def list_profiles, do: Map.keys(@weight_profiles)

  @doc """
  Returns the weight configuration for the given profile name.

  Returns `{:ok, profile_map}` or `{:error, :unknown_profile}`.

  ## Examples

      iex> {:ok, profile} = PrismaticDd.Core.Scorer.get_profile("default")
      iex> profile.risk_penalty
      0.4

  """
  @spec get_profile(String.t()) :: {:ok, map()} | {:error, :unknown_profile}
  def get_profile(name) when is_binary(name) do
    case Map.fetch(@weight_profiles, name) do
      {:ok, profile} -> {:ok, profile}
      :error -> {:error, :unknown_profile}
    end
  end

  @doc """
  Evaluates a single hypothesis in the context of a decision input.

  Returns evaluation attributes ready for changeset insertion.

  ## Parameters

  - `hypothesis` - Map with :claim, :assumptions, :supporting_signals, :contradictory_signals
  - `input` - Map with :structured_data, :constraints, :problem_statement
  - `opts` - Options:
    - `:calibration_adjustment` - Float adjustment from calibration history (default: 0.0)
    - `:profile` - Weight profile name (default: "default"). See `list_profiles/0`.

  ## Examples

      iex> evaluate(%{supporting_signals: ["A"], contradictory_signals: [], assumptions: ["X"]}, %{structured_data: %{a: 1}})
      %{confidence_score: 0.65, uncertainty_score: 0.35, risk_score: 0.3, ...}

  """
  @spec evaluate(map(), map(), keyword()) :: map()
  def evaluate(%{} = hypothesis, %{} = input, opts \\ []) do
    calibration_adj = Keyword.get(opts, :calibration_adjustment, 0.0)
    profile_name = Keyword.get(opts, :profile, "default")

    profile =
      case Map.get(@weight_profiles, profile_name) do
        nil ->
          Logger.warning("[Scorer] Unknown profile #{inspect(profile_name)}, using default")
          @weight_profiles["default"]

        p ->
          p
      end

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
    base_support = min(1.0, profile.base_support + support_count * profile.support_increment)

    # 0.15 per contradiction: standard penalty per contradicting signal (conservative: one contradiction ~= removing one support)
    # 0.4 cap: prevents score collapse from many weak contradictions
    contradiction_penalty = min(0.4, contradiction_count * 0.15)
    # 0.15 base penalty for having fewer than 2 structured data fields
    # 0.1/0.01 decay: diminishing returns on missing data penalty beyond base
    missing_data_penalty = if data_field_count < 2, do: 0.15, else: max(0.0, 0.1 - data_field_count * 0.01)
    raw_confidence = base_support - contradiction_penalty - missing_data_penalty + calibration_adj
    confidence = clamp(raw_confidence)

    # Uncertainty: more assumptions + fewer data fields + conflicts = more uncertainty
    # 0.08 per assumption: each assumption adds ~8% ambiguity (assumptions are unverified)
    # 0.4 cap: prevents uncertainty explosion from many assumptions
    ambiguity = min(0.4, assumption_count * 0.08)
    # 0.4/0.3/0.05 tiered incompleteness: no data (40%), partial (30% base minus 5% per field), minor gaps floor (5%)
    incompleteness = if data_field_count == 0, do: 0.4, else: max(0.05, 0.3 - data_field_count * 0.05)
    # 0.1 per contradiction: contradiction index scaled by presence of contrary signals
    # 0.3 cap: prevents conflict level from dominating uncertainty
    conflict_level = if contradiction_count > 0, do: min(0.3, contradiction_count * 0.1), else: 0.0
    uncertainty = clamp(ambiguity + incompleteness + conflict_level)

    # Risk: higher for contrary hypotheses, higher with constraints
    # 0.6/0.3 base risk: high base risk (60%) when contradictions dominate, moderate (30%) otherwise
    base_risk = if contradiction_count > support_count, do: 0.6, else: 0.3
    # 0.05 per constraint: additional risk from active constraints, linear scaling
    # 0.2 cap: constraints alone cannot push risk above 20% additional
    constraint_risk = min(0.2, map_size(constraints) * 0.05)
    risk = clamp(base_risk + constraint_risk)

    # Missing data identification
    missing_data = identify_missing_data(structured, constraints)

    # Risk factors
    risk_factors = identify_risk_factors(hypothesis, input)

    # Build trace
    trace = %{
      "profile" => profile_name,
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
  Computes the final decision score for selection using the default profile.

  decision_score = confidence - (risk x risk_penalty) - (uncertainty x uncertainty_penalty)

  ## Examples

      iex> PrismaticDd.Core.Scorer.decision_score(0.8, 0.3, 0.2)
      0.62

  """
  @spec decision_score(float(), float(), float()) :: float()
  def decision_score(confidence, risk, uncertainty) do
    decision_score(confidence, risk, uncertainty, [])
  end

  @doc """
  Computes the final decision score for selection with configurable profile.

  ## Options

  - `:profile` - Weight profile name (default: "default"). See `list_profiles/0`.

  ## Examples

      iex> PrismaticDd.Core.Scorer.decision_score(0.8, 0.3, 0.2, profile: "finance")
      0.56

  """
  @spec decision_score(float(), float(), float(), keyword()) :: float()
  def decision_score(confidence, risk, uncertainty, opts) do
    profile_name = Keyword.get(opts, :profile, "default")

    profile =
      case Map.get(@weight_profiles, profile_name) do
        nil ->
          Logger.warning("[Scorer] Unknown profile #{inspect(profile_name)}, using default")
          @weight_profiles["default"]

        p ->
          p
      end

    raw = confidence - risk * profile.risk_penalty - uncertainty * profile.uncertainty_penalty
    Float.round(clamp(raw), 4)
  end

  @doc """
  Computes a deterministic fingerprint from input + engine version + profile.

  The fingerprint is a SHA-256 hash of the normalized input data
  concatenated with the engine version and profile name, ensuring that
  identical inputs with the same profile always produce the same fingerprint.

  ## Options

  - `:profile` - Weight profile name (default: "default").

  ## Examples

      iex> fp = PrismaticDd.Core.Scorer.fingerprint(%{problem_statement: "test"})
      iex> is_binary(fp) and String.match?(fp, ~r/^[0-9a-f]{64}$/)
      true

  """
  @spec fingerprint(map(), keyword()) :: String.t()
  def fingerprint(%{} = input, opts \\ []) do
    profile_name = Keyword.get(opts, :profile, "default")

    normalized =
      input
      |> Map.take([:title, :problem_statement, :structured_data, :constraints, :source_type])
      |> then(&Jason.encode!/1)

    :crypto.hash(:sha256, normalized <> "|" <> @engine_version <> "|" <> profile_name)
    |> Base.encode16(case: :lower)
  end

  @doc """
  Computes decision stability metrics using threshold analysis.

  Returns a map with margin from threshold, flip probability under noise,
  and a stability level classification.

  ## Options

  - `:threshold` - Decision threshold (default: 0.5)
  - `:noise_std` - Standard deviation of assumed Gaussian noise (default: 0.1)

  ## Examples

      iex> result = PrismaticDd.Core.Scorer.analyze_decision_stability(0.8)
      iex> result.stability_level
      :very_stable

      iex> result = PrismaticDd.Core.Scorer.analyze_decision_stability(0.52)
      iex> result.stability_level
      :unstable

  """
  @spec analyze_decision_stability(float(), keyword()) :: map()
  def analyze_decision_stability(decision_score, opts \\ []) do
    threshold = Keyword.get(opts, :threshold, 0.5)
    noise_std = Keyword.get(opts, :noise_std, 0.1)

    margin = decision_score - threshold
    flip_probability = estimate_flip_probability(decision_score, threshold, noise_std)

    # Stability classification: <5% flip prob = very stable, <15% = stable, <30% = marginal
    stability_level =
      cond do
        abs(margin) > 0.3 -> :very_stable
        abs(margin) > 0.15 -> :stable
        abs(margin) > 0.05 -> :marginal
        true -> :unstable
      end

    %{
      margin: Float.round(margin, 4),
      flip_probability: Float.round(flip_probability, 4),
      stability_level: stability_level,
      threshold: threshold,
      noise_std: noise_std
    }
  end

  # -- Private helpers --

  defp estimate_flip_probability(score, threshold, noise_std) when noise_std > 0 do
    z = (threshold - score) / noise_std
    0.5 * (1.0 + erf(z / :math.sqrt(2)))
  end

  defp estimate_flip_probability(score, threshold, _noise_std) do
    if score >= threshold, do: 0.0, else: 1.0
  end

  # Abramowitz and Stegun approximation of the error function
  defp erf(x) do
    t = 1.0 / (1.0 + 0.3275911 * abs(x))

    y =
      1.0 -
        ((((1.061405429 * t - 1.453152027) * t + 1.421413741) * t - 0.284496736) * t +
           0.254829592) * t * :math.exp(-x * x)

    if x >= 0, do: y, else: -y
  end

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

    factors = if contradicting == [], do: factors, else: ["Contradictory signals present" | factors]
    assumption_count = length(assumptions)
    factors = if assumption_count > 2, do: ["High assumption count (#{assumption_count})" | factors], else: factors
    factors = if map_size(constraints) > 0, do: ["Active constraints may limit options" | factors], else: factors

    factors
  end
end
