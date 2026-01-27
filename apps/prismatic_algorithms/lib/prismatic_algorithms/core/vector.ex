defmodule PrismaticAlgorithms.Core.Vector do
  @moduledoc """
  Vector operations and utilities.
  """

  alias PrismaticAlgorithms.Core.Validate

  @doc """
  Compute L1 norm (Manhattan norm) of a vector.
  """
  @spec l1_norm(Nx.t()) :: {:ok, number()} | {:error, String.t()}
  def l1_norm(vector) do
    with {:ok, vector} <- Validate.tensor(vector),
         {:ok, vector} <- Validate.tensor_rank(vector, 1),
         {:ok, vector} <- Validate.tensor_finite(vector) do
      norm = vector |> Nx.abs() |> Nx.sum() |> Nx.to_number()
      {:ok, norm}
    end
  end

  @doc """
  Compute L2 norm (Euclidean norm) of a vector.
  """
  @spec l2_norm(Nx.t()) :: {:ok, number()} | {:error, String.t()}
  def l2_norm(vector) do
    with {:ok, vector} <- Validate.tensor(vector),
         {:ok, vector} <- Validate.tensor_rank(vector, 1),
         {:ok, vector} <- Validate.tensor_finite(vector) do
      norm = vector |> Nx.pow(2) |> Nx.sum() |> Nx.sqrt() |> Nx.to_number()
      {:ok, norm}
    end
  end

  @doc """
  Compute Lp norm of a vector for arbitrary p.
  """
  @spec lp_norm(Nx.t(), number()) :: {:ok, number()} | {:error, String.t()}
  def lp_norm(vector, p) when is_number(p) and p > 0 do
    with {:ok, vector} <- Validate.tensor(vector),
         {:ok, vector} <- Validate.tensor_rank(vector, 1),
         {:ok, vector} <- Validate.tensor_finite(vector) do
      norm = vector |> Nx.abs() |> Nx.pow(p) |> Nx.sum() |> Nx.pow(1 / p) |> Nx.to_number()
      {:ok, norm}
    end
  end

  def lp_norm(_vector, p) do
    {:error, "p must be a positive number, got #{inspect(p)}"}
  end

  @doc """
  Normalize vector to unit length.
  """
  @spec normalize(Nx.t()) :: {:ok, Nx.t()} | {:error, String.t()}
  def normalize(vector) do
    with {:ok, vector} <- Validate.tensor(vector),
         {:ok, vector} <- Validate.tensor_rank(vector, 1),
         {:ok, vector} <- Validate.tensor_finite(vector),
         {:ok, norm} <- l2_norm(vector) do
      if norm > 1.0e-12 do
        normalized = Nx.divide(vector, norm)
        {:ok, normalized}
      else
        {:error, "Cannot normalize zero vector"}
      end
    end
  end

  @doc """
  Compute dot product of two vectors.
  """
  @spec dot_product(Nx.t(), Nx.t()) :: {:ok, number()} | {:error, String.t()}
  def dot_product(a, b) do
    with {:ok, a} <- Validate.tensor(a),
         {:ok, a} <- Validate.tensor_rank(a, 1),
         {:ok, a} <- Validate.tensor_finite(a),
         {:ok, b} <- Validate.tensor(b),
         {:ok, b} <- Validate.tensor_rank(b, 1),
         {:ok, b} <- Validate.tensor_finite(b) do
      if Nx.shape(a) == Nx.shape(b) do
        product = Nx.dot(a, b) |> Nx.to_number()
        {:ok, product}
      else
        {:error, "Vector dimensions must match: #{inspect(Nx.shape(a))} vs #{inspect(Nx.shape(b))}"}
      end
    end
  end

  @doc """
  Compute cosine similarity between two vectors.
  """
  @spec cosine_similarity(Nx.t(), Nx.t()) :: {:ok, number()} | {:error, String.t()}
  def cosine_similarity(a, b) do
    with {:ok, a} <- Validate.tensor(a),
         {:ok, a} <- Validate.tensor_rank(a, 1),
         {:ok, a} <- Validate.tensor_finite(a),
         {:ok, b} <- Validate.tensor(b),
         {:ok, b} <- Validate.tensor_rank(b, 1),
         {:ok, b} <- Validate.tensor_finite(b) do
      if Nx.shape(a) == Nx.shape(b) do
        with {:ok, norm_a} <- l2_norm(a),
             {:ok, norm_b} <- l2_norm(b),
             {:ok, dot_ab} <- dot_product(a, b) do
          if norm_a > 1.0e-12 and norm_b > 1.0e-12 do
            similarity = dot_ab / (norm_a * norm_b)
            {:ok, similarity}
          else
            {:error, "Cannot compute cosine similarity with zero vector"}
          end
        end
      else
        {:error, "Vector dimensions must match: #{inspect(Nx.shape(a))} vs #{inspect(Nx.shape(b))}"}
      end
    end
  end

  @doc """
  Compute element-wise difference between two vectors.
  """
  @spec difference(Nx.t(), Nx.t()) :: {:ok, Nx.t()} | {:error, String.t()}
  def difference(a, b) do
    with {:ok, a} <- Validate.tensor(a),
         {:ok, a} <- Validate.tensor_rank(a, 1),
         {:ok, a} <- Validate.tensor_finite(a),
         {:ok, b} <- Validate.tensor(b),
         {:ok, b} <- Validate.tensor_rank(b, 1),
         {:ok, b} <- Validate.tensor_finite(b) do
      if Nx.shape(a) == Nx.shape(b) do
        diff = Nx.subtract(a, b)
        {:ok, diff}
      else
        {:error, "Vector dimensions must match: #{inspect(Nx.shape(a))} vs #{inspect(Nx.shape(b))}"}
      end
    end
  end

  @doc """
  Check if two vectors are approximately equal within tolerance.
  """
  @spec approximately_equal?(Nx.t(), Nx.t(), number()) :: {:ok, boolean()} | {:error, String.t()}
  def approximately_equal?(a, b, tolerance \\ 1.0e-10) when is_number(tolerance) and tolerance >= 0 do
    with {:ok, diff} <- difference(a, b),
         {:ok, diff_norm} <- l2_norm(diff) do
      {:ok, diff_norm <= tolerance}
    end
  end
end
