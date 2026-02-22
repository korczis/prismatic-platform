# Attribution Domain

**Module**: `PrismaticAlgorithms.Attribution`
**Status**: Production Ready
**Last Updated**: 2026-01-27

---

## Overview

The attribution domain provides algorithms for understanding how individual features contribute to model predictions. Feature attribution is the cornerstone of explainable AI, answering "why did the model make this prediction?"

---

## Mathematical Foundation

### Attribution Problem

Given a model $f: \mathbb{R}^n \rightarrow \mathbb{R}$ and input $x$, find attributions $\phi_i$ such that:

1. **Relevance**: Attributions explain the prediction
2. **Completeness**: $\sum_i \phi_i = f(x) - f(x')$ where $x'$ is baseline
3. **Sensitivity**: If changing feature $i$ changes output, $\phi_i \neq 0$

### Leave-One-Out (LOO)

Measures importance by ablation:
$$\phi_i^{LOO} = f(x) - f(x_{-i})$$

where $x_{-i}$ replaces feature $i$ with baseline value.

**Pros**: Simple, model-agnostic
**Cons**: Doesn't satisfy completeness, ignores interactions

### Integrated Gradients

Satisfies completeness axiom:
$$\phi_i^{IG} = (x_i - x'_i) \cdot \int_0^1 \frac{\partial f(x' + t(x - x'))}{\partial x_i} dt$$

**Pros**: Theoretically grounded, satisfies axioms
**Cons**: Requires many model evaluations

### Shapley Values

Game-theoretic attribution:
$$\phi_i^{SV} = \sum_{S \subseteq N \setminus \{i\}} \frac{|S|!(n-|S|-1)!}{n!}[f(S \cup \{i\}) - f(S)]$$

**Pros**: Unique method satisfying all fairness axioms
**Cons**: $O(2^n)$ complexity, requires approximation

---

## Algorithm Implementations

### Leave-One-Out Attribution

**Location**: `PrismaticAlgorithms.Attribution.leave_one_out_attribution/3`

Measures feature importance by removing each feature.

```elixir
model_fn = fn x ->
  weights = Nx.tensor([0.5, 0.3, 0.8, 0.2])
  Nx.sum(Nx.multiply(x, weights)) |> Nx.to_number()
end

input = Nx.tensor([0.5, 0.3, 0.8, 0.2])

{:ok, result} = PrismaticAlgorithms.Attribution.leave_one_out_attribution(model_fn, input,
  baseline: :zero
)
# %{
#   attributions: #Nx.Tensor<[0.25, 0.09, 0.64, 0.04]>,
#   original_prediction: 1.02,
#   ablated_predictions: #Nx.Tensor<[0.77, 0.93, 0.38, 0.98]>,
#   most_important_features: [2, 0, 1, 3]
# }
```

**Baseline Options**:
- `:zero` - Replace with 0 (default)
- `:mean` - Replace with feature mean (requires `:reference_data`)
- `{:value, v}` - Replace with specific value

```elixir
# Using mean baseline
reference_data = Nx.tensor([
  [0.4, 0.2, 0.7, 0.3],
  [0.6, 0.4, 0.9, 0.1],
  [0.5, 0.3, 0.8, 0.2]
])

{:ok, result} = Attribution.leave_one_out_attribution(model_fn, input,
  baseline: :mean,
  reference_data: reference_data
)
```

### Additive Attribution

**Location**: `PrismaticAlgorithms.Attribution.additive_attribution/3`

For linear models, exact decomposition of prediction.

```elixir
features = Nx.tensor([0.5, 0.3, 0.8])
weights = Nx.tensor([0.4, 0.2, 0.3])

{:ok, result} = PrismaticAlgorithms.Attribution.additive_attribution(features, weights,
  intercept: 0.1
)
# %{
#   attributions: #Nx.Tensor<[0.2, 0.06, 0.24]>,
#   baseline_prediction: 0.1,
#   sum_of_attributions: 0.5,
#   completeness_error: 0.0
# }
```

### Permutation Importance

**Location**: `PrismaticAlgorithms.Attribution.permutation_importance/4`

Measures importance by shuffling feature values.

```elixir
model_fn = fn x -> predict(model, x) end
inputs = Nx.tensor([[0.1, 0.2], [0.3, 0.4], [0.5, 0.6], [0.7, 0.8]])
targets = Nx.tensor([0, 0, 1, 1])

{:ok, result} = PrismaticAlgorithms.Attribution.permutation_importance(
  model_fn,
  inputs,
  targets,
  n_permutations: 100,
  metric: :mse,
  seed: 42
)
# %{
#   importances: #Nx.Tensor<[0.15, 0.08]>,
#   importance_std: #Nx.Tensor<[0.02, 0.01]>,
#   rankings: [0, 1]
# }
```

**Metrics**:
- `:mse` - Mean squared error (default)
- `:mae` - Mean absolute error
- `:accuracy` - Classification accuracy

### Gradient Attribution

**Location**: `PrismaticAlgorithms.Attribution.gradient_attribution/3`

Uses numerical gradients as attribution.

```elixir
{:ok, result} = PrismaticAlgorithms.Attribution.gradient_attribution(model_fn, input,
  epsilon: 1.0e-5,
  method: :central,
  multiply_by_input: true  # Gradient * Input
)
# %{
#   gradients: #Nx.Tensor<[0.5, 0.3, 0.8, 0.2]>,
#   attributions: #Nx.Tensor<[0.25, 0.09, 0.64, 0.04]>
# }
```

### Integrated Gradients

**Location**: `PrismaticAlgorithms.Attribution.integrated_gradients/4`

Axiomatically-grounded attribution via path integration.

```elixir
input = Nx.tensor([0.5, 0.3, 0.8, 0.2])
baseline = Nx.tensor([0.0, 0.0, 0.0, 0.0])  # Zero baseline

{:ok, result} = PrismaticAlgorithms.Attribution.integrated_gradients(model_fn, input, baseline,
  n_steps: 50,
  epsilon: 1.0e-5
)
# %{
#   attributions: #Nx.Tensor<[0.25, 0.09, 0.64, 0.04]>,
#   convergence_delta: 0.001  # Should be close to 0
# }
```

### Shapley Sampling

**Location**: `PrismaticAlgorithms.Attribution.shapley_sampling/4`

Approximates Shapley values via Monte Carlo sampling.

```elixir
reference_data = Nx.tensor([
  [0.4, 0.2, 0.7, 0.3],
  [0.6, 0.4, 0.9, 0.1],
  [0.5, 0.3, 0.8, 0.2],
  [0.3, 0.5, 0.6, 0.4]
])

{:ok, result} = PrismaticAlgorithms.Attribution.shapley_sampling(model_fn, input, reference_data,
  n_samples: 1000,
  seed: 42
)
# %{
#   attributions: #Nx.Tensor<[0.23, 0.10, 0.62, 0.05]>,
#   baseline_value: 0.48
# }
```

### Attribution Normalization

**Location**: `PrismaticAlgorithms.Attribution.normalize_attributions/2`

Ensures attributions sum to target value (completeness).

```elixir
raw_attributions = Nx.tensor([0.2, 0.1, 0.5, 0.05])
target_sum = 1.0  # e.g., f(x) - f(baseline)

{:ok, normalized} = PrismaticAlgorithms.Attribution.normalize_attributions(
  raw_attributions,
  target_sum
)
# Attributions now sum to 1.0
```

---

## Usage Patterns

### Complete Explanation Pipeline

```elixir
defmodule MyApp.ModelExplainer do
  alias PrismaticAlgorithms.Attribution

  @feature_names ["age", "income", "credit_score", "debt_ratio"]

  def explain_prediction(model_fn, input, reference_data) do
    # 1. Compute multiple attribution methods
    {:ok, loo} = Attribution.leave_one_out_attribution(model_fn, input,
      baseline: :mean,
      reference_data: reference_data
    )

    {:ok, ig} = Attribution.integrated_gradients(model_fn, input, nil,
      n_steps: 100
    )

    {:ok, shapley} = Attribution.shapley_sampling(model_fn, input, reference_data,
      n_samples: 2000
    )

    # 2. Compare methods
    agreement = compute_ranking_agreement([
      loo.most_important_features,
      rank_by_abs(ig.attributions),
      rank_by_abs(shapley.attributions)
    ])

    # 3. Generate consensus attribution
    consensus = average_attributions([
      loo.attributions,
      ig.attributions,
      shapley.attributions
    ])

    # 4. Create human-readable explanation
    explanation = format_explanation(consensus, loo.original_prediction)

    %{
      prediction: loo.original_prediction,
      attributions: %{
        leave_one_out: loo.attributions,
        integrated_gradients: ig.attributions,
        shapley: shapley.attributions,
        consensus: consensus
      },
      method_agreement: agreement,
      explanation: explanation
    }
  end

  defp rank_by_abs(attributions) do
    attributions
    |> Nx.abs()
    |> Nx.to_list()
    |> Enum.with_index()
    |> Enum.sort_by(fn {val, _} -> -val end)
    |> Enum.map(fn {_, idx} -> idx end)
  end

  defp compute_ranking_agreement(rankings) do
    # Compute Kendall's tau or similar agreement measure
    # Simplified: check if top 2 features agree
    top2_sets = Enum.map(rankings, &Enum.take(&1, 2) |> MapSet.new())

    pairwise_agreements = for r1 <- top2_sets, r2 <- top2_sets, r1 != r2 do
      MapSet.intersection(r1, r2) |> MapSet.size()
    end

    Enum.sum(pairwise_agreements) / length(pairwise_agreements) / 2
  end

  defp average_attributions(attr_list) do
    attr_list
    |> Enum.map(&Nx.to_list/1)
    |> Enum.zip_with(fn vals -> Enum.sum(vals) / length(vals) end)
    |> Nx.tensor()
  end

  defp format_explanation(attributions, prediction) do
    sorted = attributions
    |> Nx.to_list()
    |> Enum.zip(@feature_names)
    |> Enum.sort_by(fn {val, _} -> -abs(val) end)

    main_drivers = sorted
    |> Enum.take(2)
    |> Enum.map(fn {val, name} ->
      direction = if val > 0, do: "increases", else: "decreases"
      "#{name} #{direction} the prediction by #{Float.round(abs(val), 3)}"
    end)
    |> Enum.join("; ")

    "Prediction: #{Float.round(prediction, 3)}. Main drivers: #{main_drivers}"
  end
end
```

### Global Feature Importance

```elixir
defmodule MyApp.GlobalImportance do
  alias PrismaticAlgorithms.Attribution

  def compute_global_importance(model_fn, dataset, opts \\ []) do
    n_samples = Keyword.get(opts, :n_samples, 100)
    method = Keyword.get(opts, :method, :permutation)

    case method do
      :permutation ->
        compute_permutation_global(model_fn, dataset)

      :mean_absolute_attribution ->
        compute_mean_attribution(model_fn, dataset, n_samples)

      :shap_global ->
        compute_shap_global(model_fn, dataset, n_samples)
    end
  end

  defp compute_permutation_global(model_fn, dataset) do
    inputs = dataset.features
    targets = dataset.labels

    {:ok, result} = Attribution.permutation_importance(model_fn, inputs, targets,
      n_permutations: 50
    )

    format_importance(result.importances, result.importance_std, dataset.feature_names)
  end

  defp compute_mean_attribution(model_fn, dataset, n_samples) do
    inputs = dataset.features
    n_total = Nx.axis_size(inputs, 0)
    n_features = Nx.axis_size(inputs, 1)

    # Sample subset
    indices = Enum.take_random(0..(n_total - 1), min(n_samples, n_total))

    all_attributions = for idx <- indices do
      input = Nx.slice(inputs, [idx, 0], [1, n_features]) |> Nx.squeeze()
      {:ok, attr} = Attribution.leave_one_out_attribution(model_fn, input)
      Nx.to_list(attr.attributions)
    end

    # Mean absolute attribution
    mean_abs = 0..(n_features - 1)
    |> Enum.map(fn j ->
      values = Enum.map(all_attributions, &Enum.at(&1, j))
      Enum.sum(Enum.map(values, &abs/1)) / length(values)
    end)
    |> Nx.tensor()

    format_importance(mean_abs, nil, dataset.feature_names)
  end

  defp compute_shap_global(model_fn, dataset, n_samples) do
    inputs = dataset.features
    n_total = Nx.axis_size(inputs, 0)
    n_features = Nx.axis_size(inputs, 1)

    indices = Enum.take_random(0..(n_total - 1), min(n_samples, n_total))

    all_attributions = for idx <- indices do
      input = Nx.slice(inputs, [idx, 0], [1, n_features]) |> Nx.squeeze()
      {:ok, attr} = Attribution.shapley_sampling(model_fn, input, inputs, n_samples: 500)
      Nx.to_list(attr.attributions)
    end

    mean_abs = 0..(n_features - 1)
    |> Enum.map(fn j ->
      values = Enum.map(all_attributions, &Enum.at(&1, j))
      Enum.sum(Enum.map(values, &abs/1)) / length(values)
    end)
    |> Nx.tensor()

    format_importance(mean_abs, nil, dataset.feature_names)
  end

  defp format_importance(importances, stds, feature_names) do
    importance_list = Nx.to_list(importances)
    std_list = if stds, do: Nx.to_list(stds), else: List.duplicate(nil, length(importance_list))

    Enum.zip([feature_names, importance_list, std_list])
    |> Enum.map(fn {name, imp, std} ->
      %{feature: name, importance: imp, std: std}
    end)
    |> Enum.sort_by(& -&1.importance)
  end
end
```

---

## Performance Characteristics

| Algorithm | Time Complexity | Space Complexity | Model Evaluations |
|-----------|-----------------|------------------|-------------------|
| Leave-One-Out | O(n * model) | O(n) | n + 1 |
| Additive | O(n) | O(n) | 0 |
| Permutation | O(P * n * m * model) | O(n) | P * n * m |
| Gradient | O(n * model) | O(n) | 2n (central) |
| Integrated Gradients | O(S * n * model) | O(n) | S * 2n |
| Shapley Sampling | O(K * n * model) | O(n) | K * n |

Where: n = features, m = samples, P = permutations, S = steps, K = coalition samples

**Benchmarks** (100 features, simple model):
- Leave-One-Out: ~10ms
- Gradient: ~20ms
- Integrated Gradients (50 steps): ~1s
- Shapley Sampling (1000 samples): ~5s

---

## Integration with Other Domains

### With Counterfactual

```elixir
# Use attribution to guide counterfactual generation
{:ok, attr} = Attribution.leave_one_out_attribution(model_fn, input)

# Focus counterfactual search on most important features
important_features = attr.most_important_features |> Enum.take(3)
all_features = 0..(Nx.axis_size(input, 0) - 1) |> Enum.to_list()
frozen = all_features -- important_features

{:ok, cf} = Counterfactual.minimal_change_counterfactual(
  model_fn, input, 0.5,
  %{frozen_features: frozen}
)
```

### With Integrity

```elixir
# Combine attribution with stability for risk assessment
{:ok, attr} = Attribution.leave_one_out_attribution(model_fn, input)
{:ok, stability} = Integrity.analyze_stability(attr.original_prediction, 0.5)

# High importance + low stability = high risk feature
risk_features = attr.attributions
|> Nx.to_list()
|> Enum.with_index()
|> Enum.filter(fn {imp, _} -> abs(imp) > 0.1 end)
|> Enum.map(fn {imp, idx} ->
  %{
    feature: idx,
    importance: imp,
    risk: abs(imp) * (1 - stability.stability)
  }
end)
```

### With Drift

```elixir
# Monitor if attribution patterns drift
reference_attributions = get_reference_attribution_distribution()

current_attrs = for sample <- current_samples do
  {:ok, attr} = Attribution.leave_one_out_attribution(model_fn, sample)
  attr.attributions
end

# Compare distribution of feature importance
for feature_idx <- 0..(n_features - 1) do
  ref_dist = get_feature_importance_dist(reference_attributions, feature_idx)
  cur_dist = get_feature_importance_dist(current_attrs, feature_idx)

  {:ok, drift} = Drift.population_stability_index(ref_dist, cur_dist)
  {feature_idx, drift.psi}
end
```

---

## Common Pitfalls and Best Practices

### Pitfall 1: Baseline Selection

**Problem**: Wrong baseline leads to meaningless attributions.

**Solution**: Choose domain-appropriate baselines:

```elixir
def choose_baseline(input, domain, reference_data) do
  case domain do
    :image ->
      # Black image or average image
      Nx.broadcast(0.0, Nx.shape(input))

    :tabular ->
      # Mean or median of training data
      Nx.mean(reference_data, axes: [0])

    :text ->
      # Pad tokens or masked tokens
      create_mask_baseline(input)

    :time_series ->
      # Zero or first observation
      Nx.broadcast(0.0, Nx.shape(input))
  end
end
```

### Pitfall 2: Ignoring Completeness

**Problem**: Attributions don't sum to prediction difference.

**Solution**: Check and enforce completeness:

```elixir
def ensure_completeness(attributions, prediction, baseline_pred) do
  expected_sum = prediction - baseline_pred
  actual_sum = Nx.sum(attributions) |> Nx.to_number()
  completeness_error = abs(expected_sum - actual_sum)

  if completeness_error > 0.01 * abs(expected_sum) do
    # Normalize to enforce completeness
    {:ok, normalized} = Attribution.normalize_attributions(attributions, expected_sum)
    {normalized, :normalized}
  else
    {attributions, :complete}
  end
end
```

### Pitfall 3: Method Disagreement

**Problem**: Different methods give different attributions.

**Solution**: Use ensemble attribution with agreement metrics:

```elixir
def robust_attribution(model_fn, input, reference_data) do
  methods = [
    {:loo, fn -> Attribution.leave_one_out_attribution(model_fn, input) end},
    {:ig, fn -> Attribution.integrated_gradients(model_fn, input, nil) end},
    {:shapley, fn -> Attribution.shapley_sampling(model_fn, input, reference_data) end}
  ]

  results = for {name, compute} <- methods do
    {:ok, result} = compute.()
    {name, result.attributions}
  end

  # Check agreement on ranking
  rankings = for {_name, attrs} <- results do
    rank_features(attrs)
  end

  agreement = compute_ranking_agreement(rankings)

  if agreement < 0.7 do
    Logger.warning("Low agreement between attribution methods: #{agreement}")
  end

  # Return with confidence based on agreement
  consensus = ensemble_attributions(results)
  %{attributions: consensus, agreement: agreement, methods: results}
end
```

### Pitfall 4: Local vs Global Interpretation

**Problem**: Confusing local (instance) and global (model) attribution.

**Solution**: Clearly separate and aggregate appropriately:

```elixir
# Local attribution - for single prediction
def explain_instance(model_fn, input) do
  {:ok, attr} = Attribution.integrated_gradients(model_fn, input, nil)
  %{type: :local, input: input, attributions: attr.attributions}
end

# Global attribution - averaged over dataset
def explain_model(model_fn, dataset, n_samples \\ 100) do
  local_attrs = for _ <- 1..n_samples do
    input = sample_random(dataset)
    {:ok, attr} = Attribution.integrated_gradients(model_fn, input, nil)
    Nx.abs(attr.attributions)  # Absolute for global importance
  end

  mean_importance = Nx.stack(local_attrs) |> Nx.mean(axes: [0])
  %{type: :global, n_samples: n_samples, importance: mean_importance}
end
```

### Pitfall 5: Computational Cost

**Problem**: Shapley values are too expensive for large feature sets.

**Solution**: Use cheaper approximations or feature groups:

```elixir
def scalable_attribution(model_fn, input, n_features) do
  cond do
    n_features <= 10 ->
      # Exact Shapley feasible
      Attribution.shapley_sampling(model_fn, input, ref_data, n_samples: 5000)

    n_features <= 50 ->
      # Integrated gradients is efficient
      Attribution.integrated_gradients(model_fn, input, nil, n_steps: 100)

    n_features <= 200 ->
      # LOO is fastest
      Attribution.leave_one_out_attribution(model_fn, input)

    true ->
      # Group features first
      grouped_input = group_features(input)
      {:ok, group_attr} = Attribution.leave_one_out_attribution(model_fn, grouped_input)
      expand_group_attributions(group_attr)
  end
end
```

---

## References

1. Sundararajan, M. et al. (2017). "Axiomatic Attribution for Deep Networks" (Integrated Gradients)
2. Lundberg, S. & Lee, S.I. (2017). "A Unified Approach to Interpreting Model Predictions" (SHAP)
3. Ribeiro, M.T. et al. (2016). "Why Should I Trust You?: Explaining the Predictions of Any Classifier" (LIME)
4. Shapley, L.S. (1953). "A Value for n-Person Games"
5. Breiman, L. (2001). "Random Forests" (Permutation Importance)

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
