# Data Preprocessing - Statistical Normalization and Feature Engineering

**Advanced statistical preprocessing algorithms with mathematical guarantees for numerical stability and information preservation**

## Abstract

The `preprocessing/` module implements **statistically principled** data preparation algorithms essential for machine learning pipeline stability. Based on **robust statistics** and **information theory**, these algorithms ensure **numerical stability**, **outlier resistance**, and **invertible transformations** while preserving the mathematical structure necessary for downstream algorithms.

```
┌─────────────────────────────────────────────────────────────────────────────┐
│                    STATISTICAL PREPROCESSING PIPELINE                       │
│                                                                             │
│   Raw Data     Normalization     Feature Engineering     ML Algorithm       │
│   ┌─────────┐  ┌──────────────┐  ┌─────────────────┐    ┌──────────────┐   │
│   │ Noisy   │─▶│ Z-Score      │─▶│ One-Hot Encode  │───▶│ PCA, SVM,    │   │
│   │ Scaled  │  │ Robust Scale │  │ Positional Enc  │    │ Neural Net   │   │
│   │ Mixed   │  │ MinMax Scale │  │ Feature Hashing │    │ Calibration  │   │
│   │ Sparse  │  │ Quantile     │  │ Polynomial      │    │ Sensitivity  │   │
│   └─────────┘  └──────────────┘  └─────────────────┘    └──────────────┘   │
│                                                                             │
│   ┌─────────────────────────────────────────────────────────────────────────┤
│   │                      MATHEMATICAL PROPERTIES                            │
│   ├─────────────────────────────────────────────────────────────────────────┤
│   │ • Statistical Consistency: E[f(X)] → E[f(Y)] under transformation      │
│   │ • Invertibility: f⁻¹(f(x)) = x (exact reconstruction possible)         │
│   │ • Outlier Robustness: Bounded influence function for robust methods    │
│   │ • Information Preservation: Mutual information I(X;f(X)) maximized     │
│   │ • Numerical Stability: Condition number κ controlled, no overflow      │
│   └─────────────────────────────────────────────────────────────────────────┘
└─────────────────────────────────────────────────────────────────────────────┘
```

## Module Architecture

### Preprocessing Domains

| Module | Statistical Foundation | Invariant Properties | Complexity |
|--------|----------------------|---------------------|------------|
| **`normalize.ex`** | Location-Scale Transformations | Mean/variance preservation | O(n) |
| **`embed.ex`** | Representation Learning | Information preservation | O(nk) |
| **`preprocess.ex`** | Facade & Composition | Pipeline invariants | Composition |

### Transformation Hierarchy

```mermaid
graph TB
    A[Raw Data] --> B[Statistical Analysis]
    B --> C[Outlier Detection]
    C --> D{Normalization Strategy}

    D -->|Gaussian Data| E[Z-Score Transform]
    D -->|Heavy Tails| F[Robust Scaling]
    D -->|Bounded Range| G[Min-Max Scaling]
    D -->|Non-Parametric| H[Quantile Transform]

    E --> I[Feature Engineering]
    F --> I
    G --> I
    H --> I

    I --> J[Categorical Encoding]
    I --> K[Positional Encoding]

    subgraph "Mathematical Guarantees"
        L[Invertibility]
        M[Numerical Stability]
        N[Information Preservation]
    end

    E --> L
    F --> M
    G --> N
```

## Statistical Normalization (`normalize.ex`)

### Mathematical Foundation

**Location-Scale Family**: All normalization methods belong to the **location-scale transformation family**:

```
Y = (X - μ) / σ
```

Where μ (location) and σ (scale) are estimated using different robust statistics depending on data characteristics.

### Core Normalization Methods

#### Z-Score Standardization

**Mathematical Definition**:
```
z_i = (x_i - x̄) / s
where x̄ = (1/n)Σx_i, s² = (1/(n-1))Σ(x_i - x̄)²
```

**Properties**:
- **Moment Preservation**: E[Z] = 0, Var[Z] = 1
- **Linear Transformation**: Preserves correlation structure
- **Gaussian Assumption**: Optimal for normally distributed data
- **Outlier Sensitivity**: High breakdown point vulnerability

