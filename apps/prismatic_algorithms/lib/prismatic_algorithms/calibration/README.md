# Probability Calibration - Well-Calibrated Decision Uncertainty

**Mathematical foundation for converting raw model scores into reliable probability estimates with proven statistical guarantees**

## Abstract

The `calibration/` module provides **mathematically rigorous probability calibration** algorithms that transform raw classifier scores into well-calibrated probability estimates. Following **statistical learning theory** and **proper scoring rule** principles, it ensures **calibrated uncertainty quantification** through parametric (Platt scaling) and non-parametric (isotonic regression) approaches with formal reliability guarantees.

```
┌─────────────────────────────────────────────────────────────────────────────┐
│                     PROBABILITY CALIBRATION PIPELINE                        │
│                                                                             │
│   Raw Scores     Statistical Fit     Calibrated Probs   Decision Policy    │
│   ┌──────────┐   ┌──────────────┐    ┌──────────────┐   ┌──────────────┐   │
│   │ Uncalib  │──▶│ Platt/PAV    │───▶│ P(y=1|score) │──▶│ Threshold-   │   │
│   │ [-∞,+∞]  │   │ Optimization │    │ [0,1]        │   │ Free Decide  │   │
│   │ s₁,s₂... │   │ MLE/PAV      │    │ p₁,p₂...     │   │ via Costs    │   │
│   └──────────┘   └──────────────┘    └──────────────┘   └──────────────┘   │
│                                                                             │
│   ┌─────────────────────────────────────────────────────────────────────────│
│   │                     CALIBRATION GUARANTEES                             │
│   ├─────────────────────────────────────────────────────────────────────────│
│   │ • Reliability:      E[Y|P(Y)=p] = p (empirical frequency = predicted)  │
│   │ • Monotonicity:     P(y=1|s₁) ≤ P(y=1|s₂) if s₁ ≤ s₂ (isotonic only) │
│   │ • Proper Scoring:   Optimizes Brier score, log-likelihood             │
│   │ • Statistical:      Asymptotic consistency, finite-sample bounds      │
│   │ • Numerical:        IEEE 754 compliance, extreme score stability      │
│   └─────────────────────────────────────────────────────────────────────────┘
└─────────────────────────────────────────────────────────────────────────────┘
```

## Module Architecture

### Core Components

| Module | Mathematical Domain | Implementation | Theoretical Foundation |
|--------|-------------------|----------------|----------------------|
| **`calibration.ex`** | Statistical Learning Theory | Unified facade with method selection | Proper scoring rules |
| **`platt.ex`** | Logistic Regression, MLE | Newton-Raphson with regularization | Sigmoid likelihood maximization |
| **`isotonic.ex`** | Order Statistics, Monotonic Regression | Pool Adjacent Violators (PAV) | Non-parametric monotonic fitting |
| **`metrics.ex`** | Calibration Assessment | ECE, MCE, Brier Score, Reliability | Statistical validation measures |

### Mathematical Relationships

```mermaid
graph TB
    A[Raw Scores] --> B[Statistical Assessment]
    B --> C{Calibration Method Selection}
    C -->|Parametric| D[Platt Scaling]
    C -->|Non-parametric| E[Isotonic Regression]
    C -->|Ensemble| F[Multi-method Fusion]

    D --> G[Sigmoid P(y|s)]
    E --> H[Piecewise Constant P(y|s)]
    F --> I[Weighted Combination]

    G --> J[Calibration Metrics]
    H --> J
    I --> J

    subgraph "Theoretical Guarantees"
        K[Consistency]
        L[Reliability]
        M[Monotonicity]
        N[Proper Scoring]
    end

    J --> K
    J --> L
    J --> M
    J --> N
```

## Platt Scaling (`platt.ex`)

### Theoretical Foundation

**Maximum Likelihood Estimation**: Fits a **sigmoid transformation** to map raw scores to calibrated probabilities using the logistic model.

**Statistical Model**: Given training pairs (sᵢ, yᵢ) where sᵢ are raw scores and yᵢ ∈ {0,1} are binary labels:

