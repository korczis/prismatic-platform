# Sensitivity Domain

**Module**: `PrismaticAlgorithms.Sensitivity`
**Status**: Production Ready
**Last Updated**: 2026-01-27

---

## Overview

The sensitivity domain provides algorithms for understanding how model outputs change in response to input perturbations. Sensitivity analysis reveals which inputs have the greatest influence on predictions and quantifies model robustness.

---

## Mathematical Foundation

### Local Sensitivity Analysis

Local sensitivity measures the rate of change of output with respect to input at a specific point:

$$S_i(x) = \frac{\partial f(x)}{\partial x_i}$$

For models without analytical gradients, we approximate using finite differences.

### Finite Difference Methods

**Forward Difference**:
$$\frac{\partial f}{\partial x_i} \approx \frac{f(x + \epsilon e_i) - f(x)}{\epsilon}$$

**Central Difference** (more accurate):
$$\frac{\partial f}{\partial x_i} \approx \frac{f(x + \epsilon e_i) - f(x - \epsilon e_i)}{2\epsilon}$$

where $e_i$ is the unit vector in direction $i$ and $\epsilon$ is a small perturbation.

### Error Analysis

- Forward difference: $O(\epsilon)$ error
- Central difference: $O(\epsilon^2)$ error
- Optimal $\epsilon \approx \sqrt{\text{machine precision}} \approx 10^{-5}$ for float32

---

## Algorithm Implementations

### Finite Difference Sensitivity

**Location**: `PrismaticAlgorithms.Sensitivity.finite_diff_sensitivity/3`

Computes local sensitivity using numerical differentiation.

```elixir
# Define a model function
model_fn = fn input ->
  # Simple linear model: w1*x1 + w2*x2 + w3*x3
  weights = Nx.tensor([0.5, 0.3, 0.2])
  Nx.sum(Nx.multiply(input, weights)) |> Nx.to_number()
end

input = Nx.tensor([1.0, 2.0, 3.0])

# Using forward difference (faster, less accurate)
{:ok, sensitivity} = PrismaticAlgorithms.Sensitivity.finite_diff_sensitivity(
  model_fn,
  input,
  epsilon: 1.0e-5,
  method: :forward
)
# #Nx.Tensor<[0.5, 0.3, 0.2]>

# Using central difference (slower, more accurate)
{:ok, sensitivity} = PrismaticAlgorithms.Sensitivity.finite_diff_sensitivity(
  model_fn,
  input,
  epsilon: 1.0e-5,
  method: :central
)
# #Nx.Tensor<[0.5, 0.3, 0.2]>
```

**Options**:
- `:epsilon` - Perturbation size (default: 1e-5)
- `:method` - `:forward` or `:central` (default: `:central`)

---

## Usage Patterns

### Basic Sensitivity Analysis

```elixir
defmodule MyApp.SensitivityAnalysis do
  alias PrismaticAlgorithms.Sensitivity

  def analyze_model_sensitivity(model_fn, input, feature_names \\ nil) do
    {:ok, sensitivities} = Sensitivity.finite_diff_sensitivity(model_fn, input)
    sens_list = Nx.to_list(sensitivities)

    # Create named sensitivity report
    feature_names = feature_names || Enum.map(0..(length(sens_list) - 1), &"feature_#{&1}")

    ranked_features =
      Enum.zip(feature_names, sens_list)
      |> Enum.sort_by(fn {_name, sens} -> -abs(sens) end)

    %{
      sensitivities: sensitivities,
      ranked_features: ranked_features,
      most_sensitive: hd(ranked_features),
      total_sensitivity: Enum.sum(Enum.map(sens_list, &abs/1))
    }
  end
end

# Usage
model_fn = &MyModel.predict/1
input = Nx.tensor([0.5, 0.3, 0.8, 0.2])
feature_names = ["age", "income", "credit_score", "debt_ratio"]

analysis = MyApp.SensitivityAnalysis.analyze_model_sensitivity(model_fn, input, feature_names)
# %{
#   sensitivities: #Nx.Tensor<[0.12, 0.08, 0.45, -0.15]>,
#   ranked_features: [
#     {"credit_score", 0.45},
#     {"debt_ratio", -0.15},
#     {"age", 0.12},
#     {"income", 0.08}
#   ],
#   most_sensitive: {"credit_score", 0.45},
#   total_sensitivity: 0.8
# }
```

### Robustness Analysis

