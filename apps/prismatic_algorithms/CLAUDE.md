# CLAUDE.md - Prismatic Algorithms

| **Field** | **Value** |
|-----------|-----------|
| **Version** | 0.1.0 |
| **Status** | Production Ready |
| **Domain** | Pure Functional Decision Algorithms |
| **Architecture** | Lambda-Calculus-Style, Deterministic |
| **Quality Level** | Zero Compromise |

---

## Quick Navigation

| Level | Document | Description |
|-------|----------|-------------|
| **Platform** | [CLAUDE.md](../../CLAUDE.md) | Main platform documentation |
| **Agents** | [AGENTS.md](../../AGENTS.md) | Platform agent ecosystem |
| **Knowledge** | [KNOWLEDGE_INDEX.md](../../.claude/KNOWLEDGE_INDEX.md) | Documentation cross-reference |

### App Documentation Hierarchy

| Document | Purpose | Depth |
|----------|---------|-------|
| **[README.md](./README.md)** | User-facing overview and integration | Surface |
| **[CLAUDE.md](./CLAUDE.md)** | Development guide (this file) | Deep |
| **[ARCHITECTURE.md](./ARCHITECTURE.md)** | System design and principles | Deep |
| **[CHANGELOG.md](../../CHANGELOG.md)** | Version history and migration | Reference |
| **[docs/](./docs/)** | Detailed domain documentation | Hierarchical |

---

## Overview

`prismatic_algorithms` provides a comprehensive library of **pure functional decision algorithms** designed with lambda-calculus principles. Every algorithm is deterministic, referentially transparent, and free from side effects.

### Purpose & Constraints

- **🎯 Pure Functions**: Input → Output, deterministic, no side effects
- **🚫 No Database**: No Ecto, Repo, or persistent storage
- **🚫 No Phoenix**: No web dependencies or framework coupling
- **🚫 No I/O**: No File.read/write, network calls, or telemetry
- **🚫 No Global State**: All configuration explicit, no Application.get_env in core
- **✅ Explicit Randomness**: RNG seed/state passed explicitly when needed

---

## Architecture

### Directory Structure

```
apps/prismatic_algorithms/
├── lib/
│   ├── prismatic_algorithms.ex                    # Main facade
│   └── prismatic_algorithms/
│       ├── backend/                               # Computational backends
│       │   ├── behaviour.ex                       # Backend contract
│       │   ├── nx_only.ex                        # Pure Nx implementation
│       │   └── exla.ex                           # EXLA JIT compilation
│       ├── core/                                  # Foundational utilities
│       │   ├── validate.ex                       # Input validation
│       │   ├── vector.ex                         # Vector operations
│       │   └── matrix.ex                         # Matrix operations
│       ├── preprocessing/                         # Data preprocessing
│       │   ├── normalize.ex                      # Normalization methods
│       │   └── embed.ex                          # Embedding utilities
│       ├── reduction/                             # Dimensionality reduction
│       │   ├── svd.ex                            # SVD algorithms
│       │   └── pca.ex                            # Principal Component Analysis
│       ├── calibration/                          # Probability calibration
│       │   ├── platt.ex                          # Platt scaling
│       │   ├── isotonic.ex                      # Isotonic regression
│       │   └── metrics.ex                        # Calibration metrics
│       ├── uncertainty/                          # Uncertainty quantification
│       │   ├── bootstrap.ex                      # Bootstrap methods
│       │   └── decomposition.ex                  # Uncertainty decomposition
│       ├── sensitivity/                          # Sensitivity analysis
│       │   └── local.ex                          # Local sensitivity
│       ├── counterfactual/                       # Counterfactual generation
│       │   ├── constrained.ex                    # Constrained optimization
│       │   └── plausibility.ex                   # Plausibility checking
│       ├── integrity/                            # Decision stability
│       │   ├── threshold_stability.ex            # Threshold analysis
│       │   └── margin.ex                         # Margin-based metrics
│       ├── aggregation/                          # Multi-criteria aggregation
│       │   ├── pareto.ex                         # Pareto dominance
│       │   ├── veto.ex                           # Veto rules
│       │   └── nonlinear.ex                      # Advanced aggregation
│       ├── drift/                                # Distribution drift
│       │   ├── psi.ex                            # Population Stability Index
│       │   ├── kl.ex                             # KL divergence
│       │   └── decay.ex                          # Time decay weighting
│       └── attribution/                          # Feature attribution
│           ├── leave_one_out.ex                  # Ablation methods
│           └── additive.ex                       # Additive attribution
├── test/
│   ├── property/                                 # Property-based tests
│   ├── unit/                                     # Unit tests
│   ├── integration/                              # Integration tests
│   └── benchmarks/                               # Performance tests
├── docs/                                         # Detailed documentation
│   ├── theory/                                   # Mathematical foundations
│   ├── performance/                              # Optimization guides
│   └── examples/                                 # Complete examples
└── mix.exs                                       # Project configuration
```

