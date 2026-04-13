defmodule PrismaticDd.Decision.UncertaintyEstimator do
  @moduledoc """
  Structured uncertainty estimation for decision-making.

  Decomposes decision uncertainty into epistemic (reducible) and aleatoric
  (irreducible) components, providing actionable insight into what
  additional evidence would improve the decision.

  ## Uncertainty Model

  Total uncertainty = epistemic + aleatoric

  - **Epistemic uncertainty** (reducible): Caused by insufficient evidence,
    low coverage, contradictions, and low source diversity. Can be reduced
    by gathering more/better evidence.

  - **Aleatoric uncertainty** (irreducible): Inherent unpredictability of
    the subject domain. Cannot be reduced by more evidence.

  ## Design Principles

  - All outputs bounded [0.0, 1.0]
  - Deterministic: same evidence always produces same estimate
  - No LLM: pure algorithmic computation
  - Actionable: identifies what would reduce uncertainty most
  """

  alias PrismaticDd.Decision.ScoringEngine

  # Evidence quantity considered "sufficient" for full coverage
  @sufficient_evidence_count 15
  # Minimum evidence count before flagging as insufficient
  @min_evidence_threshold 5
  # Number of source types considered "fully diverse"
  @full_diversity_sources 4
  # Minimum source types before flagging low diversity
  @min_diversity_threshold 3

  @type uncertainty_estimate :: %{
          epistemic: float(),
          aleatoric: float(),
          total: float(),
          confidence_interval: {float(), float()},
          evidence_stability: float(),
          reducibility: float(),
          limiting_factors: [limiting_factor()],
          sensitivity: %{String.t() => float()}
        }

  @type limiting_factor :: %{
          factor: atom(),
          severity: float(),
          description: String.t(),
          remediation: String.t()
        }

  @doc """
  Estimates structured uncertainty from evidence items and a scorecard.

  Takes a list of evidence items and the computed scorecard, returns
  a structured uncertainty estimate with epistemic/aleatoric decomposition.

  ## Examples

      iex> evidence = [%{category: "legal", direction: "positive", reliability: 0.8}]
      iex> scorecard = ScoringEngine.compute(evidence)
      iex> estimate = UncertaintyEstimator.estimate(evidence, scorecard)
      iex> estimate.epistemic >= 0.0 and estimate.epistemic <= 1.0
      true

  """
  @spec estimate(list(map()), map()) :: uncertainty_estimate()
  def estimate(evidence_items, scorecard) do
    epistemic = compute_epistemic_uncertainty(evidence_items, scorecard)
    aleatoric = compute_aleatoric_uncertainty(evidence_items, scorecard)
    total = clamp(epistemic + aleatoric, 0.0, 1.0)
    confidence = Map.get(scorecard, :confidence, 0.5)
    stability = compute_evidence_stability(evidence_items)
    sensitivity = compute_category_sensitivity(evidence_items, scorecard)
    limiting_factors = identify_limiting_factors(evidence_items, scorecard, epistemic, aleatoric)

    # Heuristic uncertainty band (NOT a statistical confidence interval).
    # Width proportional to total uncertainty, centered on confidence score.
    # This is a rule-of-thumb margin, not derived from a quantile function.
    band_half_width = total * 0.5
    ci_lower = clamp(confidence - band_half_width, 0.0, 1.0)
    ci_upper = clamp(confidence + band_half_width, 0.0, 1.0)

    %{
      epistemic: Float.round(epistemic, 4),
      aleatoric: Float.round(aleatoric, 4),
      total: Float.round(total, 4),
      # NOTE: This is a heuristic band, not a statistical confidence interval
      uncertainty_band: {Float.round(ci_lower, 4), Float.round(ci_upper, 4)},
      # Keep old key for backwards compatibility during migration
      confidence_interval: {Float.round(ci_lower, 4), Float.round(ci_upper, 4)},
      evidence_stability: Float.round(stability, 4),
      reducibility: Float.round(reducibility(epistemic, total), 4),
      limiting_factors: limiting_factors,
      sensitivity: sensitivity
    }
  end

  @doc """
  Runs bootstrap resampling to estimate score variability.

  Resamples evidence with replacement N times, re-scores each sample,
  and returns the distribution statistics of the overall score.

  Deterministic by default: the bootstrap is seeded from a hash of the
  evidence so identical inputs always produce identical distributions.
  Pass `:rng_seed` to override or `rng_seed: :random` for non-deterministic
  sampling.

  ## Examples

      iex> evidence = [%{category: "legal", direction: "negative", reliability: 0.8}]
      iex> result = UncertaintyEstimator.bootstrap_score(evidence, iterations: 100)
      iex> result.mean >= 0 and result.mean <= 100
      true

  """
  @spec bootstrap_score(list(map()), keyword()) :: %{
          mean: float(),
          std_dev: float(),
          percentile_5: float(),
          percentile_95: float(),
          scores: [non_neg_integer()]
        }
  def bootstrap_score(evidence_items, opts \\ []) do
    iterations = Keyword.get(opts, :iterations, 500)
    n = length(evidence_items)

    if n == 0 do
      %{mean: 50.0, std_dev: 0.0, percentile_5: 50.0, percentile_95: 50.0, scores: [50]}
    else
      # Deterministic seeding: same evidence -> same bootstrap distribution.
      # Uses :rand.seed_s/2 to avoid mutating process-global RNG state,
      # making this safe for concurrent use in GenServers/LiveViews/Tasks.
      rng_state = derive_rng_seed(opts, evidence_items) |> then(&:rand.seed_s(:exsplus, &1))

      # Convert to tuple for O(1) random access (Enum.at is O(n) on lists)
      evidence_tuple = List.to_tuple(evidence_items)

      {scores, _final_rng} =
        Enum.map_reduce(1..iterations, rng_state, fn _i, rng ->
          {sampled, rng2} =
            Enum.map_reduce(1..n, rng, fn _, r ->
              {idx, r2} = :rand.uniform_s(n, r)
              {elem(evidence_tuple, idx - 1), r2}
            end)

          scorecard = ScoringEngine.compute(sampled)
          {scorecard.overall_score, rng2}
        end)

      scores = Enum.sort(scores)

      mean = Enum.sum(scores) / iterations
      variance = Enum.reduce(scores, 0.0, fn s, acc -> acc + (s - mean) * (s - mean) end) / iterations
      std_dev = :math.sqrt(variance)

      p5_idx = max(round(iterations * 0.05) - 1, 0)
      p95_idx = min(round(iterations * 0.95) - 1, iterations - 1)

      %{
        mean: Float.round(mean, 2),
        std_dev: Float.round(std_dev, 2),
        percentile_5: Float.round(Enum.at(scores, p5_idx) * 1.0, 2),
        percentile_95: Float.round(Enum.at(scores, p95_idx) * 1.0, 2),
        scores: scores
      }
    end
  end

  @doc """
  Computes leave-one-out sensitivity for each evidence item.

  For each evidence item, removes it and re-scores. Returns the
  score impact of each item, showing which evidence matters most.

  ## Examples

      iex> evidence = [
      ...>   %{id: "a", category: "legal", direction: "negative", reliability: 0.9},
      ...>   %{id: "b", category: "financial", direction: "positive", reliability: 0.7}
      ...> ]
      iex> impacts = UncertaintyEstimator.leave_one_out(evidence)
      iex> length(impacts) == 2
      true

  """
  @spec leave_one_out(list(map())) :: [%{evidence_id: term(), score_impact: float(), title: String.t()}]
  def leave_one_out(evidence_items) do
    if evidence_items == [] do
      []
    else
      baseline = ScoringEngine.compute(evidence_items)
      baseline_score = baseline.overall_score

      evidence_items
      |> Enum.with_index()
      |> Enum.map(fn {item, idx} ->
        without = List.delete_at(evidence_items, idx)
        reduced = ScoringEngine.compute(without)
        impact = reduced.overall_score - baseline_score

        %{
          evidence_id: Map.get(item, :id, idx),
          title: Map.get(item, :title, "Evidence #{idx + 1}"),
          score_impact: Float.round(impact * 1.0, 2)
        }
      end)
      |> Enum.sort_by(&abs(&1.score_impact), :desc)
    end
  end

  # ---------------------------------------------------------------------------
  # Epistemic Uncertainty (reducible by more/better evidence)
  # ---------------------------------------------------------------------------

  defp compute_epistemic_uncertainty(evidence_items, scorecard) do
    coverage = Map.get(scorecard, :evidence_coverage, 0.0)
    contradiction = Map.get(scorecard, :contradiction_index, 0.0)
    total = length(evidence_items)

    # Coverage gap: missing categories increase epistemic uncertainty
    coverage_gap = 1.0 - coverage

    # Quantity gap: fewer items = more uncertain
    quantity_gap = 1.0 - min(total / (@sufficient_evidence_count * 1.0), 1.0)

    # Source diversity gap
    source_types =
      evidence_items
      |> Enum.map(&Map.get(&1, :source_type, "manual"))
      |> Enum.uniq()
      |> length()

    diversity_gap = 1.0 - min(source_types / (@full_diversity_sources * 1.0), 1.0)

    # Reliability gap: low average reliability increases epistemic uncertainty
    avg_reliability =
      if evidence_items == [] do
        0.0
      else
        evidence_items
        |> Enum.map(&Map.get(&1, :reliability, 0.5))
        |> then(&(Enum.sum(&1) / length(&1)))
      end

    reliability_gap = 1.0 - avg_reliability

    # Contradiction adds epistemic uncertainty (indicates conflicting information)
    contradiction_penalty = contradiction * 0.5

    # Heuristic weighted combination (NOT Bayesian epistemic/aleatoric decomposition).
    # These weights are engineering estimates, not calibrated from outcome data.
    # Treat as ordinal indicators of evidence completeness, not precise probabilities.
    epistemic =
      coverage_gap * 0.30 +
        quantity_gap * 0.20 +
        diversity_gap * 0.15 +
        reliability_gap * 0.15 +
        contradiction_penalty * 0.20

    clamp(epistemic, 0.0, 1.0)
  end

  # ---------------------------------------------------------------------------
  # Aleatoric Uncertainty (irreducible, inherent domain noise)
  # ---------------------------------------------------------------------------

  defp compute_aleatoric_uncertainty(evidence_items, _scorecard) do
    if evidence_items == [] do
      0.15
    else
      # Aleatoric uncertainty comes from inherent variability in evidence directions
      total = length(evidence_items)
      negative = Enum.count(evidence_items, &(Map.get(&1, :direction) == "negative"))
      positive = Enum.count(evidence_items, &(Map.get(&1, :direction) == "positive"))
      contradictory = Enum.count(evidence_items, &(Map.get(&1, :direction) == "contradictory"))

      # Entropy-like measure: how mixed are the directions?
      p_neg = negative / max(total, 1)
      p_pos = positive / max(total, 1)
      p_con = contradictory / max(total, 1)
      p_neu = max(1.0 - p_neg - p_pos - p_con, 0.0)

      # Shannon entropy (normalized to [0,1])
      entropy =
        [p_neg, p_pos, p_con, p_neu]
        |> Enum.reject(&(&1 <= 0.0))
        |> Enum.reduce(0.0, fn p, acc -> acc - p * :math.log(p) / :math.log(4.0) end)

      # Reliability variance: high variance in reliability = more noise
      reliabilities = Enum.map(evidence_items, &Map.get(&1, :reliability, 0.5))
      mean_rel = Enum.sum(reliabilities) / max(length(reliabilities), 1)

      rel_variance =
        reliabilities
        |> Enum.reduce(0.0, fn r, acc -> acc + (r - mean_rel) * (r - mean_rel) end)
        |> Kernel./(max(length(reliabilities), 1))

      # Base aleatoric = entropy of directions + reliability variance
      aleatoric = entropy * 0.6 + min(rel_variance * 4.0, 0.4) * 0.4

      # Floor: there's always some irreducible uncertainty
      max(aleatoric, 0.05)
    end
  end

  # ---------------------------------------------------------------------------
  # Evidence Stability
  # ---------------------------------------------------------------------------

  defp compute_evidence_stability(evidence_items) do
    if length(evidence_items) < 2 do
      0.0
    else
      # Stability = agreement between evidence items
      # High stability = most evidence points the same direction
      total = length(evidence_items)
      negative = Enum.count(evidence_items, &(Map.get(&1, :direction) == "negative"))
      positive = Enum.count(evidence_items, &(Map.get(&1, :direction) == "positive"))
      dominant = max(negative, positive)

      # If most items agree on direction, stability is high
      agreement_ratio = dominant / max(total, 1)

      # Weight by reliability: more reliable = more stable
      avg_reliability =
        evidence_items
        |> Enum.map(&Map.get(&1, :reliability, 0.5))
        |> then(&(Enum.sum(&1) / length(&1)))

      clamp(agreement_ratio * 0.6 + avg_reliability * 0.4, 0.0, 1.0)
    end
  end

  # ---------------------------------------------------------------------------
  # Category Sensitivity
  # ---------------------------------------------------------------------------

  defp compute_category_sensitivity(evidence_items, scorecard) do
    if evidence_items == [] do
      %{}
    else
      baseline_score = Map.get(scorecard, :overall_score, 50)

      # For each category present, compute how much removing it changes the score
      evidence_items
      |> Enum.group_by(&Map.get(&1, :category, "general"))
      |> Map.new(fn {category, _items} ->
        without = Enum.reject(evidence_items, &(Map.get(&1, :category) == category))
        reduced = ScoringEngine.compute(without)
        impact = abs(reduced.overall_score - baseline_score)

        {category, Float.round(impact * 1.0, 2)}
      end)
    end
  end

  # ---------------------------------------------------------------------------
  # Limiting Factors
  # ---------------------------------------------------------------------------

  defp identify_limiting_factors(evidence_items, scorecard, epistemic, _aleatoric) do
    factors = []

    coverage = Map.get(scorecard, :evidence_coverage, 0.0)
    contradiction = Map.get(scorecard, :contradiction_index, 0.0)
    missing = Map.get(scorecard, :missing_evidence, [])
    total = length(evidence_items)

    factors =
      if coverage < 0.5 do
        [
          %{
            factor: :low_coverage,
            severity: Float.round(1.0 - coverage, 3),
            description: "Evidence covers only #{Float.round(coverage * 100, 1)}% of critical categories",
            remediation: "Gather evidence for: #{Enum.join(missing, ", ")}"
          }
          | factors
        ]
      else
        factors
      end

    factors =
      if total < @min_evidence_threshold do
        [
          %{
            factor: :insufficient_quantity,
            severity: Float.round(1.0 - total / 10.0, 3),
            description: "Only #{total} evidence items (recommend 10+)",
            remediation: "Collect additional evidence from diverse sources"
          }
          | factors
        ]
      else
        factors
      end

    factors =
      if contradiction > 0.25 do
        [
          %{
            factor: :high_contradiction,
            severity: Float.round(contradiction, 3),
            description: "#{Float.round(contradiction * 100, 1)}% contradiction rate",
            remediation: "Investigate conflicting evidence to resolve discrepancies"
          }
          | factors
        ]
      else
        factors
      end

    source_types =
      evidence_items
      |> Enum.map(&Map.get(&1, :source_type, "manual"))
      |> Enum.uniq()
      |> length()

    factors =
      if source_types < @min_diversity_threshold and total > 0 do
        [
          %{
            factor: :low_source_diversity,
            severity: Float.round(1.0 - source_types / (@full_diversity_sources * 1.0), 3),
            description: "Only #{source_types} unique source type(s)",
            remediation: "Add evidence from different source types (OSINT, documents, interviews)"
          }
          | factors
        ]
      else
        factors
      end

    factors =
      if epistemic > 0.5 do
        [
          %{
            factor: :high_epistemic_uncertainty,
            severity: Float.round(epistemic, 3),
            description: "Epistemic uncertainty is #{Float.round(epistemic * 100, 1)}% (reducible)",
            remediation: "More evidence will materially improve decision quality"
          }
          | factors
        ]
      else
        factors
      end

    Enum.sort_by(factors, & &1.severity, :desc)
  end

  # ---------------------------------------------------------------------------
  # Helpers
  # ---------------------------------------------------------------------------

  defp reducibility(epistemic, total) do
    if total > 0.0 do
      clamp(epistemic / total, 0.0, 1.0)
    else
      0.0
    end
  end

  defp clamp(value, min_val, max_val), do: value |> max(min_val) |> min(max_val)

  # Derives a deterministic RNG seed from evidence content. Same evidence
  # set yields identical bootstrap distributions; different evidence yields
  # independent ones. Pass `rng_seed: :random` to opt out.
  defp derive_rng_seed(opts, evidence_items) do
    case Keyword.get(opts, :rng_seed) do
      :random ->
        {:erlang.phash2(:erlang.monotonic_time()), :erlang.phash2(make_ref()), :erlang.unique_integer([:positive])}

      {a, b, c} when is_integer(a) and is_integer(b) and is_integer(c) ->
        {a, b, c}

      _ ->
        digest =
          evidence_items
          |> Enum.map(fn item ->
            {Map.get(item, :id), Map.get(item, :category), Map.get(item, :direction), Map.get(item, :reliability)}
          end)
          |> :erlang.term_to_binary()
          |> then(&:crypto.hash(:sha256, &1))

        <<a::32, b::32, c::32, _rest::binary>> = digest
        {a, b, c}
    end
  end
end