```elixir
defmodule MyApp.RobustnessAnalysis do
  alias PrismaticAlgorithms.Sensitivity

  @perturbation_levels [0.01, 0.05, 0.1, 0.2]

  def analyze_robustness(model_fn, input) do
    base_prediction = model_fn.(input)

    # Compute sensitivity at base point
    {:ok, sensitivity} = Sensitivity.finite_diff_sensitivity(model_fn, input)

    # Estimate output change for different perturbation levels
    robustness_profile =
      for epsilon <- @perturbation_levels do
        # Maximum possible output change using L-infinity perturbation
        max_change = estimate_max_change(sensitivity, epsilon)

        # Actually test with random perturbations
        actual_changes = test_random_perturbations(model_fn, input, epsilon, 100)

        %{
          epsilon: epsilon,
          estimated_max_change: max_change,
          actual_mean_change: Enum.sum(actual_changes) / length(actual_changes),
          actual_max_change: Enum.max(actual_changes),
          prediction_stable: Enum.max(actual_changes) < 0.1
        }
      end

    %{
      base_prediction: base_prediction,
      sensitivity: sensitivity,
      robustness_profile: robustness_profile,
      is_robust: Enum.all?(robustness_profile, & &1.prediction_stable)
    }
  end

  defp estimate_max_change(sensitivity, epsilon) do
    # Linear approximation of max change
    sensitivity
    |> Nx.abs()
    |> Nx.multiply(epsilon)
    |> Nx.sum()
    |> Nx.to_number()
  end

  defp test_random_perturbations(model_fn, input, epsilon, n_tests) do
    input_list = Nx.to_list(input)
    base_pred = model_fn.(input)

    for _ <- 1..n_tests do
      # Random perturbation in [-epsilon, epsilon]
      perturbation = Enum.map(input_list, fn _ ->
        :rand.uniform() * 2 * epsilon - epsilon
      end)

      perturbed = Enum.zip(input_list, perturbation)
                  |> Enum.map(fn {x, p} -> x + p end)
                  |> Nx.tensor()

      perturbed_pred = model_fn.(perturbed)
      abs(perturbed_pred - base_pred)
    end
  end
end
```

### Feature Importance via Sensitivity

```elixir
defmodule MyApp.SensitivityBasedImportance do
  alias PrismaticAlgorithms.Sensitivity

  def compute_importance(model_fn, inputs, feature_names) do
    n_samples = Nx.axis_size(inputs, 0)
    n_features = Nx.axis_size(inputs, 1)

    # Compute sensitivity for each sample
    all_sensitivities =
      for i <- 0..(n_samples - 1) do
        input = Nx.slice(inputs, [i, 0], [1, n_features]) |> Nx.squeeze()
        {:ok, sens} = Sensitivity.finite_diff_sensitivity(model_fn, input)
        Nx.to_list(sens)
      end

    # Aggregate importance as mean absolute sensitivity
    importance_scores =
      0..(n_features - 1)
      |> Enum.map(fn j ->
        feature_sensitivities = Enum.map(all_sensitivities, &Enum.at(&1, j))
        mean_abs = Enum.sum(Enum.map(feature_sensitivities, &abs/1)) / n_samples
        std = compute_std(feature_sensitivities)

        %{
          feature: Enum.at(feature_names, j),
          mean_importance: mean_abs,
          std_importance: std,
          consistent: std < mean_abs  # Low variance relative to mean
        }
      end)
      |> Enum.sort_by(& -&1.mean_importance)

    %{
      importance_ranking: importance_scores,
      consistent_features: Enum.filter(importance_scores, & &1.consistent),
      variable_features: Enum.reject(importance_scores, & &1.consistent)
    }
  end

  defp compute_std(values) do
    mean = Enum.sum(values) / length(values)
    variance = Enum.map(values, fn v -> (v - mean) * (v - mean) end) |> Enum.sum() |> Kernel./(length(values))
    :math.sqrt(variance)
  end
end
```

---

## Performance Characteristics

| Method | Model Evaluations | Accuracy | Best For |
|--------|-------------------|----------|----------|
| Forward Difference | n + 1 | O(epsilon) | Fast approximation |
| Central Difference | 2n | O(epsilon^2) | Accurate gradients |

Where n = number of features

**Benchmarks** (100 features, simple model):
- Forward difference: ~2ms
- Central difference: ~4ms

For complex models, time scales linearly with model inference time.

---

## Integration with Other Domains

### With Attribution

```elixir
# Sensitivity provides local gradients, attribution provides feature importance
{:ok, sensitivity} = PrismaticAlgorithms.Sensitivity.finite_diff_sensitivity(model_fn, input)
{:ok, attribution} = PrismaticAlgorithms.Attribution.gradient_attribution(model_fn, input,
  multiply_by_input: true
)

# Compare gradient-based metrics
gradient_comparison = %{
  raw_gradients: sensitivity,
  input_weighted_gradients: attribution.attributions,
  correlation: compute_correlation(sensitivity, attribution.attributions)
}
```

### With Counterfactual

```elixir
# Use sensitivity to guide counterfactual search direction
{:ok, sensitivity} = PrismaticAlgorithms.Sensitivity.finite_diff_sensitivity(model_fn, input)

# Find features with highest positive sensitivity (increase prediction)
sens_list = Nx.to_list(sensitivity)
best_features = sens_list
|> Enum.with_index()
|> Enum.filter(fn {sens, _idx} -> sens > 0 end)
|> Enum.sort_by(fn {sens, _idx} -> -sens end)
|> Enum.map(fn {_sens, idx} -> idx end)

# Use these as priority features for counterfactual
{:ok, counterfactual} = PrismaticAlgorithms.Counterfactual.minimal_change_counterfactual(
  model_fn,
  input,
  0.5,  # target threshold
  %{},  # no constraints
  direction: :increase
)
```