**Implementation**:
```elixir
@spec zscore(Nx.t(), keyword()) :: {:ok, %{normalized: Nx.t(), stats: map()}} | {:error, String.t()}
def zscore(data, opts \\ []) do
  # Numerically stable computation using Welford's online algorithm
  # Handles edge cases: constant data, near-zero variance, infinite values
end
```

#### Robust Scaling

**Mathematical Definition**:
```
r_i = (x_i - median(X)) / MAD(X)
where MAD(X) = median(|x_i - median(X)|)
```

**Properties**:
- **High Breakdown Point**: 50% resistance to outliers
- **Median Absolute Deviation**: More robust than standard deviation
- **Non-Parametric**: No distributional assumptions
- **Bounded Influence**: Outliers have limited impact

**Theoretical Foundation**: Based on **M-estimators** and **robust statistics theory**.

#### Min-Max Scaling

**Mathematical Definition**:
```
m_i = (x_i - min(X)) / (max(X) - min(X))
```

**Properties**:
- **Range Preservation**: Maps to [0, 1] interval
- **Sparse Data Friendly**: Preserves zero values exactly
- **Extreme Sensitivity**: Highly sensitive to outliers
- **Information Preservation**: Maintains relative ordering

### Advanced Normalization Methods

#### Quantile Uniform Transform

**Mathematical Definition**: Maps data to uniform distribution via empirical CDF:
```
q_i = F_n(x_i) where F_n(x) = (1/n)Σ I(X_j ≤ x)
```

**Properties**:
- **Distribution-Free**: Works with any continuous distribution
- **Histogram Equalization**: Flattens data distribution
- **Non-Linear**: Preserves ranks but not linear relationships

```elixir
@spec quantile_uniform(Nx.t(), keyword()) :: {:ok, %{normalized: Nx.t(), quantiles: Nx.t()}} | {:error, String.t()}
def quantile_uniform(data, opts \\ []) do
  # Implementation via sorting + empirical CDF
  # Returns quantile function for inverse transformation
end
```

### Normalization API

```elixir
# Complete normalization interface
@spec normalize(Nx.t(), atom(), keyword()) :: {:ok, normalization_result()} | {:error, String.t()}
def normalize(data, method, opts \\ [])

# Method-specific functions
@spec zscore(Nx.t(), keyword()) :: {:ok, normalization_result()} | {:error, String.t()}
@spec robust_scale(Nx.t(), keyword()) :: {:ok, normalization_result()} | {:error, String.t()}
@spec min_max_scale(Nx.t(), keyword()) :: {:ok, normalization_result()} | {:error, String.t()}
@spec quantile_uniform(Nx.t(), keyword()) :: {:ok, normalization_result()} | {:error, String.t()}

# Inverse transformations (exact reconstruction)
@spec inverse_normalize(Nx.t(), atom(), map()) :: {:ok, Nx.t()} | {:error, String.t()}
```

### Normalization Comparison

| Method | Robustness | Assumptions | Preservation | Use Case |
|--------|------------|-------------|--------------|----------|
| **Z-Score** | Low | Gaussian | Linear structure | Clean, normal data |
| **Robust** | High | None | Median-based | Outlier-contaminated |
| **Min-Max** | Very Low | Bounded | Range/order | Neural networks |
| **Quantile** | High | Continuous | Rank-based | Non-parametric ML |

## Feature Engineering (`embed.ex`)

### Mathematical Foundation

**Representation Learning**: Transforms discrete/sequential data into continuous vector spaces while preserving relevant mathematical structure.

### Categorical Encoding Methods

#### One-Hot Encoding

**Mathematical Definition**: Embedding discrete labels into orthonormal basis:
```
e_i = [0, ..., 0, 1, 0, ..., 0]  (1 at position i)
where dim(e_i) = |vocabulary|
```

**Properties**:
- **Orthogonality**: ⟨e_i, e_j⟩ = δ_ij (Kronecker delta)
- **Sparse Representation**: Exactly one non-zero element
- **Information Preservation**: Bijective mapping for finite vocabularies
- **Distance Preservation**: d(c_i, c_j) = √2 for all i ≠ j

```elixir
@spec one_hot_encode(Nx.t(), keyword()) :: {:ok, %{encoded: Nx.t(), vocabulary: list()}} | {:error, String.t()}
def one_hot_encode(labels, opts \\ []) do
  # Handles unknown categories, missing values, large vocabularies
  # Returns vocabulary mapping for consistent encoding/decoding
end
```

