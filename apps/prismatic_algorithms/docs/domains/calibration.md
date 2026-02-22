# Calibration Domain

**Module**: `PrismaticAlgorithms.Calibration`
**Status**: Production Ready
**Last Updated**: 2026-01-27

---

## Overview

The calibration domain provides algorithms for adjusting model prediction scores to produce well-calibrated probabilities. A model is well-calibrated when its predicted probabilities accurately reflect true outcome frequencies.

---

## Mathematical Foundation

### The Calibration Problem

Given a model that outputs scores $s \in \mathbb{R}$, we want to find a function $g: \mathbb{R} \rightarrow [0,1]$ such that:

$$P(Y=1 | g(s) = p) = p$$

This means among all predictions where $g(s) = 0.7$, we expect approximately 70% to be positive.

### Reliability Diagrams

Calibration is visualized using reliability diagrams that plot:
- X-axis: Mean predicted probability in each bin
- Y-axis: Fraction of positives (actual probability)

A perfectly calibrated model follows the diagonal line $y = x$.

---

## Algorithm Implementations

### Platt Scaling

**Location**: `PrismaticAlgorithms.Calibration.platt_scaling/3` and `PrismaticAlgorithms.Calibration.Platt`

Fits a sigmoid function to map raw scores to calibrated probabilities:

$$p_{calibrated} = \frac{1}{1 + e^{As + B}}$$

where $A$ and $B$ are learned parameters optimized via Newton-Raphson with maximum likelihood estimation.

```elixir
# Basic usage
scores = Nx.tensor([0.2, 0.5, 0.8, 1.2, -0.3])
labels = Nx.tensor([0, 0, 1, 1, 0])

{:ok, result} = PrismaticAlgorithms.Calibration.platt_scaling(scores, labels)
# %{a: -1.23, b: 0.45, calibrated_probs: #Nx.Tensor<...>}

# Using the struct-based API for model persistence
{:ok, model} = PrismaticAlgorithms.Calibration.Platt.fit(scores, labels,
  max_iterations: 100,
  tolerance: 1.0e-6,
  regularization: 1.0e-6
)

# Apply to new data
new_scores = Nx.tensor([0.3, 0.6, 0.9])
{:ok, calibrated} = PrismaticAlgorithms.Calibration.Platt.predict(model, new_scores)
```

**When to use**: Best for model outputs that are approximately normally distributed (e.g., SVM decision values, logistic regression logits).

### Isotonic Regression

**Location**: `PrismaticAlgorithms.Calibration.isotonic_regression/3`

Non-parametric calibration using Pool Adjacent Violators (PAV) algorithm. Finds a monotonically increasing step function that minimizes squared error.

```elixir
scores = Nx.tensor([0.1, 0.3, 0.2, 0.5, 0.4, 0.7, 0.6, 0.9, 0.8])
labels = Nx.tensor([0, 0, 0, 0, 1, 1, 0, 1, 1])

{:ok, result} = PrismaticAlgorithms.Calibration.isotonic_regression(scores, labels,
  increasing: true
)
# %{
#   thresholds: #Nx.Tensor<[0.1, 0.3, 0.5, ...]>,
#   values: #Nx.Tensor<[0.0, 0.33, 0.5, ...]>,
#   calibrated_probs: #Nx.Tensor<...>
# }

# Apply to new data
{:ok, new_calibrated} = PrismaticAlgorithms.Calibration.apply_isotonic_mapping(
  new_scores,
  result.thresholds,
  result.values
)
```

**When to use**: Best when you have sufficient training data (>1000 samples) and don't want to assume a functional form. More flexible than Platt scaling but can overfit with small datasets.

### Expected Calibration Error (ECE)

**Location**: `PrismaticAlgorithms.Calibration.expected_calibration_error/3`

Measures the calibration quality of a model's predictions:

$$ECE = \sum_{b=1}^{B} \frac{|B_b|}{n} |acc(B_b) - conf(B_b)|$$

