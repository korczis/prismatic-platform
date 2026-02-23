# Dimensionality Reduction - Mathematical Foundation and Implementation

**Advanced numerical algorithms for high-dimensional data analysis with provable guarantees**

## Overview

The reduction module implements state-of-the-art dimensionality reduction algorithms with emphasis on **numerical stability**, **mathematical rigor**, and **production readiness**. All algorithms use SVD-based approaches for maximum robustness against ill-conditioned data.

```
┌─────────────────────────────────────────────────────────────────────┐
│                    DIMENSIONALITY REDUCTION PIPELINE                │
│                                                                     │
│   High-Dim Data    Preprocessing     Algorithm       Low-Dim Data   │
│   ┌─────────────┐  ┌─────────────┐  ┌─────────────┐ ┌─────────────┐ │
│   │ X ∈ ℝ^(n×p) │─▶│ Center/Scale│─▶│ SVD → PCA   │▶│ Y ∈ ℝ^(n×k) │ │
│   │ n samples   │  │ Normalize   │  │ ICA → t-SNE │ │ k ≪ p dims  │ │
│   │ p features  │  │ Standardize │  │ UMAP → LLE  │ │ Preserved   │ │
│   └─────────────┘  └─────────────┘  └─────────────┘ └─────────────┘ │
│                                                                     │
│   ┌─────────────────────────────────────────────────────────────────┤
│   │                    THEORETICAL GUARANTEES                       │
│   ├─────────────────────────────────────────────────────────────────┤
│   │ • SVD: Best rank-k approximation (Eckart-Young theorem)         │
│   │ • PCA: Maximum variance preservation in linear subspace         │
│   │ • Numerical stability: Condition number bounded by σ₁/σₖ        │
│   │ • Reconstruction error: ‖X - X̂‖²_F = Σᵢ₌ₖ₊₁ʳ σᵢ²              │
│   └─────────────────────────────────────────────────────────────────┘
└─────────────────────────────────────────────────────────────────────┘
```

## Module Architecture

### Core Algorithms

| Module | Mathematical Foundation | Implementation | Use Cases |
|--------|------------------------|----------------|-----------|
| **`svd.ex`** | Singular Value Decomposition<br/>A = UΣV^T | LAPACK-based via Nx | Matrix analysis, rank estimation, pseudoinverse |
| **`pca.ex`** | Principal Component Analysis<br/>Y = XV (variance maximization) | SVD-based (numerically stable) | Dimensionality reduction, feature extraction |
| **`reduction.ex`** | Unified facade | High-level API | Application integration |

### Mathematical Relationships

```mermaid
graph LR
    A[Raw Data X] --> B[SVD: X = UΣV^T]
    B --> C[PCA Components: V]
    C --> D[Projection: Y = XV]

    B --> E[Rank Analysis: rank(X)]
    B --> F[Pseudoinverse: X⁺ = VΣ⁻¹U^T]

    D --> G[Inverse: X̂ = YV^T]
    G --> H[Reconstruction Error]

    subgraph "Numerical Guarantees"
        I[Condition Number]
        J[Frobenius Norm Bounds]
        K[Orthogonality Constraints]
    end
```

## SVD (Singular Value Decomposition)

### Mathematical Properties

**Decomposition**: A ∈ ℝ^(m×n) = U ∈ ℝ^(m×r) × Σ ∈ ℝ^(r×r) × V^T ∈ ℝ^(r×n)

Where r = rank(A), and:
- **U**: Left singular vectors (orthonormal columns)
- **Σ**: Singular values (σ₁ ≥ σ₂ ≥ ... ≥ σᵣ > 0)
- **V**: Right singular vectors (orthonormal columns)

**Theoretical Guarantees**:
- **Eckart-Young Theorem**: Best rank-k approximation in Frobenius/spectral norm
- **Numerical Stability**: Well-conditioned even for near-singular matrices
- **Uniqueness**: Singular values unique, vectors unique up to sign (if no ties)

