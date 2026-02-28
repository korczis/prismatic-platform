# Core Foundational Utilities - Mathematical Data Integrity Layer

**Mathematical foundation for production-grade algorithm implementations with provable correctness guarantees**

## Abstract

The `core/` module provides the mathematical foundation layer for all algorithm domains in PrismaticAlgorithms. Following **category theory** and **type theory** principles, it ensures **total correctness** through comprehensive input validation, **numerical stability** analysis, and **linear algebra** primitives with formal guarantees.

```
┌─────────────────────────────────────────────────────────────────────────────┐
│                        CORE MATHEMATICAL FOUNDATION                         │
│                                                                             │
│   Input Data     Validation Layer    Mathematical Core    Algorithm Domain  │
│   ┌───────────┐  ┌──────────────┐   ┌──────────────┐    ┌──────────────┐   │
│   │ Raw Data  │─▶│ Type Safety  │──▶│ Linear Alg   │───▶│ PCA, SVD,    │   │
│   │ Lists     │  │ Shape Check  │   │ Vector Ops   │    │ Calibration  │   │
│   │ Numbers   │  │ Finite Check │   │ Matrix Ops   │    │ Uncertainty  │   │
│   │ Tensors   │  │ Range Valid  │   │ Norms, Dots  │    │ Sensitivity  │   │
│   └───────────┘  └──────────────┘   └──────────────┘    └──────────────┘   │
│                                                                             │
│   ┌─────────────────────────────────────────────────────────────────────────┤
│   │                     MATHEMATICAL GUARANTEES                             │
│   ├─────────────────────────────────────────────────────────────────────────┤
│   │ • Type Safety:     All operations preserve tensor types and shapes      │
│   │ • Numerical Stability: IEEE 754 compliance, NaN/Inf detection          │
│   │ • Memory Safety:   No buffer overflows, bounds checking                 │
│   │ • Determinism:     Same inputs → identical outputs (referential transp.)│
│   │ • Error Handling:  Total functions via {:ok, result} | {:error, reason} │
│   └─────────────────────────────────────────────────────────────────────────┘
└─────────────────────────────────────────────────────────────────────────────┘
```

## Module Architecture

### Core Components

| Module | Mathematical Domain | Implementation | Theoretical Foundation |
|--------|-------------------|----------------|----------------------|
| **`validate.ex`** | Type Theory, Set Theory | Input validation with monadic composition | Category theory functors |
| **`vector.ex`** | Linear Algebra, Metric Spaces | Vector operations in ℝⁿ | Normed vector spaces |
| **`matrix.ex`** | Linear Algebra, Group Theory | Matrix operations in ℝᵐˣⁿ | Linear transformations |

### Mathematical Relationships

```mermaid
graph TB
    A[Raw Input] --> B[validate.ex]
    B --> C{Type & Shape Valid?}
    C -->|Yes| D[vector.ex / matrix.ex]
    C -->|No| E[Error with Details]

    D --> F[Linear Operations]
    F --> G[Algorithm Domain]

    subgraph "Mathematical Properties"
        H[Associativity]
        I[Distributivity]
        J[Numerical Stability]
        K[Error Bounds]
    end

    F --> H
    F --> I
    F --> J
    F --> K
```

## Validation Layer (`validate.ex`)

### Theoretical Foundation

**Type Safety**: Based on **dependent type theory**, ensuring that operations are only performed on mathematically valid inputs.

**Monadic Composition**: All validation functions return `{:ok, result} | {:error, reason}`, enabling **composable validation chains** via Elixir's `with` construct.

### Mathematical Properties

| Validation | Mathematical Property | Implementation |
|------------|---------------------|----------------|
| **`tensor/1`** | Type functor: T → Tensor(T) | Nx type system integration |
| **`tensor_finite/1`** | ∀x ∈ T: x ∉ {NaN, ±∞} | IEEE 754 finite number check |
| **`tensor_shape/2`** | Shape(T) = (d₁, d₂, ..., dₙ) | Dimensional analysis |
| **`tensor_rank/2`** | rank(T) = n | Tensor dimensionality verification |
| **`in_range/3`** | ∀x ∈ T: a ≤ x ≤ b | Interval membership |