#### Positional Encoding (Transformer-Style)

**Mathematical Definition**: Sinusoidal embeddings for sequence positions:
```
PE(pos, 2i) = sin(pos / 10000^(2i/d_model))
PE(pos, 2i+1) = cos(pos / 10000^(2i/d_model))
```

**Properties**:
- **Deterministic**: No learned parameters
- **Relative Position**: PE(pos+k) is linear function of PE(pos)
- **Bounded**: All values in [-1, 1]
- **Unique**: Different positions have different encodings

```elixir
@spec positional_encoding(pos_integer(), pos_integer(), keyword()) :: {:ok, Nx.t()} | {:error, String.t()}
def positional_encoding(sequence_length, d_model, opts \\ []) do
  # Generates sinusoidal position encodings
  # Supports custom frequency base, different wavelengths
end
```

### Advanced Embedding Techniques

#### Feature Hashing (Hashing Trick)

**Mathematical Definition**: Maps high-dimensional sparse features to fixed-size dense space:
```
h(f_i) = (hash(f_i) mod m, sign(hash(f_i + salt)))
```

**Properties**:
- **Memory Efficient**: O(m) space regardless of vocabulary size
- **Fast**: O(1) encoding time per feature
- **Collision Handling**: Hash collisions handled via sign function
- **Approximate**: Lossy compression with controlled error

### Statistical Analysis Integration

```elixir
# Comprehensive preprocessing pipeline
@spec full_pipeline(Nx.t(), keyword()) :: {:ok, pipeline_result()} | {:error, String.t()}
def full_pipeline(data, opts \\ []) do
  with {:ok, analyzed} <- statistical_analysis(data, opts),
       {:ok, cleaned} <- outlier_treatment(analyzed, opts),
       {:ok, normalized} <- auto_normalize(cleaned, opts),
       {:ok, encoded} <- auto_encode(normalized, opts) do
    {:ok, %{
      processed: encoded,
      pipeline_stats: build_stats(analyzed, cleaned, normalized, encoded),
      inverse_transform: build_inverse_pipeline()
    }}
  end
end
```

## Performance Characteristics

### Computational Complexity Analysis

```
Normalization Operations (n = data size):
┌─────────────────────────────────────────────────────┐
│ Method          │ Time      │ Space   │ Passes      │
│─────────────────┼───────────┼─────────┼─────────────│
│ Z-Score         │ O(n)      │ O(1)    │ 2 (μ, σ²)  │
│ Robust Scale    │ O(n log n)│ O(n)    │ 2 (median) │
│ Min-Max         │ O(n)      │ O(1)    │ 1 (scan)   │
│ Quantile Uniform│ O(n log n)│ O(n)    │ 1 (sort)   │
└─────────────────────────────────────────────────────┘

Encoding Operations (n = samples, k = categories/dims):
┌─────────────────────────────────────────────────────┐
│ Method          │ Time      │ Space   │ Properties  │
│─────────────────┼───────────┼─────────┼─────────────│
│ One-Hot         │ O(n)      │ O(nk)   │ Exact       │
│ Positional      │ O(nk)     │ O(nk)   │ Deterministic│
│ Feature Hash    │ O(n)      │ O(nm)   │ Approximate │
└─────────────────────────────────────────────────────┘
```

### Memory Optimization

```elixir
# Streaming processing for large datasets
@spec normalize_streaming(Enumerable.t(), atom(), keyword()) :: Enumerable.t()
def normalize_streaming(data_stream, method, opts \\ []) do
  data_stream
  |> Stream.chunk_every(opts[:batch_size] || 1000)
  |> Stream.transform(
    fn -> initialize_streaming_stats(method) end,
    &process_batch/2,
    &finalize_streaming_stats/1
  )
end
```

## Quality Assurance

### Property-Based Testing

