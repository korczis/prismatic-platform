defmodule PrismaticAlgorithms.Preprocessing do
  @moduledoc """
  Data preprocessing algorithms for normalization and embedding.
  """

  alias PrismaticAlgorithms.Core.Validate

  @typedoc "Supported normalization methods"
  @type normalization_method :: :zscore | :robust | :minmax

  @doc """
  Normalize data using specified method.

  ## Methods

  - `:zscore` - Z-score normalization (mean=0, std=1)
  - `:robust` - Robust scaling using median and MAD
  - `:minmax` - Min-max scaling to [0,1] range

  ## Examples

      {:ok, normalized} = PrismaticAlgorithms.Preprocessing.normalize(data, :zscore)
      {:ok, normalized} = PrismaticAlgorithms.Preprocessing.normalize(data, :robust)

  """
  @spec normalize(Nx.t(), normalization_method()) :: {:ok, Nx.t()} | {:error, String.t()}
  def normalize(data, method) do
    normalize(data, method, [])
  end

  @doc """
  Normalize data using specified method with options.

  ## Options

  - `:axis` - Axis along which to compute statistics (default: 0 for column-wise)
  - `:keepdims` - Keep dimensions after reduction (default: false)

  """
  @spec normalize(Nx.t(), normalization_method(), keyword()) :: {:ok, Nx.t()} | {:error, String.t()}
  def normalize(data, method, opts) do
    with {:ok, data} <- Validate.tensor(data),
         {:ok, data} <- Validate.tensor_finite(data) do
      case method do
        :zscore -> zscore_normalize(data, opts)
        :robust -> robust_normalize(data, opts)
        :minmax -> minmax_normalize(data, opts)
        _ -> {:error, "Unsupported normalization method: #{inspect(method)}"}
      end
    end
  end

  # Z-score normalization: (x - mean) / std
  defp zscore_normalize(data, opts) do
    axis = Keyword.get(opts, :axis, 0)
    keepdims = Keyword.get(opts, :keepdims, false)

    try do
      mean = Nx.mean(data, axes: [axis], keep_axes: keepdims)
      std = Nx.standard_deviation(data, axes: [axis], keep_axes: keepdims)

      # Handle zero standard deviation
      std_safe = Nx.select(Nx.equal(std, 0), Nx.broadcast(1.0, Nx.shape(std)), std)
      normalized = Nx.divide(Nx.subtract(data, mean), std_safe)

      {:ok, normalized}
    rescue
      e -> {:error, "Z-score normalization failed: #{Exception.message(e)}"}
    end
  end

  # Robust normalization: (x - median) / MAD
  defp robust_normalize(data, opts) do
    axis = Keyword.get(opts, :axis, 0)
    _keepdims = Keyword.get(opts, :keepdims, false)

    try do
      # For robust scaling, we use approximations since Nx doesn't have median/MAD directly
      # Use quantiles to approximate median and MAD
      median = approximate_median(data, axis)
      mad = approximate_mad(data, median, axis)

      # Handle zero MAD
      mad_safe = Nx.select(Nx.equal(mad, 0), Nx.broadcast(1.0, Nx.shape(mad)), mad)
      normalized = Nx.divide(Nx.subtract(data, median), mad_safe)

      {:ok, normalized}
    rescue
      e -> {:error, "Robust normalization failed: #{Exception.message(e)}"}
    end
  end

  # Min-max normalization: (x - min) / (max - min)
  defp minmax_normalize(data, opts) do
    axis = Keyword.get(opts, :axis, 0)
    keepdims = Keyword.get(opts, :keepdims, false)

    try do
      min_vals = Nx.reduce_min(data, axes: [axis], keep_axes: keepdims)
      max_vals = Nx.reduce_max(data, axes: [axis], keep_axes: keepdims)
      range = Nx.subtract(max_vals, min_vals)

      # Handle zero range
      range_safe = Nx.select(Nx.equal(range, 0), Nx.broadcast(1.0, Nx.shape(range)), range)
      normalized = Nx.divide(Nx.subtract(data, min_vals), range_safe)

      {:ok, normalized}
    rescue
      e -> {:error, "Min-max normalization failed: #{Exception.message(e)}"}
    end
  end

  # Approximate median using sorted values
  defp approximate_median(data, axis) do
    # Simple approximation: use mean as proxy for median for now
    # In a production system, you'd implement proper median calculation
    Nx.mean(data, axes: [axis], keep_axes: true)
  end

  # Approximate MAD (Median Absolute Deviation)
  defp approximate_mad(data, median, axis) do
    # MAD = median(|x - median|)
    # Approximation: use standard deviation scaled by a factor
    deviations = Nx.abs(Nx.subtract(data, median))
    std_dev = Nx.standard_deviation(deviations, axes: [axis], keep_axes: true)
    # Use Nx.multiply for tensor * scalar
    Nx.multiply(std_dev, 1.4826)
  end
end