where $B_b$ is the set of samples in bin $b$, $acc$ is accuracy, and $conf$ is mean confidence.

```elixir
y_true = Nx.tensor([0, 0, 1, 1, 0, 1, 1, 0, 1, 1])
y_prob = Nx.tensor([0.1, 0.2, 0.7, 0.8, 0.3, 0.6, 0.9, 0.2, 0.75, 0.85])

{:ok, result} = PrismaticAlgorithms.Calibration.expected_calibration_error(y_true, y_prob, 10)
# %{
#   ece: 0.08,
#   bin_boundaries: #Nx.Tensor<[0.0, 0.1, ..., 1.0]>,
#   bin_accuracies: #Nx.Tensor<[...]>,
#   bin_confidences: #Nx.Tensor<[...]>
# }
```

**Interpretation**:
- ECE < 0.05: Excellent calibration
- ECE 0.05-0.10: Good calibration
- ECE 0.10-0.20: Moderate miscalibration
- ECE > 0.20: Poor calibration, recalibration needed

---

## Usage Patterns

### Standard Calibration Pipeline

```elixir
defmodule MyApp.ModelCalibration do
  alias PrismaticAlgorithms.Calibration

  def calibrate_model(model_fn, validation_scores, validation_labels) do
    # 1. Assess current calibration
    with {:ok, initial_ece} <- assess_calibration(model_fn, validation_scores, validation_labels),
         # 2. Choose calibration method based on data size
         {:ok, calibrator} <- fit_calibrator(validation_scores, validation_labels),
         # 3. Verify calibration improvement
         {:ok, final_ece} <- verify_calibration(calibrator, validation_scores, validation_labels) do
      {:ok, %{
        calibrator: calibrator,
        initial_ece: initial_ece,
        final_ece: final_ece,
        improvement: initial_ece - final_ece
      }}
    end
  end

  defp assess_calibration(_model_fn, scores, labels) do
    # Assuming scores are already predictions
    Calibration.expected_calibration_error(labels, scores, 10)
    |> case do
      {:ok, %{ece: ece}} -> {:ok, ece}
      error -> error
    end
  end

  defp fit_calibrator(scores, labels) do
    n_samples = Nx.axis_size(scores, 0)

    if n_samples >= 1000 do
      Calibration.isotonic_regression(scores, labels)
    else
      Calibration.platt_scaling(scores, labels)
    end
  end

  defp verify_calibration(calibrator, scores, labels) do
    calibrated_probs = calibrator.calibrated_probs
    Calibration.expected_calibration_error(labels, calibrated_probs, 10)
    |> case do
      {:ok, %{ece: ece}} -> {:ok, ece}
      error -> error
    end
  end
end
```

### Production Calibration with Persistence

```elixir
defmodule MyApp.CalibratedPredictor do
  alias PrismaticAlgorithms.Calibration.Platt

  def train_and_save(scores, labels, model_path) do
    with {:ok, model} <- Platt.fit(scores, labels) do
      # Serialize model parameters
      model_data = %{
        a: model.a,
        b: model.b,
        convergence_info: model.convergence_info
      }
      :erlang.term_to_binary(model_data)
      |> then(&File.write!(model_path, &1))

      {:ok, model}
    end
  end

  def load_and_predict(model_path, new_scores) do
    model_data = File.read!(model_path) |> :erlang.binary_to_term()
    model = %Platt{
      a: model_data.a,
      b: model_data.b,
      convergence_info: model_data.convergence_info
    }

    Platt.predict(model, new_scores)
  end
end
```

---

## Performance Characteristics

| Algorithm | Time Complexity | Space Complexity | Best For |
|-----------|-----------------|------------------|----------|
| Platt Scaling | O(n * iterations) | O(1) | Small datasets, parametric assumptions |
| Isotonic Regression | O(n log n) | O(n) | Large datasets, non-parametric |
| ECE Computation | O(n) | O(bins) | Evaluation only |