### Module Hierarchy & Relationships

```mermaid
graph TD
    A[PrismaticAlgorithms] --> B[Backend Management]
    A --> C[Core Utilities]
    A --> D[Algorithm Domains]

    B --> B1[Behaviour]
    B --> B2[NxOnly]
    B --> B3[EXLA]

    C --> C1[Validate]
    C --> C2[Vector]
    C --> C3[Matrix]

    D --> D1[Preprocessing]
    D --> D2[Reduction]
    D --> D3[Calibration]
    D --> D4[Uncertainty]
    D --> D5[Sensitivity]
    D --> D6[Counterfactual]
    D --> D7[Integrity]
    D --> D8[Aggregation]
    D --> D9[Drift]
    D --> D10[Attribution]
```

---

## Algorithm Domain Details

### 📊 Preprocessing Domain

| Module | Key Functions | Mathematical Properties |
|--------|---------------|------------------------|
| **Normalize** | `zscore/3`, `robust/3`, `minmax/3` | Idempotent, invertible |
| **Embed** | `one_hot/1`, `positional_encoding/3` | Deterministic, dimension-preserving |

**Design Principles**:
- Statistics computed explicitly and returned for inverse transformations
- Robust scaling uses median/MAD approximations (numerically stable)
- All normalizations handle zero-variance gracefully

### 🔄 Reduction Domain

| Module | Key Functions | Mathematical Properties |
|--------|---------------|------------------------|
| **SVD** | `full_svd/1`, `truncated/2`, `pseudoinverse/2` | Rank-revealing, numerically stable |
| **PCA** | `fit/3`, `transform/2`, `explained_variance/1` | Preserves variance ordering |

**Design Principles**:
- SVD used for numerical stability over covariance matrices
- Explained variance ratios always sum to ≤ 1.0
- Inverse transforms mathematically exact within precision

### 🎯 Calibration Domain

| Module | Key Functions | Mathematical Properties |
|--------|---------------|------------------------|
| **Platt** | `fit/3`, `predict/2`, `log_likelihood/3` | Logistic, monotonic |
| **Isotonic** | `fit/3`, `apply/3` | Monotonic, order-preserving |
| **Metrics** | `expected_calibration_error/3` | Bounded [0,1] |

**Design Principles**:
- Newton-Raphson optimization with adaptive learning rates
- Pool Adjacent Violators algorithm for isotonic regression
- Numerical stability for extreme scores (±∞ handling)

### 🔮 Uncertainty Domain

| Module | Key Functions | Mathematical Properties |
|--------|---------------|------------------------|
| **Bootstrap** | `variance_estimation/3`, `confidence_intervals/4` | Unbiased, consistent |
| **Decomposition** | `epistemic_aleatoric_split/3` | Variance decomposition |

**Design Principles**:
- Stratified bootstrap sampling preserves label distributions
- Confidence intervals use percentile method
- Variance decomposition mathematically principled

---

## Implementation Standards

### 🔧 Function Design Pattern

All public functions follow this pattern:

```elixir
@spec function_name(Nx.t(), keyword()) :: {:ok, result_type()} | {:error, String.t()}
def function_name(input, opts \\ []) do
  with {:ok, input} <- Validate.tensor(input),
       {:ok, input} <- Validate.tensor_finite(input),
       # Additional validations...
       {:ok, param} <- extract_and_validate_option(opts, :param) do
    try do
      result = core_computation(input, param)
      {:ok, result}
    rescue
      e -> {:error, "Function failed: #{Exception.message(e)}"}
    end
  end
end
```

### 📋 Validation Requirements

1. **Input Validation**: Every public function validates all inputs
2. **Shape Checking**: Tensor dimensions verified against expectations
3. **Finite Values**: NaN/Infinity detection and rejection
4. **Range Validation**: Values within expected mathematical ranges
5. **Type Safety**: Comprehensive typespecs for all public APIs

### 🎲 Randomness Handling

```elixir
# CORRECT: Explicit RNG state
def bootstrap_variance(data, opts) do
  seed = Keyword.get(opts, :seed, 42)
  rng_key = Nx.Random.key(seed)
  # ... use rng_key explicitly
end

# INCORRECT: Hidden randomness
def bootstrap_variance(data, opts) do
  # :rand.uniform() -- FORBIDDEN
end
```

### ⚡ Performance Optimization

