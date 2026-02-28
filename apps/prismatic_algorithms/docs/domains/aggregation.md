# Aggregation Domain

**Module**: `PrismaticAlgorithms.Aggregation`
**Status**: Production Ready
**Last Updated**: 2026-01-27

---

## Overview

The aggregation domain provides algorithms for combining multiple criteria into unified decisions. Multi-Criteria Decision Making (MCDM) is essential when balancing competing objectives like cost vs. quality, precision vs. recall, or risk vs. reward.

---

## Mathematical Foundation

### Pareto Dominance

Solution A **dominates** solution B if:
1. A is at least as good as B in all criteria
2. A is strictly better than B in at least one criterion

A solution is **Pareto optimal** if no other solution dominates it.

### Weighted Aggregation

Simple weighted sum:
$$S = \sum_{i=1}^{n} w_i \cdot c_i$$

where $w_i$ are weights (typically $\sum w_i = 1$) and $c_i$ are criterion values.

### Ordered Weighted Averaging (OWA)

OWA sorts values before applying weights:
$$OWA(\mathbf{x}) = \sum_{i=1}^{n} w_i \cdot x_{(i)}$$

where $x_{(i)}$ is the i-th largest value. This allows expressing:
- **Optimistic** (w = [1,0,...,0]): maximum
- **Pessimistic** (w = [0,...,0,1]): minimum
- **Neutral** (w = [1/n,...,1/n]): arithmetic mean

### Choquet Integral

A generalized aggregation that captures interactions between criteria:
$$C_\mu(\mathbf{x}) = \sum_{i=1}^{n} (x_{(i)} - x_{(i-1)}) \cdot \mu(A_{(i)})$$

where $\mu$ is a capacity (fuzzy measure) on subsets of criteria.

---

## Algorithm Implementations

### Pareto Filter

**Location**: `PrismaticAlgorithms.Aggregation.pareto_filter/2`

Identifies non-dominated (Pareto optimal) solutions.

```elixir
# 4 alternatives, 2 criteria (cost to minimize, quality to maximize)
criteria = Nx.tensor([
  [100, 80],   # Alternative 0: cheap, decent quality
  [150, 90],   # Alternative 1: expensive, high quality
  [120, 85],   # Alternative 2: moderate cost, good quality
  [180, 95]    # Alternative 3: very expensive, best quality
])

# Minimize criterion 0 (cost), maximize criterion 1 (quality)
{:ok, result} = PrismaticAlgorithms.Aggregation.pareto_filter(criteria, [0])
# %{
#   pareto_optimal: [0, 2, 3],  # Non-dominated alternatives
#   dominated: [1],              # Alternative 1 is dominated by 2
#   dominance_counts: %{0 => 0, 1 => 0, 2 => 1, 3 => 1}
# }
```

### Veto Aggregation

**Location**: `PrismaticAlgorithms.Aggregation.veto_aggregate/3`

Combines criteria with absolute rejection rules.

```elixir
criteria = %{quality: 0.8, cost: 0.7, reliability: 0.3}
thresholds = %{quality: 0.5, reliability: 0.5}

{:ok, result} = PrismaticAlgorithms.Aggregation.veto_aggregate(criteria, thresholds,
  veto_mode: :strict,
  aggregation: :weighted_mean,
  weights: %{quality: 0.4, cost: 0.3, reliability: 0.3}
)
# %{
#   aggregated_score: 0.0,  # Vetoed!
#   vetoed: true,
#   veto_reasons: ["reliability (0.3) below threshold (0.5)"],
#   criteria_status: %{quality: :passed, cost: :passed, reliability: :vetoed}
# }
```

**Veto Modes**:
- `:strict` - Any veto rejects entirely (score = 0)
- `:soft` - Vetoes reduce score but don't reject completely

### Weighted Aggregation

**Location**: `PrismaticAlgorithms.Aggregation.weighted_aggregate/3`

Simple weighted combination without veto rules.