```elixir
# Mathematical invariant testing
property "zscore normalization preserves correlation structure" do
  check all(data <- matrix_data()) do
    {:ok, %{normalized: norm_data}} = Normalize.zscore(data)

    original_corr = correlation_matrix(data)
    normalized_corr = correlation_matrix(norm_data)

    # Correlation should be preserved exactly
    assert_matrices_close(original_corr, normalized_corr, 1.0e-12)
  end
end

property "normalization is invertible" do
  check all({data, method} <- {valid_data(), normalization_method()}) do
    {:ok, %{normalized: norm, stats: stats}} = Normalize.normalize(data, method)
    {:ok, reconstructed} = Normalize.inverse_normalize(norm, method, stats)

    # Perfect reconstruction within numerical precision
    assert_tensors_close(data, reconstructed, 1.0e-10)
  end
end

property "robust scaling has bounded influence function" do
  check all(data <- data_with_outliers()) do
    {:ok, %{normalized: clean}} = Normalize.robust_scale(remove_outliers(data))
    {:ok, %{normalized: contaminated}} = Normalize.robust_scale(data)

    # Bounded influence: outliers have limited impact
    influence = statistical_distance(clean, contaminated)
    assert influence < theoretical_breakdown_point(0.5)
  end
end
```

### Numerical Stability Tests

```elixir
# Edge case handling
test "handles constant data gracefully" do
  constant_data = Nx.broadcast(5.0, {1000, 10})

  {:ok, result} = Normalize.zscore(constant_data)
  assert Nx.all(Nx.is_finite(result.normalized))
  assert result.normalized |> Nx.mean() |> Nx.to_number() == 0.0
end

test "preserves sparsity in min-max scaling" do
  sparse_data = create_sparse_tensor(density: 0.1)

  {:ok, result} = Normalize.min_max_scale(sparse_data)

  # Zero values should remain exactly zero
  original_zeros = count_zeros(sparse_data)
  normalized_zeros = count_zeros(result.normalized)
  assert original_zeros == normalized_zeros
end
```

## Integration Patterns

### ML Pipeline Integration

```elixir
defmodule MLPipeline.Preprocessing do
  alias PrismaticAlgorithms.Preprocessing

  def prepare_features(raw_data, config) do
    with {:ok, analyzed} <- analyze_data_characteristics(raw_data),
         {:ok, method} <- select_normalization_method(analyzed, config),
         {:ok, processed} <- Preprocessing.normalize(raw_data, method),
         {:ok, encoded} <- encode_categorical_features(processed, config) do

      {:ok, %{
        features: encoded.normalized,
        preprocessing_pipeline: %{
          normalization: {method, processed.stats},
          encoding: encoded.encoders
        }
      }}
    end
  end
end
```

### Real-World Usage Patterns

#### Scientific Data Processing

```elixir
# Sensor data with measurement noise and outliers
sensor_data
|> Preprocessing.robust_scale()  # Resistant to sensor failures
|> then(fn {:ok, result} ->
    PrismaticAlgorithms.Reduction.pca_reduce(result.normalized, 10)
end)
```

#### NLP Feature Preparation

```elixir
# Text features with high-dimensional categorical data
text_features
|> Preprocessing.feature_hash(hash_size: 10000)  # Dimensionality control
|> Preprocessing.positional_encoding(max_length: 512)  # Sequence info
```

## Related Documentation

- **[Core](../core/README.md)** - Mathematical utilities and validation
- **[Reduction](../reduction/README.md)** - Dimensionality reduction requiring normalized data
- **[Calibration](../calibration/README.md)** - Probability calibration with preprocessed features
- **[PrismaticCore.MonteCarlo](../../../../prismatic_core/lib/prismatic_core/monte_carlo/README.md)** - Statistical simulation

## References

### Statistical Theory
- **Huber, P.J. & Ronchetti, E.M.** (2009). *Robust Statistics*, 2nd Ed. - M-estimators and breakdown points
- **Maronna, R.A. et al.** (2019). *Robust Statistics: Theory and Methods* - Modern robust methods
- **Rousseeuw, P.J. & Leroy, A.M.** (2003). *Robust Regression and Outlier Detection* - Practical robust statistics

### Information Theory
- **Cover, T.M. & Thomas, J.A.** (2006). *Elements of Information Theory*, 2nd Ed. - Information preservation principles
- **MacKay, D.J.C.** (2003). *Information Theory, Inference and Learning Algorithms* - ML theory foundations

### Implementation Standards
- **Gentle, J.E.** (2017). *Matrix Algebra: Theory, Computations and Applications in Statistics* - Numerical methods
- **Golub, G.H. & Van Loan, C.F.** (2012). *Matrix Computations*, 4th Ed. - Computational linear algebra

---

**Design Philosophy**: **Statistical Rigor** - All transformations based on mathematical theory with provable properties and explicit trade-offs.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