### With Integrity

```elixir
# Combine sensitivity with stability analysis
{:ok, sensitivity} = PrismaticAlgorithms.Sensitivity.finite_diff_sensitivity(model_fn, input)
prediction = model_fn.(input)
{:ok, stability} = PrismaticAlgorithms.Integrity.analyze_stability(prediction, 0.5)

# High sensitivity + low stability = high risk
risk_assessment = %{
  sensitivity_magnitude: Nx.sum(Nx.abs(sensitivity)) |> Nx.to_number(),
  stability_score: stability.stability,
  risk_level: compute_risk_level(sensitivity, stability)
}
```

---

## Common Pitfalls and Best Practices

### Pitfall 1: Choosing Wrong Epsilon

**Problem**: Epsilon too large leads to inaccurate approximation; too small leads to numerical errors.

**Solution**: Use epsilon around 1e-5 for float32, or adapt to input scale:

```elixir
defp adaptive_epsilon(input, base_epsilon \\ 1.0e-5) do
  # Scale epsilon by input magnitude
  input_magnitude = Nx.abs(input) |> Nx.mean() |> Nx.to_number()

  if input_magnitude > 1.0e-6 do
    base_epsilon * max(1.0, input_magnitude)
  else
    base_epsilon
  end
end

# Usage
epsilon = adaptive_epsilon(input)
{:ok, sens} = Sensitivity.finite_diff_sensitivity(model_fn, input, epsilon: epsilon)
```

### Pitfall 2: Ignoring Model Discontinuities

**Problem**: Finite differences fail at discontinuities (e.g., ReLU kinks).

**Solution**: Use smoothed approximations or multiple epsilon values:

```elixir
def robust_sensitivity(model_fn, input) do
  epsilons = [1.0e-4, 1.0e-5, 1.0e-6]

  sensitivities = for eps <- epsilons do
    {:ok, sens} = Sensitivity.finite_diff_sensitivity(model_fn, input, epsilon: eps)
    Nx.to_list(sens)
  end

  # Take median across epsilon values for robustness
  n_features = length(hd(sensitivities))

  median_sensitivity =
    0..(n_features - 1)
    |> Enum.map(fn i ->
      values = Enum.map(sensitivities, &Enum.at(&1, i))
      median(values)
    end)
    |> Nx.tensor()

  {:ok, median_sensitivity}
end

defp median(values) do
  sorted = Enum.sort(values)
  mid = div(length(sorted), 2)
  Enum.at(sorted, mid)
end
```

### Pitfall 3: Expensive Model Evaluations

**Problem**: Sensitivity requires 2n model evaluations (central) which is expensive for large n.

**Solution**: Use forward difference or batch features:

```elixir
def batched_sensitivity(model_fn, input, batch_size \\ 10) do
  n_features = Nx.axis_size(input, 0)

  # Process features in batches
  0..(n_features - 1)
  |> Enum.chunk_every(batch_size)
  |> Enum.flat_map(fn feature_indices ->
    # Compute sensitivity for batch of features
    compute_batch_sensitivity(model_fn, input, feature_indices)
  end)
  |> Nx.tensor()
end
```

### Pitfall 4: Interpreting Sensitivity as Importance

**Problem**: Sensitivity is a local property and doesn't account for feature ranges.

**Solution**: Normalize by feature scale or use input-weighted sensitivity:

```elixir
def scaled_sensitivity(model_fn, input, feature_scales) do
  {:ok, raw_sens} = Sensitivity.finite_diff_sensitivity(model_fn, input)

  # Scale sensitivity by typical feature variation
  scaled = Nx.multiply(raw_sens, Nx.tensor(feature_scales))

  {:ok, %{
    raw_sensitivity: raw_sens,
    scaled_sensitivity: scaled,
    interpretation: "Effect of one-std change in each feature"
  }}
end
```

### Pitfall 5: Non-Differentiable Models

**Problem**: Some models (tree ensembles, rule-based) have piecewise-constant outputs.

**Solution**: Use larger epsilon or alternative importance methods:

```elixir
def tree_model_sensitivity(model_fn, input) do
  # For tree models, use larger epsilon to capture splits
  {:ok, coarse_sens} = Sensitivity.finite_diff_sensitivity(model_fn, input,
    epsilon: 0.1,
    method: :central
  )

  # Also compute permutation importance as backup
  # (requires dataset)
  coarse_sens
end
```

---

## References

1. Saltelli, A. et al. (2008). "Global Sensitivity Analysis: The Primer"
2. Sobol, I.M. (2001). "Global sensitivity indices for nonlinear mathematical models"
3. Razavi, S. & REDACTED, H.V. (2015). "What do we mean by sensitivity analysis?"

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
