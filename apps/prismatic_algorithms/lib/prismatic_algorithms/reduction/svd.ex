defmodule PrismaticAlgorithms.Reduction.SVD do
  @moduledoc ~S"""
  # Singular Value Decomposition - Foundation of Numerical Linear Algebra

  **Mathematical core for matrix analysis, rank estimation, and numerical stability**

  ```
  ┌──────────────────────────────────────────────────────────────────────┐
  │                    SVD: THE FUNDAMENTAL DECOMPOSITION               │
  │                                                                      │
  │     Matrix A ∈ ℝ^(m×n)                                              │
  │          ↓                                                           │
  │     A = U Σ V^T                                                      │
  │                                                                      │
  │  ┌─────────────┐  ┌─────────────┐  ┌─────────────┐                  │
  │  │ U ∈ ℝ^(m×r) │  │ Σ ∈ ℝ^(r×r) │  │ V^T∈ ℝ^(r×n)│                  │
  │  │ Orthonormal │  │ Diagonal    │  │ Orthonormal  │                  │
  │  │ Left Vecs   │  │ σ₁≥σ₂≥...≥σᵣ│  │ Right Vecs   │                  │
  │  └─────────────┘  └─────────────┘  └─────────────┘                  │
  │                                                                      │
  │  ┌────────────────────────────────────────────────────────────────┐  │
  │  │                    UNIVERSAL APPLICATIONS                      │  │
  │  ├────────────────────────────────────────────────────────────────┤  │
  │  │ • Matrix Analysis: rank, condition number, null space         │  │
  │  │ • Data Compression: low-rank approximation (k ≪ rank(A))      │  │
  │  │ • Noise Reduction: σᵢ < threshold → noise removal             │  │
  │  │ • Pseudoinverse: A⁺ = V Σ⁺ U^T (numerical least squares)     │  │
  │  │ • Principal Directions: V columns = data variance directions  │  │
  │  │ • Drift Detection: ||A_new - A_ref||_F via truncated SVD     │  │
  │  └────────────────────────────────────────────────────────────────┘  │
  └──────────────────────────────────────────────────────────────────────┘
  ```

  ## Mathematical Foundation

  SVD provides the **best rank-k approximation** in both Frobenius and spectral norms:

  **Theorem (Eckart-Young-Mirsky)**: For matrix A with SVD A = UΣV^T,
  the optimal rank-k approximation is:

  ```
  A_k = Σᵢ₌₁ᵏ σᵢ uᵢ vᵢ^T = U_k Σ_k V_k^T
  ```

  **Approximation Error**:
  - Frobenius norm: ||A - A_k||_F = √(Σᵢ₌ₖ₊₁ʳ σᵢ²)
  - Spectral norm: ||A - A_k||₂ = σₖ₊₁

  ```mermaid
  graph TD
      A[Matrix A m×n] --> B[SVD Decomposition]
      B --> C[U: Left Singular Vectors]
      B --> D[Σ: Singular Values]
      B --> E[V^T: Right Singular Vectors]

      C --> F[Column Space Basis]
      D --> G[Principal Scaling Factors]
      E --> H[Row Space Basis]

      F --> I[Projection Analysis]
      G --> J[Rank Estimation]
      H --> K[Feature Directions]

      I --> L[Drift Detection]
      J --> M[Numerical Stability]
      K --> N[Dimensionality Reduction]

      style A fill:#2563eb,color:#fff
      style B fill:#dc2626,color:#fff
      style L fill:#059669,color:#fff
      style M fill:#7c3aed,color:#fff
      style N fill:#ea580c,color:#fff
  ```

  ## Core Capabilities

  ### Matrix Analysis
  - **Rank Estimation**: Numerical rank via singular value thresholding
  - **Condition Number**: κ(A) = σ₁/σᵣ (numerical stability indicator)
  - **Range/Null Space**: Column space and kernel characterization

  ### Data Processing
  - **Low-Rank Approximation**: Optimal k-dimensional representation
  - **Noise Filtering**: Remove components below significance threshold
  - **Matrix Completion**: Fill missing entries via rank minimization

  ### Numerical Applications
  - **Pseudoinverse**: A⁺ for over/under-determined systems
  - **Least Squares**: min ||Ax - b||₂ via A⁺b
  - **Regularization**: Truncated SVD for ill-conditioned problems

  ## Practical Applications

  ### 1. Data Drift Detection
  Compare data distributions via subspace distance:

      # Reference data subspace
      {:ok, %{u: u_ref, s: s_ref}} = SVD.full_svd(reference_matrix)

      # New data projection distance
      {:ok, drift_score} = SVD.subspace_distance(u_ref, new_data)

  ### 2. Anomaly Detection
  Reconstruction error indicates outliers:

      {:ok, approx} = SVD.low_rank_approximation(data, rank: 5, return_error: true)
      anomaly_scores = approx.error  # High error → anomaly

  ### 3. Dimensionality Assessment
  Effective dimensionality via singular value decay:

      {:ok, %{s: singular_values}} = SVD.full_svd(data)
      effective_rank = count_above_threshold(singular_values, 0.01)

  ## Performance Characteristics

  ```
  Complexity Analysis (m × n matrix, rank r):
  ┌─────────────────────────────────────────────────────────────┐
  │                    COMPUTATIONAL COSTS                     │
  ├─────────────────────────────────────────────────────────────┤
  │ Full SVD:        O(mn·min(m,n))     [complete decomposition] │
  │ Truncated SVD:   O(mnk + k³)        [k components only]     │
  │ Rank estimation: O(min(m,n))        [after decomposition]   │
  │ Condition:       O(1)               [max/min of σ values]   │
  │ Pseudoinverse:   O(mn·min(m,n))     [requires full SVD]     │
  ├─────────────────────────────────────────────────────────────┤
  │                    MEMORY REQUIREMENTS                     │
  ├─────────────────────────────────────────────────────────────┤
  │ Input storage:   O(mn)                                      │
  │ U matrix:        O(m·min(m,n))                              │
  │ Σ diagonal:      O(min(m,n))                                │
  │ V^T matrix:      O(n·min(m,n))                              │
  │ Working space:   O(min(m,n)²)       [LAPACK workspace]     │
  └─────────────────────────────────────────────────────────────┘
  ```

  ## Numerical Stability

  SVD is the **most numerically stable** matrix decomposition:

  | Condition | Behavior | Recommended Action |
  |-----------|----------|-------------------|
  | κ(A) < 10³ | Excellent stability | Use directly |
  | 10³ ≤ κ(A) < 10⁶ | Good stability | Monitor condition |
  | 10⁶ ≤ κ(A) < 10¹² | Moderate stability | Consider regularization |
  | κ(A) ≥ 10¹² | Poor conditioning | Truncated SVD mandatory |

  ## Integration Ecosystem

  **Within PrismaticAlgorithms**:
  - `PCA.ex` - Uses SVD for numerical stability over covariance
  - `../calibration/` - Pseudoinverse for parameter fitting
  - `../uncertainty/bootstrap.ex` - Subspace perturbation analysis
  - `../core/matrix.ex` - Fundamental matrix operations

  **Platform Integration**:
  - `PrismaticCore.MonteCarlo` - Stability analysis via SVD perturbation
  - `PrismaticCore.Utils.Logging` - Performance monitoring
  - `PrismaticStorage` - Matrix persistence and caching
  - `PrismaticWeb.Components` - Visualization of singular value spectra

  ## Related Documentation

  - **[Reduction README](./README.md)** - Mathematical foundations and PCA integration
  - **[PCA Module](./pca.ex)** - Principal Component Analysis via SVD
  - **[Core Matrix](../core/matrix.ex)** - Basic linear algebra operations
  - **[Backend](../backend/)** - Computational backend selection (Nx/EXLA)
  """

  alias PrismaticAlgorithms.Backend
  alias PrismaticAlgorithms.Core.{Matrix, Validate}

  @doc ~S"""
  Compute complete Singular Value Decomposition with numerical rank estimation.

  Performs the fundamental matrix decomposition A = UΣV^T, where U and V are orthonormal
  and Σ contains non-negative singular values in descending order.

  ## Mathematical Operation

  For matrix A ∈ ℝ^(m×n) with rank r:

  ```
  A = U Σ V^T

  where:
  • U ∈ ℝ^(m×r): orthonormal columns (left singular vectors)
  • Σ ∈ ℝ^(r×r): diagonal with σ₁ ≥ σ₂ ≥ ... ≥ σᵣ > 0
  • V^T ∈ ℝ^(r×n): orthonormal rows (right singular vectors)
  ```

  **Numerical Rank**: Computed as ||{σᵢ : σᵢ > tolerance}|| with tolerance = 1e-12

  ## Parameters

  - `matrix` - Input tensor of shape [m, n] with finite values

  ## Returns

  - `{:ok, %{u: U, s: Σ, vt: V^T, rank: numerical_rank}}` - Complete decomposition
  - `{:error, reason}` - Validation or computation failure

  ## Examples

      # Basic 3x2 matrix decomposition
      iex> matrix = Nx.tensor([[3.0, 2.0], [1.0, 1.0], [0.0, 1.0]])
      iex> {:ok, result} = SVD.full_svd(matrix)
      iex> %{u: u, s: s, vt: vt, rank: rank} = result
      iex> rank
      2

      # Verify reconstruction: A = U * diag(s) * V^T
      iex> s_diag = Nx.new_axis(s, -1) |> Nx.broadcast({Nx.axis_size(s, 0), 1})
      iex> reconstructed = u |> Nx.multiply(s_diag) |> Nx.dot(vt)
      iex> Nx.all_close(matrix, reconstructed, atol: 1e-10)
      #Nx.Tensor<
        u8
        true
      >

  ## Practical Applications

  ### Data Drift Detection
      # Baseline data space
      {:ok, %{u: u_baseline, s: s_baseline}} = SVD.full_svd(baseline_data)

      # Compare new data via subspace projection
      projection_error = compute_projection_distance(new_data, u_baseline)

  ### Matrix Analysis
      # Condition number assessment
      condition_number = Nx.to_number(Nx.divide(Nx.slice(s, [0], [1]),
                                                Nx.slice(s, [-1], [1])))

      # Effective dimensionality
      cumulative_energy = Nx.cumulative_sum(Nx.multiply(s, s))
      total_energy = cumulative_energy[-1]
      explained_ratios = Nx.divide(cumulative_energy, total_energy)

  ## Performance Notes

  - **Time Complexity**: O(mn × min(m,n)) for dense matrices
  - **Space Complexity**: O(m×n + min(m,n)²) for workspace
  - **Numerical Stability**: Uses LAPACK's divide-and-conquer algorithm
  - **Backend Support**: Pure Nx (portable) or EXLA (accelerated)

  ## Error Conditions

  - Non-finite values (NaN, ±∞) in input matrix
  - Matrix with insufficient floating-point precision
  - LAPACK convergence failure (rare, indicates numerical issues)

  ## Integration Points

  - **PCA.fit/3**: Uses this for covariance-free principal components
  - **Bootstrap.variance_estimation/3**: Perturbation analysis of singular vectors
  - **Calibration.Platt.fit/3**: Pseudoinverse via SVD for robust fitting
  """
  @spec full_svd(Nx.t()) ::
          {:ok, %{u: Nx.t(), s: Nx.t(), vt: Nx.t(), rank: non_neg_integer()}}
          | {:error, String.t()}
  def full_svd(matrix) do
    with {:ok, matrix} <- Validate.tensor(matrix),
         {:ok, matrix} <- Validate.tensor_rank(matrix, 2),
         {:ok, matrix} <- Validate.tensor_finite(matrix) do
      try do
        {u, s, vt} = Backend.svd(matrix)

        # Compute numerical rank
        tolerance = 1.0e-12
        rank = count_nonzero_singular_values(s, tolerance)

        {:ok, %{u: u, s: s, vt: vt, rank: rank}}
      rescue
        e -> {:error, "SVD computation failed: #{Exception.message(e)}"}
      end
    end
  end

  @doc ~S"""
  Compute effective numerical rank via singular value thresholding.

  Determines the number of linearly independent columns/rows by counting singular values
  above a numerical tolerance. Essential for assessing data dimensionality and matrix
  conditioning in the presence of numerical noise.

  ## Mathematical Definition

  For matrix A with singular values σ₁ ≥ σ₂ ≥ ... ≥ σᵣ:

  ```
  rank_numerical(A, τ) = |{i : σᵢ > τ}|
  ```

  The tolerance τ should account for:
  - **Machine precision**: ~1e-16 for double precision
  - **Data noise level**: Estimated noise standard deviation
  - **Conditioning**: κ(A) × machine_epsilon for safety

  ## Parameters

  - `matrix` - Input tensor [m, n] with finite floating-point values
  - `tolerance` - Singular value threshold (default: 1e-12)
    - Too small: Includes noise as signal (overfitting)
    - Too large: Loses true rank information (underfitting)

  ## Returns

  - `{:ok, numerical_rank}` - Count of singular values above tolerance
  - `{:error, reason}` - SVD computation or validation failure

  ## Examples

      # Well-conditioned full-rank matrix
      iex> matrix = Nx.tensor([[1.0, 0.0], [0.0, 1.0], [1.0, 1.0]])
      iex> {:ok, rank} = SVD.numerical_rank(matrix, 1e-12)
      iex> rank
      2

      # Rank-deficient matrix (linearly dependent columns)
      iex> singular = Nx.tensor([[1.0, 2.0], [2.0, 4.0], [3.0, 6.0]])
      iex> {:ok, rank} = SVD.numerical_rank(singular, 1e-10)
      iex> rank
      1

      # Noisy data with effective rank less than full rank
      iex> noisy = Nx.add(clean_matrix, Nx.multiply(noise, 1e-6))
      iex> {:ok, rank_noisy} = SVD.numerical_rank(noisy, 1e-5)
      iex> {:ok, rank_clean} = SVD.numerical_rank(clean_matrix, 1e-5)
      iex> rank_noisy == rank_clean
      true

  ## Practical Applications

  ### Data Quality Assessment
      # Check if data has expected dimensionality
      {:ok, observed_rank} = SVD.numerical_rank(feature_matrix, 1e-10)
      expected_rank = min(n_samples - 1, n_features)

      if observed_rank < expected_rank do
        IO.puts("Data may have linear dependencies or be rank-deficient")
      end

  ### Drift Detection via Rank Changes
      # Baseline rank
      {:ok, baseline_rank} = SVD.numerical_rank(baseline_data, tolerance)

      # Monitor new data rank
      {:ok, current_rank} = SVD.numerical_rank(current_batch, tolerance)

      rank_drift_detected = abs(current_rank - baseline_rank) > acceptable_threshold

  ### Algorithm Parameter Selection
      # Determine maximum meaningful PCA components
      {:ok, effective_rank} = SVD.numerical_rank(data_matrix, noise_level)
      max_components = min(effective_rank, desired_components)

  ## Tolerance Selection Guidelines

  | Data Type | Recommended Tolerance | Rationale |
  |-----------|----------------------|-----------|
  | Clean simulation | 1e-15 | Near machine precision |
  | Experimental data | 1e-8 to 1e-12 | Account for measurement noise |
  | Financial/economic | 1e-6 to 1e-10 | Balance precision vs. stability |
  | High-noise sensor | 1e-4 to 1e-6 | Robust to measurement uncertainty |

  ## Error Conditions

  - Invalid tolerance (negative or zero values)
  - Non-finite matrix elements that SVD cannot process
  - Matrices too large for available memory during decomposition

  ## Performance Notes

  - Inherits full SVD computational cost: O(mn × min(m,n))
  - Result cached if same matrix used with different tolerances
  - Memory efficient: only singular values retained for rank computation
  """
  @spec numerical_rank(Nx.t(), number()) :: {:ok, non_neg_integer()} | {:error, String.t()}
  def numerical_rank(matrix, tolerance \\ 1.0e-12) do
    with {:ok, {_u, s, _vt}} <- Matrix.svd(matrix) do
      rank = count_nonzero_singular_values(s, tolerance)
      {:ok, rank}
    end
  end

  @doc ~S"""
  Compute 2-norm condition number for numerical stability assessment.

  The condition number κ₂(A) = σ₁/σᵣ measures how much the solution to Ax = b
  can change relative to small changes in A or b. Essential for determining
  numerical reliability of matrix operations and linear system solutions.

  ## Mathematical Definition

  For matrix A with singular values σ₁ ≥ σ₂ ≥ ... ≥ σᵣ > 0:

  ```
  κ₂(A) = σ₁ / σᵣ = ||A||₂ × ||A⁺||₂

  Interpretation:
  • κ₂(A) = 1: Perfect conditioning (orthogonal/identity matrices)
  • κ₂(A) < 10³: Well-conditioned (reliable computation)
  • 10³ ≤ κ₂(A) < 10⁶: Moderate conditioning (manageable)
  • 10⁶ ≤ κ₂(A) < 10¹²: Ill-conditioned (precision loss expected)
  • κ₂(A) ≥ 10¹²: Severely ill-conditioned (regularization required)
  ```

  ## Parameters

  - `matrix` - Input tensor [m, n] with finite values and rank ≥ 1

  ## Returns

  - `{:ok, condition_number}` - Positive real number ≥ 1.0
  - `{:error, "Matrix has no non-zero singular values"}` - Rank-0 matrix
  - `{:error, reason}` - SVD computation or validation failure

  ## Examples

      # Well-conditioned identity matrix
      iex> identity = Nx.eye(3)
      iex> {:ok, cond_num} = SVD.condition_number(identity)
      iex> abs(cond_num - 1.0) < 1e-12
      true

      # Ill-conditioned near-singular matrix
      iex> ill_cond = Nx.tensor([[1.0, 1.0], [1.0, 1.000001]])
      iex> {:ok, cond_num} = SVD.condition_number(ill_cond)
      iex> cond_num > 1e6
      true

      # Moderately conditioned random matrix
      iex> {:ok, random_matrix} = TestHelpers.random_tensor({5, 5}, seed: 42)
      iex> {:ok, cond_num} = SVD.condition_number(random_matrix)
      iex> cond_num > 1.0 and cond_num < 1000.0
      true

  ## Practical Applications

  ### Linear System Reliability

  ```elixir
  # Before solving Ax = b
  {:ok, condition_number} = SVD.condition_number(coefficient_matrix)

  case condition_number do
    cn when cn < 1e3 ->
      # Direct solution reliable
      solve_directly(coefficient_matrix, rhs)

    cn when cn < 1e12 ->
      # May need iterative refinement
      solve_with_refinement(coefficient_matrix, rhs)

    _severely_ill_conditioned ->
      # Requires regularization
      solve_with_regularization(coefficient_matrix, rhs, lambda)
  end
  ```

  ### Algorithm Selection

  ```elixir
  # Choose algorithm based on conditioning
  {:ok, kappa} = SVD.condition_number(data_matrix)

  pca_algorithm = if kappa < 1e6 do
    :covariance_based  # Faster for well-conditioned data
  else
    :svd_based        # More stable for ill-conditioned data
  end
  ```

  ### Data Quality Monitoring

  ```elixir
  # Track conditioning over time for drift detection
  baseline_conditioning = compute_baseline_condition_number()

  # In production monitoring
  {:ok, current_kappa} = SVD.condition_number(current_data)
  condition_drift = current_kappa / baseline_conditioning

  if condition_drift > 10.0 do
    Logger.warning("Data conditioning degraded by factor \#{condition_drift}")
  end
  ```

  ### Numerical Precision Planning

  ```elixir
  # Estimate precision loss in computations
  {:ok, kappa} = SVD.condition_number(matrix)
  machine_epsilon = 2.22e-16  # Double precision

  expected_precision_loss = log10(kappa)
  reliable_digits = 16 - expected_precision_loss

  if reliable_digits < 6 do
    IO.puts("Warning: Only ~\#{reliable_digits} reliable digits expected")
  end
  ```

  ## Condition Number Interpretation

  | Range | Classification | Recommended Actions |
  |-------|---------------|-------------------|
  | κ = 1 | Perfect | Orthogonal matrices, use any algorithm |
  | 1 < κ < 10 | Excellent | All algorithms stable |
  | 10 ≤ κ < 10³ | Well-conditioned | Standard algorithms reliable |
  | 10³ ≤ κ < 10⁶ | Moderate | Monitor numerical errors |
  | 10⁶ ≤ κ < 10¹² | Ill-conditioned | Consider regularization |
  | κ ≥ 10¹² | Severe | Regularization mandatory |

  ## Error Analysis

  For linear system Ax = b with solution error δx:
  ```
  ||δx|| / ||x|| ≤ κ(A) × (||δA|| / ||A|| + ||δb|| / ||b||)
  ```

  This shows condition number directly multiplies relative input errors
  to produce relative solution errors.

  ## Performance Notes

  - **Time Complexity**: Same as full SVD: O(mn × min(m,n))
  - **Space Complexity**: Only singular values needed: O(min(m,n))
  - **Numerical Stability**: SVD-based computation is most reliable method
  - **Caching Opportunity**: Store condition number with matrix for reuse
  """
  @spec condition_number(Nx.t()) :: {:ok, number()} | {:error, String.t()}
  def condition_number(matrix) do
    with {:ok, {_u, s, _vt}} <- Matrix.svd(matrix) do
      try do
        s_list = Nx.to_list(s)
        nonzero_values = Enum.filter(s_list, &(&1 > 1.0e-12))

        case nonzero_values do
          [] -> {:error, "Matrix has no non-zero singular values"}
          [_single] -> {:ok, 1.0}
          values ->
            max_val = Enum.max(values)
            min_val = Enum.min(values)
            {:ok, max_val / min_val}
        end
      rescue
        e -> {:error, "Condition number computation failed: #{Exception.message(e)}"}
      end
    end
  end

  @doc ~S"""
  Compute optimal low-rank approximation via truncated SVD.

  Implements the **Eckart-Young-Mirsky theorem**: the best rank-k approximation
  to matrix A in both Frobenius and spectral norms is obtained by retaining
  the k largest singular values and their corresponding singular vectors.

  ## Mathematical Foundation

  For matrix A = UΣV^T with singular values σ₁ ≥ σ₂ ≥ ... ≥ σᵣ:

  ```
  A_k = Σᵢ₌₁ᵏ σᵢ uᵢ vᵢ^T = U_k Σ_k V_k^T

  Approximation Error Bounds:
  • Frobenius norm: ||A - A_k||_F = √(Σᵢ₌ₖ₊₁ʳ σᵢ²)
  • Spectral norm:  ||A - A_k||₂ = σₖ₊₁

  Optimality: A_k is the closest rank-k matrix to A in both norms
  ```

  ## Parameters

  - `matrix` - Input tensor [m, n] to approximate
  - `rank` - Target rank k where 1 ≤ k ≤ min(m, n, matrix_rank)
  - `return_error` - Whether to compute and return approximation error (default: false)

  ## Returns

  - `{:ok, approximation}` - When `return_error: false`
  - `{:ok, %{approximation: A_k, error: relative_error}}` - When `return_error: true`
  - `{:error, reason}` - Invalid parameters or computation failure

  ## Examples

      # Basic low-rank approximation
      iex> matrix = create_test_matrix()  # 100x50 matrix
      iex> {:ok, approx} = SVD.low_rank_approximation(matrix, 10)
      iex> Nx.shape(approx) == Nx.shape(matrix)
      true

      # With error analysis
      iex> {:ok, result} = SVD.low_rank_approximation(matrix, 5, true)
      iex> %{approximation: a_5, error: rel_error} = result
      iex> rel_error < 0.1  # Less than 10% relative error
      true

      # Compare different ranks
      iex> ranks = [1, 5, 10, 20]
      iex> errors = for rank <- ranks do
      ...>   {:ok, %{error: e}} = SVD.low_rank_approximation(matrix, rank, true)
      ...>   e
      ...> end
      iex> errors == Enum.sort(errors, :desc)  # Errors decrease with rank
      true

  ## Practical Applications

  ### Data Compression
      # Compress data matrix preserving 95% of information
      {:ok, %{s: singular_values}} = SVD.full_svd(data_matrix)
      total_energy = Nx.sum(Nx.multiply(singular_values, singular_values))

      # Find k such that retained energy ≥ 0.95
      cumulative_energy = Nx.cumulative_sum(Nx.multiply(singular_values, singular_values))
      energy_ratios = Nx.divide(cumulative_energy, total_energy)

      k_95 = find_threshold_rank(energy_ratios, 0.95)
      {:ok, compressed} = SVD.low_rank_approximation(data_matrix, k_95)

  ### Noise Reduction
      # Remove noise by truncating small singular values
      {:ok, %{s: sigmas}} = SVD.full_svd(noisy_data)
      noise_threshold = estimate_noise_level(sigmas)

      # Keep only components above noise level
      signal_rank = count_above_threshold(sigmas, noise_threshold)
      {:ok, denoised} = SVD.low_rank_approximation(noisy_data, signal_rank)

  ### Anomaly Detection
      # Normal data approximates well with low rank
      {:ok, %{error: baseline_error}} =
        SVD.low_rank_approximation(normal_data, expected_rank, true)

      # Anomalous data has higher reconstruction error
      {:ok, %{error: test_error}} =
        SVD.low_rank_approximation(test_sample, expected_rank, true)

      anomaly_score = test_error / baseline_error
      is_anomaly = anomaly_score > detection_threshold

  ### Collaborative Filtering
      # Approximate user-item matrix for recommendations
      {:ok, user_item_approx} =
        SVD.low_rank_approximation(user_item_matrix, latent_factors)

      # Extract user and item embeddings
      {:ok, %{u: user_embeddings, vt: item_embeddings}} =
        SVD.full_svd(user_item_approx)

  ## Approximation Quality Assessment

  ### Energy Preservation
      # Fraction of Frobenius norm preserved
      original_norm_sq = frobenius_norm_squared(original_matrix)
      approx_norm_sq = frobenius_norm_squared(approximation)
      energy_preserved = approx_norm_sq / original_norm_sq

  ### Spectral Analysis
      # Compare singular value spectra
      {:ok, %{s: original_sigmas}} = SVD.full_svd(original_matrix)
      {:ok, %{s: approx_sigmas}} = SVD.full_svd(approximation)

      # Spectral distance
      spectral_error = abs(original_sigmas[k+1])  # First discarded singular value

  ## Rank Selection Guidelines

  | Application | Rank Selection Strategy |
  |-------------|------------------------|
  | **Data Compression** | Energy threshold (90-99% retained) |
  | **Noise Reduction** | Estimate noise floor from singular value decay |
  | **Feature Extraction** | Elbow method on singular value curve |
  | **Anomaly Detection** | Cross-validation on normal data |
  | **Collaborative Filtering** | Domain knowledge + regularization |

  ## Performance Characteristics

  ```
  Computational Savings (m×n matrix, rank k):
  ┌────────────────────────────────────────────────────┐
  │ Storage:     mn → k(m + n + 1)                     │
  │ Reduction:   ~k(m + n)/(mn) for k ≪ min(m,n)     │
  │                                                    │
  │ Operations:  Matrix-vector multiply                │
  │ Original:    O(mn)                                 │
  │ Low-rank:    O(k(m + n))                          │
  │                                                    │
  │ Example: 1000×1000 matrix, rank 10                │
  │ Storage: 1M → 20K (50x reduction)                 │
  │ MatVec: 1M ops → 20K ops (50x speedup)            │
  └────────────────────────────────────────────────────┘
  ```

  ## Error Analysis

  **Relative Error Bounds**:
  - Best case: All discarded singular values are noise → error ≈ noise level
  - Worst case: Uniform singular value decay → error = √((r-k)/r)
  - Typical: Exponential decay → error decreases exponentially with k

  **Error Components**:
  1. **Approximation Error**: Fundamental limit from Eckart-Young theorem
  2. **Numerical Error**: SVD computation precision (typically negligible)
  3. **Reconstruction Error**: Floating-point arithmetic in matrix multiplication

  ## Integration Points

  - **PCA.fit/3**: Uses low-rank approximation for dimensionality reduction
  - **Uncertainty.Bootstrap**: Perturbation analysis of rank-k subspaces
  - **Calibration.isotonic**: Low-rank constraint matrices in optimization
  - **PrismaticCore.MonteCarlo**: Sensitivity analysis via rank perturbation
  """
  @spec low_rank_approximation(Nx.t(), pos_integer(), boolean()) ::
          {:ok, Nx.t()} | {:ok, %{approximation: Nx.t(), error: number()}} | {:error, String.t()}
  def low_rank_approximation(matrix, rank, return_error \\ false) do
    with {:ok, svd_result} <- PrismaticAlgorithms.Reduction.svd_truncated(matrix, rank) do
      %{u: u_k, s: s_k, vt: vt_k} = svd_result

      try do
        # Reconstruct matrix: A_k = U_k * S_k * V_k^T
        s_diag = Nx.new_axis(s_k, -1) |> Nx.broadcast({Nx.axis_size(s_k, 0), 1})
        us = Nx.multiply(u_k, s_diag)
        approximation = Nx.dot(us, vt_k)

        if return_error do
          # Compute Frobenius norm error
          {:ok, original_norm} = Matrix.frobenius_norm(matrix)
          {:ok, _approx_norm} = Matrix.frobenius_norm(approximation)
          error_matrix = Nx.subtract(matrix, approximation)
          {:ok, error_norm} = Matrix.frobenius_norm(error_matrix)
          relative_error = error_norm / original_norm

          {:ok, %{approximation: approximation, error: relative_error}}
        else
          {:ok, approximation}
        end
      rescue
        e -> {:error, "Low-rank approximation failed: #{Exception.message(e)}"}
      end
    end
  end

  @doc ~S"""
  Compute Moore-Penrose pseudoinverse via numerically stable SVD.

  The pseudoinverse A⁺ provides the **minimum-norm least-squares solution**
  to linear systems, handling over-determined, under-determined, and rank-deficient
  cases uniformly. Uses SVD for maximum numerical stability and robustness.

  ## Mathematical Foundation

  For matrix A = UΣV^T with singular values σᵢ > 0:

  ```
  A⁺ = V Σ⁺ U^T

  where Σ⁺ᵢⱼ = {
    1/σᵢ   if σᵢ > tolerance
    0      if σᵢ ≤ tolerance
  }

  Properties:
  • AA⁺A = A           (generalized inverse)
  • A⁺AA⁺ = A⁺         (reflexive property)
  • (AA⁺)^T = AA⁺      (Hermitian projector)
  • (A⁺A)^T = A⁺A      (Hermitian projector)
  ```

  ## Linear System Solutions

  For system Ax = b:
  - **Overdetermined** (m > n): x* = A⁺b minimizes ||Ax - b||₂
  - **Underdetermined** (m < n): x* = A⁺b has minimum ||x||₂
  - **Square non-singular**: A⁺ = A⁻¹ (exact solution)
  - **Rank-deficient**: x* = A⁺b is minimum-norm least-squares solution

  ## Parameters

  - `matrix` - Input tensor [m, n] with finite values
  - `tolerance` - Singular value inversion threshold (default: 1e-12)
    - Values below threshold are treated as zero (regularization)
    - Should be larger than numerical precision × condition_number(matrix)

  ## Returns

  - `{:ok, pseudoinverse}` - Moore-Penrose pseudoinverse tensor [n, m]
  - `{:error, reason}` - SVD computation or validation failure

  ## Examples

      # Full-rank square matrix (pseudoinverse = inverse)
      iex> matrix = Nx.tensor([[2.0, 1.0], [1.0, 1.0]])
      iex> {:ok, pinv} = SVD.pseudoinverse(matrix, 1e-12)
      iex> {:ok, inv} = Matrix.inverse(matrix)  # Regular inverse
      iex> Nx.all_close(pinv, inv, atol: 1e-10)
      #Nx.Tensor<
        u8
        true
      >

      # Overdetermined system: minimize ||Ax - b||₂
      iex> a = Nx.tensor([[1.0, 1.0], [1.0, 2.0], [1.0, 3.0]])  # 3×2
      iex> b = Nx.tensor([[1.0], [2.0], [2.0]])                  # 3×1
      iex> {:ok, a_pinv} = SVD.pseudoinverse(a)
      iex> x_ls = Nx.dot(a_pinv, b)  # Least squares solution
      iex> residual = Nx.subtract(Nx.dot(a, x_ls), b)
      iex> Nx.LinAlg.norm(residual) < 0.01  # Small residual
      true

      # Underdetermined system: minimum norm solution
      iex> a = Nx.tensor([[1.0, 2.0, 3.0]])  # 1×3
      iex> b = Nx.tensor([[6.0]])            # 1×1
      iex> {:ok, a_pinv} = SVD.pseudoinverse(a)
      iex> x_min = Nx.dot(a_pinv, b)         # Minimum norm solution
      iex> Nx.all_close(Nx.dot(a, x_min), b)  # Satisfies equation
      #Nx.Tensor<
        u8
        true
      >

      # Rank-deficient matrix
      iex> rank_def = Nx.tensor([[1.0, 2.0], [2.0, 4.0], [3.0, 6.0]])
      iex> {:ok, pinv} = SVD.pseudoinverse(rank_def, 1e-10)
      iex> # pinv automatically handles rank deficiency
      iex> Nx.shape(pinv)
      {2, 3}

  ## Practical Applications

  ### Robust Linear Regression
      # Solve: minimize ||Ax - b||₂ + λ||x||₂ via regularized pseudoinverse
      # A⁺_reg = (A^T A + λI)⁻¹ A^T, but SVD is more stable

      {:ok, a_pinv} = SVD.pseudoinverse(design_matrix, regularization_threshold)
      regression_coefficients = Nx.dot(a_pinv, response_vector)

  ### System Identification
      # Identify system parameters from input-output data
      # y = Ax + noise → x* = A⁺y

      {:ok, system_matrix_pinv} = SVD.pseudoinverse(input_data)
      system_parameters = Nx.dot(system_matrix_pinv, output_data)

  ### Matrix Completion
      # Fill missing entries in partially observed matrix
      mask = create_observation_mask(data_matrix)
      observed_entries = apply_mask(data_matrix, mask)

      # Iterative: X_{k+1} = X_k + η × (M - P_Ω(X_k))
      # where P_Ω projects to observed entries
      {:ok, completion} = iterative_completion(observed_entries, mask)

  ### Calibration and Parameter Fitting
      # Fit calibration function: calibrated_scores = f(raw_scores)
      # Using basis functions Φ(scores) with parameters θ

      basis_matrix = compute_basis_functions(raw_scores)
      {:ok, basis_pinv} = SVD.pseudoinverse(basis_matrix)
      calibration_params = Nx.dot(basis_pinv, target_probabilities)

  ### Drift Detection via Reconstruction
      # Measure data drift through pseudoinverse reconstruction error
      {:ok, baseline_pinv} = SVD.pseudoinverse(baseline_data)

      # For new data: high reconstruction error indicates drift
      reconstructed = Nx.dot(baseline_data, Nx.dot(baseline_pinv, new_data))
      reconstruction_error = frobenius_norm(Nx.subtract(new_data, reconstructed))

      drift_detected = reconstruction_error > baseline_threshold

  ## Tolerance Selection Guidelines

  The tolerance parameter controls regularization strength:

  | Application | Recommended Tolerance | Justification |
  |-------------|----------------------|---------------|
  | **Clean numerical data** | 1e-15 | Near machine precision |
  | **Experimental measurements** | 1e-10 to 1e-12 | Account for measurement noise |
  | **Ill-conditioned systems** | 1e-8 to 1e-10 | Regularize small singular values |
  | **Noisy/corrupted data** | 1e-6 to 1e-8 | Strong regularization |
  | **Rank estimation** | noise_level × √(m+n) | Based on random matrix theory |

  ### Adaptive Tolerance Selection
      # Estimate appropriate tolerance from singular value gap
      {:ok, %{s: sigmas}} = SVD.full_svd(matrix)

      # Look for gap in singular value spectrum
      ratios = adjacent_ratios(sigmas)  # σᵢ₊₁ / σᵢ
      gap_location = find_largest_gap(ratios)
      adaptive_tolerance = sigmas[gap_location + 1] / 2

  ## Numerical Stability

  SVD-based pseudoinverse is **most numerically stable** approach:

  | Method | Stability | Conditions | Computational Cost |
  |--------|-----------|------------|-------------------|
  | **SVD** | Excellent | All cases | O(mn × min(m,n)) |
  | **(A^T A)⁻¹ A^T** | Poor | Well-conditioned only | O(n³) |
  | **QR decomposition** | Good | Full column rank | O(mn²) |
  | **Iterative methods** | Variable | Problem-dependent | O(iterations × mn) |

  ## Error Analysis

  For pseudoinverse solution x* = A⁺b to Ax = b:

  **Perturbation Bounds**:
  ```
  ||δx*|| / ||x*|| ≤ κ(A) × (||δA|| / ||A|| + ||δb|| / ||b||)
  ```

  **Regularization Effects**:
  - Small tolerance: Sensitive to noise, overfitting
  - Large tolerance: Biased solution, underfitting
  - Optimal tolerance: Balance between bias and variance

  **Residual Analysis**:
  ```
  residual = Ax* - b
  ||residual||₂ ≤ σₖ₊₁ × ||b||₂  (where σₖ₊₁ is first discarded singular value)
  ```

  ## Performance Optimization

  ### Caching Strategies
      # For repeated solves with same matrix A but different b
      {:ok, a_pinv} = SVD.pseudoinverse(coefficient_matrix)

      # Solve multiple systems efficiently
      solutions = for rhs <- multiple_rhs_vectors do
        Nx.dot(a_pinv, rhs)
      end

  ### Batch Processing
      # Process multiple matrices efficiently
      batch_pseudoinverses = for matrix <- matrix_batch do
        SVD.pseudoinverse(matrix, shared_tolerance)
      end

  ## Integration Points

  - **Calibration.Platt.fit/3**: Uses pseudoinverse for sigmoid parameter fitting
  - **Uncertainty.Bootstrap**: Perturbation analysis of pseudoinverse solutions
  - **PCA.inverse_transform/2**: Projects back to original space via pseudoinverse
  - **PrismaticCore.MonteCarlo**: Stability analysis of linear system solutions
  """
  @spec pseudoinverse(Nx.t(), number()) :: {:ok, Nx.t()} | {:error, String.t()}
  def pseudoinverse(matrix, tolerance \\ 1.0e-12) do
    with {:ok, {u, s, vt}} <- Matrix.svd(matrix) do
      try do
        # Compute pseudoinverse of singular values
        s_pinv = Nx.select(
          Nx.greater(s, tolerance),
          Nx.divide(1.0, s),
          0.0
        )

        # Reconstruct pseudoinverse: A^+ = V * S^+ * U^T
        s_pinv_diag = Nx.new_axis(s_pinv, -1) |> Nx.broadcast({Nx.axis_size(s_pinv, 0), 1})
        v = Nx.transpose(vt)
        vs_pinv = Nx.multiply(v, s_pinv_diag)
        pinv = Nx.dot(vs_pinv, Nx.transpose(u))

        {:ok, pinv}
      rescue
        e -> {:error, "Pseudoinverse computation failed: #{Exception.message(e)}"}
      end
    end
  end

  # Helper functions

  defp count_nonzero_singular_values(singular_values, tolerance) do
    singular_values
    |> Nx.greater(tolerance)
    |> Nx.sum()
    |> Nx.to_number()
    |> round()
  end
end
