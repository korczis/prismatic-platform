# Uncertainty Domain

**Module**: `PrismaticAlgorithms.Uncertainty`
**Status**: Production Ready
**Last Updated**: 2026-01-27

---

## Overview

The uncertainty domain provides algorithms for quantifying and decomposing prediction uncertainty. Understanding uncertainty is critical for building trustworthy AI systems that know when they don't know.

---

## Mathematical Foundation

### Types of Uncertainty

**Epistemic Uncertainty** (Model Uncertainty)
- Arises from limited knowledge or data
- Reducible with more training data
- Represents "what the model doesn't know"

**Aleatoric Uncertainty** (Data Uncertainty)
- Inherent randomness in the data
- Irreducible even with infinite data
- Represents "what cannot be known"

**Total Uncertainty**
$$\sigma^2_{total} = \sigma^2_{epistemic} + \sigma^2_{aleatoric}$$

### Bootstrap Theory

Given $n$ samples, bootstrap generates $B$ resamples with replacement. The variance of the statistic of interest estimates prediction uncertainty:

$$\hat{\sigma}^2 = \frac{1}{B-1} \sum_{b=1}^{B} (\theta^{*b} - \bar{\theta}^*)^2$$

where $\theta^{*b}$ is the statistic from bootstrap sample $b$.

---

## Algorithm Implementations

### Bootstrap Variance Estimation

**Location**: `PrismaticAlgorithms.Uncertainty.bootstrap_variance/2`

Estimates prediction variance using stratified bootstrap sampling.

```elixir
predictions = Nx.tensor([0.8, 0.3, 0.9, 0.1, 0.7, 0.4, 0.85, 0.2])

{:ok, result} = PrismaticAlgorithms.Uncertainty.bootstrap_variance(predictions,
  n_bootstrap: 1000,
  confidence_level: 0.95,
  seed: 42,
  method: :percentile
)
# %{
#   variance: 0.082,
#   confidence_interval: {0.35, 0.72},
#   bootstrap_samples: #Nx.Tensor<[...]>
# }
```

**Options**:
- `:n_bootstrap` - Number of bootstrap iterations (default: 1000)
- `:confidence_level` - Confidence level for intervals (default: 0.95)
- `:seed` - RNG seed for reproducibility (default: 42)
- `:method` - CI method: `:percentile` or `:bca` (default: `:percentile`)
- `:stratify_by` - Labels for stratified sampling (optional)

**Stratified Bootstrap**:

```elixir
predictions = Nx.tensor([0.9, 0.85, 0.8, 0.2, 0.15, 0.1])
labels = Nx.tensor([1, 1, 1, 0, 0, 0])  # Class labels

{:ok, result} = PrismaticAlgorithms.Uncertainty.bootstrap_variance(predictions,
  n_bootstrap: 1000,
  stratify_by: labels
)
```

### Uncertainty Decomposition

**Location**: `PrismaticAlgorithms.Uncertainty.uncertainty_decomposition/3`

Decomposes total uncertainty into epistemic and aleatoric components using ensemble predictions.

```elixir
# Predictions from 5 ensemble members for 10 samples
ensemble_predictions = Nx.tensor([
  [0.8, 0.7, 0.9, 0.3, 0.2, 0.85, 0.75, 0.65, 0.4, 0.35],
  [0.75, 0.72, 0.88, 0.28, 0.22, 0.82, 0.78, 0.68, 0.38, 0.32],
  [0.82, 0.68, 0.92, 0.32, 0.18, 0.88, 0.72, 0.62, 0.42, 0.38],
  [0.78, 0.73, 0.85, 0.27, 0.25, 0.80, 0.76, 0.66, 0.36, 0.34],
  [0.85, 0.65, 0.91, 0.35, 0.15, 0.90, 0.70, 0.60, 0.45, 0.30]
])

true_labels = Nx.tensor([1, 1, 1, 0, 0, 1, 1, 1, 0, 0])

{:ok, result} = PrismaticAlgorithms.Uncertainty.uncertainty_decomposition(
  ensemble_predictions,
  true_labels
)
# %{
#   total_variance: #Nx.Tensor<[0.0012, 0.0009, ...]>,
#   epistemic: #Nx.Tensor<[0.0010, 0.0007, ...]>,
#   aleatoric: #Nx.Tensor<[0.0002, 0.0002, ...]>
# }
```

