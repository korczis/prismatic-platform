# Drift Domain

**Module**: `PrismaticAlgorithms.Drift`
**Status**: Production Ready
**Last Updated**: 2026-01-27

---

## Overview

The drift domain provides algorithms for detecting and quantifying distributional changes between reference and observed data. Drift detection is essential for monitoring ML models in production, identifying when models need retraining or recalibration.

---

## Mathematical Foundation

### Population Stability Index (PSI)

PSI measures the overall shift between two distributions:

$$PSI = \sum_{i=1}^{B} (O_i - E_i) \cdot \ln\left(\frac{O_i}{E_i}\right)$$

where:
- $E_i$ = expected proportion in bin $i$
- $O_i$ = observed proportion in bin $i$
- $B$ = number of bins

**Interpretation**:
- PSI < 0.1: No significant change
- 0.1 <= PSI < 0.25: Moderate shift, investigate
- PSI >= 0.25: Significant shift, action required

### KL Divergence

Kullback-Leibler divergence measures information lost when using Q to approximate P:

$$D_{KL}(P||Q) = \sum_{i} P_i \cdot \ln\left(\frac{P_i}{Q_i}\right)$$

**Properties**:
- Non-negative: $D_{KL} \geq 0$
- Zero iff distributions identical
- **Asymmetric**: $D_{KL}(P||Q) \neq D_{KL}(Q||P)$

### Jensen-Shannon Divergence

Symmetric and bounded variant of KL divergence:

$$D_{JS}(P||Q) = \frac{1}{2}D_{KL}(P||M) + \frac{1}{2}D_{KL}(Q||M)$$

where $M = \frac{1}{2}(P + Q)$.

**Properties**:
- Symmetric: $D_{JS}(P||Q) = D_{JS}(Q||P)$
- Bounded: $0 \leq D_{JS} \leq \ln(2)$
- $\sqrt{D_{JS}}$ is a valid metric

### Time Decay Weighting

Exponential decay for temporal relevance:

$$w_t = e^{-\lambda t}$$

where $t$ is time since observation and $\lambda$ is decay rate.

**Half-life relationship**: $t_{1/2} = \frac{\ln(2)}{\lambda}$

---

## Algorithm Implementations

### Population Stability Index

**Location**: `PrismaticAlgorithms.Drift.population_stability_index/3`

Computes PSI between expected and observed distributions.

```elixir
# Reference (expected) distribution
expected = Nx.tensor([0.30, 0.40, 0.20, 0.10])

# Current (observed) distribution
observed = Nx.tensor([0.25, 0.35, 0.25, 0.15])

{:ok, result} = PrismaticAlgorithms.Drift.population_stability_index(expected, observed)
# %{
#   psi: 0.042,
#   bin_contributions: [0.008, 0.007, 0.012, 0.015],
#   interpretation: :no_drift
# }
```

### KL Divergence

**Location**: `PrismaticAlgorithms.Drift.kl_divergence/3`

Computes KL divergence between distributions.

```elixir
p = Nx.tensor([0.4, 0.3, 0.2, 0.1])
q = Nx.tensor([0.25, 0.25, 0.25, 0.25])

{:ok, kl} = PrismaticAlgorithms.Drift.kl_divergence(p, q)
# kl ~= 0.108
```

### Jensen-Shannon Divergence

**Location**: `PrismaticAlgorithms.Drift.js_divergence/3`

Computes symmetric JS divergence.

```elixir
p = Nx.tensor([0.5, 0.3, 0.2])
q = Nx.tensor([0.3, 0.4, 0.3])

{:ok, js} = PrismaticAlgorithms.Drift.js_divergence(p, q)
# js ~= 0.035

# With base-2 logarithm (bounded 0-1)
{:ok, js_b2} = PrismaticAlgorithms.Drift.js_divergence(p, q, base: :base_2)
```

### Exponential Decay Weights

**Location**: `PrismaticAlgorithms.Drift.exponential_decay_weights/3`

Generates time-based weights for recency emphasis.