### Validation Composition Pattern

```elixir
# Monadic validation chain with mathematical guarantees
@spec validate_for_pca(any()) :: {:ok, Nx.t()} | {:error, String.t()}
def validate_for_pca(input) do
  with {:ok, tensor} <- Validate.tensor(input),
       {:ok, tensor} <- Validate.tensor_finite(tensor),
       {:ok, tensor} <- Validate.tensor_rank(tensor, 2),
       {:ok, tensor} <- Validate.matrix_dimensions_compatible(tensor) do
    {:ok, tensor}
  else
    {:error, reason} -> {:error, "PCA validation failed: #{reason}"}
  end
end
```

### Complete Validation API

```elixir
# Type and Structure Validation
@spec tensor(any()) :: {:ok, Nx.t()} | {:error, String.t()}
@spec tensor_finite(Nx.t()) :: {:ok, Nx.t()} | {:error, String.t()}
@spec tensor_shape(Nx.t(), tuple()) :: {:ok, Nx.t()} | {:error, String.t()}
@spec tensor_rank(Nx.t(), non_neg_integer()) :: {:ok, Nx.t()} | {:error, String.t()}

# Numerical Range Validation
@spec in_range(Nx.t(), number(), number()) :: {:ok, Nx.t()} | {:error, String.t()}
@spec positive(Nx.t()) :: {:ok, Nx.t()} | {:error, String.t()}
@spec non_negative(Nx.t()) :: {:ok, Nx.t()} | {:error, String.t()}
@spec unit_interval(Nx.t()) :: {:ok, Nx.t()} | {:error, String.t()}

# Matrix-Specific Validation
@spec square_matrix(Nx.t()) :: {:ok, Nx.t()} | {:error, String.t()}
@spec symmetric_matrix(Nx.t()) :: {:ok, Nx.t()} | {:error, String.t()}
@spec positive_definite(Nx.t()) :: {:ok, Nx.t()} | {:error, String.t()}
```

## Vector Operations (`vector.ex`)

### Mathematical Foundation

**Vector Space**: Operations in **finite-dimensional real vector space** ℝⁿ with standard inner product.

**Metric Space Properties**: All distance and norm computations satisfy:
- **Non-negativity**: ‖x‖ ≥ 0, with ‖x‖ = 0 iff x = 0
- **Triangle inequality**: ‖x + y‖ ≤ ‖x‖ + ‖y‖
- **Homogeneity**: ‖αx‖ = |α|‖x‖

### Core Operations

| Operation | Mathematical Definition | Complexity | Numerical Stability |
|-----------|----------------------|------------|-------------------|
| **Dot Product** | ⟨x,y⟩ = Σᵢ xᵢyᵢ | O(n) | Kahan summation for accuracy |
| **L₂ Norm** | ‖x‖₂ = √(Σᵢ xᵢ²) | O(n) | Overflow-safe via scaling |
| **L₁ Norm** | ‖x‖₁ = Σᵢ \|xᵢ\| | O(n) | Direct summation |
| **L∞ Norm** | ‖x‖∞ = maxᵢ \|xᵢ\| | O(n) | Maximum absolute value |
| **Euclidean Distance** | d(x,y) = ‖x-y‖₂ | O(n) | Numerically stable subtraction |

### Advanced Vector Operations

