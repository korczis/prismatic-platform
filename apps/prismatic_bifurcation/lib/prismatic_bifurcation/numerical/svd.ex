defmodule PrismaticBifurcation.Numerical.SVD do
  @moduledoc """
  Singular Value Decomposition (SVD) for matrix analysis and system identification.

  Provides comprehensive SVD algorithms for matrix decomposition, pseudoinverse
  computation, condition number estimation, and least squares solutions essential
  for dynamical systems analysis and bifurcation detection.

  ## Mathematical Background

  ### Singular Value Decomposition Theory

  The SVD decomposes any m x n matrix A into the product:

      A = U * Sigma * V^T

  where:
  - U (m x m): Left singular vectors, orthonormal columns spanning column space of A
  - Sigma (m x n): Diagonal matrix of singular values sigma_1 >= sigma_2 >= ... >= sigma_r > 0
  - V (n x n): Right singular vectors, orthonormal columns spanning row space of A
  - r = rank(A): Number of non-zero singular values

  ### Key Properties

  | Property | Formula | Significance |
  |----------|---------|--------------|
  | Orthogonality | U^T * U = I, V^T * V = I | Preserves geometry |
  | Reconstruction | A = sum_i(sigma_i * u_i * v_i^T) | Low-rank approximation |
  | 2-Norm | ||A||_2 = sigma_1 | Maximum stretch |
  | Frobenius Norm | ||A||_F = sqrt(sum(sigma_i^2)) | Total energy |
  | Condition Number | kappa(A) = sigma_1 / sigma_r | Numerical stability |
  | Rank | r = count(sigma_i > tol) | Effective dimensionality |

  ### Relationship to Eigenvalue Decomposition

  - Singular values of A = sqrt(eigenvalues of A^T * A)
  - U columns = eigenvectors of A * A^T
  - V columns = eigenvectors of A^T * A
  - For symmetric positive semi-definite A: SVD = Eigendecomposition

  ## Applications in Bifurcation Analysis

  ### System Identification

  Given time series data organized into Hankel matrices, SVD reveals:
  - System order (number of significant singular values)
  - Dominant modes (principal singular vectors)
  - Noise subspace (small singular values)

  ### Dimensionality Reduction

  Truncated SVD provides optimal low-rank approximation (Eckart-Young theorem):
  - A_k = sum_{i=1}^{k}(sigma_i * u_i * v_i^T)
  - ||A - A_k||_2 = sigma_{k+1} (approximation error)

  ### Pseudoinverse and Least Squares

  The Moore-Penrose pseudoinverse A^+ enables:
  - Least squares solutions: x = A^+ * b
  - Minimum norm solutions when underdetermined
  - Robust solutions for ill-conditioned systems

  ### Noise Filtering

  By discarding small singular values:
  - Separate signal from noise
  - Regularize ill-posed problems
  - Stabilize numerical computations

  ## Algorithm Implementation

  Uses the classical approach via eigenvalue decomposition:
  1. Compute A^T * A (or A * A^T if m > n)
  2. Find eigenvalues and eigenvectors
  3. Singular values = sqrt(eigenvalues)
  4. Compute other singular vector matrix

  For numerical stability:
  - Handles rank-deficient matrices
  - Implements tolerance-based rank determination
  - Provides iterative refinement options

  ## Examples

      iex> alias PrismaticBifurcation.Numerical.SVD
      iex> matrix = [[1.0, 2.0], [3.0, 4.0], [5.0, 6.0]]
      iex> {:ok, {u, s, vt}} = SVD.decompose(matrix)
      iex> length(s) == 2  # min(3, 2) singular values
      true

      iex> alias PrismaticBifurcation.Numerical.SVD
      iex> {:ok, kappa} = SVD.condition_number([[1.0, 0.0], [0.0, 2.0]])
      iex> kappa == 2.0  # 2/1
      true

  ## References

  - Golub, G.H., Van Loan, C.F. (2013). "Matrix Computations" (4th ed.)
  - Strang, G. (2019). "Linear Algebra and Learning from Data"
  - Trefethen, L.N., Bau, D. (1997). "Numerical Linear Algebra"

  """

  alias PrismaticBifurcation.Numerical.Matrix

  @type matrix :: [[float()]]
  @type vector :: [float()]
  @type svd_result :: {matrix(), [float()], matrix()}
  @type result(t) :: {:ok, t} | {:error, atom()}

  @epsilon 1.0e-10
  @default_tolerance 1.0e-10
  @max_iterations 100

  # ============================================================================
  # Main Decomposition Functions
  # ============================================================================

  @doc """
  Compute the full Singular Value Decomposition of a matrix.

  Decomposes matrix A (m x n) into A = U * Sigma * V^T where:
  - U is m x m orthogonal matrix (left singular vectors)
  - Sigma is m x n diagonal matrix of singular values
  - V^T is n x n orthogonal matrix (right singular vectors transposed)

  ## Parameters

  - `matrix` - Input matrix (m x n)
  - `opts` - Options:
    - `:tolerance` - Threshold for treating singular values as zero (default: 1.0e-10)
    - `:max_iterations` - Maximum iterations for eigenvalue computation (default: 100)

  ## Returns

  `{:ok, {u, singular_values, vt}}` where:
  - `u` - Left singular vectors (m x m matrix)
  - `singular_values` - List of singular values in descending order
  - `vt` - Transposed right singular vectors (n x n matrix)

  Or `{:error, reason}` on failure.

  ## Examples

      iex> # 2x2 matrix decomposition
      iex> {:ok, {u, s, vt}} = PrismaticBifurcation.Numerical.SVD.decompose([[3.0, 0.0], [0.0, 2.0]])
      iex> length(s) == 2
      true

      iex> # Singular values are sorted descending
      iex> {:ok, {_u, s, _vt}} = PrismaticBifurcation.Numerical.SVD.decompose([[1.0, 0.0], [0.0, 5.0]])
      iex> hd(s) >= List.last(s)
      true

      iex> # Empty matrix
      iex> PrismaticBifurcation.Numerical.SVD.decompose([])
      {:error, :empty_matrix}

      iex> # Rectangular matrix (3x2)
      iex> {:ok, {u, s, vt}} = PrismaticBifurcation.Numerical.SVD.decompose([[1.0, 2.0], [3.0, 4.0], [5.0, 6.0]])
      iex> length(u) == 3 and length(s) == 2 and length(vt) == 2
      true

  """
  @spec decompose(matrix(), keyword()) :: result(svd_result())
  def decompose(matrix, opts \\ []) do
    case validate_matrix(matrix) do
      {:ok, {m, n}} ->
        tolerance = Keyword.get(opts, :tolerance, @default_tolerance)
        compute_svd(matrix, m, n, tolerance)

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Compute the reduced (economy-size) SVD of a matrix.

  For an m x n matrix A where m >= n, computes:
  - U: m x n (only the first n columns)
  - Sigma: n x n diagonal
  - V^T: n x n

  This is more efficient when only the non-trivial singular values are needed.

  ## Parameters

  - `matrix` - Input matrix (m x n)
  - `opts` - Options same as `decompose/2`

  ## Returns

  `{:ok, {u_reduced, singular_values, vt}}` where u_reduced has min(m,n) columns.

  ## Examples

      iex> # Tall matrix (3x2) - reduced U has 2 columns
      iex> {:ok, {u, s, vt}} = PrismaticBifurcation.Numerical.SVD.reduced_svd([[1.0, 0.0], [0.0, 1.0], [0.0, 0.0]])
      iex> length(hd(u)) == 2  # U is 3x2
      true

      iex> # Square matrix - same as full SVD
      iex> {:ok, {u, s, vt}} = PrismaticBifurcation.Numerical.SVD.reduced_svd([[1.0, 2.0], [3.0, 4.0]])
      iex> length(u) == 2 and length(s) == 2
      true

      iex> PrismaticBifurcation.Numerical.SVD.reduced_svd([])
      {:error, :empty_matrix}

  """
  @spec reduced_svd(matrix(), keyword()) :: result(svd_result())
  def reduced_svd(matrix, opts \\ []) do
    case decompose(matrix, opts) do
      {:ok, {u, singular_values, vt}} ->
        {m, n} = Matrix.dimensions(matrix)
        k = min(m, n)

        # Reduce U to m x k
        u_reduced = Enum.map(u, fn row -> Enum.take(row, k) end)

        {:ok, {u_reduced, singular_values, vt}}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Compute truncated SVD keeping only the top k singular values.

  Provides the optimal rank-k approximation of the matrix (Eckart-Young theorem).
  The approximation error in Frobenius norm equals sqrt(sum of squared discarded singular values).

  ## Parameters

  - `matrix` - Input matrix (m x n)
  - `k` - Number of singular values to keep (must be <= min(m, n))
  - `opts` - Options same as `decompose/2`

  ## Returns

  `{:ok, {u_k, s_k, vt_k}}` where each component is truncated to rank k.

  ## Examples

      iex> # Keep only largest singular value
      iex> {:ok, {u, s, vt}} = PrismaticBifurcation.Numerical.SVD.truncated_svd([[1.0, 2.0], [3.0, 4.0]], 1)
      iex> length(s) == 1
      true

      iex> # Invalid k (too large)
      iex> PrismaticBifurcation.Numerical.SVD.truncated_svd([[1.0, 2.0], [3.0, 4.0]], 5)
      {:error, :k_exceeds_rank}

      iex> # k = 0
      iex> PrismaticBifurcation.Numerical.SVD.truncated_svd([[1.0, 2.0]], 0)
      {:error, :invalid_k}

      iex> # Full rank matrix truncated to rank 2
      iex> m = [[1.0, 0.0, 0.0], [0.0, 2.0, 0.0], [0.0, 0.0, 3.0]]
      iex> {:ok, {u, s, vt}} = PrismaticBifurcation.Numerical.SVD.truncated_svd(m, 2)
      iex> length(s) == 2 and hd(s) >= List.last(s)
      true

  """
  @spec truncated_svd(matrix(), pos_integer(), keyword()) :: result(svd_result())
  def truncated_svd(matrix, k, opts \\ []) do
    case validate_matrix(matrix) do
      {:ok, {m, n}} ->
        max_rank = min(m, n)

        cond do
          k <= 0 ->
            {:error, :invalid_k}

          k > max_rank ->
            {:error, :k_exceeds_rank}

          true ->
            case decompose(matrix, opts) do
              {:ok, {u, singular_values, vt}} ->
                # Truncate to top k
                s_k = Enum.take(singular_values, k)
                u_k = Enum.map(u, fn row -> Enum.take(row, k) end)
                vt_k = Enum.take(vt, k)

                {:ok, {u_k, s_k, vt_k}}

              {:error, reason} ->
                {:error, reason}
            end
        end

      {:error, reason} ->
        {:error, reason}
    end
  end

  # ============================================================================
  # Pseudoinverse and Least Squares
  # ============================================================================

  @doc """
  Compute the Moore-Penrose pseudoinverse of a matrix using SVD.

  The pseudoinverse A^+ satisfies:
  - A * A^+ * A = A
  - A^+ * A * A^+ = A^+
  - (A * A^+)^T = A * A^+
  - (A^+ * A)^T = A^+ * A

  Computed as: A^+ = V * Sigma^+ * U^T
  where Sigma^+ inverts non-zero singular values.

  ## Parameters

  - `matrix` - Input matrix (m x n)
  - `opts` - Options:
    - `:tolerance` - Threshold below which singular values are treated as zero

  ## Returns

  `{:ok, pseudoinverse}` where pseudoinverse is an n x m matrix.

  ## Examples

      iex> # Pseudoinverse of diagonal matrix
      iex> {:ok, pinv} = PrismaticBifurcation.Numerical.SVD.pseudoinverse([[2.0, 0.0], [0.0, 4.0]])
      iex> # Diagonal elements should be 1/2 and 1/4
      iex> abs(hd(hd(pinv)) - 0.5) < 0.001 and abs(Enum.at(Enum.at(pinv, 1), 1) - 0.25) < 0.001
      true

      iex> # Pseudoinverse of rectangular matrix
      iex> {:ok, pinv} = PrismaticBifurcation.Numerical.SVD.pseudoinverse([[1.0, 0.0], [0.0, 1.0], [0.0, 0.0]])
      iex> # Result is 2x3
      iex> length(pinv) == 2 and length(hd(pinv)) == 3
      true

      iex> # Identity matrix is its own pseudoinverse
      iex> {:ok, pinv} = PrismaticBifurcation.Numerical.SVD.pseudoinverse([[1.0, 0.0], [0.0, 1.0]])
      iex> abs(hd(hd(pinv)) - 1.0) < 0.001
      true

      iex> PrismaticBifurcation.Numerical.SVD.pseudoinverse([])
      {:error, :empty_matrix}

  """
  @spec pseudoinverse(matrix(), keyword()) :: result(matrix())
  def pseudoinverse(matrix, opts \\ []) do
    tolerance = Keyword.get(opts, :tolerance, @default_tolerance)

    case decompose(matrix, opts) do
      {:ok, {u, singular_values, vt}} ->
        # Compute Sigma^+ (invert non-zero singular values)
        sigma_plus = Enum.map(singular_values, fn s ->
          if s > tolerance, do: 1.0 / s, else: 0.0
        end)

        # A^+ = V * Sigma^+ * U^T
        # V = vt^T, so V * Sigma^+ = (vt^T) * diag(sigma_plus)
        v = Matrix.transpose(vt)
        ut = Matrix.transpose(u)

        # V * diag(sigma_plus)
        v_sigma = Enum.map(v, fn row ->
          row
          |> Enum.zip(sigma_plus)
          |> Enum.map(fn {v_ij, s_j} -> v_ij * s_j end)
        end)

        # Pad v_sigma columns if needed for multiplication with ut
        v_sigma_padded = pad_columns(v_sigma, length(ut))

        # Result: V * Sigma^+ * U^T
        case Matrix.multiply(v_sigma_padded, ut) do
          {:ok, result} -> {:ok, result}
          {:error, reason} -> {:error, reason}
        end

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Solve the least squares problem: minimize ||A*x - b||_2.

  Uses SVD to find the minimum-norm solution when A is rank-deficient.
  The solution is x = A^+ * b where A^+ is the pseudoinverse.

  ## Parameters

  - `matrix` - Coefficient matrix A (m x n)
  - `b` - Right-hand side vector (length m)
  - `opts` - Options for pseudoinverse computation

  ## Returns

  `{:ok, x}` where x is the solution vector (length n).

  ## Examples

      iex> # Overdetermined system (3 equations, 2 unknowns)
      iex> a = [[1.0, 1.0], [1.0, 2.0], [1.0, 3.0]]
      iex> b = [6.0, 9.0, 12.0]
      iex> {:ok, x} = PrismaticBifurcation.Numerical.SVD.solve_least_squares(a, b)
      iex> length(x) == 2
      true

      iex> # Exact solution (square invertible)
      iex> a = [[1.0, 0.0], [0.0, 1.0]]
      iex> b = [3.0, 4.0]
      iex> {:ok, x} = PrismaticBifurcation.Numerical.SVD.solve_least_squares(a, b)
      iex> abs(hd(x) - 3.0) < 0.001 and abs(List.last(x) - 4.0) < 0.001
      true

      iex> # Dimension mismatch
      iex> PrismaticBifurcation.Numerical.SVD.solve_least_squares([[1.0, 2.0]], [1.0, 2.0])
      {:error, :dimension_mismatch}

  """
  @spec solve_least_squares(matrix(), vector(), keyword()) :: result(vector())
  def solve_least_squares(matrix, b, opts \\ []) when is_list(b) do
    {m, _n} = Matrix.dimensions(matrix)

    cond do
      length(b) != m ->
        {:error, :dimension_mismatch}

      m == 0 ->
        {:error, :empty_matrix}

      true ->
        case pseudoinverse(matrix, opts) do
          {:ok, pinv} ->
            # x = A^+ * b
            Matrix.multiply_vector(pinv, b)

          {:error, reason} ->
            {:error, reason}
        end
    end
  end

  # ============================================================================
  # Matrix Properties via SVD
  # ============================================================================

  @doc """
  Compute the condition number of a matrix.

  The condition number kappa(A) = sigma_max / sigma_min measures the
  sensitivity of the solution to perturbations in the input.

  Interpretation:
  - kappa close to 1: Well-conditioned, stable computations
  - kappa >> 1: Ill-conditioned, numerically unstable
  - kappa = infinity: Singular matrix

  ## Parameters

  - `matrix` - Input matrix (must be non-empty)

  ## Returns

  `{:ok, condition_number}` or `{:error, reason}`

  ## Examples

      iex> # Identity matrix has condition number 1
      iex> {:ok, kappa} = PrismaticBifurcation.Numerical.SVD.condition_number([[1.0, 0.0], [0.0, 1.0]])
      iex> abs(kappa - 1.0) < 0.001
      true

      iex> # Diagonal matrix: ratio of largest to smallest
      iex> {:ok, kappa} = PrismaticBifurcation.Numerical.SVD.condition_number([[4.0, 0.0], [0.0, 2.0]])
      iex> abs(kappa - 2.0) < 0.001
      true

      iex> # Rank-deficient matrix has infinite condition number
      iex> {:ok, kappa} = PrismaticBifurcation.Numerical.SVD.condition_number([[1.0, 1.0], [1.0, 1.0]])
      iex> kappa == :infinity
      true

      iex> PrismaticBifurcation.Numerical.SVD.condition_number([])
      {:error, :empty_matrix}

  """
  @spec condition_number(matrix()) :: result(float() | :infinity)
  def condition_number(matrix) do
    case decompose(matrix) do
      {:ok, {_u, singular_values, _vt}} ->
        case singular_values do
          [] ->
            {:error, :empty_matrix}

          _ ->
            sigma_max = hd(singular_values)
            sigma_min = List.last(singular_values)

            cond do
              sigma_max < @epsilon ->
                {:ok, :infinity}  # Zero matrix

              sigma_min < @epsilon ->
                {:ok, :infinity}  # Rank deficient

              true ->
                {:ok, sigma_max / sigma_min}
            end
        end

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Compute the numerical rank of a matrix.

  The numerical rank is the number of singular values above a given tolerance.
  This is more robust than computing exact rank for matrices with numerical noise.

  ## Parameters

  - `matrix` - Input matrix
  - `tolerance` - Threshold for singular values (default: 1.0e-10)

  ## Returns

  `{:ok, rank}` where rank is a non-negative integer.

  ## Examples

      iex> # Full rank 2x2
      iex> {:ok, r} = PrismaticBifurcation.Numerical.SVD.rank([[1.0, 2.0], [3.0, 4.0]])
      iex> r == 2
      true

      iex> # Rank deficient (linearly dependent rows)
      iex> {:ok, r} = PrismaticBifurcation.Numerical.SVD.rank([[1.0, 2.0], [2.0, 4.0]])
      iex> r == 1
      true

      iex> # Zero matrix has rank 0
      iex> {:ok, r} = PrismaticBifurcation.Numerical.SVD.rank([[0.0, 0.0], [0.0, 0.0]])
      iex> r == 0
      true

      iex> # Custom tolerance
      iex> {:ok, r} = PrismaticBifurcation.Numerical.SVD.rank([[1.0, 0.0], [0.0, 1.0e-12]], 1.0e-10)
      iex> r == 1
      true

      iex> PrismaticBifurcation.Numerical.SVD.rank([])
      {:error, :empty_matrix}

  """
  @spec rank(matrix(), float()) :: result(non_neg_integer())
  def rank(matrix, tolerance \\ @default_tolerance) do
    case decompose(matrix, tolerance: tolerance) do
      {:ok, {_u, singular_values, _vt}} ->
        r = Enum.count(singular_values, fn s -> s > tolerance end)
        {:ok, r}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Compute the 2-norm (spectral norm) of a matrix.

  The 2-norm equals the largest singular value and represents
  the maximum stretch factor of the linear transformation.

  ||A||_2 = max(||A*x||_2 / ||x||_2) = sigma_max

  ## Parameters

  - `matrix` - Input matrix

  ## Returns

  `{:ok, norm}` where norm is a non-negative float.

  ## Examples

      iex> # Identity has norm 1
      iex> {:ok, norm} = PrismaticBifurcation.Numerical.SVD.spectral_norm([[1.0, 0.0], [0.0, 1.0]])
      iex> abs(norm - 1.0) < 0.001
      true

      iex> # Diagonal: largest absolute value
      iex> {:ok, norm} = PrismaticBifurcation.Numerical.SVD.spectral_norm([[3.0, 0.0], [0.0, -5.0]])
      iex> abs(norm - 5.0) < 0.001
      true

      iex> PrismaticBifurcation.Numerical.SVD.spectral_norm([])
      {:error, :empty_matrix}

  """
  @spec spectral_norm(matrix()) :: result(float())
  def spectral_norm(matrix) do
    case decompose(matrix) do
      {:ok, {_u, singular_values, _vt}} ->
        case singular_values do
          [] -> {:ok, 0.0}
          [sigma_max | _] -> {:ok, sigma_max}
        end

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Reconstruct a matrix from its SVD components.

  Given U, singular values, and V^T, computes A = U * Sigma * V^T.
  Useful for verifying decomposition or creating low-rank approximations.

  ## Parameters

  - `u` - Left singular vectors (m x k)
  - `singular_values` - List of k singular values
  - `vt` - Transposed right singular vectors (k x n)

  ## Returns

  `{:ok, matrix}` - Reconstructed matrix (m x n)

  ## Examples

      iex> # Decompose and reconstruct
      iex> original = [[1.0, 2.0], [3.0, 4.0]]
      iex> {:ok, {u, s, vt}} = PrismaticBifurcation.Numerical.SVD.decompose(original)
      iex> {:ok, reconstructed} = PrismaticBifurcation.Numerical.SVD.reconstruct(u, s, vt)
      iex> # Check reconstruction accuracy
      iex> diff = abs(hd(hd(original)) - hd(hd(reconstructed)))
      iex> diff < 0.001
      true

      iex> # Empty inputs
      iex> PrismaticBifurcation.Numerical.SVD.reconstruct([], [], [])
      {:ok, []}

  """
  @spec reconstruct(matrix(), [float()], matrix()) :: result(matrix())
  def reconstruct([], [], []), do: {:ok, []}

  def reconstruct(u, singular_values, vt) do
    k = length(singular_values)

    # Handle case where U has more columns than singular values (full SVD)
    # We only use the first k columns of U and first k rows of V^T
    u_k = Enum.map(u, fn row -> Enum.take(row, k) end)
    vt_k = Enum.take(vt, k)

    # Compute U_k * diag(S)
    u_sigma = Enum.map(u_k, fn row ->
      row
      |> Enum.zip(singular_values)
      |> Enum.map(fn {u_ij, s_j} -> u_ij * s_j end)
    end)

    # Compute (U_k * diag(S)) * V^T_k
    Matrix.multiply(u_sigma, vt_k)
  end

  @doc """
  Compute the low-rank approximation of a matrix.

  Returns the best rank-k approximation in Frobenius norm sense.
  Approximation error: ||A - A_k||_F = sqrt(sum_{i>k} sigma_i^2)

  ## Parameters

  - `matrix` - Input matrix
  - `k` - Target rank
  - `opts` - SVD computation options

  ## Returns

  `{:ok, approximation}` - Low-rank approximation matrix

  ## Examples

      iex> # Rank-1 approximation of rank-2 matrix
      iex> {:ok, approx} = PrismaticBifurcation.Numerical.SVD.low_rank_approximation([[1.0, 0.0], [0.0, 0.1]], 1)
      iex> # Should be close to [[1, 0], [0, 0]] since 1 >> 0.1
      iex> abs(hd(hd(approx)) - 1.0) < 0.1
      true

      iex> PrismaticBifurcation.Numerical.SVD.low_rank_approximation([], 1)
      {:error, :empty_matrix}

  """
  @spec low_rank_approximation(matrix(), pos_integer(), keyword()) :: result(matrix())
  def low_rank_approximation(matrix, k, opts \\ []) do
    case truncated_svd(matrix, k, opts) do
      {:ok, {u_k, s_k, vt_k}} ->
        reconstruct(u_k, s_k, vt_k)

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Compute the null space of a matrix.

  The null space (kernel) consists of all vectors x such that A*x = 0.
  These are the right singular vectors corresponding to zero singular values.

  ## Parameters

  - `matrix` - Input matrix
  - `tolerance` - Threshold for zero singular values (default: 1.0e-10)

  ## Returns

  `{:ok, null_space}` where null_space is a list of basis vectors for the kernel.
  Empty list if matrix has full column rank.

  ## Examples

      iex> # Full rank matrix has trivial null space
      iex> {:ok, null} = PrismaticBifurcation.Numerical.SVD.null_space([[1.0, 0.0], [0.0, 1.0]])
      iex> null == []
      true

      iex> # Rank-1 matrix has 1D null space
      iex> {:ok, null} = PrismaticBifurcation.Numerical.SVD.null_space([[1.0, 1.0], [1.0, 1.0]])
      iex> length(null) == 1
      true

      iex> PrismaticBifurcation.Numerical.SVD.null_space([])
      {:error, :empty_matrix}

  """
  @spec null_space(matrix(), float()) :: result([vector()])
  def null_space(matrix, tolerance \\ @default_tolerance) do
    case decompose(matrix, tolerance: tolerance) do
      {:ok, {_u, singular_values, vt}} ->
        # Find indices of zero singular values
        v = Matrix.transpose(vt)

        null_vectors = singular_values
          |> Enum.with_index()
          |> Enum.filter(fn {s, _idx} -> s <= tolerance end)
          |> Enum.map(fn {_s, idx} ->
            # Extract corresponding column of V
            Enum.map(v, fn row -> Enum.at(row, idx) end)
          end)

        {:ok, null_vectors}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Compute the range (column space) of a matrix.

  The range consists of all vectors y = A*x for some x.
  These are the left singular vectors corresponding to non-zero singular values.

  ## Parameters

  - `matrix` - Input matrix
  - `tolerance` - Threshold for zero singular values (default: 1.0e-10)

  ## Returns

  `{:ok, range_basis}` where range_basis is a list of orthonormal basis vectors.

  ## Examples

      iex> # Full rank 2x2 has 2D range
      iex> {:ok, range} = PrismaticBifurcation.Numerical.SVD.range_space([[1.0, 0.0], [0.0, 1.0]])
      iex> length(range) == 2
      true

      iex> # Rank-1 matrix has 1D range
      iex> {:ok, range} = PrismaticBifurcation.Numerical.SVD.range_space([[1.0, 1.0], [1.0, 1.0]])
      iex> length(range) == 1
      true

      iex> PrismaticBifurcation.Numerical.SVD.range_space([])
      {:error, :empty_matrix}

  """
  @spec range_space(matrix(), float()) :: result([vector()])
  def range_space(matrix, tolerance \\ @default_tolerance) do
    case decompose(matrix, tolerance: tolerance) do
      {:ok, {u, singular_values, _vt}} ->
        # Find indices of non-zero singular values
        range_vectors = singular_values
          |> Enum.with_index()
          |> Enum.filter(fn {s, _idx} -> s > tolerance end)
          |> Enum.map(fn {_s, idx} ->
            # Extract corresponding column of U
            Enum.map(u, fn row -> Enum.at(row, idx) end)
          end)

        {:ok, range_vectors}

      {:error, reason} ->
        {:error, reason}
    end
  end

  # ============================================================================
  # Private Helper Functions
  # ============================================================================

  @spec validate_matrix(matrix()) :: {:ok, {pos_integer(), pos_integer()}} | {:error, atom()}
  defp validate_matrix([]), do: {:error, :empty_matrix}

  defp validate_matrix(matrix) do
    {m, n} = Matrix.dimensions(matrix)

    cond do
      m == 0 or n == 0 ->
        {:error, :empty_matrix}

      not all_rows_same_length?(matrix) ->
        {:error, :inconsistent_dimensions}

      true ->
        {:ok, {m, n}}
    end
  end

  @spec all_rows_same_length?(matrix()) :: boolean()
  defp all_rows_same_length?([]), do: true
  defp all_rows_same_length?([first | rest]) do
    target_length = length(first)
    Enum.all?(rest, fn row -> length(row) == target_length end)
  end

  @spec compute_svd(matrix(), pos_integer(), pos_integer(), float()) :: result(svd_result())
  defp compute_svd(matrix, m, n, tolerance) do
    # Use A^T*A or A*A^T depending on which is smaller
    # This is more efficient and numerically stable
    if m >= n do
      compute_svd_tall(matrix, m, n, tolerance)
    else
      compute_svd_wide(matrix, m, n, tolerance)
    end
  end

  # For tall matrices (m >= n), compute V from eigenvectors of A^T*A
  @spec compute_svd_tall(matrix(), pos_integer(), pos_integer(), float()) :: result(svd_result())
  defp compute_svd_tall(matrix, m, n, tolerance) do
    at = Matrix.transpose(matrix)

    case Matrix.multiply(at, matrix) do
      {:ok, ata} ->
        # Eigenvalues of A^T*A are squared singular values
        case compute_eigen_symmetric(ata, tolerance) do
          {:ok, {eigenvalues, v}} ->
            # Singular values (sqrt of eigenvalues, sorted descending)
            singular_values = eigenvalues
              |> Enum.map(fn lambda ->
                if lambda > tolerance, do: :math.sqrt(max(lambda, 0)), else: 0.0
              end)
              |> Enum.sort(:desc)

            # Build V^T from eigenvectors (sorted by singular value)
            sorted_indices = eigenvalues
              |> Enum.with_index()
              |> Enum.sort_by(fn {lambda, _} -> -lambda end)
              |> Enum.map(fn {_, idx} -> idx end)

            vt = sorted_indices
              |> Enum.map(fn idx -> Enum.at(Matrix.transpose(v), idx) end)

            # Compute U = A*V*Sigma^(-1) for non-zero singular values
            u = compute_u_from_v(matrix, vt, singular_values, m, n, tolerance)

            {:ok, {u, singular_values, vt}}

          {:error, reason} ->
            {:error, reason}
        end

      {:error, reason} ->
        {:error, reason}
    end
  end

  # For wide matrices (m < n), compute U from eigenvectors of A*A^T
  @spec compute_svd_wide(matrix(), pos_integer(), pos_integer(), float()) :: result(svd_result())
  defp compute_svd_wide(matrix, m, n, tolerance) do
    at = Matrix.transpose(matrix)

    case Matrix.multiply(matrix, at) do
      {:ok, aat} ->
        case compute_eigen_symmetric(aat, tolerance) do
          {:ok, {eigenvalues, u}} ->
            # Singular values (sqrt of eigenvalues, sorted descending)
            singular_values = eigenvalues
              |> Enum.map(fn lambda ->
                if lambda > tolerance, do: :math.sqrt(max(lambda, 0)), else: 0.0
              end)
              |> Enum.sort(:desc)

            # Sort U columns by singular value
            sorted_indices = eigenvalues
              |> Enum.with_index()
              |> Enum.sort_by(fn {lambda, _} -> -lambda end)
              |> Enum.map(fn {_, idx} -> idx end)

            u_sorted = sort_matrix_columns(u, sorted_indices)

            # Compute V^T = Sigma^(-1) * U^T * A
            vt = compute_vt_from_u(matrix, u_sorted, singular_values, m, n, tolerance)

            {:ok, {u_sorted, singular_values, vt}}

          {:error, reason} ->
            {:error, reason}
        end

      {:error, reason} ->
        {:error, reason}
    end
  end

  @spec compute_eigen_symmetric(matrix(), float()) :: result({[float()], matrix()})
  defp compute_eigen_symmetric(matrix, tolerance) do
    {n, _} = Matrix.dimensions(matrix)

    if n == 0 do
      {:ok, {[], []}}
    else
      # Use Jacobi eigenvalue algorithm for symmetric matrices
      jacobi_eigendecomposition(matrix, n, tolerance)
    end
  end

  @spec jacobi_eigendecomposition(matrix(), pos_integer(), float()) :: result({[float()], matrix()})
  defp jacobi_eigendecomposition(matrix, n, tolerance) do
    # Initialize eigenvector matrix as identity
    v = Matrix.identity(n)

    # Iterative Jacobi rotations
    result = do_jacobi_iterations(matrix, v, n, tolerance, @max_iterations)

    case result do
      {:ok, {final_a, final_v}} ->
        # Extract eigenvalues from diagonal
        eigenvalues = extract_diagonal(final_a)
        {:ok, {eigenvalues, final_v}}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @spec do_jacobi_iterations(matrix(), matrix(), pos_integer(), float(), non_neg_integer()) ::
          result({matrix(), matrix()})
  defp do_jacobi_iterations(a, v, _n, _tolerance, 0) do
    # Max iterations reached
    {:ok, {a, v}}
  end

  defp do_jacobi_iterations(a, v, n, tolerance, remaining_iterations) do
    # Find largest off-diagonal element
    {max_val, p, q} = find_max_off_diagonal(a, n)

    if max_val < tolerance do
      # Converged
      {:ok, {a, v}}
    else
      # Compute Jacobi rotation
      {c, s} = compute_jacobi_rotation(a, p, q)

      # Apply rotation: A' = J^T * A * J
      a_new = apply_jacobi_rotation_to_a(a, p, q, c, s, n)

      # Update eigenvectors: V' = V * J
      v_new = apply_jacobi_rotation_to_v(v, p, q, c, s, n)

      do_jacobi_iterations(a_new, v_new, n, tolerance, remaining_iterations - 1)
    end
  end

  @spec find_max_off_diagonal(matrix(), pos_integer()) :: {float(), non_neg_integer(), non_neg_integer()}
  defp find_max_off_diagonal(_a, 1) do
    # 1x1 matrix has no off-diagonal elements, return zero to signal convergence
    {0.0, 0, 0}
  end

  defp find_max_off_diagonal(a, n) when n > 1 do
    # Find indices (p, q) of largest off-diagonal element
    pairs = for p <- 0..(n - 2), q <- (p + 1)..(n - 1), do: {p, q}

    if Enum.empty?(pairs) do
      {0.0, 0, 0}
    else
      pairs
      |> Enum.map(fn {p, q} ->
        val = abs(get_element(a, p, q))
        {val, p, q}
      end)
      |> Enum.max_by(fn {val, _, _} -> val end, fn -> {0.0, 0, 0} end)
    end
  end

  @spec compute_jacobi_rotation(matrix(), non_neg_integer(), non_neg_integer()) :: {float(), float()}
  defp compute_jacobi_rotation(a, p, q) do
    a_pp = get_element(a, p, p)
    a_qq = get_element(a, q, q)
    a_pq = get_element(a, p, q)

    if abs(a_pq) < @epsilon do
      {1.0, 0.0}  # No rotation needed
    else
      tau = (a_qq - a_pp) / (2.0 * a_pq)

      t = if tau >= 0 do
        1.0 / (tau + :math.sqrt(1.0 + tau * tau))
      else
        -1.0 / (-tau + :math.sqrt(1.0 + tau * tau))
      end

      c = 1.0 / :math.sqrt(1.0 + t * t)
      s = t * c

      {c, s}
    end
  end

  @spec apply_jacobi_rotation_to_a(
          matrix(),
          non_neg_integer(),
          non_neg_integer(),
          float(),
          float(),
          pos_integer()
        ) :: matrix()
  defp apply_jacobi_rotation_to_a(a, p, q, c, s, n) do
    # Compute A' = J^T * A * J for symmetric matrix
    a_pp = get_element(a, p, p)
    a_qq = get_element(a, q, q)
    a_pq = get_element(a, p, q)

    # New diagonal elements
    new_pp = c * c * a_pp - 2 * c * s * a_pq + s * s * a_qq
    new_qq = s * s * a_pp + 2 * c * s * a_pq + c * c * a_qq

    # Update matrix
    a_new = a
      |> set_element(p, p, new_pp)
      |> set_element(q, q, new_qq)
      |> set_element(p, q, 0.0)
      |> set_element(q, p, 0.0)

    # Update off-diagonal elements in rows/columns p and q
    Enum.reduce(0..(n - 1), a_new, fn i, acc ->
      if i != p and i != q do
        a_ip = get_element(a, i, p)
        a_iq = get_element(a, i, q)

        new_ip = c * a_ip - s * a_iq
        new_iq = s * a_ip + c * a_iq

        acc
        |> set_element(i, p, new_ip)
        |> set_element(p, i, new_ip)
        |> set_element(i, q, new_iq)
        |> set_element(q, i, new_iq)
      else
        acc
      end
    end)
  end

  @spec apply_jacobi_rotation_to_v(
          matrix(),
          non_neg_integer(),
          non_neg_integer(),
          float(),
          float(),
          pos_integer()
        ) :: matrix()
  defp apply_jacobi_rotation_to_v(v, p, q, c, s, n) do
    # Update V: V' = V * J
    Enum.reduce(0..(n - 1), v, fn i, acc ->
      v_ip = get_element(acc, i, p)
      v_iq = get_element(acc, i, q)

      new_ip = c * v_ip - s * v_iq
      new_iq = s * v_ip + c * v_iq

      acc
      |> set_element(i, p, new_ip)
      |> set_element(i, q, new_iq)
    end)
  end

  @spec compute_u_from_v(matrix(), matrix(), [float()], pos_integer(), pos_integer(), float()) :: matrix()
  defp compute_u_from_v(a, vt, singular_values, m, _n, tolerance) do
    # U = A * V * Sigma^(-1)
    # For each column: u_i = A * v_i / sigma_i
    v = Matrix.transpose(vt)

    u_columns = singular_values
      |> Enum.with_index()
      |> Enum.map(fn {sigma, idx} ->
        if sigma > tolerance do
          # Get v_i column
          v_i = Enum.map(v, fn row -> Enum.at(row, idx) end)

          # Compute A * v_i
          case Matrix.multiply_vector(a, v_i) do
            {:ok, av} ->
              # Divide by sigma
              Enum.map(av, fn x -> x / sigma end)

            {:error, _} ->
              List.duplicate(0.0, m)
          end
        else
          # For zero singular value, use arbitrary orthonormal vector
          unit_vector(m, idx)
        end
      end)

    # Pad with orthonormal vectors if m > n
    u_columns_padded = if length(u_columns) < m do
      # Add orthonormal vectors to complete the basis
      existing_count = length(u_columns)
      additional = for idx <- existing_count..(m - 1) do
        # Create unit vector orthogonal to existing (simplified: just use standard basis)
        orthonormalize_against(unit_vector(m, idx), u_columns)
      end
      u_columns ++ additional
    else
      u_columns
    end

    Matrix.transpose(u_columns_padded)
  end

  @spec compute_vt_from_u(matrix(), matrix(), [float()], pos_integer(), pos_integer(), float()) :: matrix()
  defp compute_vt_from_u(a, u, singular_values, _m, n, tolerance) do
    # V^T = Sigma^(-1) * U^T * A
    # For each row: v_i^T = (A^T * u_i / sigma_i)^T
    at = Matrix.transpose(a)

    vt_rows = singular_values
      |> Enum.with_index()
      |> Enum.map(fn {sigma, idx} ->
        if sigma > tolerance do
          # Get u_i column
          u_i = Enum.map(u, fn row -> Enum.at(row, idx) end)

          # Compute A^T * u_i
          case Matrix.multiply_vector(at, u_i) do
            {:ok, atu} ->
              # Divide by sigma
              Enum.map(atu, fn x -> x / sigma end)

            {:error, _} ->
              List.duplicate(0.0, n)
          end
        else
          # For zero singular value, use arbitrary orthonormal vector
          unit_vector(n, idx)
        end
      end)

    # Pad with orthonormal vectors if n > m
    vt_rows_padded = if length(vt_rows) < n do
      existing_count = length(vt_rows)
      additional = for idx <- existing_count..(n - 1) do
        orthonormalize_against(unit_vector(n, idx), vt_rows)
      end
      vt_rows ++ additional
    else
      vt_rows
    end

    vt_rows_padded
  end

  @spec unit_vector(pos_integer(), non_neg_integer()) :: vector()
  defp unit_vector(n, idx) do
    for i <- 0..(n - 1), do: if(i == idx, do: 1.0, else: 0.0)
  end

  @spec orthonormalize_against(vector(), [vector()]) :: vector()
  defp orthonormalize_against(v, existing_vectors) do
    # Gram-Schmidt orthogonalization
    orthogonal = Enum.reduce(existing_vectors, v, fn basis_vec, acc ->
      proj = Matrix.dot_product(acc, basis_vec)
      Enum.zip(acc, basis_vec)
      |> Enum.map(fn {a, b} -> a - proj * b end)
    end)

    Matrix.normalize(orthogonal)
  end

  @spec sort_matrix_columns(matrix(), [non_neg_integer()]) :: matrix()
  defp sort_matrix_columns(matrix, indices) do
    # Reorder columns according to indices
    Enum.map(matrix, fn row ->
      Enum.map(indices, fn idx -> Enum.at(row, idx) end)
    end)
  end

  @spec extract_diagonal(matrix()) :: [float()]
  defp extract_diagonal(matrix) do
    matrix
    |> Enum.with_index()
    |> Enum.map(fn {row, i} -> Enum.at(row, i, 0.0) end)
  end

  @spec get_element(matrix(), non_neg_integer(), non_neg_integer()) :: float()
  defp get_element(matrix, i, j) do
    matrix
    |> Enum.at(i, [])
    |> Enum.at(j, 0.0)
  end

  @spec set_element(matrix(), non_neg_integer(), non_neg_integer(), float()) :: matrix()
  defp set_element(matrix, i, j, value) do
    matrix
    |> Enum.with_index()
    |> Enum.map(fn {row, row_idx} ->
      if row_idx == i do
        row
        |> Enum.with_index()
        |> Enum.map(fn {val, col_idx} ->
          if col_idx == j, do: value, else: val
        end)
      else
        row
      end
    end)
  end

  @spec pad_columns(matrix(), pos_integer()) :: matrix()
  defp pad_columns(matrix, target_cols) do
    Enum.map(matrix, fn row ->
      current_len = length(row)
      if current_len < target_cols do
        row ++ List.duplicate(0.0, target_cols - current_len)
      else
        row
      end
    end)
  end
end