**Interpretation**:
- High epistemic, low aleatoric: Model needs more data in this region
- Low epistemic, high aleatoric: Inherent noise, model is doing its best
- High both: Complex region requiring both more data and acknowledgment of limits

### Monte Carlo Dropout Uncertainty

**Location**: `PrismaticAlgorithms.Uncertainty.monte_carlo_dropout_uncertainty/3`

Approximates Bayesian inference by running multiple forward passes with dropout enabled.

```elixir
# Define a model function with stochastic dropout
model_function = fn input_data, rng_key ->
  # Your model prediction with dropout enabled
  # This would typically use Axon/Nx.Defn
  apply_model_with_dropout(input_data, rng_key)
end

input_data = Nx.tensor([[0.5, 0.3, 0.8], [0.2, 0.7, 0.4]])

{:ok, result} = PrismaticAlgorithms.Uncertainty.monte_carlo_dropout_uncertainty(
  model_function,
  input_data,
  n_samples: 100,
  seed: 42
)
# %{
#   mean: #Nx.Tensor<[0.72, 0.45]>,
#   variance: #Nx.Tensor<[0.015, 0.022]>,
#   samples: #Nx.Tensor<[100, 2]>
# }
```

### Prediction Intervals

**Location**: `PrismaticAlgorithms.Uncertainty.prediction_intervals/4`

Estimates prediction intervals using residual quantiles.

```elixir
predictions = Nx.tensor([0.5, 0.6, 0.7, 0.4, 0.8])
residuals = Nx.tensor([-0.05, 0.03, -0.02, 0.08, -0.01])

{:ok, result} = PrismaticAlgorithms.Uncertainty.prediction_intervals(
  predictions,
  residuals,
  [0.025, 0.975]  # 95% prediction interval
)
# %{
#   intervals: #Nx.Tensor<[[0.42, 0.58], [0.52, 0.68], ...]>,
#   coverage: 0.95
# }
```

---

## Usage Patterns

### Full Uncertainty Pipeline

```elixir
defmodule MyApp.UncertaintyAwarePredictions do
  alias PrismaticAlgorithms.Uncertainty

  def predict_with_uncertainty(ensemble_models, input_data, labels \\ nil) do
    # 1. Get predictions from all ensemble members
    ensemble_preds = get_ensemble_predictions(ensemble_models, input_data)

    # 2. Compute mean prediction
    mean_prediction = Nx.mean(ensemble_preds, axes: [0])

    # 3. Decompose uncertainty
    {:ok, decomposition} = Uncertainty.uncertainty_decomposition(ensemble_preds, labels)

    # 4. Bootstrap for confidence intervals
    {:ok, bootstrap} = Uncertainty.bootstrap_variance(mean_prediction,
      n_bootstrap: 1000,
      confidence_level: 0.95
    )

    # 5. Return comprehensive uncertainty report
    {:ok, %{
      prediction: mean_prediction,
      total_uncertainty: decomposition.total_variance,
      epistemic_uncertainty: decomposition.epistemic,
      aleatoric_uncertainty: decomposition.aleatoric,
      confidence_interval: bootstrap.confidence_interval,
      uncertainty_ratio: compute_uncertainty_ratio(decomposition)
    }}
  end

  defp get_ensemble_predictions(models, input_data) do
    models
    |> Enum.map(fn model -> model.(input_data) end)
    |> Nx.stack()
  end

  defp compute_uncertainty_ratio(decomposition) do
    # Ratio of epistemic to total uncertainty
    # High ratio = uncertainty is reducible with more data
    epistemic_mean = Nx.mean(decomposition.epistemic) |> Nx.to_number()
    total_mean = Nx.mean(decomposition.total_variance) |> Nx.to_number()

    if total_mean > 1.0e-10 do
      epistemic_mean / total_mean
    else
      0.0
    end
  end
end
```