### API Reference

```elixir
# Complete decomposition
{:ok, {u, s, vt}} = SVD.full_svd(matrix)

# Memory-efficient truncated SVD
{:ok, {u_k, s_k, vt_k}} = SVD.truncated(matrix, k: 10)

# Pseudoinverse via SVD (numerically stable)
{:ok, pinv} = SVD.pseudoinverse(matrix, tolerance: 1e-12)

# Numerical rank estimation
{:ok, rank} = SVD.rank(matrix, tolerance: 1e-10)
```

## PCA (Principal Component Analysis)

### Mathematical Foundation

PCA finds orthogonal directions of maximum variance in data:

**Optimization Problem**:
```
maximize: v^T Σ v  subject to: ‖v‖ = 1
```

Where Σ = (1/n) X^T X is the empirical covariance matrix.

**Solution via SVD**:
1. Center data: X_c = X - μ
2. SVD: X_c = UΣV^T
3. Principal components: columns of V
4. Explained variance: σᵢ²/(Σⱼσⱼ²)

### Geometric Interpretation

```
           PC2 ↑
               │   •
         •     │     •    Original high-dimensional data
           •   │ •      projected onto 2D subspace
         ──────┼────────→ PC1
               │   •
           •   │     •
               │

   Variance along PC1: 78.3%  (maximum possible)
   Variance along PC2: 15.2%  (maximum remaining)
   Total preserved:    93.5%
```

### API Reference

```elixir
# Fit PCA model with automatic centering
{:ok, model} = PCA.fit(data, n_components: 10, center: true, scale: false)

# Transform new data using fitted model
{:ok, projected} = PCA.transform(model, test_data)

# Combined fit + transform
{:ok, {model, projected}} = PCA.fit_transform(data, 10)

# Inverse transformation (reconstruction)
{:ok, reconstructed} = PCA.inverse_transform(model, projected)

# Quality assessment
{:ok, error} = PCA.reconstruction_error(model, validation_data)
cumulative_var = PCA.cumulative_explained_variance(model)

# Automatic component selection
{:ok, k} = PCA.optimal_components(data, variance_threshold: 0.95)
```

## Advanced Features

### Numerical Stability Analysis

| Condition | SVD Stability | PCA Behavior | Recommendation |
|-----------|---------------|--------------|----------------|
| Well-conditioned (κ < 100) | Excellent | Stable components | Standard settings |
| Moderate (100 ≤ κ < 10⁶) | Good | Robust results | Monitor condition number |
| Ill-conditioned (κ ≥ 10⁶) | Degraded | Noisy components | Regularization/truncation |
| Rank-deficient | Handles gracefully | Automatic rank detection | Use `rank/2` first |

### Performance Characteristics

```
Performance Analysis (n=samples, p=features, k=components):

SVD Complexity:
┌─────────────────────────────────────────┐
│ Time:  O(min(n,p)² × max(n,p))         │
│ Space: O(n×p + min(n,p)²)              │
│                                         │
│ Critical Points:                        │
│ • n ≈ p: Balanced, optimal performance  │
│ • n ≫ p: Tall matrix, time ∝ p²n       │
│ • n ≪ p: Wide matrix, time ∝ n²p       │
└─────────────────────────────────────────┘

PCA Operations:
┌─────────────────────────────────────────┐
│ fit/3:       O(min(n,p)² × max(n,p))   │
│ transform/2: O(n × p × k)               │
│ inverse/2:   O(n × k × p)               │
│                                         │
│ Memory Requirements:                    │
│ • Model: O(p × k + p) [components+mean]│
│ • Temp:  O(n × p) [SVD workspace]      │
└─────────────────────────────────────────┘
```

## Integration Ecosystem

### Cross-References

