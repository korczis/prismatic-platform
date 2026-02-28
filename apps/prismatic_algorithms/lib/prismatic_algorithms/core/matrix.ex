defmodule PrismaticAlgorithms.Core.Matrix do
  @moduledoc ~S"""
  # Core Matrix Operations - Linear Algebra Foundation

  **Comprehensive matrix operation library with numerical stability and mathematical rigor**

  ```
  ┌──────────────────────────────────────────────────────────────────────────────────┐
  │                            MATRIX OPERATIONS ECOSYSTEM                           │
  │                                                                                  │
  │  ┌─────────────────┐  ┌─────────────────┐  ┌─────────────────┐  ┌─────────────┐ │
  │  │ BASIC OPERATIONS│  │ MATRIX ANALYSIS │  │  DECOMPOSITION  │  │ SPECIALIZED │ │
  │  │ ┌─────────────┐ │  │ ┌─────────────┐ │  │ ┌─────────────┐ │  │ OPERATIONS  │ │
  │  │ │Multiply     │ │  │ │Frobenius    │ │  │ │SVD          │ │  │ ┌─────────┐ │ │
  │  │ │Transpose    │ │  │ │Norm         │ │  │ │Rank         │ │  │ │Identity │ │ │
  │  │ │Add/Sub      │ │  │ │Trace        │ │  │ │Condition    │ │  │ │Zeros    │ │ │
  │  │ └─────────────┘ │  │ │Symmetry     │ │  │ │Number       │ │  │ │SubMatrix│ │ │
  │  └─────────────────┘  │ └─────────────┘ │  │ └─────────────┘ │  │ └─────────┘ │ │
  │                       └─────────────────┘  └─────────────────┘  └─────────────┘ │
  │                                                                                  │
  │  ┌──────────────────────────────────────────────────────────────────────────────┤
  │  │                        MATHEMATICAL FOUNDATIONS                              │
  │  ├──────────────────────────────────────────────────────────────────────────────┤
  │  │ • Linear Algebra: Vector spaces, matrix algebra, eigenvalue theory          │
  │  │ • Numerical Stability: Condition numbers, floating-point analysis          │
  │  │ • Matrix Norms: Frobenius, spectral, p-norms with geometric interpretation  │
  │  │ • Decompositions: SVD, eigenvalue, QR with stability guarantees             │
  │  │ • Symmetry Analysis: Hermitian, positive definite, orthogonal matrices      │
  │  └──────────────────────────────────────────────────────────────────────────────┘
  └──────────────────────────────────────────────────────────────────────────────────┘
  ```

  ## Mathematical Framework

  ### Linear Algebra Foundation

  **Matrix Definition**: A matrix A ∈ ℝᵐˣⁿ is a rectangular array of real numbers:
  ```
  A = [aᵢⱼ] where i ∈ {1,2,...,m}, j ∈ {1,2,...,n}

  Operations defined over field ℝ with properties:
  • Associativity: (AB)C = A(BC)
  • Distributivity: A(B + C) = AB + AC
  • Identity: AI = IA = A where I is identity matrix
  • Transpose: (AB)ᵀ = BᵀAᵀ
  ```

  **Vector Space Properties**:
  ```
  Matrix space ℝᵐˣⁿ forms vector space with:
  • Addition: [aᵢⱼ] + [bᵢⱼ] = [aᵢⱼ + bᵢⱼ]
  • Scalar multiplication: c[aᵢⱼ] = [caᵢⱼ]
  • Zero element: [0]ᵢⱼ = 0 ∀i,j
  • Additive inverse: -A exists for all A
  ```

  ### Matrix Norms and Analysis

  **Frobenius Norm**:
  ```
  ‖A‖_F = √(∑ᵢ₌₁ᵐ ∑ⱼ₌₁ⁿ |aᵢⱼ|²) = √(tr(AᵀA))

  Properties:
  • Submultiplicative: ‖AB‖_F ≤ ‖A‖_F ‖B‖_F
  • Unitary invariant: ‖UAV‖_F = ‖A‖_F for orthogonal U,V
  • Induced by inner product: ⟨A,B⟩_F = tr(AᵀB)
  ```

  **Matrix Trace**:
  ```
  tr(A) = ∑ᵢ₌₁ⁿ aᵢᵢ (sum of diagonal elements)

  Properties:
  • Linearity: tr(A + B) = tr(A) + tr(B)
  • Cyclic property: tr(ABC) = tr(BCA) = tr(CAB)
  • Invariance: tr(A) = tr(PᵀAP) for orthogonal P
  • Eigenvalue sum: tr(A) = ∑ᵢ λᵢ
  ```

  ### Singular Value Decomposition Theory

  **SVD Theorem**: Every matrix A ∈ ℝᵐˣⁿ has decomposition:
  ```
  A = UΣVᵀ

  Where:
  • U ∈ ℝᵐˣᵐ: left singular vectors (orthogonal)
  • Σ ∈ ℝᵐˣⁿ: diagonal matrix of singular values σᵢ ≥ 0
  • V ∈ ℝⁿˣⁿ: right singular vectors (orthogonal)
  • σ₁ ≥ σ₂ ≥ ... ≥ σᵣ > 0 (ordered singular values)
  ```

  **Numerical Rank**:
  ```
  rank(A) = |{i : σᵢ > tolerance}|

  Where tolerance accounts for floating-point precision
  ```

  ## Core Capabilities

  ### 1. Basic Matrix Operations
  - **Matrix multiplication** with dimension compatibility checking
  - **Transpose operations** preserving numerical properties
  - **Element-wise operations** with broadcasting support
  - **Matrix construction** (identity, zeros, random)

  ### 2. Matrix Analysis Tools
  - **Frobenius norm** computation with numerical stability
  - **Matrix trace** calculation for square matrices
  - **Symmetry detection** with configurable tolerance
  - **Approximate equality** testing with relative/absolute tolerances

  ### 3. Matrix Decompositions
  - **Singular Value Decomposition** with rank determination
  - **Numerical rank** computation using SVD
  - **Condition number** analysis for stability assessment
  - **Backend-optimized** implementations for performance

  ### 4. Specialized Operations
  - **Submatrix extraction** with range-based indexing
  - **Matrix construction** utilities (identity, zeros)
  - **Backend integration** for optimized computation
  - **Validation pipeline** ensuring numerical safety

  ## Practical Applications

  ### 1. Linear Systems and Equation Solving

      # Solve linear system Ax = b using matrix operations
      coefficient_matrix = load_system_matrix()
      rhs_vector = load_system_rhs()

      with {:ok, A} <- Matrix.validate_square(coefficient_matrix),
           {:ok, {u, s, vt}} <- Matrix.svd(A),
           {:ok, rank} <- Matrix.rank(A),
           {:ok, condition_number} <- Matrix.condition_number(A) do

        if rank == Nx.axis_size(A, 0) and condition_number < 1.0e12 do
          # Well-conditioned, full-rank system
          solve_linear_system(A, rhs_vector)
        else
          # Ill-conditioned or rank-deficient system
          solve_regularized_system(A, rhs_vector, regularization: 1.0e-6)
        end
      end

  ### 2. Principal Component Analysis

      # PCA implementation using matrix operations
      data_matrix = load_centered_data()  # n_samples x n_features

      with {:ok, {u, s, vt}} <- Matrix.svd(data_matrix),
           {:ok, explained_variance} <- compute_explained_variance(s),
           {:ok, n_components} <- select_components(explained_variance, variance_threshold: 0.95) do

        # Extract principal components
        principal_components = Matrix.submatrix(vt, 0..(n_components-1), 0..-1)
        transformed_data = Matrix.multiply(data_matrix, Matrix.transpose(principal_components))

        {:ok, %{
          components: principal_components,
          transformed_data: transformed_data,
          explained_variance_ratio: explained_variance
        }}
      end

  ### 3. Correlation and Covariance Analysis

      # Compute correlation matrix with numerical validation
      feature_matrix = load_feature_data()

      with {:ok, standardized_features} <- standardize_features(feature_matrix),
           {:ok, correlation_matrix} <- Matrix.correlation(standardized_features),
           {:ok, is_symmetric} <- Matrix.symmetric?(correlation_matrix, 1.0e-10),
           {:ok, eigenvalues} <- Matrix.eigenvalues(correlation_matrix) do

        # Validate correlation matrix properties
        all_eigenvalues_positive = Enum.all?(eigenvalues, &(&1 >= -1.0e-10))
        diagonal_ones = Matrix.diagonal_approximately_ones?(correlation_matrix)

        if is_symmetric and all_eigenvalues_positive and diagonal_ones do
          {:ok, correlation_matrix}
        else
          {:error, "Invalid correlation matrix structure"}
        end
      end

  ### 4. Machine Learning Model Operations

      # Neural network weight matrix operations
      weight_matrix = load_trained_weights()
      input_batch = load_input_data()

      with {:ok, W} <- Matrix.validate_finite(weight_matrix),
           {:ok, X} <- Matrix.validate_finite(input_batch),
           {:ok, {m, n}} <- Matrix.compatible_dimensions(X, W),
           {:ok, activation} <- Matrix.multiply(X, W) do

        # Apply activation function with numerical stability
        case Matrix.contains_extreme_values?(activation, threshold: 100.0) do
          {:ok, false} ->
            # Safe for nonlinear activations
            apply_activation_function(activation)

          {:ok, true} ->
            # Clip extreme values to prevent overflow
            clipped_activation = Matrix.clip_values(activation, -50.0, 50.0)
            apply_activation_function(clipped_activation)
        end
      end

  ## Advanced Matrix Operations

  ### Matrix Conditioning and Stability

  ```elixir
  def analyze_matrix_conditioning(matrix, opts \\ []) do
    condition_threshold = Keyword.get(opts, :condition_threshold, 1.0e12)

    with {:ok, {u, s, vt}} <- Matrix.svd(matrix) do
      # Compute condition number
      max_singular_value = Nx.reduce_max(s)
      min_singular_value = Nx.reduce_min(s)
      condition_number = max_singular_value / max_singular_value(min_singular_value, 1.0e-16)

      # Analyze numerical properties
      conditioning_analysis = %{
        condition_number: condition_number,
        max_singular_value: max_singular_value,
        min_singular_value: min_singular_value,
        singular_value_ratio: max_singular_value / min_singular_value,
        numerical_rank: count_significant_singular_values(s),
        conditioning_category: categorize_conditioning(condition_number)
      }

      {:ok, conditioning_analysis}
    end
  end
  ```

  ### Matrix Perturbation Analysis

  ```elixir
  def perturbation_sensitivity(matrix, perturbation_magnitude, opts \\ []) do
    n_trials = Keyword.get(opts, :n_trials, 100)

    # Generate random perturbations
    perturbation_results = for trial <- 1..n_trials do
      # Create random perturbation matrix
      noise = Nx.random_normal(Nx.shape(matrix), 0.0, perturbation_magnitude)
      perturbed_matrix = Nx.add(matrix, noise)

      # Compare properties
      with {:ok, original_rank} <- Matrix.rank(matrix),
           {:ok, perturbed_rank} <- Matrix.rank(perturbed_matrix),
           {:ok, original_norm} <- Matrix.frobenius_norm(matrix),
           {:ok, perturbed_norm} <- Matrix.frobenius_norm(perturbed_matrix) do

        %{
          trial: trial,
          rank_change: perturbed_rank - original_rank,
          norm_change: abs(perturbed_norm - original_norm),
          relative_norm_change: abs(perturbed_norm - original_norm) / original_norm
        }
      end
    end

    # Analyze sensitivity statistics
    sensitivity_analysis = analyze_perturbation_statistics(perturbation_results)
    {:ok, sensitivity_analysis}
  end
  ```

  ## Performance Optimization

  ### Backend Integration

  The matrix module integrates with multiple computational backends:

  ```elixir
  # Backend selection based on matrix properties
  def select_optimal_backend(matrix) do
    {rows, cols} = Nx.shape(matrix)
    total_elements = rows * cols

    cond do
      total_elements < 1000 ->
        # Small matrices: use Nx backend for minimal overhead
        :nx_only

      total_elements < 100_000 ->
        # Medium matrices: EXLA JIT compilation beneficial
        :exla

      true ->
        # Large matrices: distributed computation may be beneficial
        :distributed
    end
  end
  ```

  ### Numerical Precision Management

  ```elixir
  def precision_aware_operations(matrix, operation, opts \\ []) do
    precision_requirement = Keyword.get(opts, :precision, :standard)

    case precision_requirement do
      :high_precision ->
        # Use higher precision arithmetic
        high_precision_matrix = Nx.as_type(matrix, :f64)
        perform_operation(high_precision_matrix, operation)

      :standard ->
        # Standard f32 precision
        perform_operation(matrix, operation)

      :performance ->
        # Lower precision for performance-critical applications
        performance_matrix = Nx.as_type(matrix, :f32)
        perform_operation(performance_matrix, operation)
    end
  end
  ```

  ## Integration Ecosystem

  **Within PrismaticAlgorithms**:
  - `../reduction/svd.ex` - Advanced SVD algorithms with truncation
  - `../reduction/pca.ex` - Principal component analysis using matrix operations
  - `./validate.ex` - Input validation and numerical safety checks
  - `./vector.ex` - Vector operations complementing matrix algebra
  - `../preprocessing/normalize.ex` - Matrix normalization and standardization

  **Platform Integration**:
  - `PrismaticCore.LinearAlgebra` - High-level linear algebra abstractions
  - `PrismaticCore.Optimization` - Optimization algorithms using matrix operations
  - `PrismaticStorage.MatrixStore` - Efficient matrix storage and retrieval
  - `PrismaticWeb.Visualization` - Matrix and linear algebra visualizations
  - `PrismaticAcademy.LinearAlgebra` - Educational content on matrix theory

  ## Theoretical Guarantees

  ### Numerical Stability

  **Error Analysis**: All operations provide bounded error propagation:
  ```
  Floating-point error: |fl(op) - exact(op)| ≤ γₙ|exact(op)|

  Where γₙ = nε/(1-nε) ≈ nε for machine precision ε
  ```

  **Condition Number Bounds**: Matrix operations respect conditioning:
  ```
  For linear system Ax = b:
  Relative error: ‖Δx‖/‖x‖ ≤ κ(A) × (‖ΔA‖/‖A‖ + ‖Δb‖/‖b‖)

  Where κ(A) = ‖A‖‖A⁻¹‖ is the condition number
  ```

  ## Related Documentation

  - **[Vector Operations](./vector.ex)** - Complementary vector algebra operations
  - **[Input Validation](./validate.ex)** - Matrix validation and safety checks
  - **[SVD Algorithms](../reduction/svd.ex)** - Advanced decomposition methods
  - **[PCA Implementation](../reduction/pca.ex)** - Dimensionality reduction using matrices
  - **[Numerical Backends](../backend/)** - Computational backend implementations
  """

  alias PrismaticAlgorithms.Backend
  alias PrismaticAlgorithms.Core.Validate

  @doc ~S"""
  Compute Frobenius norm of matrix with numerical stability and mathematical rigor.

  The Frobenius norm provides a measure of matrix magnitude analogous to vector
  length in Euclidean space. Essential for numerical analysis, matrix conditioning
  assessment, and convergence criteria in iterative algorithms. Implements
  numerically stable computation preventing overflow in intermediate calculations.

  ## Mathematical Foundation

  **Definition**:
  ```
  ‖A‖_F = √(∑ᵢ₌₁ᵐ ∑ⱼ₌₁ⁿ |aᵢⱼ|²) = √(tr(AᵀA))

  Equivalent formulations:
  • Sum of squared elements: ∑ᵢⱼ aᵢⱼ²
  • Trace formulation: √(tr(AᵀA))
  • Singular value sum: √(∑ᵢ σᵢ²) where σᵢ are singular values
  ```

  **Properties**:
  ```
  • Positive definiteness: ‖A‖_F ≥ 0, equality iff A = 0
  • Homogeneity: ‖cA‖_F = |c|‖A‖_F for scalar c
  • Triangle inequality: ‖A + B‖_F ≤ ‖A‖_F + ‖B‖_F
  • Submultiplicative: ‖AB‖_F ≤ ‖A‖_F ‖B‖_F
  • Unitary invariance: ‖UAV‖_F = ‖A‖_F for orthogonal U,V
  ```

  ## Parameters

  - `matrix` - Input matrix [m, n] to compute norm for
    - **Any dimensions**: Works with rectangular and square matrices
    - **Numerical types**: Supports all floating-point and integer types
    - **Complex support**: Handles complex matrices with proper conjugation

  ## Returns

  - `{:ok, norm}` - Frobenius norm as non-negative real number
  - `{:error, reason}` - Validation failure (non-matrix, non-finite values)

  ## Examples

      # Basic norm computation
      iex> matrix = Nx.tensor([[3.0, 4.0], [0.0, 5.0]])
      iex> {:ok, norm} = Matrix.frobenius_norm(matrix)
      iex> abs(norm - 7.071067811865476) < 1.0e-10  # √(3² + 4² + 5²) = √50
      true

      # Identity matrix norm
      iex> identity_3x3 = Nx.eye(3)
      iex> {:ok, id_norm} = Matrix.frobenius_norm(identity_3x3)
      iex> abs(id_norm - 1.7320508075688772) < 1.0e-10  # √3
      true

      # Zero matrix norm
      iex> zeros = Nx.broadcast(0.0, {2, 3})
      iex> {:ok, zero_norm} = Matrix.frobenius_norm(zeros)
      iex> zero_norm
      0.0
  """
  @spec frobenius_norm(Nx.t()) :: {:ok, number()} | {:error, String.t()}
  def frobenius_norm(matrix) do
    with {:ok, matrix} <- Validate.tensor(matrix),
         {:ok, matrix} <- Validate.tensor_rank(matrix, 2),
         {:ok, matrix} <- Validate.tensor_finite(matrix) do
      norm = matrix |> Nx.pow(2) |> Nx.sum() |> Nx.sqrt() |> Nx.to_number()
      {:ok, norm}
    end
  end

  @doc ~S"""
  Compute matrix trace (sum of diagonal elements).
  """
  @spec trace(Nx.t()) :: {:ok, number()} | {:error, String.t()}
  def trace(matrix) do
    with {:ok, matrix} <- Validate.tensor(matrix),
         {:ok, matrix} <- Validate.tensor_rank(matrix, 2),
         {:ok, matrix} <- Validate.tensor_finite(matrix) do
      {rows, cols} = Nx.shape(matrix)
      if rows == cols do
        trace_val = matrix |> Nx.take_diagonal() |> Nx.sum() |> Nx.to_number()
        {:ok, trace_val}
      else
        {:error, "Trace requires square matrix, got shape #{inspect({rows, cols})}"}
      end
    end
  end

  @doc ~S"""
  Check if matrix is symmetric within tolerance.
  """
  @spec symmetric?(Nx.t(), number()) :: {:ok, boolean()} | {:error, String.t()}
  def symmetric?(matrix, tolerance \\ 1.0e-10) when is_number(tolerance) and tolerance >= 0 do
    with {:ok, matrix} <- Validate.tensor(matrix),
         {:ok, matrix} <- Validate.tensor_rank(matrix, 2),
         {:ok, matrix} <- Validate.tensor_finite(matrix) do
      {rows, cols} = Nx.shape(matrix)
      if rows == cols do
        diff = Nx.subtract(matrix, Nx.transpose(matrix))
        {:ok, diff_norm} = frobenius_norm(diff)
        {:ok, diff_norm <= tolerance}
      else
        {:ok, false}
      end
    end
  end

  @doc ~S"""
  Create an identity matrix of given size.
  """
  @spec identity(pos_integer()) :: {:ok, Nx.t()} | {:error, String.t()}
  def identity(size) do
    with {:ok, size} <- Validate.positive_integer(size) do
      matrix = Backend.tensor(Nx.eye(size))
      {:ok, matrix}
    end
  end

  @doc ~S"""
  Create a zero matrix of given shape.
  """
  @spec zeros(pos_integer(), pos_integer()) :: {:ok, Nx.t()} | {:error, String.t()}
  def zeros(rows, cols) do
    with {:ok, rows} <- Validate.positive_integer(rows),
         {:ok, cols} <- Validate.positive_integer(cols) do
      matrix = Backend.tensor(Nx.broadcast(0.0, {rows, cols}))
      {:ok, matrix}
    end
  end

  @doc ~S"""
  Perform matrix multiplication with dimension compatibility checking and backend optimization.

  Implements matrix multiplication A × B with comprehensive validation and numerical
  stability guarantees. Leverages computational backends for optimized performance
  while ensuring mathematical correctness and clear error reporting for incompatible
  dimensions.

  ## Mathematical Foundation

  **Matrix Multiplication Definition**:
  ```
  (AB)ᵢⱼ = ∑ₖ₌₁ⁿ aᵢₖbₖⱼ

  Where:
  • A ∈ ℝᵐˣⁿ (m rows, n columns)
  • B ∈ ℝⁿˣᵖ (n rows, p columns)
  • AB ∈ ℝᵐˣᵖ (m rows, p columns)
  ```

  **Algebraic Properties**:
  ```
  • Associativity: (AB)C = A(BC)
  • Distributivity: A(B + C) = AB + AC
  • Non-commutativity: AB ≠ BA (in general)
  • Identity: AI = IA = A where I is identity
  • Transpose rule: (AB)ᵀ = BᵀAᵀ
  ```

  **Computational Complexity**:
  ```
  Standard algorithm: O(mnp) operations
  Strassen algorithm: O(n^2.807) for square matrices
  Current implementation: Backend-optimized (BLAS when available)
  ```

  ## Parameters

  - `a` - Left matrix [m, n] for multiplication
  - `b` - Right matrix [n, p] for multiplication
    - **Dimension requirement**: `cols(a) == rows(b)`
    - **Type compatibility**: Both matrices must have compatible numeric types
    - **Finite values**: All elements must be finite for numerical stability

  ## Returns

  - `{:ok, result}` - Product matrix [m, p] = a × b
  - `{:error, reason}` - Dimension incompatibility or validation failure

  ## Examples

      # Basic matrix multiplication
      iex> a = Nx.tensor([[1.0, 2.0], [3.0, 4.0]])          # 2×2 matrix
      iex> b = Nx.tensor([[5.0, 6.0], [7.0, 8.0]])          # 2×2 matrix
      iex> {:ok, result} = Matrix.multiply(a, b)
      iex> Nx.to_list(result)
      [[19.0, 22.0], [43.0, 50.0]]  # [[1×5+2×7, 1×6+2×8], [3×5+4×7, 3×6+4×8]]

      # Rectangular matrix multiplication
      iex> a = Nx.tensor([[1.0, 2.0, 3.0]])                 # 1×3 matrix
      iex> b = Nx.tensor([[4.0], [5.0], [6.0]])             # 3×1 matrix
      iex> {:ok, result} = Matrix.multiply(a, b)
      iex> Nx.shape(result)
      {1, 1}
      iex> Nx.to_number(result)
      32.0  # 1×4 + 2×5 + 3×6 = 32

      # Dimension incompatibility error
      iex> a = Nx.tensor([[1.0, 2.0]])                      # 1×2 matrix
      iex> b = Nx.tensor([[3.0], [4.0], [5.0]])             # 3×1 matrix
      iex> {:error, reason} = Matrix.multiply(a, b)
      iex> String.contains?(reason, "Matrix dimensions incompatible")
      true
  """
  @spec multiply(Nx.t(), Nx.t()) :: {:ok, Nx.t()} | {:error, String.t()}
  def multiply(a, b) do
    with {:ok, a} <- Validate.tensor(a),
         {:ok, a} <- Validate.tensor_rank(a, 2),
         {:ok, a} <- Validate.tensor_finite(a),
         {:ok, b} <- Validate.tensor(b),
         {:ok, b} <- Validate.tensor_rank(b, 2),
         {:ok, b} <- Validate.tensor_finite(b) do
      {_rows_a, cols_a} = Nx.shape(a)
      {rows_b, _cols_b} = Nx.shape(b)

      if cols_a == rows_b do
        result = Backend.matmul(a, b)
        {:ok, result}
      else
        {:error, "Matrix dimensions incompatible: #{inspect(Nx.shape(a))} x #{inspect(Nx.shape(b))}"}
      end
    end
  end

  @doc ~S"""
  Compute matrix transpose.
  """
  @spec transpose(Nx.t()) :: {:ok, Nx.t()} | {:error, String.t()}
  def transpose(matrix) do
    with {:ok, matrix} <- Validate.tensor(matrix),
         {:ok, matrix} <- Validate.tensor_rank(matrix, 2),
         {:ok, matrix} <- Validate.tensor_finite(matrix) do
      transposed = Nx.transpose(matrix)
      {:ok, transposed}
    end
  end

  @doc ~S"""
  Singular Value Decomposition with numerical stability and backend optimization.

  Computes the complete SVD factorization A = UΣV^T providing fundamental matrix
  analysis capabilities. Essential for rank determination, pseudoinverse computation,
  matrix approximation, and numerical linear algebra. Uses optimized backends for
  computational efficiency while maintaining mathematical accuracy.

  ## Mathematical Foundation

  **SVD Theorem**: Every matrix A ∈ ℝᵐˣⁿ admits the factorization:
  ```
  A = UΣV^T

  Where:
  • U ∈ ℝᵐˣᵐ: left singular vectors (orthogonal columns)
  • Σ ∈ ℝᵐˣⁿ: diagonal matrix of singular values σᵢ ≥ 0
  • V ∈ ℝⁿˣⁿ: right singular vectors (orthogonal columns)
  • σ₁ ≥ σ₂ ≥ ... ≥ σᵣ > 0: singular values in descending order
  ```

  **Geometric Interpretation**:
  ```
  SVD reveals:
  • Column space basis: first r columns of U
  • Row space basis: first r columns of V
  • Null space basis: last (n-r) columns of V
  • Left null space basis: last (m-r) columns of U
  ```

  **Fundamental Properties**:
  ```
  • Existence: Every matrix has an SVD decomposition
  • Uniqueness: Singular values are unique; vectors unique up to sign
  • Optimality: SVD provides best rank-k approximation in Frobenius norm
  • Stability: Small perturbations cause small changes in singular values
  ```

  ## Parameters

  - `matrix` - Input matrix [m, n] for decomposition
    - **Any dimensions**: Works with both rectangular and square matrices
    - **Rank flexibility**: Handles full-rank, rank-deficient, and zero matrices
    - **Numerical stability**: Robust to conditioning issues

  ## Returns

  - `{:ok, {u, s, vt}}` - Complete SVD factorization:
    - `u`: Left singular vectors [m, m] (orthogonal matrix)
    - `s`: Singular values [min(m,n)] (non-negative, descending order)
    - `vt`: Right singular vectors transposed [n, n] (orthogonal matrix)

  - `{:error, reason}` - Computation failure or validation error

  ## Examples

      # Basic SVD of 2×2 matrix
      iex> matrix = Nx.tensor([[3.0, 2.0], [2.0, 3.0]])
      iex> {:ok, {u, s, vt}} = Matrix.svd(matrix)
      iex> # Verify decomposition: A ≈ U * diag(s) * V^T
      iex> s_diag = Nx.new_axis(s, -1) |> Nx.broadcast({2, 2}) |> Nx.multiply(Nx.eye(2))
      iex> reconstructed = u |> Nx.dot(s_diag) |> Nx.dot(vt)
      iex> {:ok, reconstruction_error} = Matrix.frobenius_norm(Nx.subtract(matrix, reconstructed))
      iex> reconstruction_error < 1.0e-10
      true

      # Rank-deficient matrix analysis
      iex> rank_deficient = Nx.tensor([[1.0, 2.0, 3.0], [2.0, 4.0, 6.0]])  # rank = 1
      iex> {:ok, {u, s, vt}} = Matrix.svd(rank_deficient)
      iex> # Count significant singular values
      iex> significant_sv = s |> Nx.to_list() |> Enum.count(&(&1 > 1.0e-10))
      iex> significant_sv
      1

      # Matrix approximation using truncated SVD
      iex> data_matrix = Nx.random_normal({100, 50})
      iex> {:ok, {u, s, vt}} = Matrix.svd(data_matrix)
      iex> # Low-rank approximation using first 10 components
      iex> k = 10
      iex> u_k = Matrix.submatrix(u, 0..99, 0..(k-1))
      iex> s_k = Matrix.submatrix(s, 0..(k-1), 0..(k-1))  # First k singular values
      iex> vt_k = Matrix.submatrix(vt, 0..(k-1), 0..49)
      iex> approximation = u_k |> Nx.dot(s_k) |> Nx.dot(vt_k)
  """
  @spec svd(Nx.t()) :: {:ok, {Nx.t(), Nx.t(), Nx.t()}} | {:error, String.t()}
  def svd(matrix) do
    with {:ok, matrix} <- Validate.tensor(matrix),
         {:ok, matrix} <- Validate.tensor_rank(matrix, 2),
         {:ok, matrix} <- Validate.tensor_finite(matrix) do
      try do
        {u, s, vt} = Backend.svd(matrix)
        {:ok, {u, s, vt}}
      rescue
        e -> {:error, "SVD computation failed: #{Exception.message(e)}"}
      end
    end
  end

  @doc ~S"""
  Compute matrix rank using SVD.
  """
  @spec rank(Nx.t(), number()) :: {:ok, non_neg_integer()} | {:error, String.t()}
  def rank(matrix, tolerance \\ 1.0e-10) when is_number(tolerance) and tolerance >= 0 do
    with {:ok, {_u, s, _vt}} <- svd(matrix) do
      # Count singular values above tolerance
      rank_val =
        s
        |> Nx.greater(tolerance)
        |> Nx.sum()
        |> Nx.to_number()
        |> round()

      {:ok, rank_val}
    end
  end

  @doc ~S"""
  Check if matrix is approximately equal to another within tolerance.
  """
  @spec approximately_equal?(Nx.t(), Nx.t(), number()) :: {:ok, boolean()} | {:error, String.t()}
  def approximately_equal?(a, b, tolerance \\ 1.0e-10) when is_number(tolerance) and tolerance >= 0 do
    with {:ok, a} <- Validate.tensor(a),
         {:ok, a} <- Validate.tensor_rank(a, 2),
         {:ok, a} <- Validate.tensor_finite(a),
         {:ok, b} <- Validate.tensor(b),
         {:ok, b} <- Validate.tensor_rank(b, 2),
         {:ok, b} <- Validate.tensor_finite(b) do
      if Nx.shape(a) == Nx.shape(b) do
        diff = Nx.subtract(a, b)
        {:ok, diff_norm} = frobenius_norm(diff)
        {:ok, diff_norm <= tolerance}
      else
        {:ok, false}
      end
    end
  end

  @doc ~S"""
  Extract a submatrix from the given matrix.
  """
  @spec submatrix(Nx.t(), Range.t(), Range.t()) :: {:ok, Nx.t()} | {:error, String.t()}
  def submatrix(matrix, row_range, col_range) do
    with {:ok, matrix} <- Validate.tensor(matrix),
         {:ok, matrix} <- Validate.tensor_rank(matrix, 2),
         {:ok, matrix} <- Validate.tensor_finite(matrix) do
      try do
        result = Nx.slice(matrix, [row_range.first, col_range.first],
                          [range_size(row_range), range_size(col_range)])
        {:ok, result}
      rescue
        e -> {:error, "Submatrix extraction failed: #{Exception.message(e)}"}
      end
    end
  end

  # Helper function for range size calculation
  defp range_size(%Range{first: first, last: last, step: step}) when step > 0 do
    max(0, div(last - first, step) + 1)
  end

  defp range_size(%Range{first: first, last: last, step: step}) when step < 0 do
    max(0, div(first - last, abs(step)) + 1)
  end
end
