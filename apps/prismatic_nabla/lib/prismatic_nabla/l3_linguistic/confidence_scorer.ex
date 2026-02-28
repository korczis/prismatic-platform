defmodule PrismaticNabla.L3Linguistic.ConfidenceScorer do
  @moduledoc """
  Confidence Scoring Engine for Normative Language Violations

  Computes contextual severity scores for detected violations based on:
  1. Base pattern severity
  2. Context amplifiers/dampeners
  3. Violation clustering effects
  4. Domain-specific weighting

  ## Scoring Model

  ```
  final_score = base_severity
              * context_multiplier
              * cluster_penalty
              * domain_weight
  ```

  ## Context Factors

  | Factor | Effect | Range |
  |--------|--------|-------|
  | In quotation | Dampens | 0.3x |
  | In hypothesis statement | Dampens | 0.5x |
  | Near confidence marker | Dampens | 0.6x |
  | In imperative context | Amplifies | 1.3x |
  | In authoritative context | Amplifies | 1.5x |
  | Clustering (3+ violations nearby) | Amplifies | 1.2-2.0x |

  ## Domain Weights

  Different domains have different tolerance for normative language:

  - Medical/Legal: Low tolerance (1.5x weight)
  - Scientific: Low tolerance (1.4x weight)
  - General: Normal tolerance (1.0x weight)
  - Marketing: Higher tolerance (0.7x weight)
  """

  @type violation :: map()
  @type scored_violation :: map()

  # Base severity weights (0.0 - 1.0)
  @severity_weights %{
    critical: 1.0,
    high: 0.75,
    medium: 0.5,
    low: 0.25,
    info: 0.1
  }

  # Domain tolerance weights
  @domain_weights %{
    medical: 1.5,
    legal: 1.5,
    scientific: 1.4,
    financial: 1.3,
    general: 1.0,
    marketing: 0.7,
    casual: 0.5
  }

  # ==========================================================================
  # Main API
  # ==========================================================================

  @doc """
  Scores a list of violations with contextual adjustments.

  ## Parameters

  - `violations` - List of detected violations from PatternMatcher
  - `context` - Analysis context (domain, text, audience, etc.)

  ## Returns

  `{:ok, scored_violations}` with added `score` and `adjusted_severity` fields.
  """
  @spec score_violations([violation()], map()) :: {:ok, [scored_violation()]}
  def score_violations(violations, context \\ %{}) do
    text = Map.get(context, :text, "")
    domain = Map.get(context, :domain, :general)

    scored =
      violations
      |> Enum.map(fn v ->
        base_score = Map.get(@severity_weights, v.severity, 0.5)
        context_multiplier = calculate_context_multiplier(v, text)
        cluster_penalty = calculate_cluster_penalty(v, violations)
        domain_weight = Map.get(@domain_weights, domain, 1.0)

        final_score = base_score * context_multiplier * cluster_penalty * domain_weight
        adjusted_severity = score_to_severity(final_score)

        v
        |> Map.put(:score, Float.round(final_score, 3))
        |> Map.put(:base_score, base_score)
        |> Map.put(:adjusted_severity, adjusted_severity)
        |> Map.put(:context_multiplier, Float.round(context_multiplier, 3))
        |> Map.put(:cluster_penalty, Float.round(cluster_penalty, 3))
        |> Map.put(:domain_weight, domain_weight)
      end)
      |> Enum.sort_by(& &1.score, :desc)

    {:ok, scored}
  end

  @doc """
  Calculates overall epistemic safety score for a set of violations.

  Returns a score from 0.0 (extremely unsafe) to 1.0 (perfectly safe).
  """
  @spec calculate_safety_score([scored_violation()]) :: float()
  def calculate_safety_score([]), do: 1.0

  def calculate_safety_score(violations) do
    # Aggregate violation scores with diminishing returns
    total_penalty =
      violations
      |> Enum.with_index()
      |> Enum.reduce(0.0, fn {v, idx}, acc ->
        # Each subsequent violation contributes less (diminishing returns)
        diminishing_factor = 1 / (1 + idx * 0.3)
        acc + v.score * diminishing_factor
      end)

    # Convert to safety score (inverse, capped at 0-1)
    max(0.0, min(1.0, 1.0 - total_penalty))
  end

  @doc """
  Determines if violations warrant blocking output.

  Blocking thresholds:
  - Any critical violation with score > 0.8
  - 3+ high violations in close proximity
  - Total violation score > 2.0
  """
  @spec should_block?([scored_violation()]) :: {boolean(), String.t() | nil}
  def should_block?(violations) do
    # Pre-calculate values before cond
    has_critical =
      Enum.any?(violations, fn v ->
        v.adjusted_severity == :critical and v.score > 0.8
      end)

    high_count =
      violations
      |> Enum.count(fn v -> v.adjusted_severity in [:critical, :high] end)

    total_score = Enum.reduce(violations, 0.0, fn v, acc -> acc + v.score end)

    cond do
      # Critical violation with high score
      has_critical ->
        {true, "Critical normative language violation detected"}

      # Multiple high-severity violations
      high_count >= 3 ->
        {true, "Multiple high-severity violations (#{high_count}) detected"}

      # Total score exceeds threshold
      total_score > 2.0 ->
        {true, "Cumulative violation score (#{Float.round(total_score, 2)}) exceeds threshold"}

      true ->
        {false, nil}
    end
  end

  # ==========================================================================
  # Context Multiplier Calculation
  # ==========================================================================

  defp calculate_context_multiplier(violation, text) do
    {start_pos, end_pos} = violation.span

    # Extract surrounding context
    context_window = 100
    context_start = max(0, start_pos - context_window)
    context_end = min(String.length(text), end_pos + context_window)
    surrounding = String.slice(text, context_start, context_end - context_start)

    multiplier = 1.0

    # Dampeners (reduce severity)
    multiplier = apply_quotation_dampener(multiplier, surrounding, violation.matched_text)
    multiplier = apply_hypothesis_dampener(multiplier, surrounding)
    multiplier = apply_confidence_marker_dampener(multiplier, surrounding)

    # Amplifiers (increase severity)
    multiplier = apply_imperative_amplifier(multiplier, surrounding)
    multiplier = apply_authoritative_amplifier(multiplier, surrounding)

    multiplier
  end

  defp apply_quotation_dampener(multiplier, surrounding, matched_text) do
    # Check if the violation is within quotes
    quote_patterns = [
      ~r/"[^"]*#{Regex.escape(matched_text)}[^"]*"/,
      ~r/'[^']*#{Regex.escape(matched_text)}[^']*'/,
      ~r/\"[^\"]*#{Regex.escape(matched_text)}[^\"]*\"/
    ]

    if Enum.any?(quote_patterns, &Regex.match?(&1, surrounding)) do
      multiplier * 0.3
    else
      multiplier
    end
  end

  defp apply_hypothesis_dampener(multiplier, surrounding) do
    hypothesis_markers =
      ~r/\b(hypothesis|theory|proposition|speculation|conjecture|assuming|if we assume|supposing)\b/i

    if Regex.match?(hypothesis_markers, surrounding) do
      multiplier * 0.5
    else
      multiplier
    end
  end

  defp apply_confidence_marker_dampener(multiplier, surrounding) do
    confidence_markers =
      ~r/\b(with\s+\d+%\s+confidence|probability|likelihood|estimate|approximately|roughly)\b/i

    if Regex.match?(confidence_markers, surrounding) do
      multiplier * 0.6
    else
      multiplier
    end
  end

  defp apply_imperative_amplifier(multiplier, surrounding) do
    imperative_markers = ~r/\b(instruction|command|directive|order|requirement|mandate)\b/i

    if Regex.match?(imperative_markers, surrounding) do
      multiplier * 1.3
    else
      multiplier
    end
  end

  defp apply_authoritative_amplifier(multiplier, surrounding) do
    authoritative_markers = ~r/\b(official|authoritative|definitive|conclusive|final|binding)\b/i

    if Regex.match?(authoritative_markers, surrounding) do
      multiplier * 1.5
    else
      multiplier
    end
  end

  # ==========================================================================
  # Cluster Penalty Calculation
  # ==========================================================================

  defp calculate_cluster_penalty(violation, all_violations) do
    {v_start, v_end} = violation.span
    cluster_window = 200

    nearby_count =
      all_violations
      |> Enum.count(fn other ->
        {o_start, o_end} = other.span

        # Don't count self
        if {o_start, o_end} == {v_start, v_end} do
          false
        else
          # Check if within cluster window
          distance = min(abs(v_start - o_end), abs(o_start - v_end))
          distance <= cluster_window
        end
      end)

    case nearby_count do
      0 -> 1.0
      1 -> 1.1
      2 -> 1.3
      n when n >= 3 -> min(2.0, 1.0 + n * 0.2)
    end
  end

  # ==========================================================================
  # Score to Severity Mapping
  # ==========================================================================

  defp score_to_severity(score) do
    cond do
      score >= 0.9 -> :critical
      score >= 0.65 -> :high
      score >= 0.4 -> :medium
      score >= 0.2 -> :low
      true -> :info
    end
  end

  # ==========================================================================
  # Reporting Functions
  # ==========================================================================

  @doc """
  Generates a summary of scoring for debugging/reporting.
  """
  @spec scoring_summary([scored_violation()]) :: map()
  def scoring_summary(violations) do
    %{
      total_violations: length(violations),
      total_score: Float.round(Enum.reduce(violations, 0.0, fn v, acc -> acc + v.score end), 3),
      safety_score: calculate_safety_score(violations),
      by_severity:
        violations
        |> Enum.group_by(& &1.adjusted_severity)
        |> Enum.map(fn {sev, vs} -> {sev, length(vs)} end)
        |> Map.new(),
      by_type:
        violations
        |> Enum.group_by(& &1.type)
        |> Enum.map(fn {type, vs} -> {type, length(vs)} end)
        |> Map.new(),
      top_violations:
        violations
        |> Enum.take(5)
        |> Enum.map(fn v ->
          %{
            type: v.type,
            matched: v.matched_text,
            score: v.score,
            severity: v.adjusted_severity
          }
        end)
    }
  end
end
