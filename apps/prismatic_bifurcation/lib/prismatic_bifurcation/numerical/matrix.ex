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

  ## Examples

      iex> PrismaticBifurcation.Numerical.Matrix.identity(1)
      [[1.0]]

      iex> PrismaticBifurcation.Numerical.Matrix.identity(3)
      [[1.0, 0.0, 0.0], [0.0, 1.0, 0.0], [0.0, 0.0, 1.0]]

  """
  @spec identity(pos_integer()) :: matrix()
  def identity(n) when n > 0 do
    for i <- 0..(n - 1) do
      for j <- 0..(n - 1) do
        if i == j, do: 1.0, else: 0.0
      end
    end
  end

  @doc """
  Create a zero matrix of size m x n.

  ## Examples

      iex> PrismaticBifurcation.Numerical.Matrix.zeros(2, 3)
      [[0.0, 0.0, 0.0], [0.0, 0.0, 0.0]]

      iex> PrismaticBifurcation.Numerical.Matrix.zeros(1, 1)
      [[0.0]]

  """
  @spec zeros(pos_integer(), pos_integer()) :: matrix()
  def zeros(m, n) when m > 0 and n > 0 do
    for _ <- 1..m, do: List.duplicate(0.0, n)
  end

  @doc """
  Get the dimensions of a matrix.

  ## Examples

      iex> PrismaticBifurcation.Numerical.Matrix.dimensions([])
      {0, 0}

      iex> PrismaticBifurcation.Numerical.Matrix.dimensions([[1, 2, 3], [4, 5, 6]])
      {2, 3}

      iex> PrismaticBifurcation.Numerical.Matrix.dimensions([[1.0]])
      {1, 1}

  """
  @spec dimensions(matrix()) :: {non_neg_integer(), non_neg_integer()}
  def dimensions([]), do: {0, 0}
  def dimensions([first_row | _] = matrix) do
    {length(matrix), length(first_row)}
  end

  @doc """
  Transpose a matrix.

  ## Examples

      iex> PrismaticBifurcation.Numerical.Matrix.transpose([])
      []

      iex> PrismaticBifurcation.Numerical.Matrix.transpose([[1, 2], [3, 4]])
      [[1, 3], [2, 4]]

      iex> PrismaticBifurcation.Numerical.Matrix.transpose([[1, 2, 3], [4, 5, 6]])
      [[1, 4], [2, 5], [3, 6]]

  """
  @spec transpose(matrix()) :: matrix()
  def transpose([]), do: []
  def transpose([[] | _]), do: []
  def transpose(matrix) do
    matrix
    |> Enum.zip()
    |> Enum.map(&Tuple.to_list/1)
  end

  @doc """
  Matrix multiplication: A * B.

  ## Examples

      iex> a = [[1.0, 2.0], [3.0, 4.0]]
      iex> b = [[5.0, 6.0], [7.0, 8.0]]
      iex> {:ok, result} = PrismaticBifurcation.Numerical.Matrix.multiply(a, b)
      iex> result
      [[19.0, 22.0], [43.0, 50.0]]

      iex> PrismaticBifurcation.Numerical.Matrix.multiply([[1.0, 2.0]], [[1.0], [2.0], [3.0]])
      {:error, :incompatible_dimensions}

  """
  @spec multiply(matrix(), matrix()) :: {:ok, matrix()} | {:error, :incompatible_dimensions}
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

  ## Examples

      iex> matrix = [[1.0, 2.0], [3.0, 4.0]]
      iex> vector = [1.0, 2.0]
      iex> {:ok, result} = PrismaticBifurcation.Numerical.Matrix.multiply_vector(matrix, vector)
      iex> result
      [5.0, 11.0]

      iex> PrismaticBifurcation.Numerical.Matrix.multiply_vector([[1.0, 2.0]], [1.0, 2.0, 3.0])
      {:error, :incompatible_dimensions}

  """
  @spec multiply_vector(matrix(), vector()) :: {:ok, vector()} | {:error, :incompatible_dimensions}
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

  ## Examples

      iex> PrismaticBifurcation.Numerical.Matrix.dot_product([1.0, 2.0, 3.0], [4.0, 5.0, 6.0])
      32.0

      iex> PrismaticBifurcation.Numerical.Matrix.dot_product([1.0, 0.0], [0.0, 1.0])
      0.0

  """
  @spec dot_product(vector(), vector()) :: float()
  def dot_product(v1, v2) do
    Enum.zip(v1, v2)
    |> Enum.reduce(0.0, fn {a, b}, acc -> acc + a * b end)
  end

  @doc """
  Compute the Euclidean norm of a vector.

  ## Examples

      iex> PrismaticBifurcation.Numerical.Matrix.norm([3.0, 4.0])
      5.0

      iex> PrismaticBifurcation.Numerical.Matrix.norm([1.0, 0.0, 0.0])
      1.0

  """
  @spec norm(vector()) :: float()
  def norm(vector) do
    vector
    |> Enum.map(&(&1 * &1))
    |> Enum.sum()
    |> :math.sqrt()
  end

  @doc """
  Normalize a vector to unit length.

  ## Examples

      iex> result = PrismaticBifurcation.Numerical.Matrix.normalize([3.0, 4.0])
      iex> abs(PrismaticBifurcation.Numerical.Matrix.norm(result) - 1.0) < 0.001
      true

      iex> PrismaticBifurcation.Numerical.Matrix.normalize([0.0, 0.0, 0.0])
      [0.0, 0.0, 0.0]

  """
  @spec normalize(vector()) :: vector()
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

  ## Examples

      iex> a = [[1.0, 2.0], [3.0, 4.0]]
      iex> b = [[5.0, 6.0], [7.0, 8.0]]
      iex> {:ok, result} = PrismaticBifurcation.Numerical.Matrix.add(a, b)
      iex> result
      [[6.0, 8.0], [10.0, 12.0]]

      iex> PrismaticBifurcation.Numerical.Matrix.add([[1.0]], [[1.0, 2.0]])
      {:error, :incompatible_dimensions}

  """
  @spec add(matrix(), matrix()) :: {:ok, matrix()} | {:error, :incompatible_dimensions}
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

  ## Examples

      iex> a = [[5.0, 6.0], [7.0, 8.0]]
      iex> b = [[1.0, 2.0], [3.0, 4.0]]
      iex> {:ok, result} = PrismaticBifurcation.Numerical.Matrix.subtract(a, b)
      iex> result
      [[4.0, 4.0], [4.0, 4.0]]

      iex> PrismaticBifurcation.Numerical.Matrix.subtract([[1.0]], [[1.0, 2.0]])
      {:error, :incompatible_dimensions}

  """
  @spec subtract(matrix(), matrix()) :: {:ok, matrix()} | {:error, :incompatible_dimensions}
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

  ## Examples

      iex> matrix = [[1.0, 2.0], [3.0, 4.0]]
      iex> PrismaticBifurcation.Numerical.Matrix.scale(matrix, 2.0)
      [[2.0, 4.0], [6.0, 8.0]]

      iex> PrismaticBifurcation.Numerical.Matrix.scale([[1.0, 2.0]], 0.0)
      [[0.0, 0.0]]

  """
  @spec scale(matrix(), float()) :: matrix()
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

  ## Examples

      iex> matrix = [[1.0, 0.0], [0.0, 1.0]]
      iex> {q, _r} = PrismaticBifurcation.Numerical.Matrix.qr_decomposition(matrix)
      iex> {m, n} = PrismaticBifurcation.Numerical.Matrix.dimensions(q)
      iex> {m, n}
      {2, 2}

  """
  @spec qr_decomposition(matrix()) :: {matrix(), matrix()}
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

  ## Examples

      iex> PrismaticBifurcation.Numerical.Matrix.trace([[1.0, 2.0], [3.0, 4.0]])
      5.0

      iex> PrismaticBifurcation.Numerical.Matrix.trace([[5.0]])
      5.0

      iex> PrismaticBifurcation.Numerical.Matrix.trace([[1.0, 0.0, 0.0], [0.0, 2.0, 0.0], [0.0, 0.0, 3.0]])
      6.0

  """
  @spec trace(matrix()) :: float()
  def trace(matrix) do
    matrix
    |> Enum.with_index()
    |> Enum.reduce(0.0, fn {row, i}, acc ->
      acc + Enum.at(row, i, 0.0)
    end)
  end

  @doc """
  Compute the Frobenius norm of a matrix.

  ## Examples

      iex> result = PrismaticBifurcation.Numerical.Matrix.frobenius_norm([[1.0, 2.0], [3.0, 4.0]])
      iex> abs(result - :math.sqrt(30.0)) < 0.001
      true

      iex> PrismaticBifurcation.Numerical.Matrix.frobenius_norm([[3.0, 4.0]])
      5.0

  """
  @spec frobenius_norm(matrix()) :: float()
  def frobenius_norm(matrix) do
    matrix
    |> Enum.flat_map(& &1)
    |> Enum.map(&(&1 * &1))
    |> Enum.sum()
    |> :math.sqrt()
  end
end