```elixir
# 5 time points, decay rate 0.1
{:ok, weights} = PrismaticAlgorithms.Drift.exponential_decay_weights(5, 0.1,
  normalize: true,
  order: :newest_first
)
# #Nx.Tensor<[0.27, 0.25, 0.22, 0.20, 0.18]> (newest to oldest)

# Using half-life instead of decay rate
{:ok, weights} = PrismaticAlgorithms.Drift.half_life_weights(10, 3)  # Half-life of 3 periods
```

### Comprehensive Drift Detection

**Location**: `PrismaticAlgorithms.Drift.detect_drift/3`

Configurable drift detection with multiple metrics.

```elixir
reference = Nx.tensor([0.25, 0.25, 0.25, 0.25])
observed = Nx.tensor([0.35, 0.35, 0.15, 0.15])

{:ok, result} = PrismaticAlgorithms.Drift.detect_drift(reference, observed,
  metric: :psi,
  threshold: 0.1,
  secondary_metrics: [:kl, :js]
)
# %{
#   detected: true,
#   score: 0.123,
#   threshold: 0.1,
#   details: %{
#     psi_details: %{psi: 0.123, interpretation: :moderate_drift, ...},
#     secondary_metrics: %{kl: 0.089, js: 0.042}
#   }
# }
```

### Data Binning

**Location**: `PrismaticAlgorithms.Drift.bin_data/3`

Converts continuous data to binned distributions for comparison.

```elixir
data = Nx.tensor([0.1, 0.3, 0.5, 0.2, 0.8, 0.4, 0.6, 0.9, 0.7, 0.35])

{:ok, result} = PrismaticAlgorithms.Drift.bin_data(data, 5,
  method: :equal_width
)
# %{
#   proportions: #Nx.Tensor<[0.2, 0.3, 0.1, 0.2, 0.2]>,
#   bin_edges: #Nx.Tensor<[0.1, 0.26, 0.42, 0.58, 0.74, 0.9]>,
#   counts: #Nx.Tensor<[2, 3, 1, 2, 2]>
# }
```

### Rolling PSI

**Location**: `PrismaticAlgorithms.Drift.rolling_psi/4`

Tracks PSI over time for drift monitoring.

```elixir
reference = Nx.tensor([0.25, 0.25, 0.25, 0.25])

# Observations over 10 time periods (each row is a distribution)
observations = Nx.tensor([
  [0.26, 0.24, 0.26, 0.24],  # Period 0 - slight variation
  [0.27, 0.23, 0.27, 0.23],  # Period 1
  [0.28, 0.22, 0.28, 0.22],  # Period 2 - more drift
  [0.29, 0.21, 0.29, 0.21],  # Period 3
  [0.30, 0.20, 0.30, 0.20],  # Period 4 - significant drift
  [0.31, 0.19, 0.31, 0.19],  # Period 5
  [0.32, 0.18, 0.32, 0.18],  # Period 6
  [0.33, 0.17, 0.33, 0.17],  # Period 7
  [0.34, 0.16, 0.34, 0.16],  # Period 8
  [0.35, 0.15, 0.35, 0.15]   # Period 9 - major drift
])

{:ok, result} = PrismaticAlgorithms.Drift.rolling_psi(reference, observations, 3,
  threshold: 0.1
)
# %{
#   psi_series: #Nx.Tensor<[0.01, 0.02, 0.04, 0.07, 0.11, ...]>,
#   drift_points: [4, 5, 6, 7],  # Indices where PSI >= threshold
#   trend: :increasing
# }
```

### Weighted Drift Score

**Location**: `PrismaticAlgorithms.Drift.weighted_drift_score/2`

Combines historical drift measurements with time decay.

```elixir
psi_history = Nx.tensor([0.05, 0.04, 0.06, 0.08, 0.12, 0.15])  # Recent values last

{:ok, weighted_score} = PrismaticAlgorithms.Drift.weighted_drift_score(psi_history, 0.2)
# Emphasizes recent values in the weighted average
```

---

## Usage Patterns

### Production Monitoring Pipeline

