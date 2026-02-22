# ARCHITECTURE.md - Prismatic Algorithms

**Version**: 1.0.0
**Last Updated**: 2025-01-27
**Status**: Production Reference Document

---

## Table of Contents

1. [System Design Overview](#system-design-overview)
2. [4-Layer Architecture](#4-layer-architecture)
3. [Domain Interaction Patterns](#domain-interaction-patterns)
4. [Backend Selection Strategy](#backend-selection-strategy)
5. [Integration Patterns](#integration-patterns)
6. [Algorithm Composition Guidelines](#algorithm-composition-guidelines)
7. [Performance Optimization](#performance-optimization)
8. [Mathematical Foundations](#mathematical-foundations)
9. [Data Flow Diagrams](#data-flow-diagrams)
10. [Error Handling Architecture](#error-handling-architecture)

---

## System Design Overview

`prismatic_algorithms` implements a **pure functional algorithm library** following lambda-calculus principles. The architecture enforces strict separation between computational backends, core utilities, domain algorithms, and integration interfaces.

### Design Philosophy

| Principle | Implementation |
|-----------|----------------|
| **Referential Transparency** | Same inputs always produce same outputs |
| **No Side Effects** | No I/O, no database, no network calls |
| **Explicit State** | All state passed explicitly, no globals |
| **Backend Agnostic** | Algorithms work with any supported backend |
| **Fail-Fast Validation** | All inputs validated at entry points |
| **Mathematical Rigor** | Algorithms backed by formal theory |

### Architectural Constraints

```
+----------------------------------------------------------+
|                    FORBIDDEN OPERATIONS                   |
+----------------------------------------------------------+
| - File I/O (File.read/write)                             |
| - Network calls (HTTP, TCP)                               |
| - Database access (Ecto, Repo)                           |
| - Process spawning (GenServer, Task)                     |
| - Global state (Application.get_env in core)             |
| - Implicit randomness (:rand.uniform)                    |
| - Side-effecting telemetry                               |
+----------------------------------------------------------+
```

---

## 4-Layer Architecture

```
+============================================================+
|                    LAYER 4: INTEGRATION                     |
|  PrismaticAlgorithms (Facade Module)                       |
|  - Convenience delegations                                  |
|  - Backend management API                                   |
|  - Public entry points                                      |
+============================================================+
                              |
                              v
+============================================================+
|                    LAYER 3: DOMAIN                          |
|  Preprocessing | Reduction | Calibration | Uncertainty     |
|  Sensitivity | Counterfactual | Integrity | Aggregation    |
|  Drift | Attribution                                        |
|  - Algorithm implementations                                |
|  - Domain-specific logic                                    |
|  - Input validation                                         |
+============================================================+
                              |
                              v
+============================================================+
|                    LAYER 2: CORE                            |
|  Core.Validate | Core.Vector | Core.Matrix                 |
|  - Input validation utilities                               |
|  - Mathematical primitives                                  |
|  - Tensor operations                                        |
+============================================================+
                              |
                              v
+============================================================+
|                    LAYER 1: BACKEND                         |
|  Backend.Behaviour | Backend.NxOnly | Backend.EXLA         |
|  - Computational substrate                                  |
|  - JIT compilation                                          |
|  - Hardware abstraction                                     |
+============================================================+
```

### Layer Responsibilities

#### Layer 1: Backend (Computational Substrate)

**Purpose**: Abstract computational hardware and provide consistent tensor operations.

**Components**:
- `Backend.Behaviour` - Contract definition for all backends
- `Backend.NxOnly` - Pure Nx implementation (portable, no dependencies)
- `Backend.EXLA` - EXLA JIT compilation (high performance)

**Key Operations**:
```elixir
@callback tensor(Nx.Container.t()) :: Nx.t()
@callback matmul(Nx.t(), Nx.t()) :: Nx.t()
@callback svd(Nx.t()) :: {Nx.t(), Nx.t(), Nx.t()}
@callback compile() :: :ok
```

**State Management**:
```elixir
# Backend state stored in persistent_term for O(1) access
:persistent_term.put(PrismaticAlgorithms.Backend, :nx_only | :exla)
```

#### Layer 2: Core (Foundational Utilities)

**Purpose**: Provide validated mathematical primitives shared across domains.

**Components**:
- `Core.Validate` - Comprehensive input validation
- `Core.Vector` - Vector operations (dot product, norm, normalize)
- `Core.Matrix` - Matrix operations (determinant, inverse, eigenvalues)

**Validation Contract**:
```elixir
# All validation functions return tagged tuples
@spec tensor(term()) :: {:ok, Nx.t()} | {:error, String.t()}
@spec tensor_finite(Nx.t()) :: {:ok, Nx.t()} | {:error, String.t()}
@spec tensor_shape(Nx.t(), list()) :: {:ok, Nx.t()} | {:error, String.t()}
@spec tensor_rank(Nx.t(), pos_integer()) :: {:ok, Nx.t()} | {:error, String.t()}
@spec tensor_range(Nx.t(), number(), number()) :: {:ok, Nx.t()} | {:error, String.t()}
```

#### Layer 3: Domain (Algorithm Implementation)

**Purpose**: Implement domain-specific algorithms with mathematical rigor.

**Domains**:

| Domain | Purpose | Key Algorithms |
|--------|---------|----------------|
| **Preprocessing** | Data preparation | Z-score, Robust, MinMax normalization |
| **Reduction** | Dimensionality reduction | SVD, PCA, Truncated SVD |
| **Calibration** | Probability adjustment | Platt scaling, Isotonic regression |
| **Uncertainty** | Confidence estimation | Bootstrap, MC Dropout, Intervals |
| **Sensitivity** | Feature importance | Finite differences, Gradients |
| **Counterfactual** | What-if analysis | Constrained optimization |
| **Integrity** | Decision stability | Threshold stability, Margin analysis |
| **Aggregation** | Multi-criteria | Pareto filtering, Veto rules |
| **Drift** | Distribution monitoring | PSI, KL divergence, JS divergence |
| **Attribution** | Feature contribution | Leave-one-out, Additive attribution |

#### Layer 4: Integration (Public Interface)

**Purpose**: Provide clean, discoverable API for consumers.

**Features**:
- Convenience delegations to domain modules
- Backend selection API
- Compilation management
- Documentation entry point

---

## Domain Interaction Patterns

### Standard Pipeline: Preprocessing -> Reduction -> Calibration

```
Raw Data                    Normalized Data              Reduced Data
   |                             |                            |
   v                             v                            v
+--------+    normalize     +----------+    pca_reduce    +----------+
| Input  | --------------> | Centered | ----------------> | PC Space |
| [m,n]  |    :zscore      | [m,n]    |    n_comp=k      | [m,k]    |
+--------+                 +----------+                   +----------+
                                                              |
                                                              v
                                                     +----------------+
                                                     | Model Scores   |
                                                     | [m]            |
                                                     +----------------+
                                                              |
                                                              v
                                                     +----------------+
                                                     | platt_scaling  |
                                                     +----------------+
                                                              |
                                                              v
                                                     +----------------+
                                                     | Calibrated     |
                                                     | Probabilities  |
                                                     +----------------+
```

### Implementation Pattern

```elixir
defmodule MyApp.Pipeline do
  alias PrismaticAlgorithms.{Preprocessing, Reduction, Calibration}

  @spec run(Nx.t(), Nx.t()) :: {:ok, map()} | {:error, String.t()}
  def run(features, labels) do
    with {:ok, normalized} <- Preprocessing.normalize(features, :zscore),
         {:ok, pca_result} <- Reduction.pca_reduce(normalized, 10),
         {:ok, calibrated} <- Calibration.platt_scaling(
           compute_scores(pca_result.transformed),
           labels
         ) do
      {:ok, %{
        pca_model: pca_result,
        calibration: calibrated
      }}
    end
  end
end
```

### Cross-Domain Data Flow

```
+---------------+     +---------------+     +---------------+
| Preprocessing |     |   Reduction   |     |  Calibration  |
+---------------+     +---------------+     +---------------+
       |                     |                     |
       | {:ok, normalized}   | {:ok, %{            | {:ok, %{
       | Nx.t()              |   transformed,      |   a, b,
       |                     |   components,       |   calibrated_probs
       |                     |   explained_var}}   | }}
       v                     v                     v
+---------------+     +---------------+     +---------------+
|  Uncertainty  |     |  Sensitivity  |     |    Drift      |
+---------------+     +---------------+     +---------------+
       |                     |                     |
       | {:ok, %{            | {:ok, gradients}}   | {:ok, %{
       |   variance,         | Nx.t()              |   psi,
       |   epistemic,        |                     |   interpretation
       |   aleatoric}}       |                     | }}
       v                     v                     v
```

---

## Backend Selection Strategy

### Decision Matrix

| Scenario | Recommended Backend | Rationale |
|----------|---------------------|-----------|
| Development/Testing | `:nx_only` | No dependencies, faster startup |
| Single large computation | `:nx_only` | EXLA compilation overhead > benefit |
| Repeated computations | `:exla` | JIT amortizes over iterations |
| Production batch processing | `:exla` | Significant speedup (2-10x) |
| GPU available | `:exla` | Hardware acceleration |
| Memory constrained | `:nx_only` | Lower memory footprint |
| CI/CD pipelines | `:nx_only` | Reproducibility, no native deps |

### Performance Characteristics

```
Operation: 1000x1000 Matrix Multiplication

+----------+----------------+----------------+
| Backend  | First Call     | Subsequent     |
+----------+----------------+----------------+
| nx_only  | ~50ms          | ~50ms          |
| exla     | ~200ms (JIT)   | ~5ms           |
+----------+----------------+----------------+

Breakeven point: ~4 iterations for EXLA
```

### Runtime Backend Switching

```elixir
# Set backend for session
PrismaticAlgorithms.set_backend(:exla)

# Pre-compile critical functions
PrismaticAlgorithms.compile()

# Execute algorithms (uses configured backend)
{:ok, result} = PrismaticAlgorithms.pca_reduce(data, 10)

# Query current backend
backend = PrismaticAlgorithms.get_backend()  # => :exla
```

### Backend Fallback Strategy

The EXLA backend implements automatic fallback:

```elixir
# In Backend.EXLA
def svd(matrix) do
  if exla_available?() do
    compiled_svd().(matrix)  # JIT-compiled path
  else
    Nx.LinAlg.svd(matrix)    # Pure Nx fallback
  end
end

defp exla_available? do
  Code.ensure_loaded?(EXLA) and Code.ensure_loaded?(EXLA.Backend)
end
```

---

## Integration Patterns

### Pattern 1: Direct Domain Usage

Best for: Single algorithm calls, research, prototyping.

```elixir
# Direct module access
alias PrismaticAlgorithms.Calibration

{:ok, result} = Calibration.platt_scaling(scores, labels,
  max_iterations: 200,
  tolerance: 1.0e-8
)

calibrated_probs = result.calibrated_probs
```

### Pattern 2: Facade Delegation

Best for: Simple workflows, discovery.

```elixir
# Via main module
alias PrismaticAlgorithms

{:ok, normalized} = PrismaticAlgorithms.normalize(data, :zscore)
{:ok, psi_result} = PrismaticAlgorithms.population_stability_index(expected, observed)
```

### Pattern 3: Adapter Pattern (Recommended for Production)

Best for: Complex workflows, multi-step pipelines.

```elixir
defmodule MyApp.MLAdapter do
  @moduledoc """
  Application-specific adapter for prismatic_algorithms.
  """

  alias PrismaticAlgorithms.{Preprocessing, Reduction, Calibration, Uncertainty}

  defstruct [:pca_model, :calibration_params, :preprocessing_stats]

  @type t :: %__MODULE__{}

  @spec fit(Nx.t(), Nx.t(), keyword()) :: {:ok, t()} | {:error, String.t()}
  def fit(features, labels, opts \\ []) do
    n_components = Keyword.get(opts, :n_components, 10)
    norm_method = Keyword.get(opts, :normalize, :zscore)

    with {:ok, normalized} <- Preprocessing.normalize(features, norm_method),
         {:ok, pca_result} <- Reduction.pca_reduce(normalized, n_components),
         scores = compute_model_scores(pca_result.transformed, labels),
         {:ok, calibration} <- Calibration.platt_scaling(scores, labels) do
      {:ok, %__MODULE__{
        pca_model: pca_result,
        calibration_params: %{a: calibration.a, b: calibration.b},
        preprocessing_stats: extract_stats(normalized)
      }}
    end
  end

  @spec predict(t(), Nx.t()) :: {:ok, Nx.t()} | {:error, String.t()}
  def predict(%__MODULE__{} = model, features) do
    with {:ok, normalized} <- apply_preprocessing(features, model.preprocessing_stats),
         {:ok, reduced} <- Reduction.pca_transform(normalized, model.pca_model.components),
         scores = compute_model_scores(reduced, nil),
         {:ok, probs} <- Calibration.apply_platt_scaling(
           scores,
           model.calibration_params.a,
           model.calibration_params.b
         ) do
      {:ok, probs}
    end
  end
end
```

### Pattern 4: Streaming/Batch Pattern

Best for: Large datasets, memory efficiency.

```elixir
defmodule MyApp.BatchProcessor do
  @batch_size 1000

  def process_large_dataset(data_stream) do
    data_stream
    |> Stream.chunk_every(@batch_size)
    |> Stream.map(&process_batch/1)
    |> Enum.reduce({:ok, []}, &merge_results/2)
  end

  defp process_batch(batch) do
    with {:ok, tensor} <- to_tensor(batch),
         {:ok, normalized} <- PrismaticAlgorithms.normalize(tensor, :zscore) do
      {:ok, normalized}
    end
  end
end
```

### Anti-Patterns to Avoid

```elixir
# WRONG: Mixing backends mid-computation
PrismaticAlgorithms.set_backend(:nx_only)
{:ok, step1} = PrismaticAlgorithms.normalize(data, :zscore)
PrismaticAlgorithms.set_backend(:exla)  # Backend switch mid-pipeline!
{:ok, step2} = PrismaticAlgorithms.pca_reduce(step1, 10)

# CORRECT: Set backend once at initialization
PrismaticAlgorithms.set_backend(:exla)
PrismaticAlgorithms.compile()
# ... then use consistently
```

---

## Algorithm Composition Guidelines

### Composition Rules

1. **Validate at Entry**: All public functions validate inputs
2. **Pass Results Explicitly**: No hidden state between calls
3. **Preserve Statistics**: Return transformation parameters for inverse ops
4. **Chain with `with`**: Use Elixir's `with` for clean pipelines

### Standard Composition Template

```elixir
def compose_pipeline(input, opts \\ []) do
  with {:ok, validated} <- validate_input(input),
       {:ok, step1_result} <- step1(validated, opts),
       {:ok, step2_result} <- step2(step1_result.data, opts),
       {:ok, step3_result} <- step3(step2_result.data, opts) do
    {:ok, %{
      final_output: step3_result.data,
      intermediate: %{
        step1: step1_result,
        step2: step2_result
      }
    }}
  end
end
```

### Reversibility Patterns

Many algorithms support inverse operations:

```elixir
# PCA: fit -> transform -> inverse_transform
{:ok, model} = PCA.fit(data, 10)
{:ok, reduced} = PCA.transform(model, data)
{:ok, reconstructed} = PCA.inverse_transform(model, reduced)

# Reconstruction error indicates information loss
{:ok, mse} = PCA.reconstruction_error(model, data)
```

### Model Struct Pattern

Domain modules use structs to encapsulate fitted parameters:

```elixir
defmodule PrismaticAlgorithms.Reduction.PCA do
  defstruct [
    :components,           # Principal component vectors
    :mean,                 # Data mean (for centering)
    :explained_variance_ratio,
    :singular_values,
    :n_components
  ]

  @type t :: %__MODULE__{...}

  @spec fit(Nx.t(), pos_integer(), keyword()) :: {:ok, t()} | {:error, String.t()}
  @spec transform(t(), Nx.t()) :: {:ok, Nx.t()} | {:error, String.t()}
  @spec inverse_transform(t(), Nx.t()) :: {:ok, Nx.t()} | {:error, String.t()}
end
```

---

## Performance Optimization

### Memory Management Strategies

#### 1. Avoid Intermediate Allocations

```elixir
# INEFFICIENT: Creates many intermediate tensors
def inefficient(data) do
  step1 = Nx.subtract(data, Nx.mean(data, axes: [0]))
  step2 = Nx.divide(step1, Nx.standard_deviation(data, axes: [0]))
  step3 = Nx.dot(step2, weights)
  step3
end

# EFFICIENT: Fuse operations where possible
def efficient(data) do
  mean = Nx.mean(data, axes: [0], keep_axes: true)
  std = Nx.standard_deviation(data, axes: [0], keep_axes: true)
  std_safe = Nx.select(Nx.equal(std, 0), Nx.broadcast(1.0, Nx.shape(std)), std)

  data
  |> Nx.subtract(mean)
  |> Nx.divide(std_safe)
  |> Nx.dot(weights)
end
```

#### 2. Batch Processing for Large Datasets

```elixir
defmodule BatchNormalization do
  @doc """
  Normalize large dataset in batches to control memory usage.
  """
  def batch_normalize(data, batch_size \\ 1000) do
    {n_samples, n_features} = Nx.shape(data)

    # First pass: compute global statistics
    {sum, sum_sq, count} =
      stream_batches(data, batch_size)
      |> Enum.reduce({zeros(n_features), zeros(n_features), 0}, &accumulate_stats/2)

    mean = Nx.divide(sum, count)
    variance = Nx.subtract(Nx.divide(sum_sq, count), Nx.pow(mean, 2))
    std = Nx.sqrt(variance)

    # Second pass: apply normalization
    stream_batches(data, batch_size)
    |> Enum.map(fn batch ->
      Nx.divide(Nx.subtract(batch, mean), std)
    end)
    |> Nx.concatenate()
  end
end
```

#### 3. Lazy Evaluation with defn

```elixir
defmodule OptimizedOps do
  import Nx.Defn

  # Compiled function - operations fused by EXLA
  defn normalized_dot(data, weights) do
    mean = Nx.mean(data, axes: [0], keep_axes: true)
    std = Nx.standard_deviation(data, axes: [0], keep_axes: true)
    centered = data - mean
    scaled = centered / Nx.max(std, 1.0e-10)
    Nx.dot(scaled, weights)
  end
end
```

### Computational Complexity Reference

| Algorithm | Time Complexity | Space Complexity |
|-----------|-----------------|------------------|
| Z-score normalization | O(n*m) | O(m) |
| MinMax normalization | O(n*m) | O(m) |
| SVD (full) | O(min(n,m)^2 * max(n,m)) | O(n*m) |
| PCA fit | O(min(n,m)^2 * max(n,m)) | O(n*m + m^2) |
| PCA transform | O(n*m*k) | O(n*k) |
| Platt scaling | O(n*I) | O(1) |
| Isotonic regression | O(n log n) | O(n) |
| Bootstrap variance | O(B*n) | O(B) |
| PSI computation | O(b) | O(b) |
| KL divergence | O(b) | O(1) |

Where: n=samples, m=features, k=components, b=bins, I=iterations, B=bootstrap samples

### Profiling Integration

```elixir
defmodule AlgorithmProfiler do
  def profile_algorithm(algorithm_fn, input, name) do
    {time_us, result} = :timer.tc(fn -> algorithm_fn.(input) end)

    memory_before = :erlang.memory(:total)
    _result2 = algorithm_fn.(input)
    memory_after = :erlang.memory(:total)

    IO.puts("#{name}: #{time_us / 1000}ms, ~#{(memory_after - memory_before) / 1024}KB")

    result
  end
end
```

---

## Mathematical Foundations

### Preprocessing Domain

#### Z-Score Normalization
Transform data to zero mean and unit variance:
```
z = (x - mu) / sigma
```
where mu = mean(x), sigma = std(x)

**Properties**: Preserves relative distances, sensitive to outliers.

#### Robust Scaling
Use median and MAD for outlier resistance:
```
z = (x - median) / MAD
MAD = median(|x - median|) * 1.4826
```

**Properties**: Robust to outliers, preserves median.

### Reduction Domain

#### Singular Value Decomposition (SVD)
Factor matrix A into orthogonal components:
```
A = U * S * V^T
```
where U, V are orthonormal, S is diagonal with singular values.

**Properties**: Rank-revealing, numerically stable, unique up to sign.

#### Principal Component Analysis (PCA)
Find orthogonal directions of maximum variance:
```
Cov(X) = V * Lambda * V^T
PC_k = X_centered * v_k
```

**Implementation**: Uses SVD for numerical stability (avoids explicit covariance).

### Calibration Domain

#### Platt Scaling
Logistic regression on model outputs:
```
P(y=1|x) = 1 / (1 + exp(A*f(x) + B))
```

Optimized via Newton-Raphson with L2 regularization.

**Properties**: Monotonic, bounded [0,1], handles extreme scores.

#### Isotonic Regression
Pool Adjacent Violators Algorithm (PAVA):
```
Minimize: sum((y_i - f(x_i))^2)
Subject to: f(x_1) <= f(x_2) <= ... <= f(x_n)
```

**Properties**: Non-parametric, order-preserving, optimal L2 fit.

### Drift Domain

#### Population Stability Index (PSI)
Measure distribution shift:
```
PSI = sum((O_i - E_i) * ln(O_i / E_i))
```

Equivalent to sum of forward and reverse KL divergences.

**Interpretation**:
- PSI < 0.1: No significant drift
- 0.1 <= PSI < 0.25: Moderate drift
- PSI >= 0.25: Significant drift

#### Kullback-Leibler Divergence
Information-theoretic distance:
```
KL(P||Q) = sum(P_i * ln(P_i / Q_i))
```

**Properties**: Non-negative, asymmetric, unbounded above.

#### Jensen-Shannon Divergence
Symmetric, bounded version:
```
JS(P||Q) = 0.5 * KL(P||M) + 0.5 * KL(Q||M)
M = 0.5 * (P + Q)
```

**Properties**: Symmetric, bounded [0, ln(2)], sqrt(JS) is a metric.

### Uncertainty Domain

#### Bootstrap Variance Estimation
Resample with replacement to estimate variance:
```
Var_boot(theta) = (1/(B-1)) * sum((theta_b - theta_mean)^2)
```

**Properties**: Non-parametric, consistent, requires i.i.d. assumption.

#### Epistemic/Aleatoric Decomposition
```
Total Variance = Epistemic + Aleatoric
Epistemic = Var[E[Y|X, theta]]  (model uncertainty)
Aleatoric = E[Var[Y|X, theta]]  (data noise)
```

---

## Data Flow Diagrams

### Complete ML Pipeline Flow

```
                    +------------------+
                    |   Raw Features   |
                    |   [n_samples,    |
                    |    n_features]   |
                    +--------+---------+
                             |
                             v
              +-----------------------------+
              |        PREPROCESSING        |
              +-----------------------------+
              | 1. Validate tensor          |
              | 2. Check finite values      |
              | 3. Normalize (zscore/robust)|
              | 4. Return stats for inverse |
              +-------------+---------------+
                            |
                            v
              +-----------------------------+
              |         REDUCTION           |
              +-----------------------------+
              | 1. Center data (optional)   |
              | 2. SVD decomposition        |
              | 3. Select top k components  |
              | 4. Project to PC space      |
              +-------------+---------------+
                            |
                            v
              +-----------------------------+
              |       MODEL SCORING         |
              +-----------------------------+
              | (External model - not in    |
              |  prismatic_algorithms)      |
              +-------------+---------------+
                            |
                            v
              +-----------------------------+
              |        CALIBRATION          |
              +-----------------------------+
              | 1. Fit Platt/Isotonic       |
              | 2. Validate probability     |
              | 3. Return calibrated probs  |
              +-------------+---------------+
                            |
                            v
              +-----------------------------+
              |        UNCERTAINTY          |
              +-----------------------------+
              | 1. Bootstrap sampling       |
              | 2. Variance estimation      |
              | 3. Confidence intervals     |
              +-------------+---------------+
                            |
                            v
                    +------------------+
                    | Final Decision   |
                    | with Confidence  |
                    +------------------+
```

### Production Monitoring Flow

```
                    +------------------+
                    | Reference Data   |
                    | (Training Dist)  |
                    +--------+---------+
                             |
                             | bin_data()
                             v
                    +------------------+
                    | Reference Bins   |
                    | [n_bins]         |
                    +--------+---------+
                             |
          +------------------+------------------+
          |                                     |
          v                                     v
+------------------+                  +------------------+
| Production Data  |                  | Rolling Windows  |
| (Live Stream)    |                  | (Time Series)    |
+--------+---------+                  +--------+---------+
         |                                     |
         | bin_data()                          | rolling_psi()
         v                                     v
+------------------+                  +------------------+
| Observed Bins    |                  | PSI Time Series  |
| [n_bins]         |                  | + Drift Points   |
+--------+---------+                  | + Trend Analysis |
         |                            +------------------+
         | population_stability_index()
         v
+------------------+
| Drift Detection  |
| {psi, interp,    |
|  bin_contrib}    |
+------------------+
         |
         v
+------------------+
| Alert Decision   |
| psi >= threshold |
+------------------+
```

---

## Error Handling Architecture

### Error Propagation Pattern

All public functions return tagged tuples:

```elixir
@type result(t) :: {:ok, t} | {:error, String.t()}
```

### Error Categories

| Category | Pattern | Example |
|----------|---------|---------|
| **Validation Error** | Input fails checks | "Expected rank 2, got 1" |
| **Shape Error** | Dimension mismatch | "Scores and labels must have same length" |
| **Value Error** | Invalid values | "Tensor contains non-finite values" |
| **Range Error** | Out of bounds | "n_components must be <= min(m,n)" |
| **Computation Error** | Algorithm failure | "SVD computation failed: ..." |

### Error Handling Best Practices

```elixir
# Consumer code pattern
case PrismaticAlgorithms.pca_reduce(data, n_components) do
  {:ok, result} ->
    process_success(result)

  {:error, reason} when is_binary(reason) ->
    Logger.warning("PCA failed: #{reason}")
    fallback_strategy(data)
end

# Pipeline error propagation
def pipeline(data) do
  with {:ok, step1} <- step1(data),
       {:ok, step2} <- step2(step1),
       {:ok, step3} <- step3(step2) do
    {:ok, step3}
  else
    {:error, reason} = error ->
      Logger.error("Pipeline failed at step: #{reason}")
      error
  end
end
```

### Validation Chain Pattern

Used internally for comprehensive input checking:

```elixir
def some_algorithm(input, opts \\ []) do
  with {:ok, input} <- Validate.tensor(input),
       {:ok, input} <- Validate.tensor_rank(input, 2),
       {:ok, input} <- Validate.tensor_finite(input),
       {:ok, param} <- Validate.positive_integer(Keyword.get(opts, :param, 10)) do
    try do
      result = compute(input, param)
      {:ok, result}
    rescue
      e -> {:error, "Computation failed: #{Exception.message(e)}"}
    end
  end
end
```

---

## Appendix: Module Reference

### Public API Surface

| Module | Public Functions |
|--------|------------------|
| `PrismaticAlgorithms` | `set_backend/1`, `get_backend/0`, `compile/0`, + delegations |
| `Preprocessing` | `normalize/2`, `normalize/3` |
| `Reduction` | `svd_truncated/2`, `pca_reduce/2-3`, `pca_transform/2-3` |
| `Reduction.PCA` | `fit/2-3`, `transform/2`, `fit_transform/2-3`, `inverse_transform/2` |
| `Calibration` | `platt_scaling/2-3`, `isotonic_regression/2-3`, `expected_calibration_error/2-3` |
| `Uncertainty` | `bootstrap_variance/1-2`, `uncertainty_decomposition/1-3` |
| `Drift` | `population_stability_index/2-3`, `kl_divergence/2-3`, `js_divergence/2-3` |
| `Attribution` | `leave_one_out_attribution/2`, `additive_attribution/2` |

### Configuration Options Reference

| Option | Default | Applicable Modules |
|--------|---------|-------------------|
| `:axis` | 0 | Preprocessing |
| `:center` | true | Reduction.PCA |
| `:scale` | false | Reduction.PCA |
| `:max_iterations` | 100 | Calibration |
| `:tolerance` | 1e-6 | Calibration |
| `:regularization` | 1e-6 | Calibration |
| `:n_bootstrap` | 1000 | Uncertainty |
| `:confidence_level` | 0.95 | Uncertainty |
| `:seed` | 42 | Uncertainty |
| `:epsilon` | 1e-10 | Drift |

---

**Document Version**: 1.0.0
**Maintainer**: Platform Architecture Team
**Compliance**: [No Mercy No Doubts Doctrine](../../.aiad/doctrine/no-mercy-no-doubts.doctrine.md)

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