```elixir
# Backend-aware computation
def matrix_multiply(a, b) do
  case Backend.get() do
    :exla -> compiled_multiply().(a, b)
    :nx_only -> Nx.dot(a, b)
  end
end

defp compiled_multiply do
  fn a, b -> Nx.dot(a, b) end
  |> Nx.Defn.compile(compiler: EXLA)
end
```

---

## Testing Strategy

### 🧪 Test Categories

| Test Type | Coverage Target | Purpose |
|-----------|-----------------|---------|
| **Unit Tests** | 100% | Function correctness |
| **Property Tests** | Critical invariants | Mathematical properties |
| **Integration Tests** | Cross-module | Algorithm composition |
| **Benchmark Tests** | Performance | Regression detection |

### 🎯 Property Testing Examples

```elixir
# Mathematical invariant
property "SVD reconstruction accuracy" do
  check all(
    m <- integer(3..10),
    n <- integer(3..10),
    seed <- integer(0..1000)
  ) do
    matrix = TestHelpers.random_tensor({m, n}, seed: seed)
    {:ok, {u, s, vt}} = PrismaticAlgorithms.Reduction.SVD.full_svd(matrix)

    # Reconstruct matrix
    s_diag = Nx.new_axis(s, -1) |> Nx.broadcast({Nx.axis_size(s, 0), 1})
    reconstructed = u |> Nx.multiply(s_diag) |> Nx.dot(vt)

    # Should match original within numerical precision
    TestHelpers.assert_tensors_close(matrix, reconstructed, 1.0e-10)
  end
end
```

### 📊 Benchmark Structure

```elixir
def benchmark_domain(domain) do
  Benchee.run(
    %{
      "small" => fn -> run_algorithm(small_data()) end,
      "medium" => fn -> run_algorithm(medium_data()) end,
      "large" => fn -> run_algorithm(large_data()) end
    },
    warmup: 2,
    time: 10,
    memory_time: 2,
    formatters: [
      Benchee.Formatters.HTML,
      Benchee.Formatters.Console
    ]
  )
end
```

---

## Quality Assurance

### 🔍 Static Analysis

```bash
# Zero warnings compilation
mix compile --warnings-as-errors --force

# Strict linting with custom rules
mix credo --strict --config-file .credo_algorithms.exs

# Comprehensive dialyzer analysis
mix dialyzer --halt-exit-status
```

### 🎯 Quality Gates

| Gate | Requirement | Tool |
|------|------------|------|
| **Compilation** | Zero warnings | `mix compile` |
| **Linting** | Zero violations | `mix credo --strict` |
| **Static Analysis** | Zero type errors | `mix dialyzer` |
| **Unit Tests** | 100% pass, 95%+ coverage | `mix test --cover` |
| **Property Tests** | 100% pass | `mix test --only property` |
| **Performance** | No regressions > 10% | Custom benchmarks |

### 📋 Code Review Checklist

- [ ] All functions have comprehensive typespecs
- [ ] Input validation covers all edge cases
- [ ] Error messages provide actionable information
- [ ] Property tests verify mathematical invariants
- [ ] Documentation includes examples and complexity notes
- [ ] Performance characteristics documented
- [ ] No side effects or global state access
- [ ] RNG usage is explicit with seed parameters

---

## Integration Patterns

### 🔌 Adapter Pattern (Recommended)

Create domain-specific adapters in client applications:

```elixir
defmodule MyApp.MLPipeline do
  alias PrismaticAlgorithms

  def preprocess_features(data, config) do
    with {:ok, normalized} <- PrismaticAlgorithms.normalize(data, config.norm_method),
         {:ok, {pca_model, reduced}} <- PrismaticAlgorithms.pca_reduce(normalized, config.n_components) do
      {:ok, %{data: reduced, pca_model: pca_model}}
    end
  end

  def calibrate_predictions(scores, labels, config) do
    method = Map.get(config, :calibration_method, :platt)
    PrismaticAlgorithms.Calibration.fit_and_predict(scores, labels, method)
  end
end
```

### 📦 Direct Usage

For research or prototyping:

```elixir
# Direct facade usage
{:ok, normalized} = PrismaticAlgorithms.normalize(data, :zscore)
{:ok, {u, s, vt}} = PrismaticAlgorithms.svd_truncated(matrix, 10)
{:ok, ece} = PrismaticAlgorithms.expected_calibration_error(y_true, y_prob)
```

---

## Performance Tuning

### ⚡ EXLA Backend Setup

```elixir
# In application startup
PrismaticAlgorithms.set_backend(:exla)
PrismaticAlgorithms.compile()

# For specific high-performance operations
defp optimize_for_production do
  # Pre-compile critical paths
  PrismaticAlgorithms.Backend.EXLA.compile()

  # Warm up with representative data
  warm_up_data = generate_typical_input()
  PrismaticAlgorithms.pca_reduce(warm_up_data, 10)
end
```

