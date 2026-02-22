# Integrity Domain

**Module**: `PrismaticAlgorithms.Integrity`
**Status**: Production Ready
**Last Updated**: 2026-01-27

---

## Overview

The integrity domain provides algorithms for analyzing decision stability and robustness near thresholds. In production ML systems, understanding how stable a decision is helps identify high-risk predictions that may flip with small changes.

---

## Mathematical Foundation

### Threshold Stability

For a score $s$ and threshold $T$, stability measures how robust the decision is:

**Margin**: $m = s - T$ (signed distance to threshold)

**Stability Score**:
$$S = 1 - e^{-|m|/\sigma}$$

where $\sigma$ (scale parameter) controls the sharpness of transition.

- $S = 0$ when $s = T$ (at threshold)
- $S \to 1$ as $|s - T| \to \infty$

### Decision Flip Probability

Under Gaussian noise $\mathcal{N}(0, \sigma^2)$, the probability of crossing threshold is:

$$P(\text{flip}) = \Phi\left(\frac{T - s}{\sigma}\right) \text{ if } s > T$$
$$P(\text{flip}) = 1 - \Phi\left(\frac{T - s}{\sigma}\right) \text{ if } s \leq T$$

where $\Phi$ is the standard normal CDF.

---

## Algorithm Implementations

### Threshold Stability

**Location**: `PrismaticAlgorithms.Integrity.threshold_stability/3`

Computes a stability score indicating decision robustness.

```elixir
# Single score
{:ok, stability} = PrismaticAlgorithms.Integrity.threshold_stability(0.65, 0.5, scale: 0.1)
# stability ~= 0.78 (reasonably stable)

{:ok, stability} = PrismaticAlgorithms.Integrity.threshold_stability(0.51, 0.5, scale: 0.1)
# stability ~= 0.10 (unstable, close to threshold)

# Batch processing
scores = Nx.tensor([0.9, 0.7, 0.55, 0.51, 0.3])
{:ok, stabilities} = PrismaticAlgorithms.Integrity.threshold_stability(scores, 0.5, scale: 0.1)
# #Nx.Tensor<[0.98, 0.86, 0.39, 0.10, 0.86]>
```

**Interpretation Guide**:
| Stability | Interpretation | Action |
|-----------|----------------|--------|
| 0.0-0.3 | Unstable | Flag for review |
| 0.3-0.6 | Marginal | Monitor closely |
| 0.6-0.9 | Stable | Normal processing |
| 0.9-1.0 | Very stable | High confidence |

### Margin Analysis

**Location**: `PrismaticAlgorithms.Integrity.margin_to_threshold/2`

Computes signed distance to decision threshold.

```elixir
{:ok, margin} = PrismaticAlgorithms.Integrity.margin_to_threshold(0.65, 0.5)
# margin = 0.15 (positive = above threshold)

{:ok, margin} = PrismaticAlgorithms.Integrity.margin_to_threshold(0.35, 0.5)
# margin = -0.15 (negative = below threshold)
```

### Comprehensive Stability Analysis

**Location**: `PrismaticAlgorithms.Integrity.analyze_stability/3`

Provides detailed stability information for a single prediction.

```elixir
{:ok, analysis} = PrismaticAlgorithms.Integrity.analyze_stability(0.65, 0.5,
  scale: 0.1,
  confidence_width: 0.05
)
# %{
#   stability: 0.78,
#   margin: 0.15,
#   side: :above,
#   confidence_band: {0.60, 0.70}
# }
```

### Batch Stability Analysis

**Location**: `PrismaticAlgorithms.Integrity.batch_stability_analysis/3`

Analyzes stability across a dataset to identify systematic issues.

```elixir
scores = Nx.tensor([0.9, 0.8, 0.55, 0.51, 0.49, 0.45, 0.3, 0.1])

{:ok, analysis} = PrismaticAlgorithms.Integrity.batch_stability_analysis(scores, 0.5,
  scale: 0.1,
  unstable_threshold: 0.3
)
# %{
#   mean_stability: 0.72,
#   min_stability: 0.10,
#   max_stability: 0.98,
#   unstable_fraction: 0.375,  # 3 out of 8 are unstable
#   stability_distribution: #Nx.Tensor<[0.98, 0.95, 0.39, 0.10, 0.10, 0.39, 0.86, 0.98]>
# }
```

### Decision Flip Probability

**Location**: `PrismaticAlgorithms.Integrity.decision_flip_probability/3`

Estimates probability of decision change under noise.