### Uncertainty-Aware Decision Making

```elixir
defmodule MyApp.UncertaintyGatedDecision do
  alias PrismaticAlgorithms.Uncertainty

  @max_acceptable_uncertainty 0.15

  def make_decision(predictions, threshold \\ 0.5) do
    {:ok, uncertainty} = Uncertainty.bootstrap_variance(predictions,
      n_bootstrap: 500
    )

    variance = uncertainty.variance
    mean_pred = Nx.mean(predictions) |> Nx.to_number()

    cond do
      variance > @max_acceptable_uncertainty ->
        {:defer_to_human, %{
          reason: "Uncertainty too high",
          variance: variance,
          prediction: mean_pred
        }}

      mean_pred >= threshold + :math.sqrt(variance) ->
        {:confident_positive, %{
          prediction: mean_pred,
          confidence_band: uncertainty.confidence_interval
        }}

      mean_pred <= threshold - :math.sqrt(variance) ->
        {:confident_negative, %{
          prediction: mean_pred,
          confidence_band: uncertainty.confidence_interval
        }}

      true ->
        {:uncertain, %{
          reason: "Prediction near threshold with uncertainty",
          prediction: mean_pred,
          confidence_band: uncertainty.confidence_interval
        }}
    end
  end
end
```

---

## Performance Characteristics

| Algorithm | Time Complexity | Space Complexity | Parallelizable |
|-----------|-----------------|------------------|----------------|
| Bootstrap Variance | O(B * n) | O(B) | Yes |
| Uncertainty Decomposition | O(M * n) | O(M * n) | Yes |
| MC Dropout | O(S * model) | O(S * n) | Yes |
| Prediction Intervals | O(n log n) | O(n) | Limited |

Where: B = bootstrap samples, M = ensemble members, S = MC samples, n = data points

**Benchmarks** (10,000 predictions):
- Bootstrap (1000 iterations): ~50ms
- Uncertainty Decomposition (5 models): ~5ms
- Prediction Intervals: ~3ms

---

## Integration with Other Domains

### With Calibration

```elixir
# First calibrate, then quantify uncertainty on calibrated predictions
{:ok, calibration} = PrismaticAlgorithms.Calibration.platt_scaling(scores, labels)
{:ok, uncertainty} = PrismaticAlgorithms.Uncertainty.bootstrap_variance(
  calibration.calibrated_probs
)
```

### With Integrity

```elixir
# Combine uncertainty and stability analysis
{:ok, uncertainty} = PrismaticAlgorithms.Uncertainty.bootstrap_variance(predictions)
{:ok, stability} = PrismaticAlgorithms.Integrity.batch_stability_analysis(predictions, 0.5)

# Flag predictions that are both uncertain AND unstable
high_risk_indices = identify_high_risk(
  uncertainty.variance,
  stability.stability_distribution,
  variance_threshold: 0.1,
  stability_threshold: 0.3
)
```

### With Attribution

```elixir
# Use uncertainty decomposition with feature attribution
ensemble_preds = get_ensemble_predictions(models, input)
{:ok, decomposition} = PrismaticAlgorithms.Uncertainty.uncertainty_decomposition(ensemble_preds)

# For high epistemic uncertainty samples, compute attribution
high_epistemic_indices = find_high_epistemic_samples(decomposition.epistemic)

attributions = for idx <- high_epistemic_indices do
  input_sample = Nx.slice(input, [idx, 0], [1, Nx.axis_size(input, 1)]) |> Nx.squeeze()
  PrismaticAlgorithms.Attribution.leave_one_out_attribution(model_fn, input_sample)
end
```