```elixir
# Inner product with custom weights
@spec weighted_dot(Nx.t(), Nx.t(), Nx.t()) :: {:ok, float()} | {:error, String.t()}
def weighted_dot(x, y, weights) do
  # ⟨x,y⟩_w = Σᵢ wᵢxᵢyᵢ
end

# Vector projection: proj_u(v) = (⟨v,u⟩/⟨u,u⟩)u
@spec project(Nx.t(), Nx.t()) :: {:ok, Nx.t()} | {:error, String.t()}
def project(vector, onto) do
  # Mathematical: proj_onto(vector) = (vector·onto/‖onto‖²) * onto
end

# Gram-Schmidt orthogonalization
@spec gram_schmidt(list(Nx.t())) :: {:ok, list(Nx.t())} | {:error, String.t()}
def gram_schmidt(vectors) do
  # Produces orthonormal basis from linearly independent vectors
end
```

## Matrix Operations (`matrix.ex`)

### Mathematical Foundation

**Linear Transformation Space**: Operations in the space of **linear transformations** ℝᵐ → ℝⁿ, represented as matrices in ℝᵐˣⁿ.

**Numerical Linear Algebra**: All implementations follow **Golub & Van Loan** numerical stability principles with condition number monitoring.

### Core Matrix Operations

| Operation | Mathematical Definition | Complexity | Stability Notes |
|-----------|----------------------|------------|----------------|
| **Matrix Multiply** | (AB)ᵢⱼ = Σₖ Aᵢₖ Bₖⱼ | O(mnp) | BLAS-optimized via Nx |
| **Transpose** | (Aᵀ)ᵢⱼ = Aⱼᵢ | O(mn) | Memory-efficient |
| **Trace** | tr(A) = Σᵢ Aᵢᵢ | O(min(m,n)) | Numerical summation |
| **Determinant** | det(A) via LU | O(n³) | Partial pivoting |
| **Matrix Inverse** | A⁻¹ via SVD | O(n³) | Numerically stable |

### Advanced Matrix Analysis

```elixir
# Condition number analysis
@spec condition_number(Nx.t(), atom()) :: {:ok, float()} | {:error, String.t()}
def condition_number(matrix, norm_type \\ :frobenius) do
  # κ(A) = ‖A‖ * ‖A⁻¹‖ - measures numerical stability
end

# Matrix rank estimation via SVD
@spec numerical_rank(Nx.t(), float()) :: {:ok, non_neg_integer()} | {:error, String.t()}
def numerical_rank(matrix, tolerance \\ 1.0e-12) do
  # rank(A) = |{σᵢ : σᵢ > tolerance}| where σᵢ are singular values
end

# Frobenius norm (optimal for general matrices)
@spec frobenius_norm(Nx.t()) :: {:ok, float()} | {:error, String.t()}
def frobenius_norm(matrix) do
  # ‖A‖_F = √(Σᵢⱼ |Aᵢⱼ|²) = √(tr(A*A))
end
```

## Performance Characteristics

### Computational Complexity

```
Vector Operations Complexity Analysis:
┌─────────────────────────────────────────────┐
│ Operation          │ Time    │ Space        │
│────────────────────┼─────────┼──────────────│
│ dot(x,y)           │ O(n)    │ O(1)        │
│ norm_l2(x)         │ O(n)    │ O(1)        │
│ distance(x,y)      │ O(n)    │ O(1)        │
│ project(v,u)       │ O(n)    │ O(n)        │
│ gram_schmidt([v])  │ O(kn²)  │ O(kn) k=len │
└─────────────────────────────────────────────┘

Matrix Operations Complexity Analysis:
┌─────────────────────────────────────────────┐
│ Operation          │ Time      │ Space      │
│────────────────────┼───────────┼────────────│
│ multiply(A,B)      │ O(mnp)    │ O(mp)     │
│ transpose(A)       │ O(mn)     │ O(mn)     │
│ determinant(A)     │ O(n³)     │ O(n²)     │
│ inverse(A)         │ O(n³)     │ O(n²)     │
│ condition_num(A)   │ O(min(m,n)²max(m,n)) │
└─────────────────────────────────────────────┘
```

### Numerical Stability Guidelines

