defmodule PrismaticAlgorithms.Reduction.SVD do
  @moduledoc """
  Singular Value Decomposition algorithms and utilities.
  """

  alias PrismaticAlgorithms.Backend
  alias PrismaticAlgorithms.Core.{Matrix, Validate}

  @doc """
  Full SVD decomposition.

  Returns the complete SVD: A = U * S * V^T

  ## Returns

  `{:ok, %{u: u, s: s, vt: vt, rank: rank}}`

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

  @doc """
  Compute the effective numerical rank of a matrix using SVD.

  ## Parameters

  - `matrix` - Input matrix
  - `tolerance` - Threshold for considering singular values as zero

  """
  @spec numerical_rank(Nx.t(), number()) :: {:ok, non_neg_integer()} | {:error, String.t()}
  def numerical_rank(matrix, tolerance \\ 1.0e-12) do
    with {:ok, {_u, s, _vt}} <- Matrix.svd(matrix) do
      rank = count_nonzero_singular_values(s, tolerance)
      {:ok, rank}
    end
  end

  @doc """
  Compute condition number using SVD.

  The condition number is the ratio of largest to smallest nonzero singular value.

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

  @doc """
  Low-rank approximation using truncated SVD.

  ## Parameters

  - `matrix` - Input matrix [m, n]
  - `rank` - Target rank for approximation
  - `return_error` - Whether to return approximation error (default: false)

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

  @doc """
  Moore-Penrose pseudoinverse using SVD.

  Computes A^+ = V * S^+ * U^T where S^+ is the pseudoinverse of the diagonal matrix.

  ## Parameters

  - `matrix` - Input matrix
  - `tolerance` - Threshold for singular value inversion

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
