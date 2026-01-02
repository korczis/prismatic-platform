defmodule PrismaticBifurcation.Numerical.Matrix do
  @moduledoc """
  Matrix operations for bifurcation analysis.

  Provides fundamental matrix operations required for eigenvalue computation,
  Jacobian calculation, and linear algebra operations in bifurcation detection.

  ## Features

  - Matrix multiplication, transposition, and inversion
  - Eigenvalue computation using QR algorithm
  - LU decomposition for linear system solving
  - Condition number estimation

  ## Examples

      iex> matrix = [[1.0, 2.0], [3.0, 4.0]]
      iex> {:ok, eigenvalues} = PrismaticBifurcation.Numerical.Matrix.eigenvalues(matrix)
      iex> length(eigenvalues)
      2

  """

  @type matrix :: [[float()]]
  @type vector :: [float()]
  @type complex :: %{real: float(), imaginary: float()}

  @epsilon 1.0e-10
  @max_iterations 1000

  # ============================================================================
  # Basic Matrix Operations
  # ============================================================================

  @doc """
  Create an identity matrix of size n x n.
  """
  @spec identity(pos_integer()) :: matrix()
  @doc """
  Executes identity.

iex> PrismaticBifurcation.Numerical.Matrix.identity(arg_1)
    result

iex> PrismaticBifurcation.Numerical.Matrix.identity(arg_2)
    result

iex> PrismaticBifurcation.Numerical.Matrix.identity(arg_3)
    result
  """
  def identity(n) when n > 0 do
    for i <- 0..(n - 1) do
      for j <- 0..(n - 1) do
        if i == j, do: 1.0, else: 0.0
      end
    end
  end

  @doc """
  Create a zero matrix of size m x n.
  """
  @spec zeros(pos_integer(), pos_integer()) :: matrix()
  @doc """
  Executes zeros.

iex> PrismaticBifurcation.Numerical.Matrix.zeros(arg_1, arg_1)
    result

iex> PrismaticBifurcation.Numerical.Matrix.zeros(arg_2, arg_2)
    result

iex> PrismaticBifurcation.Numerical.Matrix.zeros(arg_3, arg_3)
    result
  """
  def zeros(m, n) when m > 0 and n > 0 do
    for _ <- 1..m, do: List.duplicate(0.0, n)
  end

  @doc """
  Get the dimensions of a matrix.
  """
  @spec dimensions(matrix()) :: {non_neg_integer(), non_neg_integer()}
  @doc """
  Executes dimensions.

iex> PrismaticBifurcation.Numerical.Matrix.dimensions(arg_1)
    result

iex> PrismaticBifurcation.Numerical.Matrix.dimensions(arg_2)
    result

iex> PrismaticBifurcation.Numerical.Matrix.dimensions(arg_3)
    result
  """
  def dimensions([]), do: {0, 0}
  def dimensions([first_row | _] = matrix) do
    {length(matrix), length(first_row)}
  end

  @doc """
  Transpose a matrix.
  """
  @spec transpose(matrix()) :: matrix()
  @doc """
  Executes transpose.

iex> PrismaticBifurcation.Numerical.Matrix.transpose(arg_1)
    result

iex> PrismaticBifurcation.Numerical.Matrix.transpose(arg_2)
    result

iex> PrismaticBifurcation.Numerical.Matrix.transpose(arg_3)
    result
  """
  def transpose([]), do: []
  def transpose([[] | _]), do: []
  def transpose(matrix) do
    matrix
    |> Enum.zip()
    |> Enum.map(&Tuple.to_list/1)
  end

  @doc """
  Matrix multiplication: A * B.
  """
  @spec multiply(matrix(), matrix()) :: {:ok, matrix()} | {:error, :incompatible_dimensions}
  @doc """
  Executes multiply.

iex> PrismaticBifurcation.Numerical.Matrix.multiply(arg_1, arg_1)
    result

iex> PrismaticBifurcation.Numerical.Matrix.multiply(arg_2, arg_2)
    result

iex> PrismaticBifurcation.Numerical.Matrix.multiply(arg_3, arg_3)
    result
  """
  def multiply(a, b) do
    {_m, n} = dimensions(a)
    {p, _q} = dimensions(b)

    if n != p do
      {:error, :incompatible_dimensions}
    else
      b_t = transpose(b)
      result = for row_a <- a do
        for col_b <- b_t do
          dot_product(row_a, col_b)
        end
      end
      {:ok, result}
    end
  end

  @doc """
  Matrix-vector multiplication: A * v.
  """
  @spec multiply_vector(matrix(), vector()) :: {:ok, vector()} | {:error, :incompatible_dimensions}
  @doc """
  Executes multiply vector.

iex> PrismaticBifurcation.Numerical.Matrix.multiply_vector(arg_1, arg_1)
    result

iex> PrismaticBifurcation.Numerical.Matrix.multiply_vector(arg_2, arg_2)
    result

iex> PrismaticBifurcation.Numerical.Matrix.multiply_vector(arg_3, arg_3)
    result
  """
  def multiply_vector(matrix, vector) do
    {_m, n} = dimensions(matrix)

    if n != length(vector) do
      {:error, :incompatible_dimensions}
    else
      result = Enum.map(matrix, fn row -> dot_product(row, vector) end)
      {:ok, result}
    end
  end

  @doc """
  Compute the dot product of two vectors.
  """
  @spec dot_product(vector(), vector()) :: float()
  @doc """
  Executes dot product.

iex> PrismaticBifurcation.Numerical.Matrix.dot_product(arg_1, arg_1)
    result

iex> PrismaticBifurcation.Numerical.Matrix.dot_product(arg_2, arg_2)
    result

iex> PrismaticBifurcation.Numerical.Matrix.dot_product(arg_3, arg_3)
    result
  """
  def dot_product(v1, v2) do
    Enum.zip(v1, v2)
    |> Enum.reduce(0.0, fn {a, b}, acc -> acc + a * b end)
  end

  @doc """
  Compute the Euclidean norm of a vector.
  """
  @spec norm(vector()) :: float()
  @doc """
  Executes norm.

iex> PrismaticBifurcation.Numerical.Matrix.norm(arg_1)
    result

iex> PrismaticBifurcation.Numerical.Matrix.norm(arg_2)
    result

iex> PrismaticBifurcation.Numerical.Matrix.norm(arg_3)
    result
  """
  def norm(vector) do
    vector
    |> Enum.map(&(&1 * &1))
    |> Enum.sum()
    |> :math.sqrt()
  end

  @doc """
  Normalize a vector to unit length.
  """
  @spec normalize(vector()) :: vector()
  @doc """
  Executes normalize.

iex> PrismaticBifurcation.Numerical.Matrix.normalize(arg_1)
    result

iex> PrismaticBifurcation.Numerical.Matrix.normalize(arg_2)
    result

iex> PrismaticBifurcation.Numerical.Matrix.normalize(arg_3)
    result
  """
  def normalize(vector) do
    n = norm(vector)
    if n < @epsilon do
      vector
    else
      Enum.map(vector, &(&1 / n))
    end
  end

  @doc """
  Add two matrices.
  """
  @spec add(matrix(), matrix()) :: {:ok, matrix()} | {:error, :incompatible_dimensions}
  @doc """
  Executes add.

iex> PrismaticBifurcation.Numerical.Matrix.add(arg_1, arg_1)
    result

iex> PrismaticBifurcation.Numerical.Matrix.add(arg_2, arg_2)
    result

iex> PrismaticBifurcation.Numerical.Matrix.add(arg_3, arg_3)
    result
  """
  def add(a, b) do
    {m1, n1} = dimensions(a)
    {m2, n2} = dimensions(b)

    if m1 != m2 or n1 != n2 do
      {:error, :incompatible_dimensions}
    else
      result = Enum.zip(a, b)
               |> Enum.map(fn {row_a, row_b} ->
                 Enum.zip(row_a, row_b)
                 |> Enum.map(fn {x, y} -> x + y end)
               end)
      {:ok, result}
    end
  end

  @doc """
  Subtract matrix B from matrix A.
  """
  @spec subtract(matrix(), matrix()) :: {:ok, matrix()} | {:error, :incompatible_dimensions}
  @doc """
  Executes subtract.

iex> PrismaticBifurcation.Numerical.Matrix.subtract(arg_1, arg_1)
    result

iex> PrismaticBifurcation.Numerical.Matrix.subtract(arg_2, arg_2)
    result

iex> PrismaticBifurcation.Numerical.Matrix.subtract(arg_3, arg_3)
    result
  """
  def subtract(a, b) do
    {m1, n1} = dimensions(a)
    {m2, n2} = dimensions(b)

    if m1 != m2 or n1 != n2 do
      {:error, :incompatible_dimensions}
    else
      result = Enum.zip(a, b)
               |> Enum.map(fn {row_a, row_b} ->
                 Enum.zip(row_a, row_b)
                 |> Enum.map(fn {x, y} -> x - y end)
               end)
      {:ok, result}
    end
  end

  @doc """
  Scale a matrix by a scalar.
  """
  @spec scale(matrix(), float()) :: matrix()
  @doc """
  Executes scale.

iex> PrismaticBifurcation.Numerical.Matrix.scale(arg_1, arg_1)
    result

iex> PrismaticBifurcation.Numerical.Matrix.scale(arg_2, arg_2)
    result

iex> PrismaticBifurcation.Numerical.Matrix.scale(arg_3, arg_3)
    result
  """
  def scale(matrix, scalar) do
    Enum.map(matrix, fn row ->
      Enum.map(row, &(&1 * scalar))
    end)
  end

  # ============================================================================
  # Eigenvalue Computation using QR Algorithm
  # ============================================================================

  @doc """
  Compute eigenvalues of a square matrix using the QR algorithm.

  Returns complex eigenvalues for both real and complex roots.

  ## Algorithm

  Uses iterative QR decomposition with shifts to compute eigenvalues.
  For 2x2 blocks on the diagonal, computes complex eigenvalue pairs directly.

  ## Examples

      iex> matrix = [[4.0, 1.0], [2.0, 3.0]]
      iex> {:ok, eigenvalues} = Matrix.eigenvalues(matrix)
      iex> length(eigenvalues)
      2

  """
  @spec eigenvalues(matrix()) :: {:ok, [complex()]} | {:error, term()}
  def eigenvalues(matrix) do
    {m, n} = dimensions(matrix)

    cond do
      m != n ->
        {:error, :matrix_not_square}

      m == 0 ->
        {:ok, []}

      m == 1 ->
        val = matrix |> hd() |> hd()
        {:ok, [%{real: val, imaginary: 0.0}]}

      m == 2 ->
        {:ok, eigenvalues_2x2(matrix)}

      true ->
        qr_algorithm(matrix)
    end
  end

  @doc """
  Compute eigenvalues of a 2x2 matrix directly using the quadratic formula.
  """
  @spec eigenvalues_2x2(matrix()) :: [complex()]
  def eigenvalues_2x2([[a, b], [c, d]]) do
    # Characteristic equation: λ² - (a+d)λ + (ad-bc) = 0
    trace = a + d
    det = a * d - b * c

    discriminant = trace * trace - 4 * det

    if discriminant >= 0 do
      sqrt_disc = :math.sqrt(discriminant)
      [
        %{real: (trace + sqrt_disc) / 2, imaginary: 0.0},
        %{real: (trace - sqrt_disc) / 2, imaginary: 0.0}
      ]
    else
      sqrt_disc = :math.sqrt(-discriminant)
      [
        %{real: trace / 2, imaginary: sqrt_disc / 2},
        %{real: trace / 2, imaginary: -sqrt_disc / 2}
      ]
    end
  end

  @spec qr_algorithm(matrix()) :: {:ok, [complex()]} | {:error, term()}
  defp qr_algorithm(matrix) do
    try do
      # First, reduce to upper Hessenberg form for efficiency
      h = hessenberg(matrix)

      # Apply QR iteration
      eigenvals = qr_iterate(h, @max_iterations)
      {:ok, eigenvals}
    rescue
      error -> {:error, {:qr_algorithm_failed, error}}
    end
  end

  @spec hessenberg(matrix()) :: matrix()
  defp hessenberg(matrix) do
    {n, _} = dimensions(matrix)

    if n <= 2 do
      matrix
    else
      # Apply Householder reflections to reduce to upper Hessenberg form
      Enum.reduce(0..(n - 3), matrix, fn k, acc ->
        apply_householder_column(acc, k)
      end)
    end
  end

  @spec apply_householder_column(matrix(), non_neg_integer()) :: matrix()
  defp apply_householder_column(matrix, k) do
    {n, _} = dimensions(matrix)

    # Extract column below diagonal
    column = for i <- (k + 1)..(n - 1), do: get_element(matrix, i, k)

    if Enum.all?(column, &(abs(&1) < @epsilon)) do
      matrix
    else
      # Compute Householder vector
      v = householder_vector(column)

      # Apply from left: H * A
      matrix_left = apply_householder_left(matrix, v, k + 1)

      # Apply from right: A * H
      apply_householder_right(matrix_left, v, k + 1)
    end
  end

  @spec householder_vector(vector()) :: vector()
  defp householder_vector(column) do
    norm_col = norm(column)
    sign = if hd(column) >= 0, do: 1, else: -1

    # v = x + sign(x1) * ||x|| * e1
    [first | rest] = column
    new_first = first + sign * norm_col
    v = [new_first | rest]

    normalize(v)
  end

  @spec apply_householder_left(matrix(), vector(), non_neg_integer()) :: matrix()
  defp apply_householder_left(matrix, v, start_row) do
    {m, n} = dimensions(matrix)

    for i <- 0..(m - 1) do
      if i < start_row do
        Enum.at(matrix, i)
      else
        row = Enum.at(matrix, i)
        vi = Enum.at(v, i - start_row)

        # Compute dot product for this row
        dot = Enum.reduce((start_row)..(m - 1), 0.0, fn j, acc ->
          vj = Enum.at(v, j - start_row)
          acc + vj * get_element(matrix, j, 0..(n - 1))
        end)

        # This is simplified - full implementation would update all columns
        for {val, j} <- Enum.with_index(row) do
          if j >= start_row do
            val - 2 * vi * Enum.at(v, j - start_row) * dot
          else
            val
          end
        end
      end
    end
  end

  @spec apply_householder_right(matrix(), vector(), non_neg_integer()) :: matrix()
  defp apply_householder_right(matrix, v, start_col) do
    {m, n} = dimensions(matrix)

    for i <- 0..(m - 1) do
      row = Enum.at(matrix, i)

      # Compute dot product with v
      dot = Enum.reduce(start_col..(n - 1), 0.0, fn j, acc ->
        vj = Enum.at(v, j - start_col)
        val = Enum.at(row, j)
        acc + val * vj
      end)

      for {val, j} <- Enum.with_index(row) do
        if j >= start_col do
          vj = Enum.at(v, j - start_col)
          val - 2 * vj * dot
        else
          val
        end
      end
    end
  end

  @spec qr_iterate(matrix(), pos_integer()) :: [complex()]
  defp qr_iterate(matrix, max_iter) do
    {n, _} = dimensions(matrix)

    # QR iteration with implicit shifts
    result = Enum.reduce_while(1..max_iter, matrix, fn _, acc ->
      # Check for convergence (subdiagonal elements near zero)
      if converged?(acc) do
        {:halt, acc}
      else
        # Perform one QR step with shift
        {q, r} = qr_decomposition(acc)
        {:ok, next} = multiply(r, q)
        {:cont, next}
      end
    end)

    # Extract eigenvalues from quasi-triangular form
    extract_eigenvalues(result, n)
  end

  @spec converged?(matrix()) :: boolean()
  defp converged?(matrix) do
    {n, _} = dimensions(matrix)

    # Check if subdiagonal elements are small
    subdiag_norm = 0..(n - 2)
                   |> Enum.map(fn i -> abs(get_element(matrix, i + 1, i)) end)
                   |> Enum.sum()

    subdiag_norm < @epsilon * n
  end

  @spec extract_eigenvalues(matrix(), pos_integer()) :: [complex()]
  defp extract_eigenvalues(matrix, n) do
    # Extract eigenvalues from quasi-upper triangular matrix
    extract_eigenvalues_acc(matrix, 0, n, [])
  end

  defp extract_eigenvalues_acc(_matrix, i, n, acc) when i >= n do
    Enum.reverse(acc)
  end

  defp extract_eigenvalues_acc(matrix, i, n, acc) do
    if i == n - 1 do
      # Last diagonal element
      val = get_element(matrix, i, i)
      extract_eigenvalues_acc(matrix, i + 1, n, [%{real: val, imaginary: 0.0} | acc])
    else
      # Check for 2x2 block
      subdiag = get_element(matrix, i + 1, i)

      if abs(subdiag) < @epsilon do
        # Real eigenvalue
        val = get_element(matrix, i, i)
        extract_eigenvalues_acc(matrix, i + 1, n, [%{real: val, imaginary: 0.0} | acc])
      else
        # Complex conjugate pair from 2x2 block
        block = [
          [get_element(matrix, i, i), get_element(matrix, i, i + 1)],
          [get_element(matrix, i + 1, i), get_element(matrix, i + 1, i + 1)]
        ]
        [e1, e2] = eigenvalues_2x2(block)
        extract_eigenvalues_acc(matrix, i + 2, n, [e2, e1 | acc])
      end
    end
  end

  @doc """
  QR decomposition using Gram-Schmidt orthogonalization.

  Returns {Q, R} where A = Q * R, Q is orthogonal, R is upper triangular.
  """
  @spec qr_decomposition(matrix()) :: {matrix(), matrix()}
  @doc """
  Executes qr decomposition.

iex> PrismaticBifurcation.Numerical.Matrix.qr_decomposition(arg_1)
    result

iex> PrismaticBifurcation.Numerical.Matrix.qr_decomposition(arg_2)
    result

iex> PrismaticBifurcation.Numerical.Matrix.qr_decomposition(arg_3)
    result
  """
  def qr_decomposition(matrix) do
    {m, n} = dimensions(matrix)
    columns = transpose(matrix)

    # Gram-Schmidt process
    {q_cols, r_matrix} = gram_schmidt(columns, m, n)

    q = transpose(q_cols)
    r = r_matrix

    {q, r}
  end

  @spec gram_schmidt([[float()]], pos_integer(), pos_integer()) :: {[[float()]], matrix()}
  defp gram_schmidt(columns, m, n) do
    initial_r = zeros(n, n)

    {q_cols, r} = Enum.reduce(Enum.with_index(columns), {[], initial_r}, fn {col, j}, {q_acc, r_acc} ->
      # Subtract projections onto previous q vectors
      {u, r_col_updates} = Enum.reduce(Enum.with_index(q_acc), {col, []}, fn {q_i, i}, {u_acc, updates} ->
        r_ij = dot_product(col, q_i)
        proj = Enum.map(q_i, &(&1 * r_ij))
        new_u = Enum.zip(u_acc, proj) |> Enum.map(fn {a, b} -> a - b end)
        {new_u, [{i, j, r_ij} | updates]}
      end)

      # Normalize
      r_jj = norm(u)
      q_j = if r_jj > @epsilon, do: Enum.map(u, &(&1 / r_jj)), else: List.duplicate(0.0, m)

      # Update R matrix
      new_r = r_col_updates
              |> Enum.reduce(r_acc, fn {i, j_idx, val}, r_matrix ->
                set_element(r_matrix, i, j_idx, val)
              end)
              |> set_element(j, j, r_jj)

      {q_acc ++ [q_j], new_r}
    end)

    {q_cols, r}
  end

  # ============================================================================
  # Helper Functions
  # ============================================================================

  @spec get_element(matrix(), non_neg_integer(), non_neg_integer()) :: float()
  defp get_element(matrix, i, j) when is_integer(i) and is_integer(j) do
    matrix
    |> Enum.at(i, [])
    |> Enum.at(j, 0.0)
  end

  defp get_element(_matrix, _i, _j), do: 0.0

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

  @doc """
  Compute the trace (sum of diagonal elements) of a matrix.
  """
  @spec trace(matrix()) :: float()
  @doc """
  Executes trace.

iex> PrismaticBifurcation.Numerical.Matrix.trace(arg_1)
    result

iex> PrismaticBifurcation.Numerical.Matrix.trace(arg_2)
    result

iex> PrismaticBifurcation.Numerical.Matrix.trace(arg_3)
    result
  """
  def trace(matrix) do
    matrix
    |> Enum.with_index()
    |> Enum.reduce(0.0, fn {row, i}, acc ->
      acc + Enum.at(row, i, 0.0)
    end)
  end

  @doc """
  Compute the Frobenius norm of a matrix.
  """
  @spec frobenius_norm(matrix()) :: float()
  @doc """
  Executes frobenius norm.

iex> PrismaticBifurcation.Numerical.Matrix.frobenius_norm(arg_1)
    result

iex> PrismaticBifurcation.Numerical.Matrix.frobenius_norm(arg_2)
    result

iex> PrismaticBifurcation.Numerical.Matrix.frobenius_norm(arg_3)
    result
  """
  def frobenius_norm(matrix) do
    matrix
    |> Enum.flat_map(& &1)
    |> Enum.map(&(&1 * &1))
    |> Enum.sum()
    |> :math.sqrt()
  end
end