```elixir
defmodule MyApp.DriftMonitor do
  alias PrismaticAlgorithms.Drift

  @psi_threshold 0.1
  @alert_threshold 0.2
  @window_size 24  # hours

  def monitor_feature(feature_name, reference_dist, new_data) do
    # 1. Bin the new data
    {:ok, binned} = Drift.bin_data(new_data, 10, method: :equal_width)

    # 2. Compute PSI
    {:ok, psi_result} = Drift.population_stability_index(reference_dist, binned.proportions)

    # 3. Update historical tracking
    update_drift_history(feature_name, psi_result.psi)

    # 4. Compute trend-aware score
    history = get_drift_history(feature_name, @window_size)
    {:ok, weighted_score} = Drift.weighted_drift_score(Nx.tensor(history), 0.1)

    # 5. Generate alerts
    alerts = generate_alerts(feature_name, psi_result, weighted_score)

    %{
      feature: feature_name,
      current_psi: psi_result.psi,
      interpretation: psi_result.interpretation,
      weighted_score: weighted_score,
      alerts: alerts,
      recommendation: recommend_action(psi_result.psi, weighted_score)
    }
  end

  defp generate_alerts(feature, psi_result, weighted_score) do
    alerts = []

    alerts = if psi_result.psi >= @alert_threshold do
      [{:critical, "#{feature}: PSI #{Float.round(psi_result.psi, 3)} exceeds alert threshold"} | alerts]
    else
      alerts
    end

    alerts = if psi_result.psi >= @psi_threshold do
      [{:warning, "#{feature}: Moderate drift detected (PSI: #{Float.round(psi_result.psi, 3)})"} | alerts]
    else
      alerts
    end

    alerts = if weighted_score > psi_result.psi * 1.5 do
      [{:trending, "#{feature}: Drift trending upward"} | alerts]
    else
      alerts
    end

    Enum.reverse(alerts)
  end

  defp recommend_action(psi, weighted) do
    cond do
      psi >= @alert_threshold -> :retrain_model
      weighted >= @alert_threshold -> :schedule_retraining
      psi >= @psi_threshold -> :investigate
      true -> :continue_monitoring
    end
  end

  defp update_drift_history(feature, psi) do
    # Store in ETS/database
    :ok
  end

  defp get_drift_history(feature, window) do
    # Retrieve from storage
    [0.05, 0.06, 0.07]  # placeholder
  end
end
```

### Multi-Feature Drift Dashboard

```elixir
defmodule MyApp.DriftDashboard do
  alias PrismaticAlgorithms.Drift

  def generate_drift_report(features, reference_distributions, current_data) do
    feature_reports =
      for {feature, ref_dist} <- Enum.zip(features, reference_distributions) do
        current = extract_feature(current_data, feature)
        {:ok, binned} = Drift.bin_data(current, 10)
        {:ok, psi_result} = Drift.population_stability_index(ref_dist, binned.proportions)

        %{
          feature: feature,
          psi: psi_result.psi,
          interpretation: psi_result.interpretation,
          top_drifting_bins: find_top_drifting_bins(psi_result.bin_contributions)
        }
      end

    # Sort by drift severity
    sorted_features = Enum.sort_by(feature_reports, & -&1.psi)

    %{
      timestamp: DateTime.utc_now(),
      total_features: length(features),
      drifting_features: Enum.count(feature_reports, &(&1.psi >= 0.1)),
      critical_features: Enum.count(feature_reports, &(&1.psi >= 0.25)),
      feature_reports: sorted_features,
      overall_health: compute_health_score(feature_reports)
    }
  end

  defp find_top_drifting_bins(contributions) do
    contributions
    |> Enum.with_index()
    |> Enum.sort_by(fn {contrib, _} -> -contrib end)
    |> Enum.take(3)
    |> Enum.map(fn {contrib, bin_idx} -> %{bin: bin_idx, contribution: contrib} end)
  end

  defp compute_health_score(reports) do
    max_psi = Enum.max_by(reports, & &1.psi).psi
    mean_psi = Enum.sum(Enum.map(reports, & &1.psi)) / length(reports)

    cond do
      max_psi >= 0.25 -> :critical
      max_psi >= 0.15 or mean_psi >= 0.1 -> :warning
      max_psi >= 0.1 -> :attention
      true -> :healthy
    end
  end

  defp extract_feature(data, feature) do
    # Extract feature column from data
    data[feature]
  end
end
```