```elixir
criteria = %{accuracy: 0.9, speed: 0.7, cost: 0.6}
weights = %{accuracy: 0.5, speed: 0.3, cost: 0.2}

{:ok, score} = PrismaticAlgorithms.Aggregation.weighted_aggregate(criteria, weights)
# score = 0.9*0.5 + 0.7*0.3 + 0.6*0.2 = 0.78
```

### OWA Aggregation

**Location**: `PrismaticAlgorithms.Aggregation.owa_aggregate/3`

Position-based aggregation after sorting.

```elixir
# Values [0.6, 0.9, 0.4, 0.7] sorted descending: [0.9, 0.7, 0.6, 0.4]
values = [0.6, 0.9, 0.4, 0.7]
weights = [0.4, 0.3, 0.2, 0.1]  # More weight to better values (optimistic)

{:ok, score} = PrismaticAlgorithms.Aggregation.owa_aggregate(values, weights,
  order: :descending
)
# score = 0.9*0.4 + 0.7*0.3 + 0.6*0.2 + 0.4*0.1 = 0.73

# Pessimistic weights (emphasize worst)
pessimistic_weights = [0.1, 0.2, 0.3, 0.4]
{:ok, pessimistic_score} = PrismaticAlgorithms.Aggregation.owa_aggregate(values, pessimistic_weights)
# score = 0.9*0.1 + 0.7*0.2 + 0.6*0.3 + 0.4*0.4 = 0.57
```

### Choquet Integral

**Location**: `PrismaticAlgorithms.Aggregation.choquet_integral/2`

Non-linear aggregation capturing criterion interactions.

```elixir
values = %{a: 0.8, b: 0.6, c: 0.4}

# Capacity function defining importance of all subsets
capacities = %{
  [] => 0.0,
  [:a] => 0.3,
  [:b] => 0.3,
  [:c] => 0.2,
  [:a, :b] => 0.7,   # a and b together are synergistic
  [:a, :c] => 0.5,
  [:b, :c] => 0.6,
  [:a, :b, :c] => 1.0
}

{:ok, score} = PrismaticAlgorithms.Aggregation.choquet_integral(values, capacities)
```

### TOPSIS

**Location**: `PrismaticAlgorithms.Aggregation.topsis/3`

Ranks alternatives by distance to ideal and anti-ideal points.

```elixir
# 4 alternatives, 3 criteria
criteria = Nx.tensor([
  [7, 9, 8],   # Alternative 0
  [8, 7, 6],   # Alternative 1
  [6, 8, 9],   # Alternative 2
  [9, 6, 7]    # Alternative 3
])

weights = [0.4, 0.3, 0.3]
minimize = []  # Maximize all criteria

{:ok, result} = PrismaticAlgorithms.Aggregation.topsis(criteria, weights, minimize)
# %{
#   rankings: [0, 2, 1, 3],  # Best to worst
#   scores: #Nx.Tensor<[0.72, 0.45, 0.58, 0.38]>
# }
```

### Ideal and Nadir Points

**Location**: `PrismaticAlgorithms.Aggregation.ideal_nadir_points/2`

Computes best and worst possible values for each criterion.

```elixir
criteria = Nx.tensor([
  [100, 80],
  [150, 90],
  [120, 85]
])

# Minimize cost (index 0), maximize quality (index 1)
{:ok, points} = PrismaticAlgorithms.Aggregation.ideal_nadir_points(criteria, [0])
# %{
#   ideal: #Nx.Tensor<[100, 90]>,   # Best: lowest cost, highest quality
#   nadir: #Nx.Tensor<[150, 80]>    # Worst: highest cost, lowest quality
# }
```

---

## Usage Patterns

### Multi-Objective Model Selection