**Within PrismaticAlgorithms**:
- `../preprocessing/normalize.ex` - Data standardization before PCA
- `../core/validate.ex` - Input validation utilities
- `../backend/` - Computational backend (Nx/EXLA)
- `../uncertainty/` - Bootstrap confidence intervals for PCA
- `../calibration/` - Post-PCA model calibration

**Platform Integration**:
- `PrismaticCore.MonteCarlo` - Stability analysis via simulation
- `PrismaticCore.Utils.Logging` - Performance monitoring
- `PrismaticStorage` - Model persistence and caching

### Typical Workflows

#### 1. Exploratory Data Analysis
```elixir
data
|> PrismaticAlgorithms.Preprocessing.normalize(:zscore)  # Standardize
|> then(fn {:ok, norm} -> PCA.fit_transform(norm, 2) end)  # 2D projection
|> then(fn {:ok, {_, proj}} -> visualize_2d(proj) end)     # Plot
```

#### 2. ML Pipeline Preprocessing
```elixir
# Training
{:ok, pca} = PCA.fit(train_features, k_optimal)
{:ok, train_reduced} = PCA.transform(pca, train_features)
model = train_classifier(train_reduced, train_labels)

# Inference
{:ok, test_reduced} = PCA.transform(pca, test_features)  # Same PCA!
predictions = predict(model, test_reduced)
```

#### 3. Anomaly Detection
```elixir
{:ok, pca} = PCA.fit(normal_data, n_components: 10)
{:ok, test_proj} = PCA.transform(pca, test_data)
{:ok, reconstructed} = PCA.inverse_transform(pca, test_proj)

# High reconstruction error → potential anomaly
{:ok, errors} = PCA.reconstruction_error(pca, test_data)
anomalies = Nx.greater(errors, threshold)
```

## Validation and Testing

### Property-Based Testing

The module includes comprehensive property-based tests verifying:

```elixir
# Mathematical properties
property "SVD reconstruction accuracy" do
  check all(matrix <- valid_matrix()) do
    {:ok, {u, s, vt}} = SVD.full_svd(matrix)
    reconstructed = u |> Nx.multiply(s) |> Nx.dot(vt)
    assert_matrices_close(matrix, reconstructed, 1e-10)
  end
end

# PCA invariants
property "PCA explained variance sums to ≤ 1" do
  check all(data <- sample_data()) do
    {:ok, model} = PCA.fit(data, k)
    total_var = Nx.sum(model.explained_variance_ratio)
    assert Nx.to_number(total_var) <= 1.0 + 1e-10  # Allow numerical error
  end
end
```

### Benchmarking

```bash
# Performance benchmarking
mix run bench/reduction_bench.exs

# Expected results (approximate):
# SVD 1000×100:     ~10ms   (Nx) / ~3ms (EXLA)
# PCA fit 1000×100: ~12ms   (Nx) / ~4ms (EXLA)
# PCA transform:    ~0.1ms  (scales linearly)
```

## References and Further Reading

### Academic Sources
- **Golub, G.H. & Van Loan, C.F.** (2012). *Matrix Computations*, 4th Ed. - SVD algorithms and numerical aspects
- **Jolliffe, I.T.** (2002). *Principal Component Analysis*, 2nd Ed. - Comprehensive PCA theory
- **Hastie, T. et al.** (2009). *The Elements of Statistical Learning* - ML context and applications

### Implementation Notes
- Uses LAPACK via Nx for maximum numerical stability
- Supports both pure Nx and EXLA-compiled execution
- Memory-efficient implementations for large-scale data
- Comprehensive error handling with actionable messages

## Related Documentation

- **[PrismaticAlgorithms](../README.md)** - Main algorithms overview
- **[Backend](../backend/README.md)** - Computational backend architecture
- **[Core](../core/README.md)** - Validation and utility functions
- **[Preprocessing](../preprocessing/README.md)** - Data preparation utilities
- **[PrismaticCore.MonteCarlo](../../../../prismatic_core/lib/prismatic_core/monte_carlo/README.md)** - Simulation and validation

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