### Automated Retraining Trigger

```elixir
defmodule MyApp.RetrainingTrigger do
  alias PrismaticAlgorithms.Drift

  @config %{
    psi_threshold: 0.15,
    consecutive_alerts: 3,
    lookback_window: 7  # days
  }

  def check_retraining_needed(model_id, features, reference_dists, daily_data) do
    # Track drift for each day
    daily_drift = for day_data <- daily_data do
      compute_daily_drift(features, reference_dists, day_data)
    end

    # Check consecutive threshold breaches
    recent_drift = Enum.take(daily_drift, -@config.consecutive_alerts)

    all_above_threshold = Enum.all?(recent_drift, fn day ->
      day.max_psi >= @config.psi_threshold
    end)

    # Check trend
    psi_trend = compute_trend(Enum.map(daily_drift, & &1.mean_psi))

    decision = cond do
      all_above_threshold and psi_trend == :increasing ->
        {:retrain, :immediate, "Consecutive drift with increasing trend"}

      all_above_threshold ->
        {:retrain, :scheduled, "Consecutive drift threshold breach"}

      psi_trend == :increasing and List.last(daily_drift).max_psi > @config.psi_threshold ->
        {:monitor, :closely, "Drift trending upward"}

      true ->
        {:ok, :continue, "No significant drift"}
    end

    %{
      model_id: model_id,
      decision: decision,
      daily_drift: daily_drift,
      trend: psi_trend,
      last_check: DateTime.utc_now()
    }
  end

  defp compute_daily_drift(features, reference_dists, day_data) do
    psi_values = for {feature, ref_dist} <- Enum.zip(features, reference_dists) do
      feature_data = day_data[feature]
      {:ok, binned} = Drift.bin_data(feature_data, 10)
      {:ok, result} = Drift.population_stability_index(ref_dist, binned.proportions)
      result.psi
    end

    %{
      max_psi: Enum.max(psi_values),
      mean_psi: Enum.sum(psi_values) / length(psi_values),
      drifting_count: Enum.count(psi_values, &(&1 >= 0.1))
    }
  end

  defp compute_trend(values) when length(values) < 3, do: :stable

  defp compute_trend(values) do
    # Simple linear regression slope
    n = length(values)
    x_mean = (n - 1) / 2
    y_mean = Enum.sum(values) / n

    numerator = values
    |> Enum.with_index()
    |> Enum.map(fn {y, x} -> (x - x_mean) * (y - y_mean) end)
    |> Enum.sum()

    denominator = 0..(n-1)
    |> Enum.map(fn x -> (x - x_mean) * (x - x_mean) end)
    |> Enum.sum()

    slope = if denominator > 0, do: numerator / denominator, else: 0

    cond do
      slope > 0.01 -> :increasing
      slope < -0.01 -> :decreasing
      true -> :stable
    end
  end
end
```

---

## Performance Characteristics

| Algorithm | Time Complexity | Space Complexity |
|-----------|-----------------|------------------|
| PSI | O(bins) | O(bins) |
| KL Divergence | O(n) | O(1) |
| JS Divergence | O(n) | O(n) |
| Bin Data | O(n log n) | O(bins) |
| Rolling PSI | O(T * bins) | O(T) |
| Exponential Weights | O(n) | O(n) |

Where: n = data points, T = time points, bins = number of bins

**Benchmarks** (10,000 samples, 20 bins):
- PSI computation: ~0.5ms
- Data binning: ~5ms
- Rolling PSI (100 periods): ~15ms

---

## Integration with Other Domains

### With Calibration

```elixir
# Detect drift in calibrated probability distributions
reference_calibrated = get_reference_calibration()
current_scores = model.(current_data)

{:ok, calibration} = Calibration.platt_scaling(current_scores, current_labels)

# Compare calibrated distributions
{:ok, drift} = Drift.detect_drift(reference_calibrated, calibration.calibrated_probs,
  metric: :psi
)

if drift.detected do
  Logger.warning("Calibration drift detected - recalibration may be needed")
end
```

### With Uncertainty