```elixir
# Score close to threshold with moderate noise
{:ok, flip_prob} = PrismaticAlgorithms.Integrity.decision_flip_probability(0.52, 0.5, 0.05)
# flip_prob ~= 0.34 (34% chance of flipping)

# Score far from threshold
{:ok, flip_prob} = PrismaticAlgorithms.Integrity.decision_flip_probability(0.9, 0.5, 0.05)
# flip_prob ~= 0.0 (essentially zero)
```

### Finding Unstable Predictions

**Location**: `PrismaticAlgorithms.Integrity.find_unstable_predictions/3`

Identifies predictions below stability threshold, sorted by stability.

```elixir
scores = Nx.tensor([0.9, 0.8, 0.55, 0.51, 0.49, 0.45, 0.3, 0.1])

{:ok, result} = PrismaticAlgorithms.Integrity.find_unstable_predictions(scores, 0.5,
  scale: 0.1,
  stability_cutoff: 0.5,
  max_results: 5
)
# %{
#   indices: [3, 4, 2, 5],  # Sorted by stability (most unstable first)
#   stability_scores: [0.10, 0.10, 0.39, 0.39]
# }
```

### Stability Curve

**Location**: `PrismaticAlgorithms.Integrity.stability_curve/3`

Generates stability profile across threshold range.

```elixir
score = 0.6

{:ok, curve} = PrismaticAlgorithms.Integrity.stability_curve(score, {0.0, 1.0},
  n_points: 100,
  scale: 0.1
)
# %{
#   thresholds: #Nx.Tensor<[0.0, 0.01, 0.02, ..., 1.0]>,
#   stabilities: #Nx.Tensor<[0.997, 0.996, ..., 0.98]>
# }
# Stability dips when threshold approaches the score
```

### Threshold Sensitivity

**Location**: `PrismaticAlgorithms.Integrity.threshold_sensitivity/3`

Measures how much stability changes when threshold shifts.

```elixir
{:ok, sensitivity} = PrismaticAlgorithms.Integrity.threshold_sensitivity(0.52, 0.5,
  delta: 0.01,
  scale: 0.1
)
# sensitivity ~= 8.5 (high sensitivity near threshold)

{:ok, sensitivity} = PrismaticAlgorithms.Integrity.threshold_sensitivity(0.9, 0.5,
  delta: 0.01,
  scale: 0.1
)
# sensitivity ~= 0.1 (low sensitivity far from threshold)
```

---

## Usage Patterns

### Production Decision Pipeline

```elixir
defmodule MyApp.StableDecisions do
  alias PrismaticAlgorithms.Integrity

  @stability_threshold 0.3
  @noise_level 0.05

  def make_decision(score, threshold \\ 0.5) do
    with {:ok, analysis} <- Integrity.analyze_stability(score, threshold),
         {:ok, flip_prob} <- Integrity.decision_flip_probability(score, threshold, @noise_level) do
      decision = if score >= threshold, do: :positive, else: :negative

      risk_level = cond do
        analysis.stability < 0.2 -> :critical
        analysis.stability < @stability_threshold -> :high
        analysis.stability < 0.6 -> :moderate
        true -> :low
      end

      %{
        decision: decision,
        score: score,
        stability: analysis.stability,
        margin: analysis.margin,
        flip_probability: flip_prob,
        risk_level: risk_level,
        requires_review: risk_level in [:critical, :high]
      }
    end
  end
end
```

### Batch Monitoring System

```elixir
defmodule MyApp.StabilityMonitor do
  alias PrismaticAlgorithms.Integrity

  @alert_unstable_fraction 0.1
  @alert_min_stability 0.2

  def monitor_batch(scores, threshold) do
    {:ok, analysis} = Integrity.batch_stability_analysis(scores, threshold,
      unstable_threshold: 0.3
    )

    {:ok, unstable} = Integrity.find_unstable_predictions(scores, threshold,
      stability_cutoff: 0.3
    )

    alerts = generate_alerts(analysis, unstable)

    %{
      summary: %{
        total_predictions: Nx.axis_size(scores, 0),
        mean_stability: analysis.mean_stability,
        unstable_count: length(unstable.indices),
        unstable_fraction: analysis.unstable_fraction
      },
      alerts: alerts,
      unstable_indices: unstable.indices,
      recommendations: generate_recommendations(analysis)
    }
  end

  defp generate_alerts(analysis, unstable) do
    alerts = []

    alerts = if analysis.unstable_fraction > @alert_unstable_fraction do
      [{:high_unstable_fraction,
        "#{Float.round(analysis.unstable_fraction * 100, 1)}% of predictions are unstable"} | alerts]
    else
      alerts
    end

    alerts = if analysis.min_stability < @alert_min_stability do
      [{:critically_unstable,
        "Found predictions with stability as low as #{Float.round(analysis.min_stability, 3)}"} | alerts]
    else
      alerts
    end

    alerts
  end

  defp generate_recommendations(analysis) do
    recommendations = []

    recommendations = if analysis.unstable_fraction > 0.2 do
      ["Consider adjusting decision threshold to reduce unstable predictions" | recommendations]
    else
      recommendations
    end

    recommendations = if analysis.mean_stability < 0.6 do
      ["Model may need retraining - overall stability is low" | recommendations]
    else
      recommendations
    end

    recommendations
  end
end
```