| Condition | Stability Level | Recommended Action |
|-----------|----------------|-------------------|
| **κ(A) < 100** | Excellent | Standard algorithms |
| **100 ≤ κ(A) < 10⁶** | Good | Monitor condition number |
| **κ(A) ≥ 10⁶** | Poor | Use regularization/SVD |
| **Rank Deficient** | Critical | SVD with truncation |

## Integration Patterns

### Algorithm Domain Integration

```elixir
# Typical usage in PCA implementation
defmodule PrismaticAlgorithms.Reduction.PCA do
  alias PrismaticAlgorithms.Core.{Validate, Matrix, Vector}

  def fit(data, n_components, opts \\ []) do
    with {:ok, data} <- Validate.tensor(data),
         {:ok, data} <- Validate.tensor_finite(data),
         {:ok, data} <- Validate.tensor_rank(data, 2),
         {:ok, centered} <- center_data(data),
         {:ok, cov_matrix} <- Matrix.covariance(centered),
         {:ok, {eigenvals, eigenvecs}} <- Matrix.eigendecomposition(cov_matrix) do

      # PCA-specific logic using validated, stable components
      {:ok, build_pca_model(eigenvals, eigenvecs, n_components)}
    end
  end
end
```

### Error Handling Philosophy

**Total Functions**: Every public function returns `{:ok, result} | {:error, reason}` - **no exceptions** in mathematical computation.

**Actionable Error Messages**: Error strings provide specific mathematical context:

```elixir
{:error, "Matrix not square: got shape {3, 4}, expected {n, n} for inverse computation"}
{:error, "Non-finite values detected: 3 NaN, 1 +Inf at positions [(1,2), (3,1), ...]"}
{:error, "Rank deficient matrix: rank=2, required rank≥3 for stable inversion"}
```

## Testing and Verification

### Property-Based Testing

```elixir
# Mathematical property verification
property "dot product is commutative" do
  check all({x, y} <- {vector(), vector()}) do
    {:ok, xy} = Vector.dot(x, y)
    {:ok, yx} = Vector.dot(y, x)
    assert_float_close(xy, yx, 1.0e-12)
  end
end

property "matrix multiplication associativity" do
  check all({a, b, c} <- {matrix(), matrix(), matrix()}) do
    {:ok, ab_c} = a |> Matrix.multiply(b) |> Matrix.multiply(c)
    {:ok, a_bc} = b |> Matrix.multiply(c) |> (fn bc -> Matrix.multiply(a, bc) end).()
    assert_matrices_close(ab_c, a_bc, 1.0e-10)
  end
end
```

### Benchmarking

```bash
# Performance validation
mix run bench/core_bench.exs

# Expected performance (approximate):
# dot_product_1000:     ~0.01ms  (BLAS-optimized)
# matrix_multiply_100:  ~0.5ms   (EXLA-compiled)
# condition_number:     ~2ms     (SVD-based)
```

## Related Documentation

- **[PrismaticAlgorithms](../README.md)** - Main algorithms library overview
- **[Backend](../backend/README.md)** - Computational backend (Nx/EXLA) architecture
- **[Reduction](../reduction/README.md)** - SVD/PCA algorithms using these primitives
- **[Calibration](../calibration/README.md)** - Probability calibration with numerical stability

## References

### Mathematical Foundations
- **Golub, G.H. & Van Loan, C.F.** (2012). *Matrix Computations*, 4th Ed. - Numerical linear algebra standards
- **Horn, R.A. & Johnson, C.R.** (2012). *Matrix Analysis*, 2nd Ed. - Theoretical foundations
- **Trefethen, L.N. & Bau III, D.** (1997). *Numerical Linear Algebra* - Computational methods

### Implementation Standards
- **IEEE 754-2008** - Floating point arithmetic standard
- **BLAS/LAPACK** - Basic Linear Algebra Subprograms reference

---

**Design Philosophy**: **Zero Compromise** - Mathematical correctness, numerical stability, and total error handling without performance sacrifice.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
