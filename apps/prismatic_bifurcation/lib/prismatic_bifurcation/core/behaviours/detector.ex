defmodule PrismaticBifurcation.Core.Behaviours.Detector do
  @moduledoc """
  Behaviour for bifurcation detection algorithms.

  Defines the interface that all bifurcation detectors must implement.
  Provides default implementations for common functionality.

  ## Required Callbacks

  - `new/1` - Create a new detector instance
  - `detect/3` - Perform bifurcation detection
  - `supported_bifurcations/1` - List supported bifurcation types

  ## Optional Callbacks

  - `validate/1` - Validate detector configuration (default provided)
  - `analyze_stability/2` - Analyze system stability
  - `predict_bifurcation/3` - Predict future bifurcations

  ## Examples

      defmodule MyDetector do
        use PrismaticBifurcation.Core.Behaviours.Detector

        @impl true
        def new(opts \\ []) do
          %__MODULE__{threshold: Keyword.get(opts, :threshold, 0.1)}
        end

        @impl true
        def detect(detector, time_series, opts \\ []) do
          # Implementation here
        end
      end

  """

  alias PrismaticBifurcation.{Detection, Types}

  @typedoc "Detector instance"
  @type t :: struct()

  @typedoc "Detection parameters"
  @type params :: keyword()

  @typedoc "Time series data"
  @type time_series :: [number()]

  @typedoc "Detection result"
  @type detection_result :: Detection.result()

  @typedoc "Stability analysis result"
  @type stability_result :: {Types.bifurcation_type(), float()}

  @typedoc "Prediction result"
  @type prediction_result :: %{
    bifurcation_type: Types.bifurcation_type(),
    confidence: float(),
    time_horizon: pos_integer(),
    uncertainty: float()
  }

  # Required callbacks
  @callback new(params()) :: t()
  @callback detect(t(), time_series(), keyword()) :: {:ok, detection_result()} | {:error, term()}
  @callback supported_bifurcations(t()) :: [Types.bifurcation_type()]

  # Optional callbacks
  @callback validate(t()) :: :ok | {:error, term()}
  @callback analyze_stability(t(), time_series()) :: {:ok, stability_result()} | {:error, term()}
  @callback predict_bifurcation(t(), time_series(), pos_integer()) :: {:ok, prediction_result()} | {:error, term()}

  @optional_callbacks [
    validate: 1,
    analyze_stability: 2,
    predict_bifurcation: 3
  ]

  @doc """
  Use this module to implement a bifurcation detector.

  Provides default implementations for optional callbacks and
  common utility functions.
  """
  defmacro __using__(_opts) do
    quote do
      @behaviour PrismaticBifurcation.Core.Behaviours.Detector

      import PrismaticBifurcation.Core.Behaviours.Detector

      # Default implementation for validate/1
      @impl true
      def validate(detector) do
        PrismaticBifurcation.Core.Behaviours.Detector.default_validate(detector)
      end

      # Default implementation for analyze_stability/2
      @impl true
      def analyze_stability(detector, time_series) do
        PrismaticBifurcation.Core.Behaviours.Detector.default_analyze_stability(detector, time_series)
      end

      # Allow overriding defaults
      defoverridable [validate: 1, analyze_stability: 2]
    end
  end

  @doc """
  Default validation implementation.

  Checks basic detector structure and required fields.
  """
  @spec default_validate(t()) :: :ok | {:error, term()}
  @doc """
  Executes default validate.

iex> PrismaticBifurcation.Core.Behaviours.Detector.default_validate(arg_1)
    result

iex> PrismaticBifurcation.Core.Behaviours.Detector.default_validate(arg_2)
    result

iex> PrismaticBifurcation.Core.Behaviours.Detector.default_validate(arg_3)
    result
  """
  def default_validate(detector) when is_struct(detector) do
    if function_exported?(detector.__struct__, :detect, 3) do
      :ok
    else
      {:error, :missing_detect_function}
    end
  end
  def default_validate(_), do: {:error, :invalid_detector_structure}

  @doc """
  Default stability analysis implementation.

  Provides basic stability analysis using statistical measures.
  """
  @spec default_analyze_stability(t(), time_series()) :: {:ok, stability_result()} | {:error, term()}
  @doc """
  Executes default analyze stability.

iex> PrismaticBifurcation.Core.Behaviours.Detector.default_analyze_stability(arg_1, ~T[12:00:01])
    result

iex> PrismaticBifurcation.Core.Behaviours.Detector.default_analyze_stability(arg_2, ~T[12:00:02])
    result

iex> PrismaticBifurcation.Core.Behaviours.Detector.default_analyze_stability(arg_3, ~T[12:00:03])
    result
  """
  def default_analyze_stability(_detector, time_series) when is_list(time_series) and length(time_series) > 10 do
    try do
      stability_measure = compute_stability_measure(time_series)
      bifurcation_type = infer_bifurcation_from_stability(stability_measure)

      {:ok, {bifurcation_type, stability_measure}}
    rescue
      error -> {:error, {:stability_analysis_failed, error}}
    end
  end
  def default_analyze_stability(_detector, _time_series) do
    {:error, :insufficient_data}
  end

  @doc """
  Compute a simple stability measure from time series.

  Uses variance and trend analysis to assess system stability.
  """
  @spec compute_stability_measure(time_series()) :: float()
  @doc """
  Computes stability measure given time series.

iex> PrismaticBifurcation.Core.Behaviours.Detector.compute_stability_measure(~T[12:00:01])
    result

iex> PrismaticBifurcation.Core.Behaviours.Detector.compute_stability_measure(~T[12:00:02])
    result

iex> PrismaticBifurcation.Core.Behaviours.Detector.compute_stability_measure(~T[12:00:03])
    result
  """
  def compute_stability_measure(time_series) do
    # Compute variance as a stability measure
    mean = Enum.sum(time_series) / length(time_series)
    variance = time_series
               |> Enum.map(fn x -> :math.pow(x - mean, 2) end)
               |> Enum.sum()
               |> Kernel./(length(time_series))

    # Normalize variance to [0, 1] range (simplified)
    normalized_variance = min(variance, 1.0)

    # Higher variance = lower stability
    1.0 - normalized_variance
  end

  @doc """
  Infer potential bifurcation type from stability measure.
  """
  @spec infer_bifurcation_from_stability(float()) :: Types.bifurcation_type()
  @doc """
  Executes infer bifurcation from stability.

iex> PrismaticBifurcation.Core.Behaviours.Detector.infer_bifurcation_from_stability(arg_1)
    result

iex> PrismaticBifurcation.Core.Behaviours.Detector.infer_bifurcation_from_stability(arg_2)
    result

iex> PrismaticBifurcation.Core.Behaviours.Detector.infer_bifurcation_from_stability(arg_3)
    result
  """
  def infer_bifurcation_from_stability(stability) when stability < 0.2, do: :crisis
  def infer_bifurcation_from_stability(stability) when stability < 0.4, do: :hopf
  def infer_bifurcation_from_stability(stability) when stability < 0.6, do: :saddle_node
  def infer_bifurcation_from_stability(_), do: :none

  @doc """
  Preprocess time series for analysis.

  Common preprocessing steps used by detectors.
  """
  @spec preprocess_time_series(time_series(), keyword()) :: time_series()
  @doc """
  Executes preprocess time series.

iex> PrismaticBifurcation.Core.Behaviours.Detector.preprocess_time_series(~T[12:00:01], arg_1)
    result

iex> PrismaticBifurcation.Core.Behaviours.Detector.preprocess_time_series(~T[12:00:02], arg_2)
    result

iex> PrismaticBifurcation.Core.Behaviours.Detector.preprocess_time_series(~T[12:00:03], arg_3)
    result
  """
  def preprocess_time_series(time_series, opts \\ []) do
    detrend = Keyword.get(opts, :detrend, true)
    normalize = Keyword.get(opts, :normalize, true)
    smooth = Keyword.get(opts, :smooth, false)

    time_series
    |> maybe_detrend(detrend)
    |> maybe_normalize(normalize)
    |> maybe_smooth(smooth)
  end

  @doc """
  Validate time series data quality.
  """
  @spec validate_time_series(time_series()) :: :ok | {:error, term()}
  @doc """
  Validates time series given time series.

iex> PrismaticBifurcation.Core.Behaviours.Detector.validate_time_series(~T[12:00:01])
    {:ok, validated}

iex> PrismaticBifurcation.Core.Behaviours.Detector.validate_time_series(~T[12:00:02])
    {:ok, validated}

iex> PrismaticBifurcation.Core.Behaviours.Detector.validate_time_series(~T[12:00:03])
    {:ok, validated}
  """
  def validate_time_series(time_series) when is_list(time_series) do
    cond do
      length(time_series) < 10 ->
        {:error, :insufficient_data_points}

      not Enum.all?(time_series, &is_number/1) ->
        {:error, :non_numeric_data}

      has_nan_or_infinity?(time_series) ->
        {:error, :invalid_numeric_values}

      all_same_value?(time_series) ->
        {:error, :constant_time_series}

      true ->
        :ok
    end
  end
  def validate_time_series(_), do: {:error, :invalid_time_series_format}

  @doc """
  Compute confidence score from detection evidence.
  """
  @spec compute_confidence(map(), keyword()) :: float()
  @doc """
  Computes confidence given evidence.

iex> PrismaticBifurcation.Core.Behaviours.Detector.compute_confidence("id_1", arg_1)
    result

iex> PrismaticBifurcation.Core.Behaviours.Detector.compute_confidence("id_2", arg_2)
    result

iex> PrismaticBifurcation.Core.Behaviours.Detector.compute_confidence("id_3", arg_3)
    result
  """
  def compute_confidence(evidence, opts \\ []) do
    base_confidence = Keyword.get(opts, :base_confidence, 0.5)
    evidence_weight = Keyword.get(opts, :evidence_weight, 0.4)

    # Simple confidence calculation based on evidence strength
    evidence_score = evidence
                    |> Map.values()
                    |> Enum.filter(&is_number/1)
                    |> case do
                      [] -> 0.0
                      values ->
                        avg = Enum.sum(values) / length(values)
                        min(avg, 1.0)
                    end

    min(base_confidence + evidence_score * evidence_weight, 1.0)
  end

  # Private helper functions

  @spec maybe_detrend(time_series(), boolean()) :: time_series()
  defp maybe_detrend(time_series, false), do: time_series
  defp maybe_detrend(time_series, true) do
    mean = Enum.sum(time_series) / length(time_series)
    Enum.map(time_series, &(&1 - mean))
  end

  @spec maybe_normalize(time_series(), boolean()) :: time_series()
  defp maybe_normalize(time_series, false), do: time_series
  defp maybe_normalize(time_series, true) do
    {min_val, max_val} = Enum.min_max(time_series)
    range = max_val - min_val

    if range > 0 do
      Enum.map(time_series, &((&1 - min_val) / range))
    else
      time_series
    end
  end

  @spec maybe_smooth(time_series(), boolean()) :: time_series()
  defp maybe_smooth(time_series, false), do: time_series
  defp maybe_smooth(time_series, true) do
    # Simple moving average
    window_size = max(div(length(time_series), 20), 3)
    apply_moving_average(time_series, window_size)
  end

  @spec apply_moving_average(time_series(), pos_integer()) :: time_series()
  defp apply_moving_average(time_series, window_size) do
    time_series
    |> Enum.chunk_every(window_size, 1, :discard)
    |> Enum.map(fn window ->
      Enum.sum(window) / length(window)
    end)
  end

  @spec has_nan_or_infinity?(time_series()) :: boolean()
  defp has_nan_or_infinity?(time_series) do
    Enum.any?(time_series, fn x ->
      not is_finite(x)
    end)
  end

  @spec is_finite(number()) :: boolean()
  defp is_finite(x) when is_float(x) do
    # IEEE 754: A float is finite if:
    # 1. It equals itself (NaN != NaN, so x == x means not NaN)
    # 2. It's not infinite (x != 0 and x + x == x means infinity)
    x == x and not (x != 0.0 and x + x == x)
  end
  defp is_finite(x) when is_integer(x), do: true

  @spec all_same_value?(time_series()) :: boolean()
  defp all_same_value?([]), do: false
  defp all_same_value?([_single]), do: true
  defp all_same_value?([first | rest]) do
    Enum.all?(rest, &(&1 == first))
  end
end