---

## Common Pitfalls and Best Practices

### Pitfall 1: Insufficient Bootstrap Samples

**Problem**: Too few bootstrap samples lead to unstable variance estimates.

**Solution**: Use at least 1000 bootstrap samples for reliable estimates:

```elixir
# Too few - unstable
{:ok, result} = Uncertainty.bootstrap_variance(preds, n_bootstrap: 50)

# Better - stable estimates
{:ok, result} = Uncertainty.bootstrap_variance(preds, n_bootstrap: 1000)

# Best for critical applications
{:ok, result} = Uncertainty.bootstrap_variance(preds, n_bootstrap: 5000)
```

### Pitfall 2: Ignoring Ensemble Diversity

**Problem**: Ensemble members that are too similar underestimate epistemic uncertainty.

**Solution**: Ensure ensemble diversity through different architectures, training data, or hyperparameters:

```elixir
# Bad: All same model with different seeds
models = for seed <- 1..5, do: train_model(data, seed: seed)

# Better: Different model configurations
models = [
  train_model(data, hidden_layers: [64, 32]),
  train_model(data, hidden_layers: [128]),
  train_model(data, hidden_layers: [64, 64, 64]),
  train_model(data, dropout: 0.3),
  train_model(data, regularization: 0.01)
]
```

### Pitfall 3: Confusing Uncertainty Types

**Problem**: Treating all uncertainty as reducible or all as irreducible.

**Solution**: Use decomposition to guide actions:

```elixir
{:ok, decomposition} = Uncertainty.uncertainty_decomposition(ensemble_preds, labels)

for {epistemic, aleatoric, idx} <- Enum.zip([
  Nx.to_list(decomposition.epistemic),
  Nx.to_list(decomposition.aleatoric),
  0..(Nx.axis_size(decomposition.epistemic, 0) - 1)
]) do
  cond do
    epistemic > aleatoric * 2 ->
      Logger.info("Sample #{idx}: High epistemic - collect more similar data")

    aleatoric > epistemic * 2 ->
      Logger.info("Sample #{idx}: High aleatoric - inherent noise, accept uncertainty")

    true ->
      Logger.info("Sample #{idx}: Balanced uncertainty")
  end
end
```

### Pitfall 4: Not Using Seeds for Reproducibility

**Problem**: Random bootstrap samples make debugging difficult.

**Solution**: Always set seeds for reproducible results:

```elixir
# Reproducible
{:ok, result1} = Uncertainty.bootstrap_variance(preds, seed: 42)
{:ok, result2} = Uncertainty.bootstrap_variance(preds, seed: 42)
# result1 == result2

# Also reproducible across runs
config = %{n_bootstrap: 1000, seed: Application.get_env(:my_app, :random_seed, 42)}
{:ok, result} = Uncertainty.bootstrap_variance(preds, Map.to_list(config))
```

### Pitfall 5: Ignoring Calibration Before Uncertainty

**Problem**: Uncertainty on miscalibrated predictions is meaningless.

**Solution**: Always calibrate before computing uncertainty:

```elixir
# Wrong order
{:ok, uncertainty} = Uncertainty.bootstrap_variance(raw_scores)

# Correct order
{:ok, calibration} = Calibration.platt_scaling(raw_scores, labels)
{:ok, uncertainty} = Uncertainty.bootstrap_variance(calibration.calibrated_probs)
```

---

## References

1. Efron, B. & Tibshirani, R. (1993). "An Introduction to the Bootstrap"
2. Gal, Y. & Ghahramani, Z. (2016). "Dropout as a Bayesian Approximation"
3. Lakshminarayanan, B. et al. (2017). "Simple and Scalable Predictive Uncertainty Estimation using Deep Ensembles"
4. Kendall, A. & Gal, Y. (2017). "What Uncertainties Do We Need in Bayesian Deep Learning for Computer Vision?"

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