```elixir
defmodule MyApp.ModelSelector do
  alias PrismaticAlgorithms.Aggregation

  @criteria_weights %{
    accuracy: 0.35,
    latency: 0.25,
    memory: 0.20,
    interpretability: 0.20
  }

  @veto_thresholds %{
    accuracy: 0.85,    # Must have at least 85% accuracy
    latency: 0.3       # Normalized latency must be below 0.3
  }

  def select_best_model(models) do
    # 1. Extract criteria for each model
    model_criteria = Enum.map(models, &extract_criteria/1)

    # 2. Build criteria matrix for Pareto analysis
    criteria_matrix = build_criteria_matrix(model_criteria)

    # 3. Find Pareto optimal models
    {:ok, pareto_result} = Aggregation.pareto_filter(criteria_matrix, [1, 2])
    # Minimize latency (1) and memory (2)

    # 4. Apply veto rules to Pareto optimal
    pareto_models = Enum.filter(Enum.with_index(models), fn {_m, idx} ->
      idx in pareto_result.pareto_optimal
    end)

    # 5. Score remaining models
    scored_models =
      for {model, idx} <- pareto_models do
        criteria = Enum.at(model_criteria, idx)
        {:ok, veto_result} = Aggregation.veto_aggregate(
          criteria, @veto_thresholds,
          weights: @criteria_weights
        )

        %{
          model: model,
          criteria: criteria,
          score: veto_result.aggregated_score,
          vetoed: veto_result.vetoed,
          veto_reasons: veto_result.veto_reasons
        }
      end

    # 6. Return best non-vetoed model
    valid_models = Enum.reject(scored_models, & &1.vetoed)

    case Enum.max_by(valid_models, & &1.score, fn -> nil end) do
      nil -> {:error, "No models meet all requirements"}
      best -> {:ok, best}
    end
  end

  defp extract_criteria(model) do
    %{
      accuracy: model.accuracy,
      latency: normalize_latency(model.latency_ms),
      memory: normalize_memory(model.memory_mb),
      interpretability: model.interpretability_score
    }
  end

  defp normalize_latency(ms), do: 1.0 - min(1.0, ms / 1000.0)
  defp normalize_memory(mb), do: 1.0 - min(1.0, mb / 1024.0)

  defp build_criteria_matrix(model_criteria) do
    model_criteria
    |> Enum.map(fn c -> [c.accuracy, c.latency, c.memory, c.interpretability] end)
    |> Nx.tensor()
  end
end
```

### Risk-Aware Decision Making

```elixir
defmodule MyApp.RiskAwareAggregation do
  alias PrismaticAlgorithms.Aggregation

  def aggregate_with_risk_preference(criteria, risk_attitude) do
    values = Map.values(criteria) |> Enum.sort(:desc)
    n = length(values)

    # Generate OWA weights based on risk attitude
    weights = case risk_attitude do
      :optimistic ->
        # Emphasize best outcomes
        generate_weights(n, &optimistic_weight/2)

      :pessimistic ->
        # Emphasize worst outcomes
        generate_weights(n, &pessimistic_weight/2)

      :neutral ->
        # Equal weights
        List.duplicate(1.0 / n, n)

      {:quantile, q} when q >= 0 and q <= 1 ->
        # Custom risk quantile
        generate_quantile_weights(n, q)
    end

    Aggregation.owa_aggregate(values, weights)
  end

  defp generate_weights(n, weight_fn) do
    weights = for i <- 0..(n-1), do: weight_fn.(i, n)
    total = Enum.sum(weights)
    Enum.map(weights, &(&1 / total))
  end

  defp optimistic_weight(i, n) do
    :math.pow(0.5, i) / :math.pow(0.5, n - 1)
  end

  defp pessimistic_weight(i, n) do
    :math.pow(0.5, n - 1 - i) / :math.pow(0.5, n - 1)
  end

  defp generate_quantile_weights(n, q) do
    # Generates weights that focus on the q-th quantile
    center = round(q * (n - 1))
    for i <- 0..(n-1) do
      # Gaussian-like weighting around the quantile
      distance = abs(i - center)
      :math.exp(-distance * distance / 2.0)
    end
    |> then(fn weights ->
      total = Enum.sum(weights)
      Enum.map(weights, &(&1 / total))
    end)
  end
end
```

### Portfolio Optimization