```
P(y=1|s) = σ(As + B) = 1 / (1 + exp(-(As + B)))
```

**Objective Function**: Negative log-likelihood with L2 regularization:

```
L(A,B) = -∑ᵢ [yᵢ log σ(Asᵢ + B) + (1-yᵢ) log(1 - σ(Asᵢ + B))] + λ(A² + B²)
```

### Optimization Algorithm

**Newton-Raphson Method** with adaptive learning rate and numerical safeguards:

```
∇L = [∂L/∂A, ∂L/∂B]ᵀ
H = [∂²L/∂A², ∂²L/∂A∂B; ∂²L/∂A∂B, ∂²L/∂B²]  (Hessian)

θₜ₊₁ = θₜ - αₜ H⁻¹ ∇L
```

**Gradient Components**:
```
∂L/∂A = -∑ᵢ (yᵢ - σᵢ) sᵢ + 2λA
∂L/∂B = -∑ᵢ (yᵢ - σᵢ) + 2λB
```

**Hessian Components**:
```
∂²L/∂A² = ∑ᵢ σᵢ(1-σᵢ)sᵢ² + 2λ
∂²L/∂B² = ∑ᵢ σᵢ(1-σᵢ) + 2λ
∂²L/∂A∂B = ∑ᵢ σᵢ(1-σᵢ)sᵢ
```

### Numerical Stability Techniques

| Challenge | Solution | Implementation |
|-----------|----------|----------------|
| **Extreme Scores** | Sigmoid saturation handling | `sigmoid_stable/1` with exp clipping |
| **Ill-conditioned Hessian** | Regularization + condition monitoring | L2 penalty λ ∈ [1e-8, 1e-4] |
| **Overflow Prevention** | Log-space computation | `log1p(-sigmoid(x))` for numerical precision |
| **Convergence Issues** | Adaptive learning rate | α ∈ [0.1, 1.0] with backtracking |

### Complete Platt Scaling API

```elixir
# Primary Interface
@spec fit(Nx.t(), Nx.t(), keyword()) :: {:ok, Platt.t()} | {:error, String.t()}
@spec predict(Platt.t(), Nx.t()) :: {:ok, Nx.t()} | {:error, String.t()}
@spec log_likelihood(Platt.t(), Nx.t(), Nx.t()) :: {:ok, float()} | {:error, String.t()}

# Advanced Interface
@spec fit_with_validation(Nx.t(), Nx.t(), Nx.t(), Nx.t(), keyword()) :: {:ok, {Platt.t(), map()}}
@spec cross_validate(Nx.t(), Nx.t(), pos_integer(), keyword()) :: {:ok, map()}
@spec parameter_sensitivity(Platt.t(), Nx.t(), Nx.t()) :: {:ok, map()}
```

### Advanced Platt Scaling Features

```elixir
# Cross-validation for hyperparameter selection
@spec cross_validate_regularization(Nx.t(), Nx.t(), list(float())) :: {:ok, {float(), map()}}
def cross_validate_regularization(scores, labels, lambda_candidates) do
  # K-fold cross-validation to select optimal λ
  # Returns best λ and validation metrics
end

# Bootstrap confidence intervals for parameters
@spec bootstrap_parameters(Nx.t(), Nx.t(), pos_integer(), keyword()) :: {:ok, map()}
def bootstrap_parameters(scores, labels, n_bootstrap, opts) do
  # Produces confidence intervals for A and B parameters
  # Assesses parameter estimation uncertainty
end

# Out-of-fold probability estimation
@spec stratified_fit(Nx.t(), Nx.t(), pos_integer()) :: {:ok, {Platt.t(), Nx.t()}}
def stratified_fit(scores, labels, n_folds) do
  # Prevents overfitting by using out-of-fold predictions
  # Essential for nested cross-validation
end
```

## Isotonic Regression (`isotonic.ex`)

### Theoretical Foundation