**Benchmarks** (on 10,000 samples):
- Platt Scaling: ~5ms
- Isotonic Regression: ~15ms
- ECE: ~2ms

---

## Integration with Other Domains

### With Uncertainty Quantification

```elixir
# Calibrate predictions, then estimate uncertainty
{:ok, calibration} = Calibration.platt_scaling(scores, labels)
{:ok, uncertainty} = PrismaticAlgorithms.Uncertainty.bootstrap_variance(
  calibration.calibrated_probs,
  n_bootstrap: 1000
)
```

### With Integrity Analysis

```elixir
# Calibrate first, then analyze decision stability
{:ok, calibration} = Calibration.platt_scaling(scores, labels)
{:ok, stability} = PrismaticAlgorithms.Integrity.batch_stability_analysis(
  calibration.calibrated_probs,
  0.5  # Decision threshold
)
```

### With Drift Detection

```elixir
# Monitor calibration drift over time
reference_probs = get_reference_distribution()
current_probs = get_current_distribution()

{:ok, drift} = PrismaticAlgorithms.Drift.population_stability_index(
  reference_probs,
  current_probs
)

if drift.interpretation == :significant_drift do
  # Trigger recalibration
  recalibrate_model()
end
```

---

## Common Pitfalls and Best Practices

### Pitfall 1: Using Training Data for Calibration

**Problem**: Fitting calibration on the same data used for training leads to overfitting.

**Solution**: Always use a held-out calibration set or cross-validation:

```elixir
# Split data: train (60%), calibration (20%), test (20%)
{train_scores, train_labels, calib_scores, calib_labels, test_scores, test_labels} =
  split_data(scores, labels)

# Train model on training set (external)
# Fit calibration on calibration set
{:ok, calibrator} = Calibration.platt_scaling(calib_scores, calib_labels)

# Evaluate on test set
{:ok, calibrated_test} = Calibration.apply_platt_scaling(
  test_scores,
  calibrator.a,
  calibrator.b
)
```

### Pitfall 2: Small Calibration Sets with Isotonic Regression

**Problem**: Isotonic regression can overfit with small datasets (< 500 samples).

**Solution**: Use Platt scaling or regularized isotonic regression:

```elixir
n_samples = Nx.axis_size(scores, 0)

calibrator = if n_samples < 500 do
  Calibration.platt_scaling(scores, labels)
else
  Calibration.isotonic_regression(scores, labels)
end
```

### Pitfall 3: Ignoring Class Imbalance

**Problem**: ECE can be misleading with highly imbalanced data.

**Solution**: Use class-conditional calibration or stratified binning:

```elixir
# Check class balance first
positive_rate = Nx.mean(labels) |> Nx.to_number()

if positive_rate < 0.1 or positive_rate > 0.9 do
  Logger.warning("Highly imbalanced data - consider stratified calibration")
end
```

### Pitfall 4: Not Validating Calibration Output

**Problem**: Assuming calibration always improves predictions.

**Solution**: Always verify with ECE before and after:

```elixir
{:ok, %{ece: initial_ece}} = Calibration.expected_calibration_error(labels, scores, 10)
{:ok, calibration} = Calibration.platt_scaling(scores, labels)
{:ok, %{ece: final_ece}} = Calibration.expected_calibration_error(
  labels,
  calibration.calibrated_probs,
  10
)

if final_ece >= initial_ece do
  Logger.warning("Calibration did not improve ECE: #{initial_ece} -> #{final_ece}")
end
```

---

## References

1. Platt, J. (1999). "Probabilistic Outputs for Support Vector Machines"
2. Niculescu-Mizil, A. & Caruana, R. (2005). "Predicting Good Probabilities with Supervised Learning"
3. Guo, C. et al. (2017). "On Calibration of Modern Neural Networks"

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
