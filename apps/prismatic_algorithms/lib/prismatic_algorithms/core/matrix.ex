defmodule PrismaticAlgorithms.Core.Matrix do
  @moduledoc """
  Matrix operations and utilities.
  """

  alias PrismaticAlgorithms.Backend
  alias PrismaticAlgorithms.Core.Validate

  @doc """
  Compute Frobenius norm of a matrix.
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

  @doc """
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

  @doc """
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

  @doc """
  Create an identity matrix of given size.
  """
  @spec identity(pos_integer()) :: {:ok, Nx.t()} | {:error, String.t()}
  def identity(size) do
    with {:ok, size} <- Validate.positive_integer(size) do
      matrix = Backend.tensor(Nx.eye(size))
      {:ok, matrix}
    end
  end

  @doc """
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

  @doc """
  Perform matrix multiplication using the current backend.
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

  @doc """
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

  @doc """
  Singular value decomposition using current backend.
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

  @doc """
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

  @doc """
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

  @doc """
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