**Non-parametric Monotonic Regression**: The **Pool Adjacent Violators (PAV) algorithm** finds the isotonic (monotonically non-decreasing) function that minimizes squared error while preserving order relationships.

**Mathematical Formulation**: Given training data (s₁,y₁),...,(sₙ,yₙ) with s₁ ≤ s₂ ≤ ... ≤ sₙ:

Find f̂: ℝ → [0,1] such that:
1. **Monotonicity**: f̂(sᵢ) ≤ f̂(sⱼ) if sᵢ ≤ sⱼ
2. **Optimality**: f̂ = arg min_f ∑ᵢ (yᵢ - f(sᵢ))² subject to monotonicity

**PAV Solution**: The optimal isotonic regression is a **step function** with constant segments:

```
f̂(s) = ∑ⱼ cⱼ 𝟙[s ∈ Iⱼ]
```

where Iⱼ are disjoint intervals and cⱼ are weighted averages within intervals.

### Pool Adjacent Violators Algorithm

**Algorithm Complexity**: O(n) time, O(1) space for pre-sorted data.

```
Input: (s₁,y₁),...,(sₙ,yₙ) with s₁ ≤ ... ≤ sₙ
Output: Isotonic regression f̂

1. Initialize: pools = [(y₁,1), (y₂,1), ..., (yₙ,1)]  // (value, weight)
2. For i = 1 to n-1:
   3. While pools[i].value > pools[i+1].value:
      4. Merge pools:
         - value = (pools[i].value × pools[i].weight + pools[i+1].value × pools[i+1].weight)
                  / (pools[i].weight + pools[i+1].weight)
         - weight = pools[i].weight + pools[i+1].weight
         - Remove pools[i+1], update pools[i]
5. Return step function defined by pool boundaries
```

### Advanced Isotonic Features

```elixir
# Weighted isotonic regression
@spec fit_weighted(Nx.t(), Nx.t(), Nx.t(), keyword()) :: {:ok, IsotonicModel.t()}
def fit_weighted(scores, labels, weights, opts \\ []) do
  # Incorporates instance weights into PAV algorithm
  # Useful for importance sampling and class imbalance
end

# Confidence bands via bootstrap
@spec bootstrap_bands(Nx.t(), Nx.t(), pos_integer(), keyword()) :: {:ok, {IsotonicModel.t(), map()}}
def bootstrap_bands(scores, labels, n_bootstrap, opts) do
  # Produces pointwise confidence bands around isotonic fit
  # Quantifies calibration uncertainty
end

# Spline-smoothed isotonic regression
@spec smoothed_isotonic(Nx.t(), Nx.t(), keyword()) :: {:ok, IsotonicModel.t()}
def smoothed_isotonic(scores, labels, opts) do
  # Post-process PAV solution with monotonic splines
  # Reduces overfitting while preserving monotonicity
end
```

## Calibration Metrics (`metrics.ex`)

### Reliability Assessment

**Expected Calibration Error (ECE)**: Measures average difference between confidence and accuracy:

```
ECE = ∑ᵦ (|Bᵦ|/n) |acc(Bᵦ) - conf(Bᵦ)|
```

where Bᵦ are confidence bins, acc(Bᵦ) is empirical accuracy, conf(Bᵦ) is average confidence.

**Maximum Calibration Error (MCE)**: Worst-case calibration error:

```
MCE = max_b |acc(Bᵦ) - conf(Bᵦ)|
```

**Brier Score Decomposition**: Decomposes into calibration and refinement:

```
BS = Reliability - Resolution + Uncertainty
   = ∑ᵦ nᵦ(f̄ᵦ - ōᵦ)² - ∑ᵦ nᵦ(ōᵦ - ō)² + ō(1-ō)
```

### Statistical Tests