### 📊 Memory Management

```elixir
# For large datasets, use streaming patterns
def process_large_dataset(data_stream) do
  data_stream
  |> Stream.chunk_every(1000)  # Process in batches
  |> Stream.map(&PrismaticAlgorithms.normalize(&1, :zscore))
  |> Enum.reduce({:ok, []}, &accumulate_results/2)
end
```

---

## Debugging & Troubleshooting

### 🐛 Common Issues

| Issue | Symptoms | Solution |
|-------|----------|----------|
| **Non-finite values** | `{:error, "non-finite"}` | Check for NaN/Inf in input data |
| **Singular matrices** | SVD/PCA failures | Add regularization or check rank |
| **Memory overflow** | EXLA compilation issues | Reduce batch size or use pure Nx |
| **Numerical instability** | Extreme calibration parameters | Check score distribution and scaling |

### 🔧 Debugging Tools

```elixir
# Enable detailed validation
PrismaticAlgorithms.Core.Validate.tensor_debug(suspicious_tensor)

# Inspect intermediate results
{:ok, {pca_model, _}} = PrismaticAlgorithms.Reduction.PCA.fit(data, 10)
explained_variance = PrismaticAlgorithms.Reduction.PCA.cumulative_explained_variance(pca_model)
```

---

## Documentation Hierarchy

| Level | Pattern | Example |
|-------|---------|---------|
| **Module** | `@moduledoc` + overview | Function groups and mathematical context |
| **Function** | `@doc` + `@spec` | Purpose, parameters, return values, examples |
| **Domain** | `docs/domain/` | Mathematical theory and algorithm details |
| **Example** | `docs/examples/` | Complete usage scenarios |

### 📚 Documentation Standards

```elixir
@doc """
Compute Principal Component Analysis with explained variance tracking.

## Parameters

- `data` - Input matrix [n_samples, n_features]
- `n_components` - Number of components to retain (1 to min(n_samples, n_features))
- `opts` - Options:
  - `:center` - Center data before PCA (default: true)
  - `:scale` - Scale to unit variance (default: false)

## Returns

`{:ok, {%PCA{}, transformed_data}}` or `{:error, reason}`

## Examples

    data = Nx.tensor([[1, 2], [3, 4], [5, 6]])
    {:ok, {model, transformed}} = PrismaticAlgorithms.Reduction.PCA.fit_transform(data, 2)

## Mathematical Details

Uses SVD decomposition for numerical stability. Explained variance is computed as
the ratio of eigenvalues to total variance.

## Complexity

- Time: O(min(m,n)²⋅max(m,n)) where data is m×n
- Space: O(m⋅n + min(m,n)²)

"""
@spec fit_transform(Nx.t(), pos_integer(), keyword()) ::
        {:ok, {PCA.t(), Nx.t()}} | {:error, String.t()}
def fit_transform(data, n_components, opts \\ [])
```

---

## Dependencies

### Internal Dependencies

```elixir
# NONE - No internal umbrella dependencies
```

### External Dependencies

```elixir
{:nx, "~> 0.8"},                    # Core numerical computing
{:exla, "~> 0.8", optional: true}, # JIT compilation (optional)
{:stream_data, "~> 1.0", only: [:dev, :test]}, # Property testing
{:benchee, "~> 1.0", only: [:dev, :test]}      # Performance testing
```

---

## Configuration

### Environment Configuration

```elixir
# config/config.exs (boundary only - no runtime config in core algorithms)
config :prismatic_algorithms,
  default_backend: :nx_only,
  compile_on_startup: false,
  benchmark_enabled: Mix.env() == :dev
```

### Runtime Configuration

```elixir
# All configuration explicit at call site
opts = [
  backend: :exla,
  seed: 42,
  max_iterations: 100,
  tolerance: 1.0e-6
]

PrismaticAlgorithms.some_algorithm(data, opts)
```

---

## Related Documentation

| Document | Focus | Audience |
|----------|-------|----------|
| **[README.md](./README.md)** | User guide and integration | ML engineers, data scientists |
| **[ARCHITECTURE.md](./ARCHITECTURE.md)** | System design | System architects, senior developers |
| **[Performance Guide](./docs/performance/)** | Optimization | Performance engineers |
| **[Theory Guide](./docs/theory/)** | Mathematical foundations | Researchers, algorithm developers |

---

**Compliance**: [No Mercy No Doubts](../../.aiad/doctrine/no-mercy-no-doubts.doctrine.md)
**Quality Level**: Production Ready, Zero Shortcuts
**Philosophy**: Pure Functions, Complete Testing, Mathematical Rigor

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