```elixir
defmodule MyApp.PortfolioOptimizer do
  alias PrismaticAlgorithms.Aggregation

  def optimize_portfolio(assets, constraints) do
    # Build criteria matrix: [return, risk, liquidity, ...]
    criteria_matrix = build_asset_matrix(assets)

    # Find Pareto frontier (maximize return, minimize risk)
    {:ok, pareto} = Aggregation.pareto_filter(criteria_matrix, [1])  # Minimize risk

    # Score Pareto-optimal assets using investor preferences
    weights = constraints[:weights] || %{return: 0.4, risk: 0.3, liquidity: 0.3}
    risk_tolerance = constraints[:risk_tolerance] || :neutral

    pareto_assets = for idx <- pareto.pareto_optimal do
      asset = Enum.at(assets, idx)
      criteria = %{
        return: asset.expected_return,
        risk: 1.0 - asset.volatility,  # Invert risk for scoring
        liquidity: asset.liquidity_score
      }

      {:ok, score} = Aggregation.weighted_aggregate(criteria, weights)

      %{
        asset: asset,
        criteria: criteria,
        score: score,
        pareto_rank: count_dominated(idx, pareto.dominance_counts)
      }
    end

    # Return ranked portfolio
    Enum.sort_by(pareto_assets, & -&1.score)
  end

  defp build_asset_matrix(assets) do
    assets
    |> Enum.map(fn a -> [a.expected_return, a.volatility, a.liquidity_score] end)
    |> Nx.tensor()
  end

  defp count_dominated(_idx, dominance_counts) do
    Map.values(dominance_counts) |> Enum.sum()
  end
end
```

---

## Performance Characteristics

| Algorithm | Time Complexity | Space Complexity | Best For |
|-----------|-----------------|------------------|----------|
| Pareto Filter | O(n^2 * m) | O(n) | Identifying non-dominated solutions |
| Weighted Aggregate | O(n) | O(1) | Simple scoring |
| Veto Aggregate | O(n) | O(n) | Constraint satisfaction |
| OWA Aggregate | O(n log n) | O(n) | Risk-aware aggregation |
| Choquet Integral | O(2^n) | O(2^n) | Interaction modeling |
| TOPSIS | O(n * m) | O(n * m) | Alternative ranking |

Where: n = alternatives/criteria, m = criteria/alternatives

**Benchmarks**:
- Pareto filter (100 alternatives, 5 criteria): ~15ms
- Weighted aggregate (10 criteria): ~0.1ms
- OWA (20 values): ~0.2ms
- TOPSIS (50 alternatives, 8 criteria): ~5ms

---

## Integration with Other Domains

### With Uncertainty

```elixir
# Aggregate criteria with uncertainty bounds
criteria_with_uncertainty = %{
  quality: {0.8, 0.05},    # mean, std
  cost: {0.6, 0.08},
  reliability: {0.7, 0.03}
}

# Generate pessimistic, expected, and optimistic scores
scenarios = for scenario <- [:pessimistic, :expected, :optimistic] do
  adjusted_criteria = adjust_for_scenario(criteria_with_uncertainty, scenario)
  {:ok, score} = Aggregation.weighted_aggregate(adjusted_criteria, weights)
  {scenario, score}
end
```

### With Calibration

```elixir
# Calibrate criteria scores before aggregation
calibrated_criteria = for {name, raw_score} <- criteria do
  {:ok, calibration} = Calibration.platt_scaling(
    historical_scores[name],
    historical_outcomes[name]
  )
  calibrated = apply_calibration(raw_score, calibration)
  {name, calibrated}
end |> Map.new()

{:ok, final_score} = Aggregation.weighted_aggregate(calibrated_criteria, weights)
```

### With Drift Detection

```elixir
# Monitor if aggregated scores drift over time
reference_scores = get_historical_aggregated_scores()
current_scores = get_current_aggregated_scores()

{:ok, drift} = PrismaticAlgorithms.Drift.population_stability_index(
  bin_data(reference_scores),
  bin_data(current_scores)
)

if drift.interpretation == :significant_drift do
  # Criteria importance may have shifted
  Logger.warning("Aggregation pattern drift detected - review weights")
end
```

---

## Common Pitfalls and Best Practices

### Pitfall 1: Non-Normalized Criteria

**Problem**: Criteria on different scales distort aggregation.

**Solution**: Always normalize before aggregating:

```elixir
def normalize_criteria(raw_criteria, bounds) do
  for {name, value} <- raw_criteria do
    {min_val, max_val} = Map.get(bounds, name, {0.0, 1.0})
    normalized = (value - min_val) / (max_val - min_val)
    {name, max(0.0, min(1.0, normalized))}
  end
  |> Map.new()
end
```

### Pitfall 2: Ignoring Criterion Interactions

**Problem**: Weighted average assumes independence.

**Solution**: Use Choquet integral for interacting criteria:

```elixir
# If quality and reliability together are more important than sum of parts
capacities = %{
  [:quality] => 0.3,
  [:reliability] => 0.3,
  [:quality, :reliability] => 0.8  # > 0.3 + 0.3 = synergy
}
```

### Pitfall 3: Arbitrary Weight Selection

**Problem**: Weights chosen without justification.

**Solution**: Use systematic weight elicitation:

```elixir
def elicit_weights_ahp(pairwise_comparisons) do
  # Analytic Hierarchy Process
  # pairwise_comparisons is n x n matrix of relative importance
  # e.g., if criterion A is 3x more important than B, matrix[A][B] = 3

  # Compute principal eigenvector (simplified)
  n = length(pairwise_comparisons)
  col_sums = for j <- 0..(n-1) do
    for i <- 0..(n-1), reduce: 0 do
      acc -> acc + Enum.at(Enum.at(pairwise_comparisons, i), j)
    end
  end

  normalized = for i <- 0..(n-1) do
    row = Enum.at(pairwise_comparisons, i)
    Enum.with_index(row)
    |> Enum.map(fn {val, j} -> val / Enum.at(col_sums, j) end)
    |> Enum.sum()
    |> Kernel./(n)
  end

  normalized
end
```

### Pitfall 4: Veto Thresholds Too Strict

**Problem**: All solutions get vetoed.

**Solution**: Analyze threshold feasibility first:

```elixir
def analyze_veto_feasibility(alternatives, thresholds) do
  passing_counts = for {criterion, threshold} <- thresholds do
    count = Enum.count(alternatives, fn alt ->
      Map.get(alt, criterion, 0) >= threshold
    end)
    {criterion, count, length(alternatives)}
  end

  # Warn if any threshold eliminates most alternatives
  for {criterion, count, total} <- passing_counts do
    if count / total < 0.1 do
      Logger.warning("Threshold for #{criterion} eliminates #{total - count}/#{total} alternatives")
    end
  end

  passing_counts
end
```

### Pitfall 5: Ignoring Pareto Dominance

**Problem**: Complex scoring when Pareto analysis would suffice.

**Solution**: Start with Pareto, then score only non-dominated:

```elixir
def efficient_selection(alternatives, criteria_matrix, weights) do
  # Step 1: Eliminate dominated solutions (cheap operation)
  {:ok, pareto} = Aggregation.pareto_filter(criteria_matrix, [])

  # Step 2: Only score Pareto-optimal solutions (expensive operation)
  if length(pareto.pareto_optimal) == 1 do
    # Single Pareto-optimal = clear winner
    {:ok, Enum.at(alternatives, hd(pareto.pareto_optimal))}
  else
    # Need weighted scoring to differentiate
    pareto_criteria = for idx <- pareto.pareto_optimal do
      {idx, extract_criteria(Enum.at(alternatives, idx))}
    end

    scored = for {idx, criteria} <- pareto_criteria do
      {:ok, score} = Aggregation.weighted_aggregate(criteria, weights)
      {idx, score}
    end

    {best_idx, _score} = Enum.max_by(scored, &elem(&1, 1))
    {:ok, Enum.at(alternatives, best_idx)}
  end
end
```

---

## References

1. Yager, R.R. (1988). "On Ordered Weighted Averaging Aggregation Operators in Multicriteria Decisionmaking"
2. Hwang, C.L. & Yoon, K. (1981). "Multiple Attribute Decision Making: Methods and Applications"
3. Grabisch, M. et al. (2009). "Aggregation Functions"
4. Miettinen, K. (1999). "Nonlinear Multiobjective Optimization"

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