```elixir
# Hosmer-Lemeshow goodness-of-fit test
@spec hosmer_lemeshow_test(Nx.t(), Nx.t(), keyword()) :: {:ok, map()}
def hosmer_lemeshow_test(y_true, y_prob, opts \\ []) do
  # χ² test for calibration with p-values
  # Null hypothesis: perfect calibration
end

# Kolmogorov-Smirnov calibration test
@spec ks_calibration_test(Nx.t(), Nx.t()) :: {:ok, map()}
def ks_calibration_test(y_true, y_prob) do
  # Non-parametric test comparing empirical and predicted CDFs
  # Distribution-free calibration assessment
end
```

## Performance Characteristics

### Computational Complexity

```
Calibration Algorithms Complexity Analysis:
┌─────────────────────────────────────────────┐
│ Algorithm          │ Time      │ Space      │
│────────────────────┼───────────┼────────────│
│ Platt.fit()        │ O(kn)     │ O(n)       │
│ Platt.predict()    │ O(n)      │ O(n)       │
│ Isotonic.fit()     │ O(n log n)│ O(n)       │
│ Isotonic.predict() │ O(log n)  │ O(n)       │
│ ECE.compute()      │ O(n)      │ O(b)       │
│ Brier.decompose()  │ O(n)      │ O(b)       │
└─────────────────────────────────────────────┘

Legend: n=samples, k=iterations, b=bins
```

### Memory Usage Patterns

| Operation | Memory Pattern | Optimization |
|-----------|----------------|--------------|
| **Platt Fitting** | O(n) + gradient/Hessian storage | Streaming for large datasets |
| **PAV Algorithm** | O(n) pool storage | In-place merging |
| **Cross-validation** | O(kn) fold storage | Sequential processing |
| **Bootstrap** | O(bn) sample storage | Batch processing |

## Integration Patterns

### Method Selection Strategy

```elixir
@spec select_calibration_method(Nx.t(), Nx.t(), keyword()) :: atom()
def select_calibration_method(scores, labels, opts \\ []) do
  n_samples = Nx.axis_size(scores, 0)

  cond do
    # Small samples: prefer Platt (parametric, less overfitting)
    n_samples < 100 -> :platt

    # Large samples with monotonicity violations: isotonic
    has_monotonicity_violations?(scores, labels) -> :isotonic

    # Well-behaved sigmoid-like relationship: Platt
    sigmoid_goodness_of_fit(scores, labels) > 0.8 -> :platt

    # Default: isotonic (non-parametric, fewer assumptions)
    true -> :isotonic
  end
end
```

### Production Calibration Pipeline

```elixir
defmodule ProductionCalibration do
  alias PrismaticAlgorithms.Calibration

  def train_calibrated_classifier(raw_model, cal_scores, cal_labels, opts \\ []) do
    with {:ok, cal_method} <- select_method(cal_scores, cal_labels),
         {:ok, cal_model} <- fit_calibration(cal_method, cal_scores, cal_labels),
         {:ok, metrics} <- validate_calibration(cal_model, cal_scores, cal_labels) do

      calibrated_pipeline = %{
        raw_model: raw_model,
        calibration: cal_model,
        validation_metrics: metrics,
        method: cal_method
      }

      {:ok, calibrated_pipeline}
    end
  end

  def predict_calibrated(pipeline, features) do
    with {:ok, raw_scores} <- apply_raw_model(pipeline.raw_model, features),
         {:ok, calibrated_probs} <- Calibration.predict(pipeline.calibration, raw_scores) do
      {:ok, %{
        raw_scores: raw_scores,
        calibrated_probabilities: calibrated_probs,
        method: pipeline.method
      }}
    end
  end
end
```

### Cross-Validation Framework

```elixir
# Nested cross-validation for unbiased calibration assessment
def nested_cross_validation(features, labels, raw_model_fn, opts \\ []) do
  outer_folds = stratified_kfold(labels, opts[:outer_folds] || 5)

  Enum.map(outer_folds, fn {train_idx, test_idx} ->
    # Inner CV for calibration method selection
    inner_performance = inner_cross_validation(
      Nx.take(features, train_idx),
      Nx.take(labels, train_idx),
      raw_model_fn
    )

    # Train on full fold with best method
    {:ok, model} = raw_model_fn.(Nx.take(features, train_idx))
    {:ok, scores} = apply_model(model, Nx.take(features, train_idx))

    best_method = inner_performance.best_method
    {:ok, cal_model} = fit_calibration(best_method, scores, Nx.take(labels, train_idx))

    # Test on held-out fold
    {:ok, test_scores} = apply_model(model, Nx.take(features, test_idx))
    {:ok, test_probs} = predict_calibration(cal_model, test_scores)

    evaluate_calibration(Nx.take(labels, test_idx), test_probs)
  end)
end
```