### Threshold Optimization

```elixir
defmodule MyApp.ThresholdOptimizer do
  alias PrismaticAlgorithms.Integrity

  def find_optimal_threshold(scores, labels, constraints \\ %{}) do
    min_threshold = Map.get(constraints, :min, 0.1)
    max_threshold = Map.get(constraints, :max, 0.9)
    target_precision = Map.get(constraints, :min_precision, 0.8)

    # Evaluate stability and performance at each threshold
    thresholds = for t <- 1..99, do: t / 100
    thresholds = Enum.filter(thresholds, &(&1 >= min_threshold and &1 <= max_threshold))

    evaluations =
      for threshold <- thresholds do
        {:ok, analysis} = Integrity.batch_stability_analysis(scores, threshold)

        precision = compute_precision(scores, labels, threshold)
        recall = compute_recall(scores, labels, threshold)

        %{
          threshold: threshold,
          mean_stability: analysis.mean_stability,
          unstable_fraction: analysis.unstable_fraction,
          precision: precision,
          recall: recall,
          f1: 2 * precision * recall / (precision + recall + 1.0e-10)
        }
      end

    # Filter by precision constraint
    valid = Enum.filter(evaluations, &(&1.precision >= target_precision))

    if valid == [] do
      {:error, "No threshold meets precision constraint"}
    else
      # Optimize for stability-weighted F1
      best = Enum.max_by(valid, fn e ->
        e.f1 * (1 - e.unstable_fraction)  # Penalize instability
      end)

      {:ok, best}
    end
  end

  defp compute_precision(scores, labels, threshold) do
    predictions = Nx.greater_equal(scores, threshold)
    tp = Nx.sum(Nx.logical_and(predictions, labels)) |> Nx.to_number()
    fp = Nx.sum(Nx.logical_and(predictions, Nx.logical_not(labels))) |> Nx.to_number()
    if tp + fp > 0, do: tp / (tp + fp), else: 0.0
  end

  defp compute_recall(scores, labels, threshold) do
    predictions = Nx.greater_equal(scores, threshold)
    tp = Nx.sum(Nx.logical_and(predictions, labels)) |> Nx.to_number()
    fn_ = Nx.sum(Nx.logical_and(Nx.logical_not(predictions), labels)) |> Nx.to_number()
    if tp + fn_ > 0, do: tp / (tp + fn_), else: 0.0
  end
end
```

---

## Performance Characteristics

| Algorithm | Time Complexity | Space Complexity |
|-----------|-----------------|------------------|
| threshold_stability (single) | O(1) | O(1) |
| threshold_stability (batch) | O(n) | O(n) |
| batch_stability_analysis | O(n) | O(n) |
| find_unstable_predictions | O(n log n) | O(n) |
| stability_curve | O(points) | O(points) |
| decision_flip_probability | O(1) | O(1) |

**Benchmarks** (10,000 predictions):
- Batch stability analysis: ~5ms
- Find unstable predictions: ~8ms
- Stability curve (100 points): ~2ms

---

## Integration with Other Domains

### With Calibration

```elixir
# Calibrate first, then analyze stability
{:ok, calibration} = PrismaticAlgorithms.Calibration.platt_scaling(scores, labels)
{:ok, stability} = PrismaticAlgorithms.Integrity.batch_stability_analysis(
  calibration.calibrated_probs,
  0.5
)
```

### With Uncertainty

```elixir
# Combine stability and uncertainty for comprehensive risk assessment
{:ok, stability} = PrismaticAlgorithms.Integrity.analyze_stability(score, 0.5)
{:ok, uncertainty} = PrismaticAlgorithms.Uncertainty.bootstrap_variance(predictions)

risk_score = (1 - stability.stability) * 0.5 + uncertainty.variance * 0.5
```

### With Counterfactual

