defmodule PrismaticAlgorithms.Preprocessing.Normalize do
  @moduledoc """
  Detailed normalization algorithms.
  """

  alias PrismaticAlgorithms.Core.Validate

  @doc """
  Z-score normalization with explicit statistics.

  ## Returns

  `{:ok, %{data: normalized_data, mean: mean, std: std}}`

  """
  @spec zscore_with_stats(Nx.t(), keyword()) ::
          {:ok, %{data: Nx.t(), mean: Nx.t(), std: Nx.t()}} | {:error, String.t()}
  def zscore_with_stats(data, opts \\ []) do
    with {:ok, data} <- Validate.tensor(data),
         {:ok, data} <- Validate.tensor_finite(data) do
      axis = Keyword.get(opts, :axis, 0)
      keepdims = Keyword.get(opts, :keepdims, false)

      try do
        mean = Nx.mean(data, axes: [axis], keep_axes: keepdims)
        std = Nx.standard_deviation(data, axes: [axis], keep_axes: keepdims)

        # Handle zero standard deviation
        std_safe = Nx.select(Nx.equal(std, 0), Nx.broadcast(1.0, Nx.shape(std)), std)
        normalized = Nx.divide(Nx.subtract(data, mean), std_safe)

        {:ok, %{data: normalized, mean: mean, std: std}}
      rescue
        e -> {:error, "Z-score normalization failed: #{Exception.message(e)}"}
      end
    end
  end

  @doc """
  Apply inverse Z-score transformation to reconstruct original data.

  Given normalized data and the statistics from normalization,
  reconstructs the original data: original = normalized * std + mean
  """
  @spec apply_zscore(Nx.t(), Nx.t(), Nx.t()) :: {:ok, Nx.t()} | {:error, String.t()}
  def apply_zscore(data, mean, std) do
    with {:ok, data} <- Validate.tensor(data),
         {:ok, data} <- Validate.tensor_finite(data),
         {:ok, mean} <- Validate.tensor(mean),
         {:ok, mean} <- Validate.tensor_finite(mean),
         {:ok, std} <- Validate.tensor(std),
         {:ok, std} <- Validate.tensor_finite(std) do
      try do
        # Handle zero standard deviation
        std_safe = Nx.select(Nx.equal(std, 0), Nx.broadcast(1.0, Nx.shape(std)), std)
        # Inverse transformation: original = normalized * std + mean
        reconstructed = Nx.add(Nx.multiply(data, std_safe), mean)
        {:ok, reconstructed}
      rescue
        e -> {:error, "Z-score inverse transformation failed: #{Exception.message(e)}"}
      end
    end
  end

  @doc """
  Robust scaling with explicit statistics.

  Returns both normalized data and the computed median and MAD.
  """
  @spec robust_with_stats(Nx.t(), keyword()) ::
          {:ok, %{data: Nx.t(), median: Nx.t(), mad: Nx.t()}} | {:error, String.t()}
  def robust_with_stats(data, opts \\ []) do
    with {:ok, data} <- Validate.tensor(data),
         {:ok, data} <- Validate.tensor_finite(data) do
      axis = Keyword.get(opts, :axis, 0)

      try do
        # Approximate median and MAD
        median = approximate_median(data, axis)
        mad = approximate_mad(data, median, axis)

        # Handle zero MAD
        mad_safe = Nx.select(Nx.equal(mad, 0), Nx.broadcast(1.0, Nx.shape(mad)), mad)
        normalized = Nx.divide(Nx.subtract(data, median), mad_safe)

        {:ok, %{data: normalized, median: median, mad: mad}}
      rescue
        e -> {:error, "Robust normalization failed: #{Exception.message(e)}"}
      end
    end
  end

  @doc """
  Apply pre-computed robust scaling.
  """
  @spec apply_robust(Nx.t(), Nx.t(), Nx.t()) :: {:ok, Nx.t()} | {:error, String.t()}
  def apply_robust(data, median, mad) do
    with {:ok, data} <- Validate.tensor(data),
         {:ok, data} <- Validate.tensor_finite(data),
         {:ok, median} <- Validate.tensor(median),
         {:ok, median} <- Validate.tensor_finite(median),
         {:ok, mad} <- Validate.tensor(mad),
         {:ok, mad} <- Validate.tensor_finite(mad) do
      try do
        # Handle zero MAD
        mad_safe = Nx.select(Nx.equal(mad, 0), Nx.broadcast(1.0, Nx.shape(mad)), mad)
        normalized = Nx.divide(Nx.subtract(data, median), mad_safe)
        {:ok, normalized}
      rescue
        e -> {:error, "Robust scaling application failed: #{Exception.message(e)}"}
      end
    end
  end

  # Helper functions

  defp approximate_median(data, axis) do
    # Simple approximation using mean for now
    # In production, implement proper quantile-based median
    Nx.mean(data, axes: [axis], keep_axes: true)
  end

  defp approximate_mad(data, median, axis) do
    # MAD = median(|x - median|) ≈ std * 1.4826
    deviations = Nx.abs(Nx.subtract(data, median))
    std_dev = Nx.standard_deviation(deviations, axes: [axis], keep_axes: true)
    # Use Nx.multiply for tensor * scalar
    Nx.multiply(std_dev, 1.4826)
  end
end