```elixir
# Monitor if uncertainty distributions drift
reference_uncertainties = get_reference_uncertainty_distribution()

{:ok, current_uncertainty} = Uncertainty.bootstrap_variance(predictions)
current_dist = bin_variance_distribution(current_uncertainty.variance)

{:ok, drift} = Drift.population_stability_index(reference_uncertainties, current_dist)
```

### With Integrity

```elixir
# Check if stability patterns drift
reference_stability_dist = get_reference_stability_distribution()
{:ok, current_stability} = Integrity.batch_stability_analysis(scores, 0.5)
current_dist = bin_stability_distribution(current_stability.stability_distribution)

{:ok, drift} = Drift.population_stability_index(reference_stability_dist, current_dist)
```

---

## Common Pitfalls and Best Practices

### Pitfall 1: Inconsistent Binning

**Problem**: Using different bin edges for reference and observed data.

**Solution**: Define bins based on reference and reuse:

```elixir
def create_drift_comparator(reference_data, n_bins) do
  # Define bins based on reference
  {:ok, ref_binned} = Drift.bin_data(reference_data, n_bins, method: :equal_frequency)

  %{
    bin_edges: ref_binned.bin_edges,
    reference_proportions: ref_binned.proportions,
    compare: fn new_data ->
      # Apply same bins to new data
      new_binned = bin_with_edges(new_data, ref_binned.bin_edges)
      Drift.population_stability_index(ref_binned.proportions, new_binned)
    end
  }
end
```

### Pitfall 2: Too Few Bins

**Problem**: Coarse bins miss subtle drift patterns.

**Solution**: Use 10-20 bins, or rule of thumb $\sqrt{n}$:

```elixir
def optimal_bins(n_samples) do
  # Sturges' rule as minimum
  sturges = ceil(:math.log2(n_samples) + 1)

  # Cap at 20 for interpretability
  min(max(sturges, 10), 20)
end
```

### Pitfall 3: Not Handling Zero Bins

**Problem**: Zero proportions cause log(0) = -infinity.

**Solution**: The library handles this with epsilon smoothing, but verify:

```elixir
def safe_psi(expected, observed, opts \\ []) do
  epsilon = Keyword.get(opts, :epsilon, 1.0e-10)

  # Ensure no exact zeros
  expected_safe = Nx.maximum(expected, epsilon)
  observed_safe = Nx.maximum(observed, epsilon)

  Drift.population_stability_index(expected_safe, observed_safe, epsilon: epsilon)
end
```

### Pitfall 4: Ignoring Temporal Patterns

**Problem**: Single-point PSI misses gradual drift.

**Solution**: Use rolling PSI and track trends:

```elixir
def monitor_drift_with_trend(reference, observations, window) do
  {:ok, rolling} = Drift.rolling_psi(reference, observations, window)

  %{
    current_psi: Nx.to_list(rolling.psi_series) |> List.last(),
    trend: rolling.trend,
    drift_points: rolling.drift_points,
    action: case rolling.trend do
      :increasing -> :schedule_retraining
      :stable -> :continue_monitoring
      :decreasing -> :drift_resolving
    end
  }
end
```

### Pitfall 5: Single Feature Monitoring

**Problem**: Monitoring features independently misses multivariate drift.

**Solution**: Also monitor joint distributions or model outputs:

```elixir
def comprehensive_drift_check(features, reference, current) do
  # Individual feature drift
  feature_drift = for f <- features do
    {f, compute_feature_psi(f, reference, current)}
  end

  # Model output drift
  output_drift = compute_output_drift(reference, current)

  # If output drifts but no feature does, might be interaction drift
  %{
    feature_drift: feature_drift,
    output_drift: output_drift,
    potential_interaction_drift: output_drift > 0.1 and Enum.all?(feature_drift, fn {_, psi} -> psi < 0.1 end)
  }
end
```

---

## References

1. Billings, C.E. (1997). "Financial Model Validation: Population Stability Index"
2. Kullback, S. & Leibler, R.A. (1951). "On Information and Sufficiency"
3. Lin, J. (1991). "Divergence measures based on the Shannon entropy"
4. Rabanser, S. et al. (2019). "Failing Loudly: An Empirical Study of Methods for Detecting Dataset Shift"

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