```elixir
# For unstable predictions, generate counterfactuals to stable region
{:ok, unstable} = PrismaticAlgorithms.Integrity.find_unstable_predictions(scores, 0.5)

for idx <- unstable.indices do
  input = get_input(idx)
  score = Nx.slice(scores, [idx], [1]) |> Nx.to_number()

  # Find counterfactual that moves to stable region
  target = if score >= 0.5, do: 0.8, else: 0.2  # Move away from threshold

  {:ok, cf} = PrismaticAlgorithms.Counterfactual.minimal_change_counterfactual(
    model_fn, input, target, %{}, direction: if(score >= 0.5, do: :increase, else: :decrease)
  )

  # Verify new prediction is stable
  {:ok, new_stability} = PrismaticAlgorithms.Integrity.threshold_stability(
    cf.counterfactual_score, 0.5
  )
end
```

---

## Common Pitfalls and Best Practices

### Pitfall 1: Ignoring Scale Parameter

**Problem**: Default scale may not match your score distribution.

**Solution**: Tune scale based on typical score spread:

```elixir
def adaptive_scale(scores) do
  # Use interquartile range as scale guide
  sorted = Nx.sort(scores) |> Nx.to_list()
  n = length(sorted)
  q1 = Enum.at(sorted, div(n, 4))
  q3 = Enum.at(sorted, div(3 * n, 4))
  iqr = q3 - q1

  # Scale should be ~10-20% of typical variation
  max(0.01, iqr * 0.15)
end

scale = adaptive_scale(scores)
{:ok, analysis} = Integrity.batch_stability_analysis(scores, 0.5, scale: scale)
```

### Pitfall 2: Binary Thinking About Stability

**Problem**: Treating stability as binary (stable/unstable) loses nuance.

**Solution**: Use stability scores for risk-weighted decisions:

```elixir
def risk_weighted_decision(score, threshold, stability) do
  decision = if score >= threshold, do: :positive, else: :negative

  # Weight confidence by stability
  confidence = abs(score - threshold) * stability

  %{
    decision: decision,
    confidence: confidence,
    action: cond do
      confidence > 0.3 -> :auto_approve
      confidence > 0.1 -> :queue_for_review
      true -> :manual_review_required
    end
  }
end
```

### Pitfall 3: Not Considering Noise Characteristics

**Problem**: Using flip probability without understanding actual noise.

**Solution**: Estimate noise from data or domain knowledge:

```elixir
def estimate_noise_level(historical_scores) do
  # If you have repeated measurements, use their variance
  # Otherwise, estimate from prediction confidence

  # Simple heuristic: use score standard deviation as proxy
  Nx.standard_deviation(historical_scores) |> Nx.to_number() |> Kernel.*(0.5)
end

noise = estimate_noise_level(historical_scores)
{:ok, flip_prob} = Integrity.decision_flip_probability(score, 0.5, noise)
```

### Pitfall 4: Ignoring Stability in Model Selection

**Problem**: Choosing models purely on accuracy ignores stability.

**Solution**: Include stability in model comparison:

```elixir
def compare_models(models, test_data, test_labels) do
  for {name, model} <- models do
    scores = model.(test_data)

    accuracy = compute_accuracy(scores, test_labels, 0.5)
    {:ok, stability} = Integrity.batch_stability_analysis(scores, 0.5)

    %{
      name: name,
      accuracy: accuracy,
      mean_stability: stability.mean_stability,
      unstable_fraction: stability.unstable_fraction,
      combined_score: accuracy * (1 - stability.unstable_fraction)
    }
  end
  |> Enum.sort_by(& -&1.combined_score)
end
```

### Pitfall 5: Static Threshold in Dynamic Systems

**Problem**: Fixed threshold may become suboptimal as data drifts.

**Solution**: Continuously monitor and adjust threshold:

```elixir
def adaptive_threshold_monitoring(scores, labels, current_threshold) do
  {:ok, stability} = Integrity.batch_stability_analysis(scores, current_threshold)

  if stability.unstable_fraction > 0.15 do
    # Too many unstable predictions - consider threshold adjustment
    {:ok, optimal} = ThresholdOptimizer.find_optimal_threshold(scores, labels)

    if abs(optimal.threshold - current_threshold) > 0.05 do
      {:adjust_threshold, optimal.threshold}
    else
      {:maintain, current_threshold}
    end
  else
    {:maintain, current_threshold}
  end
end
```

---

## References

1. Jiang, H. et al. (2018). "To Trust Or Not To Trust A Classifier"
2. Liang, S. et al. (2018). "Enhancing The Reliability of Out-of-distribution Image Detection"
3. Hendrycks, D. & Gimpel, K. (2017). "A Baseline for Detecting Misclassified and Out-of-Distribution Examples"

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