## Testing and Verification

### Property-Based Testing

```elixir
# Mathematical properties verification
property "Platt scaling preserves order" do
  check all(
    {scores, labels} <- calibration_dataset(),
    scores_sorted = Nx.sort(scores)
  ) do
    {:ok, model} = Calibration.Platt.fit(scores, labels)
    {:ok, probs} = Calibration.Platt.predict(model, scores_sorted)

    # Monotonicity: if s1 ≤ s2 then P(y=1|s1) ≤ P(y=1|s2)
    assert_monotonic(probs)
  end
end

property "isotonic regression exact monotonicity" do
  check all({scores, labels} <- calibration_dataset()) do
    {:ok, model} = Calibration.Isotonic.fit(scores, labels)
    {:ok, probs} = Calibration.Isotonic.predict(model, Nx.sort(scores))

    # Strict monotonicity guarantee
    assert_strictly_non_decreasing(probs)
  end
end

property "calibration improves reliability" do
  check all({scores, labels} <- well_separated_dataset()) do
    {:ok, model} = Calibration.fit(scores, labels, method: :platt)
    {:ok, cal_probs} = Calibration.predict(model, scores)

    raw_ece = calibration_error(labels, sigmoid(scores))
    cal_ece = calibration_error(labels, cal_probs)

    # Calibration should reduce expected calibration error
    assert cal_ece <= raw_ece + 0.01  # Small tolerance for numerical precision
  end
end
```

### Simulation-Based Validation

```elixir
# Test against known-calibrated synthetic data
def synthetic_calibration_test do
  # Generate perfectly calibrated data
  n = 10_000
  true_probs = Nx.random_uniform({n}, 0.0, 1.0)
  labels = Nx.greater(Nx.random_uniform({n}), true_probs)

  # Add miscalibration via transformation
  logits = Nx.log(true_probs / (1 - true_probs))
  miscalibrated_scores = 2.0 * logits + 0.5  # Known A=2, B=0.5

  # Fit calibration
  {:ok, platt_model} = Calibration.Platt.fit(miscalibrated_scores, labels)

  # Should recover true parameters within tolerance
  assert_in_delta(platt_model.a, 0.5, 0.1)   # 1/A ≈ 0.5
  assert_in_delta(platt_model.b, -0.25, 0.1) # -B/A ≈ -0.25
end
```

### Benchmarking

```elixir
def calibration_benchmarks do
  datasets = [
    {:small, generate_dataset(100)},
    {:medium, generate_dataset(1_000)},
    {:large, generate_dataset(10_000)},
    {:xlarge, generate_dataset(100_000)}
  ]

  methods = [:platt, :isotonic, :temperature_scaling]

  Benchee.run(%{
    "Platt.fit" => fn {scores, labels} ->
      Calibration.Platt.fit(scores, labels)
    end,
    "Isotonic.fit" => fn {scores, labels} ->
      Calibration.Isotonic.fit(scores, labels)
    end,
    "Temperature.fit" => fn {scores, labels} ->
      Calibration.Temperature.fit(scores, labels)
    end
  },
  inputs: datasets,
  time: 10,
  memory_time: 2,
  formatters: [Benchee.Formatters.HTML, Benchee.Formatters.Console]
  )
end
```

## AI Drift Detection Application

### Decision-Theoretic Calibration

**Problem**: Convert raw drift scores to well-calibrated P(drift) for **threshold-free decision making**.

**Solution Architecture**:

```elixir
defmodule DriftCalibration do
  def calibrate_drift_detector(drift_scores, ground_truth_labels, opts \\ []) do
    # Select calibration method based on score characteristics
    method = case analyze_score_distribution(drift_scores) do
      %{shape: :sigmoid_like} -> :platt
      %{shape: :arbitrary, monotonic: true} -> :isotonic
      %{shape: :arbitrary, monotonic: false} -> :ensemble
    end

    # Fit calibration with cross-validation
    {:ok, {cal_model, cv_results}} = cross_validate_calibration(
      drift_scores, ground_truth_labels, method
    )

    # Cost-sensitive threshold selection
    {:ok, decision_policy} = fit_decision_policy(
      cal_model, ground_truth_labels,
      cost_fn: opts[:false_negative_cost] || 5.0,
      cost_fp: opts[:false_positive_cost] || 1.0
    )

    {:ok, %{
      calibration_model: cal_model,
      decision_policy: decision_policy,
      validation_metrics: cv_results
    }}
  end

  def predict_drift_probability(model, raw_scores) do
    Calibration.predict(model.calibration_model, raw_scores)
  end

  def make_drift_decision(model, probabilities) do
    # Cost-sensitive decision using calibrated probabilities
    DecisionTheory.optimal_decision(
      probabilities,
      model.decision_policy
    )
  end
end
```

### Enterprise Integration Pattern

```elixir
# Production-ready drift detection with calibrated uncertainty
defmodule PrismaticDrift.CalibratedDetector do
  def detect_with_confidence(baseline_data, current_data, opts \\ []) do
    # Compute raw drift scores
    {:ok, drift_scores} = compute_drift_scores(baseline_data, current_data)

    # Apply pre-trained calibration
    {:ok, drift_probabilities} = apply_calibration(
      drift_scores,
      opts[:calibration_model]
    )

    # Make decisions with confidence intervals
    {:ok, decisions} = make_calibrated_decisions(
      drift_probabilities,
      confidence_level: opts[:confidence_level] || 0.95
    )

    {:ok, %{
      drift_probabilities: drift_probabilities,
      decisions: decisions,
      calibration_quality: assess_calibration_quality(drift_probabilities),
      decision_confidence: compute_decision_confidence(decisions)
    }}
  end
end
```

## Related Documentation

### Core Algorithm Theory
- **[Core](../core/README.md)** - Mathematical validation and linear algebra primitives
- **[Backend](../backend/README.md)** - Computational backend optimization for calibration algorithms

### Statistical Foundations
- **[Preprocessing](../preprocessing/README.md)** - Data normalization before calibration fitting
- **[Uncertainty](../uncertainty/README.md)** - Bootstrap confidence intervals for calibration parameters

### Production Applications
- **[PrismaticAlgorithms](../README.md)** - Main algorithms library overview and integration patterns

## References

### Mathematical Foundations
- **Platt, J.C.** (1999). *Probabilistic Outputs for Support Vector Machines*. Advances in Large Margin Classifiers
- **Robertson, T., Wright, F.T., Dykstra, R.L.** (1988). *Order Restricted Statistical Inference*. Wiley
- **Zadrozny, B. & Elkan, C.** (2002). *Transforming Classifier Scores into Accurate Multiclass Probability Estimates*. KDD

### Calibration Assessment
- **Brier, G.W.** (1950). *Verification of Forecasts Expressed in Terms of Probability*. Monthly Weather Review
- **Murphy, A.H.** (1973). *A New Vector Partition of the Probability Score*. Journal of Applied Meteorology
- **Hosmer, D.W. & Lemeshow, S.** (2000). *Applied Logistic Regression*, 2nd Ed. - Statistical goodness-of-fit testing

### Implementation Standards
- **Numerical Recipes** (2007). 3rd Ed. Ch 15 - Optimization methods for parameter fitting
- **IEEE 754-2019** - Floating point arithmetic standard for sigmoid computation

---

**Design Philosophy**: **Well-Calibrated Uncertainty** - Transform raw scores into reliable probability estimates with mathematical guarantees and statistical validation.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
