defmodule PrismaticAlgorithms.Adapters.BifurcationAdapter do
  @moduledoc """
  Bridge adapter between PrismaticAlgorithms and PrismaticBifurcation.

  This adapter provides integration patterns that connect pure functional
  preprocessing algorithms to bifurcation detection pipelines while
  maintaining algorithm purity (no side effects in core algorithms).

  ## Architecture

  ```
  Raw Data
      |
      v
  [Normalization] -----> PrismaticAlgorithms.Preprocessing
      |
      v
  [Embedding]     -----> PrismaticAlgorithms.Preprocessing.Embed
      |
      v
  [Reduction]     -----> PrismaticAlgorithms.Reduction (optional)
      |
      v
  [Detection]     -----> PrismaticBifurcation.Detection
      |
      v
  [Envelope]      -----> PrismaticBifurcation.DecisionEnvelope
  ```

  ## Design Principles

  - **Algorithm Purity**: Core algorithms remain pure - no I/O, no side effects
  - **Adapter Boundary**: Side effects (logging, telemetry) only in adapter layer
  - **Error Propagation**: Maintains {:ok, result} | {:error, reason} patterns
  - **Type Safety**: Comprehensive typespecs for all interfaces

  ## Usage

      # Full preprocessing pipeline for bifurcation detection
      {:ok, result} = BifurcationAdapter.preprocess_for_detection(
        time_series,
        normalization: :zscore,
        embedding: [dimension: 3, delay: 5]
      )

      # Use with detector
      {:ok, detection} = BifurcationAdapter.detect_with_preprocessing(
        detector,
        time_series,
        preprocessing: :full
      )

  """

  alias PrismaticAlgorithms.{Preprocessing, Reduction}

  @typedoc "Preprocessing options for bifurcation analysis"
  @type preprocessing_opts :: [
          normalization: Preprocessing.normalization_method() | nil,
          embedding: keyword() | nil,
          reduction: keyword() | nil,
          detrend: boolean()
        ]

  @typedoc "Preprocessing result structure"
  @type preprocessing_result :: %{
          processed_data: Nx.t() | [number()],
          normalization_stats: map() | nil,
          embedding_params: map() | nil,
          reduction_stats: map() | nil,
          original_shape: tuple(),
          preprocessing_steps: [atom()]
        }

  @typedoc "Detection pipeline result"
  @type detection_result :: %{
          preprocessing: preprocessing_result(),
          detection: map(),
          pipeline_metadata: map()
        }

  # ============================================================================
  # Preprocessing Pipeline
  # ============================================================================

  @doc """
  Preprocess time series data for bifurcation detection.

  Applies a configurable preprocessing pipeline that can include:
  - Normalization (zscore, robust, minmax)
  - Time-delay embedding
  - Dimensionality reduction (PCA, truncated SVD)

  ## Parameters

  - `data` - Raw time series data (list of numbers or Nx tensor)
  - `opts` - Preprocessing options:
    - `:normalization` - Normalization method (:zscore, :robust, :minmax, or nil)
    - `:embedding` - Embedding options [dimension: m, delay: tau] or nil
    - `:reduction` - Reduction options [method: :pca, components: k] or nil
    - `:detrend` - Remove linear trend (default: false)

  ## Returns

  `{:ok, preprocessing_result()}` or `{:error, reason}`

  ## Examples

      iex> data = Enum.map(1..100, fn x -> :math.sin(x * 0.1) end)
      iex> {:ok, result} = BifurcationAdapter.preprocess_for_detection(data, normalization: :zscore)
      iex> Map.has_key?(result, :processed_data)
      true

      iex> data = [1.0, 2.0, 3.0, 4.0, 5.0]
      iex> {:ok, result} = BifurcationAdapter.preprocess_for_detection(data, [])
      iex> result.preprocessing_steps
      []

  """
  @spec preprocess_for_detection([number()] | Nx.t(), preprocessing_opts()) ::
          {:ok, preprocessing_result()} | {:error, term()}
  def preprocess_for_detection(data, opts \\ []) do
    with {:ok, validated_data} <- validate_input_data(data),
         {:ok, initial_state} <- build_initial_state(validated_data),
         {:ok, detrended} <- maybe_detrend(initial_state, opts),
         {:ok, normalized} <- maybe_normalize(detrended, opts),
         {:ok, embedded} <- maybe_embed(normalized, opts),
         {:ok, reduced} <- maybe_reduce(embedded, opts) do
      {:ok, reduced}
    end
  end

  @doc """
  Apply normalization suitable for bifurcation analysis.

  Normalizes data while preserving dynamic structure important for
  detecting bifurcations (mean-centering, variance normalization).

  ## Parameters

  - `data` - Input time series
  - `method` - Normalization method (:zscore, :robust, :minmax)
  - `opts` - Additional options passed to normalizer

  ## Returns

  `{:ok, %{normalized: Nx.t(), stats: map()}}` or `{:error, reason}`

  ## Examples

      iex> data = Nx.tensor([1.0, 2.0, 3.0, 4.0, 5.0])
      iex> {:ok, result} = BifurcationAdapter.normalize_for_bifurcation(data, :zscore)
      iex> Map.has_key?(result, :normalized)
      true

  """
  @spec normalize_for_bifurcation(Nx.t() | [number()], atom(), keyword()) ::
          {:ok, %{normalized: Nx.t(), stats: map()}} | {:error, term()}
  def normalize_for_bifurcation(data, method, opts \\ []) do
    tensor = ensure_tensor(data)

    case Preprocessing.normalize(tensor, method, opts) do
      {:ok, normalized} ->
        stats = compute_normalization_stats(tensor, method)
        {:ok, %{normalized: normalized, stats: stats}}

      {:error, reason} ->
        {:error, {:normalization_failed, reason}}
    end
  end

  @doc """
  Create time-delay embedding for phase space reconstruction.

  Converts scalar time series to multi-dimensional state space using
  Takens' embedding theorem parameters.

  ## Parameters

  - `time_series` - Scalar time series (list or 1D tensor)
  - `dimension` - Embedding dimension m
  - `delay` - Time delay tau
  - `opts` - Additional options:
    - `:normalize` - Normalize before embedding (default: false)
    - `:pad_mode` - How to handle boundary (:truncate, :zero_pad)

  ## Returns

  `{:ok, %{embedded: Nx.t(), params: map()}}` or `{:error, reason}`

  ## Examples

      iex> series = [1.0, 2.0, 3.0, 4.0, 5.0, 6.0, 7.0]
      iex> {:ok, result} = BifurcationAdapter.create_embedding(series, 3, 1)
      iex> result.params.dimension
      3

  """
  @spec create_embedding([number()] | Nx.t(), pos_integer(), pos_integer(), keyword()) ::
          {:ok, %{embedded: Nx.t(), params: map()}} | {:error, term()}
  def create_embedding(time_series, dimension, delay, opts \\ []) do
    series_list = ensure_list(time_series)
    n = length(series_list)

    required_length = (dimension - 1) * delay + 1

    if n < required_length do
      {:error, {:insufficient_data, "Need at least #{required_length} points, got #{n}"}}
    else
      # Optionally normalize first
      series = if Keyword.get(opts, :normalize, false) do
        mean = Enum.sum(series_list) / n
        std = :math.sqrt(variance(series_list, mean))
        std = if std < 1.0e-10, do: 1.0, else: std
        Enum.map(series_list, fn x -> (x - mean) / std end)
      else
        series_list
      end

      # Create embedding vectors
      max_idx = n - (dimension - 1) * delay

      embedded_rows = for i <- 0..(max_idx - 1) do
        for d <- 0..(dimension - 1) do
          Enum.at(series, i + d * delay)
        end
      end

      embedded_tensor = Nx.tensor(embedded_rows, type: :f32)

      {:ok, %{
        embedded: embedded_tensor,
        params: %{
          dimension: dimension,
          delay: delay,
          original_length: n,
          embedded_length: max_idx,
          effective_window: (dimension - 1) * delay + 1
        }
      }}
    end
  end

  @doc """
  Apply dimensionality reduction for high-dimensional bifurcation data.

  Reduces dimensionality while preserving variance structure important
  for bifurcation detection.

  ## Parameters

  - `data` - Input data matrix [n_samples, n_features]
  - `opts` - Reduction options:
    - `:method` - Reduction method (:pca, :svd)
    - `:components` - Number of components to retain
    - `:preserve_variance` - Minimum variance to preserve (0.0-1.0)

  ## Returns

  `{:ok, %{reduced: Nx.t(), components: Nx.t(), explained_variance: Nx.t()}}`
  or `{:error, reason}`

  """
  @spec apply_reduction(Nx.t(), keyword()) ::
          {:ok, %{reduced: Nx.t(), components: Nx.t(), explained_variance: Nx.t()}}
          | {:error, term()}
  def apply_reduction(data, opts \\ []) do
    method = Keyword.get(opts, :method, :pca)
    n_components = Keyword.get(opts, :components, 3)

    case method do
      :pca ->
        case Reduction.pca_reduce(data, n_components) do
          {:ok, result} ->
            {:ok, %{
              reduced: result.transformed,
              components: result.components,
              explained_variance: result.explained_variance
            }}

          {:error, reason} ->
            {:error, {:pca_failed, reason}}
        end

      :svd ->
        case Reduction.svd_truncated(data, n_components) do
          {:ok, %{u: u, s: s, vt: _vt}} ->
            # Project data onto principal directions
            reduced = Nx.multiply(u, Nx.reshape(s, {1, :auto}))
            {:ok, %{
              reduced: reduced,
              components: nil,
              explained_variance: compute_svd_variance_ratio(s)
            }}

          {:error, reason} ->
            {:error, {:svd_failed, reason}}
        end

      unknown ->
        {:error, {:unknown_reduction_method, unknown}}
    end
  end

  # ============================================================================
  # Detection Integration
  # ============================================================================

  @doc """
  Run bifurcation detection with integrated preprocessing.

  Combines preprocessing and detection in a single pipeline while
  maintaining separation of concerns.

  ## Parameters

  - `detector` - Bifurcation detector struct
  - `data` - Raw time series data
  - `opts` - Options:
    - `:preprocessing` - Preprocessing level (:none, :minimal, :standard, :full)
    - `:normalization` - Specific normalization method
    - `:embedding` - Embedding parameters
    - All detector-specific options

  ## Returns

  `{:ok, detection_result()}` or `{:error, reason}`

  ## Examples

      # With minimal preprocessing (just normalization)
      {:ok, result} = BifurcationAdapter.detect_with_preprocessing(
        detector, time_series, preprocessing: :minimal
      )

      # With full pipeline
      {:ok, result} = BifurcationAdapter.detect_with_preprocessing(
        detector, time_series,
        preprocessing: :full,
        embedding: [dimension: 3, delay: 5]
      )

  """
  @spec detect_with_preprocessing(struct(), [number()] | Nx.t(), keyword()) ::
          {:ok, detection_result()} | {:error, term()}
  def detect_with_preprocessing(detector, data, opts \\ []) do
    preprocessing_level = Keyword.get(opts, :preprocessing, :standard)
    preprocessing_opts = build_preprocessing_opts(preprocessing_level, opts)

    start_time = System.monotonic_time(:microsecond)

    with {:ok, prep_result} <- preprocess_for_detection(data, preprocessing_opts),
         {:ok, detection} <- run_detection(detector, prep_result, opts) do
      end_time = System.monotonic_time(:microsecond)

      {:ok, %{
        preprocessing: prep_result,
        detection: detection,
        pipeline_metadata: %{
          preprocessing_level: preprocessing_level,
          total_time_us: end_time - start_time,
          detector_type: detector.__struct__
        }
      }}
    end
  end

  @doc """
  Convert algorithm output to bifurcation-compatible format.

  Transforms preprocessed data into the format expected by
  bifurcation detectors.

  ## Parameters

  - `preprocessing_result` - Result from preprocess_for_detection/2
  - `format` - Target format (:time_series, :state_space, :embedded)

  ## Returns

  `{:ok, formatted_data}` or `{:error, reason}`

  """
  @spec to_bifurcation_format(preprocessing_result(), atom()) ::
          {:ok, [number()] | Nx.t()} | {:error, term()}
  def to_bifurcation_format(preprocessing_result, format \\ :time_series) do
    case format do
      :time_series ->
        {:ok, ensure_list(preprocessing_result.processed_data)}

      :state_space ->
        {:ok, preprocessing_result.processed_data}

      :embedded ->
        if preprocessing_result.embedding_params do
          {:ok, preprocessing_result.processed_data}
        else
          {:error, :no_embedding_applied}
        end

      unknown ->
        {:error, {:unknown_format, unknown}}
    end
  end

  @doc """
  Create a preprocessing pipeline configuration.

  Builds a reusable pipeline configuration that can be applied
  to multiple time series.

  ## Parameters

  - `opts` - Pipeline configuration options

  ## Returns

  A pipeline configuration map that can be passed to apply_pipeline/2

  ## Examples

      pipeline = BifurcationAdapter.create_pipeline(
        normalization: :zscore,
        embedding: [dimension: 3, delay: 5],
        reduction: [method: :pca, components: 2]
      )

      {:ok, result1} = BifurcationAdapter.apply_pipeline(data1, pipeline)
      {:ok, result2} = BifurcationAdapter.apply_pipeline(data2, pipeline)

  """
  @spec create_pipeline(keyword()) :: map()
  def create_pipeline(opts \\ []) do
    %{
      normalization: Keyword.get(opts, :normalization),
      embedding: Keyword.get(opts, :embedding),
      reduction: Keyword.get(opts, :reduction),
      detrend: Keyword.get(opts, :detrend, false),
      created_at: DateTime.utc_now(),
      version: "1.0.0"
    }
  end

  @doc """
  Apply a pre-configured pipeline to data.

  ## Parameters

  - `data` - Input time series
  - `pipeline` - Pipeline configuration from create_pipeline/1

  ## Returns

  `{:ok, preprocessing_result()}` or `{:error, reason}`

  """
  @spec apply_pipeline([number()] | Nx.t(), map()) ::
          {:ok, preprocessing_result()} | {:error, term()}
  def apply_pipeline(data, pipeline) do
    opts = [
      normalization: pipeline.normalization,
      embedding: pipeline.embedding,
      reduction: pipeline.reduction,
      detrend: pipeline.detrend
    ]

    preprocess_for_detection(data, opts)
  end

  # ============================================================================
  # Private Helper Functions
  # ============================================================================

  @spec validate_input_data([number()] | Nx.t()) :: {:ok, [number()] | Nx.t()} | {:error, term()}
  defp validate_input_data(data) when is_list(data) do
    cond do
      length(data) == 0 ->
        {:error, :empty_data}

      not Enum.all?(data, &is_number/1) ->
        {:error, :non_numeric_data}

      true ->
        {:ok, data}
    end
  end

  defp validate_input_data(%Nx.Tensor{} = tensor) do
    if Nx.size(tensor) == 0 do
      {:error, :empty_tensor}
    else
      {:ok, tensor}
    end
  end

  defp validate_input_data(_), do: {:error, :invalid_input_type}

  @spec build_initial_state([number()] | Nx.t()) :: {:ok, preprocessing_result()}
  defp build_initial_state(data) do
    shape = if is_list(data), do: {length(data)}, else: Nx.shape(data)

    {:ok, %{
      processed_data: data,
      normalization_stats: nil,
      embedding_params: nil,
      reduction_stats: nil,
      original_shape: shape,
      preprocessing_steps: []
    }}
  end

  @spec maybe_detrend(preprocessing_result(), keyword()) :: {:ok, preprocessing_result()}
  defp maybe_detrend(state, opts) do
    if Keyword.get(opts, :detrend, false) do
      series = ensure_list(state.processed_data)
      n = length(series)

      if n < 2 do
        {:ok, state}
      else
        # Simple linear detrending
        x_mean = (n - 1) / 2.0
        y_mean = Enum.sum(series) / n

        numerator = series
          |> Enum.with_index()
          |> Enum.reduce(0.0, fn {y, x}, acc -> acc + (x - x_mean) * (y - y_mean) end)

        denominator = Enum.reduce(0..(n - 1), 0.0, fn x, acc ->
          acc + (x - x_mean) * (x - x_mean)
        end)

        slope = if abs(denominator) < 1.0e-10, do: 0.0, else: numerator / denominator
        intercept = y_mean - slope * x_mean

        detrended = series
          |> Enum.with_index()
          |> Enum.map(fn {y, x} -> y - (slope * x + intercept) end)

        {:ok, %{state |
          processed_data: detrended,
          preprocessing_steps: [:detrend | state.preprocessing_steps]
        }}
      end
    else
      {:ok, state}
    end
  end

  @spec maybe_normalize(preprocessing_result(), keyword()) ::
          {:ok, preprocessing_result()} | {:error, term()}
  defp maybe_normalize(state, opts) do
    case Keyword.get(opts, :normalization) do
      nil ->
        {:ok, state}

      method ->
        tensor = ensure_tensor(state.processed_data)

        case Preprocessing.normalize(tensor, method) do
          {:ok, normalized} ->
            stats = compute_normalization_stats(tensor, method)
            {:ok, %{state |
              processed_data: normalized,
              normalization_stats: stats,
              preprocessing_steps: [:normalization | state.preprocessing_steps]
            }}

          {:error, reason} ->
            {:error, {:normalization_failed, reason}}
        end
    end
  end

  @spec maybe_embed(preprocessing_result(), keyword()) ::
          {:ok, preprocessing_result()} | {:error, term()}
  defp maybe_embed(state, opts) do
    case Keyword.get(opts, :embedding) do
      nil ->
        {:ok, state}

      embedding_opts when is_list(embedding_opts) ->
        dimension = Keyword.get(embedding_opts, :dimension, 3)
        delay = Keyword.get(embedding_opts, :delay, 1)

        case create_embedding(state.processed_data, dimension, delay) do
          {:ok, embed_result} ->
            {:ok, %{state |
              processed_data: embed_result.embedded,
              embedding_params: embed_result.params,
              preprocessing_steps: [:embedding | state.preprocessing_steps]
            }}

          {:error, reason} ->
            {:error, {:embedding_failed, reason}}
        end

      _ ->
        {:error, :invalid_embedding_opts}
    end
  end

  @spec maybe_reduce(preprocessing_result(), keyword()) ::
          {:ok, preprocessing_result()} | {:error, term()}
  defp maybe_reduce(state, opts) do
    case Keyword.get(opts, :reduction) do
      nil ->
        {:ok, state}

      reduction_opts when is_list(reduction_opts) ->
        # Only apply reduction if we have a 2D tensor
        tensor = ensure_tensor(state.processed_data)

        if length(Tuple.to_list(Nx.shape(tensor))) >= 2 do
          case apply_reduction(tensor, reduction_opts) do
            {:ok, reduce_result} ->
              {:ok, %{state |
                processed_data: reduce_result.reduced,
                reduction_stats: %{
                  explained_variance: reduce_result.explained_variance,
                  method: Keyword.get(reduction_opts, :method, :pca)
                },
                preprocessing_steps: [:reduction | state.preprocessing_steps]
              }}

            {:error, reason} ->
              {:error, {:reduction_failed, reason}}
          end
        else
          {:ok, state}
        end

      _ ->
        {:error, :invalid_reduction_opts}
    end
  end

  @spec build_preprocessing_opts(atom(), keyword()) :: keyword()
  defp build_preprocessing_opts(level, opts) do
    base_opts = case level do
      :none ->
        []

      :minimal ->
        [normalization: :zscore]

      :standard ->
        [
          normalization: :zscore,
          detrend: true
        ]

      :full ->
        [
          normalization: :zscore,
          detrend: true,
          embedding: Keyword.get(opts, :embedding, [dimension: 3, delay: 1])
        ]

      _ ->
        [normalization: :zscore]
    end

    # Merge with any explicit options
    Keyword.merge(base_opts, Keyword.take(opts, [:normalization, :embedding, :reduction, :detrend]))
  end

  @spec run_detection(struct(), preprocessing_result(), keyword()) ::
          {:ok, map()} | {:error, term()}
  defp run_detection(detector, prep_result, opts) do
    # Convert processed data to format expected by detector
    {:ok, detection_data} = to_bifurcation_format(prep_result, :time_series)

    # Check if PrismaticBifurcation.Detection is available
    if Code.ensure_loaded?(PrismaticBifurcation.Detection) do
      try do
        PrismaticBifurcation.Detection.analyze(detector, detection_data, opts)
      rescue
        e -> {:error, {:detection_failed, Exception.message(e)}}
      end
    else
      # Fallback: call detector directly if available
      if function_exported?(detector.__struct__, :detect, 3) do
        detector.__struct__.detect(detector, detection_data, opts)
      else
        {:error, :detector_not_callable}
      end
    end
  end

  @spec ensure_tensor([number()] | Nx.t()) :: Nx.t()
  defp ensure_tensor(data) when is_list(data), do: Nx.tensor(data, type: :f32)
  defp ensure_tensor(%Nx.Tensor{} = tensor), do: tensor

  @spec ensure_list([number()] | Nx.t()) :: [number()]
  defp ensure_list(data) when is_list(data), do: data
  defp ensure_list(%Nx.Tensor{} = tensor), do: Nx.to_flat_list(tensor)

  @spec compute_normalization_stats(Nx.t(), atom()) :: map()
  defp compute_normalization_stats(tensor, method) do
    case method do
      :zscore ->
        %{
          mean: Nx.to_number(Nx.mean(tensor)),
          std: Nx.to_number(Nx.standard_deviation(tensor)),
          method: :zscore
        }

      :minmax ->
        %{
          min: Nx.to_number(Nx.reduce_min(tensor)),
          max: Nx.to_number(Nx.reduce_max(tensor)),
          method: :minmax
        }

      :robust ->
        %{
          median_approx: Nx.to_number(Nx.mean(tensor)),
          method: :robust
        }

      _ ->
        %{method: method}
    end
  end

  @spec compute_svd_variance_ratio(Nx.t()) :: Nx.t()
  defp compute_svd_variance_ratio(singular_values) do
    squared = Nx.pow(singular_values, 2)
    total = Nx.sum(squared)
    Nx.divide(squared, total)
  end

  @spec variance([number()], number()) :: float()
  defp variance(data, mean) do
    n = length(data)
    if n < 2 do
      0.0
    else
      sum_sq = Enum.reduce(data, 0.0, fn x, acc -> acc + (x - mean) * (x - mean) end)
      sum_sq / (n - 1)
    end
  end
end
