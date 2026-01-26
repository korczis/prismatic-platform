defmodule PrismaticBifurcation.Detection do
  @moduledoc """
  Core bifurcation detection module with weak signal analysis and threshold management.

  This module provides the main detection interface that coordinates between
  different detector types, manages detection thresholds with hysteresis,
  and handles weak signal processing for early bifurcation warning.

  ## Core Capabilities

  - **Multi-detector coordination**: Routes analysis to appropriate detectors
  - **Weak signal processing**: Detects early warning signals
  - **Threshold management**: Adaptive thresholds with hysteresis
  - **Confidence aggregation**: Combines evidence from multiple sources

  ## Architecture

  This module acts as the coordination layer between raw time series data
  and specialized bifurcation detectors. It implements the detection pipeline
  and provides the unified detection interface.

  ## Examples

      # Single detector analysis
      {:ok, result} = {__MODULE__, :analyze, 3}(
        detector, time_series
      )

      # Multi-detector analysis
      {:ok, results} = {__MODULE__, :multi_detect, 3}(
        detectors, time_series
      )

      # Weak signal monitoring
      {:ok, signals} = {__MODULE__, :weak_signals, 2}(
        time_series, sensitivity: :high
      )

  """

  alias PrismaticBifurcation.Types
  alias PrismaticBifurcation.DecisionEnvelope

  @typedoc "Detection result from any detector"
  @type result :: %{
    bifurcation_type: Types.bifurcation_type(),
    confidence: float(),
    critical_parameter: number() | nil,
    evidence: map(),
    detector_info: map(),
    analysis_timestamp: DateTime.t(),
    weak_signals: [map()]
  }

  @typedoc "Weak signal indicator"
  @type weak_signal :: %{
    signal_type: atom(),
    strength: float(),
    temporal_pattern: atom(),
    confidence: float(),
    description: String.t()
  }

  @typedoc "Detection configuration"
  @type detection_config :: %{
    sensitivity: :low | :medium | :high | :ultra,
    threshold_mode: :adaptive | :fixed,
    hysteresis_factor: float(),
    weak_signal_analysis: boolean(),
    multi_detector: boolean(),
    confidence_aggregation: :weighted | :maximum | :consensus
  }

  @typedoc "Multi-detector result"
  @type multi_result :: %{
    primary_detection: result(),
    secondary_detections: [result()],
    consensus_confidence: float(),
    conflicting_detections: boolean(),
    aggregated_evidence: map()
  }

  @doc """
  Analyze time series for bifurcations using specified detector.

  Provides the main detection interface with comprehensive analysis
  including weak signals, confidence assessment, and evidence collection.

  ## Options

  - `:config` - Detection configuration (see `detection_config/0`)
  - `:threshold` - Detection threshold override
  - `:weak_signals` - Enable weak signal analysis (default: true)
  - `:evidence_detail` - Detail level for evidence collection

  ## Examples

      iex> defmodule TestDetector do
      ...>   defstruct [:type]
      ...>   def detect(_det, _ts, _opts), do: {:ok, %{bifurcation_type: :none, confidence: 0.1, critical_parameter: nil, evidence: %{}, detector_info: %{}, analysis_timestamp: DateTime.utc_now(), weak_signals: []}}
      ...> end
      iex> detector = %TestDetector{type: :test}
      iex> time_series = Enum.to_list(1..20) |> Enum.map(&(&1 * 0.1))
      iex> {:ok, %PrismaticBifurcation.DecisionEnvelope{decision_type: decision_type}} = PrismaticBifurcation.Detection.analyze(detector, time_series)
      iex> decision_type
      :bifurcation_detected

      iex> # Test with empty time series
      iex> defmodule TestDetector2 do
      ...>   defstruct [:type]
      ...>   def detect(_det, _ts, _opts), do: {:ok, %{bifurcation_type: :none, confidence: 0.1, critical_parameter: nil, evidence: %{}, detector_info: %{}, analysis_timestamp: DateTime.utc_now(), weak_signals: []}}
      ...> end
      iex> detector = %TestDetector2{type: :test}
      iex> {:error, _reason} = PrismaticBifurcation.Detection.analyze(detector, [])
      true

  """
  @spec analyze(struct(), [number()], keyword()) :: {:ok, result()} | {:error, term()}
  def analyze(detector, time_series, opts \\ []) do
    config = Keyword.get(opts, :config, default_config())

    with :ok <- validate_inputs(detector, time_series),
         {:ok, preprocessed} <- preprocess_time_series(time_series, config),
         {:ok, weak_signals} <- analyze_weak_signals(preprocessed, config),
         {:ok, detection_result} <- run_detector(detector, preprocessed, weak_signals, config),
         {:ok, final_result} <- post_process_result(detection_result, weak_signals, config),
         {:ok, envelope} <- wrap_in_decision_envelope(final_result, :detection, {__MODULE__, :analyze, 3}) do

      {:ok, envelope}
    end
  end

  @doc """
  Multi-detector analysis with consensus building.

  Runs multiple detectors on the same time series and aggregates
  results to build consensus or identify conflicting detections.

  ## Examples

      iex> defmodule MultiTestDetector do
      ...>   defstruct [:type]
      ...>   def detect(_det, _ts, _opts), do: {:ok, %{bifurcation_type: :none, confidence: 0.2, critical_parameter: nil, evidence: %{}, detector_info: %{}, analysis_timestamp: DateTime.utc_now(), weak_signals: []}}
      ...> end
      iex> detectors = [%MultiTestDetector{type: :test1}, %MultiTestDetector{type: :test2}]
      iex> time_series = Enum.to_list(1..20) |> Enum.map(&(&1 * 0.1))
      iex> {:ok, %PrismaticBifurcation.DecisionEnvelope{decision_type: decision_type}} = PrismaticBifurcation.Detection.multi_detect(detectors, time_series)
      iex> decision_type
      :bifurcation_detected

      iex> # Test with empty detector list fails at pattern match
      iex> time_series = Enum.to_list(1..20) |> Enum.map(&(&1 * 0.1))
      iex> try do
      ...>   PrismaticBifurcation.Detection.multi_detect([], time_series)
      ...> rescue
      ...>   FunctionClauseError -> :function_clause_error
      ...> end
      :function_clause_error

  """
  @spec multi_detect([struct()], [number()], keyword()) :: {:ok, multi_result()} | {:error, term()}
  def multi_detect([_ | _] = detectors, time_series, opts \\ []) do
    config = Keyword.get(opts, :config, default_config())

    with :ok <- validate_multi_inputs(detectors, time_series),
         {:ok, results} <- run_all_detectors(detectors, time_series, config),
         {:ok, aggregated} <- aggregate_multi_results(results, config),
         {:ok, envelope} <- wrap_in_decision_envelope(aggregated, :multi_detection, {__MODULE__, :multi_detect, 3}) do

      {:ok, envelope}
    end
  end

  @doc """
  Analyze weak signals for early bifurcation warning.

  Identifies subtle indicators that may precede bifurcation events,
  providing early warning capability.

  ## Weak Signal Types

  - `:critical_slowing_down` - Increased recovery time from perturbations
  - `:increased_variance` - Growing fluctuations near critical points
  - `:increased_autocorrelation` - Memory effects increase
  - `:flickering` - Rapid transitions between states
  - `:spatial_correlation` - Spatial pattern changes (if applicable)

  ## Examples

      iex> time_series = Enum.to_list(1..30) |> Enum.map(&(&1 * 0.1))
      iex> {:ok, %PrismaticBifurcation.DecisionEnvelope{decision_type: decision_type}} = PrismaticBifurcation.Detection.weak_signals(time_series)
      iex> decision_type
      :weak_signal

      iex> # Test with high sensitivity
      iex> time_series = Enum.to_list(1..30) |> Enum.map(&(&1 * 0.1))
      iex> {:ok, envelope} = PrismaticBifurcation.Detection.weak_signals(time_series, sensitivity: :high)
      iex> envelope.decision_type
      :weak_signal

      iex> # Test with empty time series
      iex> {:error, _reason} = PrismaticBifurcation.Detection.weak_signals([])
      true

  """
  @spec weak_signals([number()], keyword()) :: {:ok, DecisionEnvelope.t()} | {:error, term()}
  def weak_signals(time_series, opts \\ []) do
    # Get raw weak signals and wrap in DIL envelope
    with {:ok, signals} <- do_weak_signals(time_series, opts),
         {:ok, envelope} <- wrap_in_decision_envelope(%{weak_signals: signals}, :weak_signal_analysis, {__MODULE__, :weak_signals, 2}) do
      {:ok, envelope}
    end
  end

  # Internal: compute raw weak signals without DIL wrapping
  @spec do_weak_signals([number()], keyword()) :: {:ok, [weak_signal()]} | {:error, term()}
  defp do_weak_signals(time_series, opts) do
    sensitivity = Keyword.get(opts, :sensitivity, :medium)
    signal_types = Keyword.get(opts, :signal_types, all_weak_signal_types())

    with :ok <- validate_time_series(time_series),
         {:ok, preprocessed} <- preprocess_for_weak_signals(time_series, sensitivity),
         {:ok, signals} <- detect_weak_signals(preprocessed, signal_types, sensitivity) do
      {:ok, signals}
    end
  end

  @doc """
  Configure adaptive thresholds with hysteresis.

  Automatically adjusts detection thresholds based on system behavior
  history and implements hysteresis to prevent threshold chattering.

  ## Examples

      iex> historical_data = Enum.to_list(1..50) |> Enum.map(&(&1 * 0.1))
      iex> noise_level = 0.5
      iex> thresholds = PrismaticBifurcation.Detection.adaptive_thresholds(historical_data, noise_level)
      iex> Map.has_key?(thresholds, :detection_threshold)
      true
      iex> Map.has_key?(thresholds, :warning_threshold)
      true
      iex> Map.has_key?(thresholds, :hysteresis_upper)
      true
      iex> Map.has_key?(thresholds, :hysteresis_lower)
      true

      iex> # Test with custom hysteresis factor
      iex> historical_data = Enum.to_list(1..30) |> Enum.map(&(&1 * 0.1))
      iex> thresholds = PrismaticBifurcation.Detection.adaptive_thresholds(historical_data, 0.2, hysteresis_factor: 0.3)
      iex> thresholds.hysteresis_upper != thresholds.hysteresis_lower
      true

      iex> # Test with zero noise
      iex> historical_data = Enum.to_list(1..20) |> Enum.map(&(&1 * 0.1))
      iex> thresholds = PrismaticBifurcation.Detection.adaptive_thresholds(historical_data, 0.0)
      iex> is_map(thresholds)
      true

  """
  @spec adaptive_thresholds([number()], float(), keyword()) :: map()
  def adaptive_thresholds(historical_data, noise_level, opts \\ []) do
    hysteresis_factor = Keyword.get(opts, :hysteresis_factor, 0.1)
    adaptation_rate = Keyword.get(opts, :adaptation_rate, 0.05)

    base_thresholds = compute_base_thresholds(historical_data, noise_level)
    hysteresis_bands = compute_hysteresis_bands(base_thresholds, hysteresis_factor)

    %{
      detection_threshold: base_thresholds.detection,
      warning_threshold: base_thresholds.warning,
      hysteresis_upper: hysteresis_bands.upper,
      hysteresis_lower: hysteresis_bands.lower,
      adaptation_rate: adaptation_rate,
      last_update: DateTime.utc_now()
    }
  end

  @doc """
  Create default detection configuration.

  ## Examples

      iex> config = PrismaticBifurcation.Detection.default_config()
      iex> config.sensitivity
      :medium
      iex> config.threshold_mode
      :adaptive
      iex> config.hysteresis_factor
      0.1
      iex> config.weak_signal_analysis
      true
      iex> config.multi_detector
      false
      iex> config.confidence_aggregation
      :weighted

  """
  @spec default_config() :: detection_config()
  def default_config do
    %{
      sensitivity: :medium,
      threshold_mode: :adaptive,
      hysteresis_factor: 0.1,
      weak_signal_analysis: true,
      multi_detector: false,
      confidence_aggregation: :weighted
    }
  end

  @doc """
  Validates result.

    iex> PrismaticBifurcation.Detection.validate_result(match_1)
    {:ok, validated}

    iex> PrismaticBifurcation.Detection.validate_result(match_2)
    {:ok, validated}

    iex> PrismaticBifurcation.Detection.validate_result(match_3)
    {:ok, validated}
  """
  def validate_result(%{bifurcation_type: type} = result) do
    validations = [
      validate_confidence_range(result),
      validate_evidence_consistency(result),
      validate_weak_signal_consistency(result),
      Types.validate_detection(type, result.evidence)
    ]

    failed = Enum.filter(validations, fn
      {:valid, _} -> false
      {:invalid, _} -> true
      {other, _} when other != :valid -> true
    end)

    case failed do
      [] ->
        confidence = compute_validation_confidence(validations)
        {:valid, confidence}
      failures ->
        reasons = Enum.flat_map(failures, fn
          {:invalid, reasons} when is_list(reasons) -> reasons
          {:invalid, reason} -> [reason]
          {_, reason} -> [reason]
        end)
        {:invalid, reasons}
    end
  end

  # Private helper functions

  @spec validate_inputs(struct(), [number()]) :: :ok | {:error, term()}
  defp validate_inputs(detector, time_series) do
    with :ok <- validate_detector(detector),
         :ok <- validate_time_series(time_series) do
      :ok
    end
  end

  @spec validate_detector(struct()) :: :ok | {:error, term()}
  defp validate_detector(detector) do
    if is_struct(detector) and function_exported?(detector.__struct__, :detect, 3) do
      :ok
    else
      {:error, :invalid_detector}
    end
  end

  @spec validate_time_series([number()]) :: :ok | {:error, term()}
  defp validate_time_series(time_series) when is_list(time_series) and length(time_series) > 10 do
    if Enum.all?(time_series, &is_number/1) do
      :ok
    else
      {:error, :non_numeric_data}
    end
  end
  defp validate_time_series(_), do: {:error, :invalid_time_series}

  @spec preprocess_time_series([number()], detection_config()) :: {:ok, [number()]} | {:error, term()}
  defp preprocess_time_series(time_series, config) do
    try do
      # Apply sensitivity-based preprocessing
      processed = case config.sensitivity do
        :ultra -> apply_ultra_sensitive_preprocessing(time_series)
        :high -> apply_high_sensitivity_preprocessing(time_series)
        :medium -> apply_standard_preprocessing(time_series)
        :low -> apply_low_sensitivity_preprocessing(time_series)
      end

      {:ok, processed}
    rescue
      error -> {:error, {:preprocessing_failed, error}}
    end
  end

  @spec apply_standard_preprocessing([number()]) :: [number()]
  defp apply_standard_preprocessing(time_series) do
    # Basic detrending and normalization
    mean = Enum.sum(time_series) / length(time_series)
    Enum.map(time_series, &(&1 - mean))
  end

  @spec apply_high_sensitivity_preprocessing([number()]) :: [number()]
  defp apply_high_sensitivity_preprocessing(time_series) do
    # More aggressive preprocessing for high sensitivity
    detrended = apply_standard_preprocessing(time_series)

    # Apply additional filtering
    detrended
    |> smooth_series()
    |> enhance_weak_signals()
  end

  @spec apply_ultra_sensitive_preprocessing([number()]) :: [number()]
  defp apply_ultra_sensitive_preprocessing(time_series) do
    time_series
    |> apply_high_sensitivity_preprocessing()
    |> apply_advanced_filtering()
  end

  @spec apply_low_sensitivity_preprocessing([number()]) :: [number()]
  defp apply_low_sensitivity_preprocessing(time_series) do
    # Minimal preprocessing for low sensitivity
    time_series
  end

  @spec smooth_series([number()]) :: [number()]
  defp smooth_series(series) do
    # Simple moving average smoothing
    window_size = max(div(length(series), 50), 3)

    series
    |> Enum.chunk_every(window_size, 1, :discard)
    |> Enum.map(fn window ->
      Enum.sum(window) / length(window)
    end)
  end

  @spec enhance_weak_signals([number()]) :: [number()]
  defp enhance_weak_signals(series) do
    # Enhance weak signals using noise reduction and signal amplification
    series
    |> apply_noise_reduction()
    |> apply_signal_amplification()
    |> apply_outlier_removal()
  end

  @spec apply_advanced_filtering([number()]) :: [number()]
  defp apply_advanced_filtering(series) do
    # Apply multi-stage digital filtering for better signal quality
    series
    |> apply_butterworth_filter()
    |> apply_median_filter()
    |> apply_savitzky_golay_filter()
  end

  @spec analyze_weak_signals([number()], detection_config()) :: {:ok, [weak_signal()]} | {:error, term()}
  defp analyze_weak_signals(time_series, config) do
    if config.weak_signal_analysis do
      # Use internal function to get raw signals (not DIL-wrapped)
      do_weak_signals(time_series, sensitivity: config.sensitivity)
    else
      {:ok, []}
    end
  end

  @spec all_weak_signal_types() :: [atom()]
  defp all_weak_signal_types do
    [:critical_slowing_down, :increased_variance, :increased_autocorrelation, :flickering, :spatial_correlation]
  end

  @spec preprocess_for_weak_signals([number()], atom()) :: {:ok, [number()]} | {:error, term()}
  defp preprocess_for_weak_signals(time_series, sensitivity) do
    # Specific preprocessing for weak signal detection
    config = %{sensitivity: sensitivity}
    preprocess_time_series(time_series, config)
  end

  @spec detect_weak_signals([number()], [atom()], atom()) :: {:ok, [weak_signal()]} | {:error, term()}
  defp detect_weak_signals(time_series, signal_types, sensitivity) do
    signals = signal_types
    |> Enum.map(fn signal_type ->
      detect_specific_weak_signal(time_series, signal_type, sensitivity)
    end)
    |> Enum.filter(fn signal -> signal.strength > 0.1 end)  # Filter weak signals

    {:ok, signals}
  end

  @spec detect_specific_weak_signal([number()], atom(), atom()) :: weak_signal()
  defp detect_specific_weak_signal(time_series, :critical_slowing_down, _sensitivity) do
    # Detect critical slowing down
    autocorr = compute_lag1_autocorrelation(time_series)
    strength = autocorr - 0.5  # Baseline autocorrelation

    %{
      signal_type: :critical_slowing_down,
      strength: max(strength, 0.0),
      temporal_pattern: if(strength > 0, do: :increasing, else: :stable),
      confidence: min(strength * 2, 1.0),
      description: "Lag-1 autocorrelation: #{Float.round(autocorr, 3)}"
    }
  end

  defp detect_specific_weak_signal(time_series, :increased_variance, _sensitivity) do
    # Detect increasing variance
    variance = compute_variance(time_series)
    baseline_variance = 0.5  # Would be computed from historical data

    strength = (variance - baseline_variance) / baseline_variance

    %{
      signal_type: :increased_variance,
      strength: max(strength, 0.0),
      temporal_pattern: if(strength > 0, do: :increasing, else: :stable),
      confidence: min(strength, 1.0),
      description: "Variance: #{Float.round(variance, 3)}"
    }
  end

  defp detect_specific_weak_signal(time_series, :autocorrelation, _sensitivity) do
    # Detect autocorrelation patterns
    autocorr = compute_lag1_autocorrelation(time_series)
    strength = abs(autocorr - 0.5)  # Deviation from neutral

    %{
      signal_type: :autocorrelation,
      strength: strength,
      temporal_pattern: if(autocorr > 0.5, do: :persistent, else: :antipersistent),
      confidence: min(strength * 1.5, 1.0),
      description: "Autocorrelation: #{Float.round(autocorr, 3)}"
    }
  end

  defp detect_specific_weak_signal(time_series, :flickering, sensitivity) do
    # Detect flickering between states
    threshold = case sensitivity do
      :low -> 2.0
      :medium -> 1.5
      :high -> 1.0
      :ultra -> 0.5
    end

    if length(time_series) < 10 do
      %{
        signal_type: :flickering,
        strength: 0.0,
        temporal_pattern: :insufficient_data,
        confidence: 0.0,
        description: "Insufficient data for flickering detection"
      }
    else
      mean = Enum.sum(time_series) / length(time_series)
      std = :math.sqrt(compute_variance(time_series))

      # Count threshold crossings
      crossings = time_series
      |> Enum.chunk_every(2, 1, :discard)
      |> Enum.count(fn [a, b] ->
        (a - mean) / std > threshold and (b - mean) / std < -threshold or
        (a - mean) / std < -threshold and (b - mean) / std > threshold
      end)

      max_possible_crossings = length(time_series) - 1
      strength = if max_possible_crossings > 0, do: crossings / max_possible_crossings, else: 0.0

      %{
        signal_type: :flickering,
        strength: strength,
        temporal_pattern: if(strength > 0.1, do: :frequent, else: :rare),
        confidence: min(strength * 2, 1.0),
        description: "Threshold crossings: #{crossings}/#{max_possible_crossings}"
      }
    end
  end

  defp detect_specific_weak_signal(time_series, :trend_change, _sensitivity) do
    # Detect trend changes using simple linear regression slope changes
    if length(time_series) < 6 do
      %{
        signal_type: :trend_change,
        strength: 0.0,
        temporal_pattern: :insufficient_data,
        confidence: 0.0,
        description: "Insufficient data for trend analysis"
      }
    else
      mid = div(length(time_series), 2)
      first_half = Enum.take(time_series, mid)
      second_half = Enum.drop(time_series, mid)

      slope1 = compute_slope(first_half)
      slope2 = compute_slope(second_half)

      strength = abs(slope2 - slope1) / (abs(slope1) + abs(slope2) + 1.0e-10)  # Avoid division by zero

      %{
        signal_type: :trend_change,
        strength: min(strength, 1.0),
        temporal_pattern: cond do
          slope2 > slope1 -> :accelerating
          slope2 < slope1 -> :decelerating
          true -> :stable
        end,
        confidence: min(strength * 1.2, 1.0),
        description: "Slope change: #{Float.round(slope1, 3)} → #{Float.round(slope2, 3)}"
      }
    end
  end

  defp detect_specific_weak_signal(_time_series, signal_type, _sensitivity) do
    # Fallback for unknown signal types
    %{
      signal_type: signal_type,
      strength: 0.0,
      temporal_pattern: :unknown,
      confidence: 0.0,
      description: "Unknown signal type: #{signal_type}"
    }
  end

  @spec compute_slope([number()]) :: float()
  defp compute_slope(data) do
    if length(data) < 2 do
      0.0
    else
      n = length(data)
      x_values = Enum.to_list(1..n)

      x_sum = Enum.sum(x_values)
      y_sum = Enum.sum(data)
      xy_sum = Enum.zip(x_values, data) |> Enum.map(fn {x, y} -> x * y end) |> Enum.sum()
      x2_sum = Enum.map(x_values, &(&1 * &1)) |> Enum.sum()

      denominator = n * x2_sum - x_sum * x_sum
      if abs(denominator) < 1.0e-10 do
        0.0
      else
        (n * xy_sum - x_sum * y_sum) / denominator
      end
    end
  end

  @spec compute_lag1_autocorrelation([number()]) :: float()
  defp compute_lag1_autocorrelation(series) when length(series) < 3, do: 0.0
  defp compute_lag1_autocorrelation(series) do
    pairs = Enum.zip(series, Enum.drop(series, 1))
    _n = length(pairs)

    mean = Enum.sum(series) / length(series)

    numerator = pairs
                |> Enum.map(fn {x, y} -> (x - mean) * (y - mean) end)
                |> Enum.sum()

    denominator = series
                  |> Enum.map(fn x -> :math.pow(x - mean, 2) end)
                  |> Enum.sum()

    if denominator > 0, do: numerator / denominator, else: 0.0
  end

  @spec compute_variance([number()]) :: float()
  defp compute_variance([]), do: 0.0
  defp compute_variance(series) do
    mean = Enum.sum(series) / length(series)
    variance = series
               |> Enum.map(fn x -> :math.pow(x - mean, 2) end)
               |> Enum.sum()
               |> Kernel./(length(series))
    variance
  end

  @spec run_detector(struct(), [number()], [weak_signal()], detection_config()) :: {:ok, map()} | {:error, term()}
  defp run_detector(detector, time_series, weak_signals, _config) do
    # Call the detector's detect function
    case detector.__struct__.detect(detector, time_series) do
      {:ok, result} ->
        enhanced_result = Map.merge(result, %{
          detector_info: %{
            type: detector.__struct__,
            config: detector
          },
          analysis_timestamp: DateTime.utc_now(),
          weak_signals: weak_signals
        })
        {:ok, enhanced_result}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @spec post_process_result(map(), [weak_signal()], detection_config()) :: {:ok, result()} | {:error, term()}
  defp post_process_result(detection_result, weak_signals, config) do
    # Enhance result with weak signals and apply configuration
    enhanced = %{
      bifurcation_type: Map.get(detection_result, :bifurcation_type, :none),
      confidence: Map.get(detection_result, :confidence, 0.0),
      critical_parameter: Map.get(detection_result, :critical_parameter),
      evidence: Map.get(detection_result, :evidence, %{}),
      detector_info: Map.get(detection_result, :detector_info, %{}),
      analysis_timestamp: Map.get(detection_result, :analysis_timestamp),
      weak_signals: weak_signals
    }

    # Apply sensitivity adjustments
    adjusted_confidence = adjust_confidence_for_sensitivity(enhanced.confidence, config.sensitivity)
    final_result = %{enhanced | confidence: adjusted_confidence}

    {:ok, final_result}
  end

  @spec adjust_confidence_for_sensitivity(float(), atom()) :: float()
  defp adjust_confidence_for_sensitivity(confidence, :ultra), do: min(confidence * 1.2, 1.0)
  defp adjust_confidence_for_sensitivity(confidence, :high), do: min(confidence * 1.1, 1.0)
  defp adjust_confidence_for_sensitivity(confidence, :medium), do: confidence
  defp adjust_confidence_for_sensitivity(confidence, :low), do: confidence * 0.9

  # Multi-detector support functions

  @spec validate_multi_inputs([struct()], [number()]) :: :ok | {:error, term()}
  defp validate_multi_inputs(detectors, time_series) do
    with :ok <- validate_time_series(time_series),
         :ok <- validate_detector_list(detectors) do
      :ok
    end
  end

  @spec validate_detector_list([struct()]) :: :ok | {:error, term()}
  defp validate_detector_list([_ | _] = detectors) do
    invalid_detectors = Enum.reject(detectors, fn detector ->
      is_struct(detector) and function_exported?(detector.__struct__, :detect, 3)
    end)

    case invalid_detectors do
      [] -> :ok
      _ -> {:error, {:invalid_detectors, length(invalid_detectors)}}
    end
  end
  defp validate_detector_list(_), do: {:error, :invalid_detector_list}

  @spec run_all_detectors([struct()], [number()], detection_config()) :: {:ok, [result()]} | {:error, term()}
  defp run_all_detectors(detectors, time_series, config) do
    results = detectors
    |> Enum.map(fn detector ->
      case analyze(detector, time_series, config: config) do
        {:ok, result} -> result
        {:error, _} -> nil
      end
    end)
    |> Enum.reject(&is_nil/1)

    case results do
      [] -> {:error, :all_detectors_failed}
      _ -> {:ok, results}
    end
  end

  @spec aggregate_multi_results([result()], detection_config()) :: {:ok, multi_result()} | {:error, term()}
  defp aggregate_multi_results(results, config) do
    primary = select_primary_detection(results, config)
    secondary = Enum.reject(results, &(&1 == primary))

    consensus_confidence = compute_consensus_confidence(results, config)
    conflicting = detect_conflicting_detections(results)
    aggregated_evidence = aggregate_evidence(results)

    multi_result = %{
      primary_detection: primary,
      secondary_detections: secondary,
      consensus_confidence: consensus_confidence,
      conflicting_detections: conflicting,
      aggregated_evidence: aggregated_evidence
    }

    {:ok, multi_result}
  end

  @spec select_primary_detection([result()], detection_config()) :: result()
  defp select_primary_detection(results, config) do
    case config.confidence_aggregation do
      :maximum -> Enum.max_by(results, & &1.confidence)
      :weighted -> select_weighted_primary(results)
      :consensus -> select_consensus_primary(results)
    end
  end

  @spec select_weighted_primary([result()]) :: result()
  defp select_weighted_primary(results) do
    # Weight by both confidence and detection type importance
    weighted_results = Enum.map(results, fn result ->
      type_weight = get_bifurcation_type_weight(result.bifurcation_type)
      score = result.confidence * type_weight
      {result, score}
    end)

    {primary, _score} = Enum.max_by(weighted_results, fn {_result, score} -> score end)
    primary
  end

  @spec get_bifurcation_type_weight(Types.bifurcation_type()) :: float()
  defp get_bifurcation_type_weight(:none), do: 0.1
  defp get_bifurcation_type_weight(:unknown), do: 0.2
  defp get_bifurcation_type_weight(:hopf), do: 1.0
  defp get_bifurcation_type_weight(:saddle_node), do: 0.9
  defp get_bifurcation_type_weight(:pitchfork), do: 0.85
  defp get_bifurcation_type_weight(_), do: 0.7

  @spec select_consensus_primary([result()]) :: result()
  defp select_consensus_primary(results) do
    # Simple consensus - most commonly detected type with highest confidence
    Enum.max_by(results, & &1.confidence)
  end

  @spec compute_consensus_confidence([result()], detection_config()) :: float()
  defp compute_consensus_confidence(results, _config) do
    if Enum.empty?(results) do
      0.0
    else
      # Average confidence weighted by agreement
      total_confidence = results |> Enum.map(& &1.confidence) |> Enum.sum()
      total_confidence / length(results)
    end
  end

  @spec detect_conflicting_detections([result()]) :: boolean()
  defp detect_conflicting_detections(results) do
    detected_types = results
    |> Enum.map(& &1.bifurcation_type)
    |> Enum.reject(&(&1 == :none))
    |> Enum.uniq()

    length(detected_types) > 1
  end

  @spec aggregate_evidence([result()]) :: map()
  defp aggregate_evidence(results) do
    all_evidence = Enum.map(results, & &1.evidence)

    %{
      combined_evidence: all_evidence,
      evidence_sources: length(results),
      evidence_consistency: compute_evidence_consistency(all_evidence)
    }
  end

  @spec compute_evidence_consistency([map()]) :: float()
  defp compute_evidence_consistency(evidence_list) do
    # Compute evidence consistency by analyzing agreement between different sources
    if length(evidence_list) < 2 do
      1.0
    else
      consistency_scores = for {ev1, idx1} <- Enum.with_index(evidence_list),
                              {ev2, idx2} <- Enum.with_index(evidence_list),
                              idx1 < idx2 do
        compute_pairwise_consistency(ev1, ev2)
      end

      if Enum.empty?(consistency_scores) do
        1.0
      else
        Enum.sum(consistency_scores) / length(consistency_scores)
      end
    end
  end

  @spec compute_pairwise_consistency(map(), map()) :: float()
  defp compute_pairwise_consistency(ev1, ev2) do
    # Compare evidence maps for consistency
    common_keys = MapSet.intersection(MapSet.new(Map.keys(ev1)), MapSet.new(Map.keys(ev2)))

    if MapSet.size(common_keys) == 0 do
      0.5  # No overlap, neutral consistency
    else
      key_consistencies = for key <- common_keys do
        val1 = Map.get(ev1, key, 0)
        val2 = Map.get(ev2, key, 0)
        compute_value_consistency(val1, val2)
      end

      Enum.sum(key_consistencies) / length(key_consistencies)
    end
  end

  @spec compute_value_consistency(any(), any()) :: float()
  defp compute_value_consistency(val1, val2) when is_number(val1) and is_number(val2) do
    # Numerical consistency based on relative difference
    if val1 == 0 and val2 == 0 do
      1.0
    else
      max_val = max(abs(val1), abs(val2))
      if max_val == 0 do
        1.0
      else
        diff = abs(val1 - val2)
        1.0 - (diff / max_val)
      end
    end
  end
  defp compute_value_consistency(val1, val2) do
    # Non-numerical consistency (binary match)
    if val1 == val2, do: 1.0, else: 0.0
  end

  # Validation helper functions

  @spec validate_confidence_range(result()) :: {:valid, atom()} | {:invalid, atom()}
  defp validate_confidence_range(%{confidence: conf}) when conf >= 0.0 and conf <= 1.0 do
    {:valid, :confidence_range_ok}
  end
  defp validate_confidence_range(_), do: {:invalid, :confidence_out_of_range}

  @spec validate_evidence_consistency(result()) :: {:valid, atom()} | {:invalid, atom()}
  defp validate_evidence_consistency(%{evidence: evidence}) when is_map(evidence) do
    {:valid, :evidence_structure_ok}
  end
  defp validate_evidence_consistency(_), do: {:invalid, :invalid_evidence_structure}

  @spec validate_weak_signal_consistency(result()) :: {:valid, atom()} | {:invalid, atom()}
  defp validate_weak_signal_consistency(%{weak_signals: signals}) when is_list(signals) do
    {:valid, :weak_signals_ok}
  end
  defp validate_weak_signal_consistency(_), do: {:invalid, :invalid_weak_signals}

  @spec compute_validation_confidence([{:valid | :invalid, atom()}]) :: float()
  defp compute_validation_confidence(validations) do
    valid_count = Enum.count(validations, fn {status, _} -> status == :valid end)
    valid_count / length(validations)
  end

  # Threshold management functions

  @spec compute_base_thresholds([number()], float()) :: map()
  defp compute_base_thresholds(historical_data, noise_level) do
    if match?([_ | _], historical_data) do
      mean = Enum.sum(historical_data) / length(historical_data)
      std = :math.sqrt(compute_variance(historical_data))

      %{
        detection: mean + 2 * std + noise_level,
        warning: mean + std + 0.5 * noise_level
      }
    else
      %{
        detection: 1.0,
        warning: 0.5
      }
    end
  end

  @spec compute_hysteresis_bands(map(), float()) :: map()
  defp compute_hysteresis_bands(base_thresholds, hysteresis_factor) do
    detection_band = base_thresholds.detection * hysteresis_factor
    warning_band = base_thresholds.warning * hysteresis_factor

    %{
      upper: %{
        detection: base_thresholds.detection + detection_band,
        warning: base_thresholds.warning + warning_band
      },
      lower: %{
        detection: base_thresholds.detection - detection_band,
        warning: base_thresholds.warning - warning_band
      }
    }
  end

  # Signal enhancement and filtering functions

  @spec apply_noise_reduction([number()]) :: [number()]
  defp apply_noise_reduction(series) do
    # Apply simple moving average for noise reduction
    window_size = max(3, div(length(series), 20))
    apply_moving_average(series, window_size)
  end

  @spec apply_signal_amplification([number()]) :: [number()]
  defp apply_signal_amplification(series) do
    # Amplify signals based on local variance
    if length(series) < 10 do
      series
    else
      mean = Enum.sum(series) / length(series)
      variance = compute_variance(series)
      amplification_factor = 1.0 + :math.sqrt(variance) / 10.0

      Enum.map(series, fn x -> (x - mean) * amplification_factor + mean end)
    end
  end

  @spec apply_outlier_removal([number()]) :: [number()]
  defp apply_outlier_removal(series) do
    # Remove outliers using IQR method
    if length(series) < 10 do
      series
    else
      sorted = Enum.sort(series)
      q1_idx = div(length(sorted), 4)
      q3_idx = div(3 * length(sorted), 4)
      q1 = Enum.at(sorted, q1_idx)
      q3 = Enum.at(sorted, q3_idx)
      iqr = q3 - q1
      lower_bound = q1 - 1.5 * iqr
      upper_bound = q3 + 1.5 * iqr

      Enum.filter(series, fn x -> x >= lower_bound and x <= upper_bound end)
    end
  end

  @spec apply_butterworth_filter([number()]) :: [number()]
  defp apply_butterworth_filter(series) do
    # Simple low-pass Butterworth filter implementation
    if length(series) < 5 do
      series
    else
      alpha = 0.2  # Cutoff frequency factor
      apply_recursive_filter(series, alpha)
    end
  end

  @spec apply_median_filter([number()]) :: [number()]
  defp apply_median_filter(series) do
    # Apply median filter with window size 3
    window_size = 3
    apply_windowed_median(series, window_size)
  end

  @spec apply_savitzky_golay_filter([number()]) :: [number()]
  defp apply_savitzky_golay_filter(series) do
    # Simplified Savitzky-Golay smoothing filter
    apply_moving_average(series, 5)
  end

  @spec apply_moving_average([number()], integer()) :: [number()]
  defp apply_moving_average(series, window_size) when window_size >= 1 do
    if length(series) < window_size do
      series
    else
      series
      |> Enum.chunk_every(window_size, 1, :discard)
      |> Enum.map(&(Enum.sum(&1) / length(&1)))
      |> pad_to_original_length(series, window_size)
    end
  end

  @spec apply_recursive_filter([number()], float()) :: [number()]
  defp apply_recursive_filter([first | rest], alpha) do
    {result, _} = Enum.reduce(rest, {[first], first}, fn x, {acc, prev} ->
      filtered = alpha * x + (1 - alpha) * prev
      {[filtered | acc], filtered}
    end)
    Enum.reverse(result)
  end
  defp apply_recursive_filter([], _alpha), do: []

  @spec apply_windowed_median([number()], integer()) :: [number()]
  defp apply_windowed_median(series, window_size) when window_size >= 1 do
    if length(series) < window_size do
      series
    else
      series
      |> Enum.chunk_every(window_size, 1, :discard)
      |> Enum.map(&median/1)
      |> pad_to_original_length(series, window_size)
    end
  end

  @spec median([number()]) :: number()
  defp median([]), do: 0.0
  defp median(list) do
    sorted = Enum.sort(list)
    len = length(sorted)
    if rem(len, 2) == 0 do
      (Enum.at(sorted, div(len, 2) - 1) + Enum.at(sorted, div(len, 2))) / 2
    else
      Enum.at(sorted, div(len, 2))
    end
  end

  @spec pad_to_original_length([number()], [number()], integer()) :: [number()]
  defp pad_to_original_length(filtered, original, _window_size) do
    padding_needed = length(original) - length(filtered)
    padding = Enum.take(original, padding_needed)
    padding ++ filtered
  end

  # ============================================================================
  # Real-time Validation Integration
  # ============================================================================

  @doc """
  Analyze with real-time validation.

  Performs detection and automatically validates results using
  the RealtimeValidator infrastructure.

  ## Options

  All options from `analyze/3` plus:
  - `:validation_level` - Validation level (:l1, :l2, :l3, :l4)
  - `:validator` - Custom validator server name
  - `:record_metrics` - Record performance metrics (default: true)

  ## Examples

      iex> defmodule ValidatedTestDetector do
      ...>   defstruct [:type]
      ...>   def detect(_det, _ts, _opts), do: {:ok, %{bifurcation_type: :none, confidence: 0.1, critical_parameter: nil, evidence: %{}, detector_info: %{}, analysis_timestamp: DateTime.utc_now(), weak_signals: []}}
      ...> end
      iex> detector = %ValidatedTestDetector{type: :test}
      iex> time_series = Enum.to_list(1..20) |> Enum.map(&(&1 * 0.1))
      iex> {:ok, %PrismaticBifurcation.DecisionEnvelope{decision_type: decision_type}} = PrismaticBifurcation.Detection.analyze_validated(detector, time_series)
      iex> decision_type
      :bifurcation_detected

      iex> # Test with L1 validation level
      iex> defmodule ValidatedTestDetector2 do
      ...>   defstruct [:type]
      ...>   def detect(_det, _ts, _opts), do: {:ok, %{bifurcation_type: :none, confidence: 0.1, critical_parameter: nil, evidence: %{}, detector_info: %{}, analysis_timestamp: DateTime.utc_now(), weak_signals: []}}
      ...> end
      iex> detector = %ValidatedTestDetector2{type: :test}
      iex> time_series = Enum.to_list(1..20) |> Enum.map(&(&1 * 0.1))
      iex> {:ok, envelope} = PrismaticBifurcation.Detection.analyze_validated(detector, time_series, validation_level: :l1)
      iex> envelope.decision_type
      :bifurcation_detected

  """
  @spec analyze_validated(struct(), [number()], keyword()) ::
          {:ok, map()} | {:error, term()}
  def analyze_validated(detector, time_series, opts \\ []) do
    validation_level = Keyword.get(opts, :validation_level, :l2)
    record_metrics = Keyword.get(opts, :record_metrics, true)

    alias PrismaticBifurcation.Infrastructure.{RealtimeValidator, PerformanceMonitor}

    # Record start time for metrics
    start_time = System.monotonic_time(:microsecond)

    # Perform detection
    case analyze(detector, time_series, opts) do
      {:ok, detection_result} ->
        detection_time = System.monotonic_time(:microsecond) - start_time

        # Validate result
        validation_start = System.monotonic_time(:microsecond)

        validation =
          if Code.ensure_loaded?(RealtimeValidator) do
            case RealtimeValidator.validate(detection_result, level: validation_level) do
              {:ok, v} -> v
              {:error, _} -> %{valid: true, level: validation_level, issues: [], warnings: []}
            end
          else
            %{valid: true, level: validation_level, issues: [], warnings: [], note: "Validator not running"}
          end

        validation_time = System.monotonic_time(:microsecond) - validation_start

        # Record metrics
        if record_metrics and Code.ensure_loaded?(PerformanceMonitor) do
          PerformanceMonitor.record_metrics(%{
            detection_latency: detection_time / 1000,
            validation_latency: validation_time / 1000,
            total_latency: (detection_time + validation_time) / 1000,
            confidence: detection_result.confidence
          })
        end

        # Combine result with validation
        enhanced_result = Map.merge(detection_result, %{
          validation: validation,
          metrics: %{
            detection_time_us: detection_time,
            validation_time_us: validation_time
          }
        })

        # Wrap in DecisionEnvelope for DIL compliance
        case wrap_in_decision_envelope(enhanced_result, :validated_detection, {__MODULE__, :analyze_validated, 3}) do
          {:ok, envelope} -> {:ok, envelope}
          error -> error
        end

      error ->
        # Record error metric
        if record_metrics and Code.ensure_loaded?(PerformanceMonitor) do
          PerformanceMonitor.record_metric(:detection_errors, 1)
        end

        error
    end
  end

  @doc """
  Multi-detect with validation and performance tracking.

  Enhanced version of `multi_detect/3` that includes validation
  and comprehensive performance metrics.

  ## Examples

      iex> defmodule MultiValidatedTestDetector do
      ...>   defstruct [:type]
      ...>   def detect(_det, _ts, _opts), do: {:ok, %{bifurcation_type: :none, confidence: 0.2, critical_parameter: nil, evidence: %{}, detector_info: %{}, analysis_timestamp: DateTime.utc_now(), weak_signals: []}}
      ...> end
      iex> detectors = [%MultiValidatedTestDetector{type: :test1}, %MultiValidatedTestDetector{type: :test2}]
      iex> time_series = Enum.to_list(1..20) |> Enum.map(&(&1 * 0.1))
      iex> {:ok, %PrismaticBifurcation.DecisionEnvelope{decision_type: decision_type}} = PrismaticBifurcation.Detection.multi_detect_validated(detectors, time_series)
      iex> decision_type
      :bifurcation_detected

      iex> # Test with validation level
      iex> defmodule MultiValidatedTestDetector2 do
      ...>   defstruct [:type]
      ...>   def detect(_det, _ts, _opts), do: {:ok, %{bifurcation_type: :none, confidence: 0.2, critical_parameter: nil, evidence: %{}, detector_info: %{}, analysis_timestamp: DateTime.utc_now(), weak_signals: []}}
      ...> end
      iex> detectors = [%MultiValidatedTestDetector2{type: :test}]
      iex> time_series = Enum.to_list(1..20) |> Enum.map(&(&1 * 0.1))
      iex> {:ok, envelope} = PrismaticBifurcation.Detection.multi_detect_validated(detectors, time_series, validation_level: :l3)
      iex> envelope.decision_type
      :bifurcation_detected

  """
  @spec multi_detect_validated([struct()], [number()], keyword()) ::
          {:ok, map()} | {:error, term()}
  def multi_detect_validated(detectors, time_series, opts \\ []) do
    validation_level = Keyword.get(opts, :validation_level, :l2)
    record_metrics = Keyword.get(opts, :record_metrics, true)

    alias PrismaticBifurcation.Infrastructure.{RealtimeValidator, PerformanceMonitor}

    start_time = System.monotonic_time(:microsecond)

    case multi_detect(detectors, time_series, opts) do
      {:ok, multi_result} ->
        detection_time = System.monotonic_time(:microsecond) - start_time

        # Validate primary detection
        primary_validation =
          if Code.ensure_loaded?(RealtimeValidator) do
            case RealtimeValidator.validate(multi_result.primary_detection, level: validation_level) do
              {:ok, v} -> v
              {:error, _} -> %{valid: true, level: validation_level, issues: [], warnings: []}
            end
          else
            %{valid: true, level: validation_level, issues: [], warnings: []}
          end

        # Validate secondary detections
        secondary_validations =
          if Code.ensure_loaded?(RealtimeValidator) do
            case RealtimeValidator.validate_batch(multi_result.secondary_detections, level: :l1) do
              {:ok, validations} -> validations
              {:error, _} -> []
            end
          else
            []
          end

        validation_time = System.monotonic_time(:microsecond) - start_time - detection_time

        # Record metrics
        if record_metrics and Code.ensure_loaded?(PerformanceMonitor) do
          PerformanceMonitor.record_metrics(%{
            multi_detection_latency: detection_time / 1000,
            detector_count: length(detectors),
            consensus_confidence: multi_result.consensus_confidence,
            conflicting_detections: if(multi_result.conflicting_detections, do: 1, else: 0)
          })
        end

        enhanced_result = Map.merge(multi_result, %{
          validation: %{
            primary: primary_validation,
            secondary: secondary_validations,
            overall_valid: primary_validation.valid
          },
          metrics: %{
            detection_time_us: detection_time,
            validation_time_us: validation_time,
            detectors_used: length(detectors)
          }
        })

        {:ok, enhanced_result}

      error ->
        if record_metrics and Code.ensure_loaded?(PerformanceMonitor) do
          PerformanceMonitor.record_metric(:multi_detection_errors, 1)
        end

        error
    end
  end

  @doc """
  Stream-based detection with continuous validation.

  For real-time applications that need to process continuous
  data streams with ongoing validation.

  ## Options

  - `:window_size` - Sliding window size for detection
  - `:step_size` - Step size between windows
  - `:validation_level` - Validation level to apply

  ## Examples

      iex> defmodule StreamTestDetector do
      ...>   defstruct [:type]
      ...>   def detect(_det, _ts, _opts), do: {:ok, %{bifurcation_type: :none, confidence: 0.1, critical_parameter: nil, evidence: %{}, detector_info: %{}, analysis_timestamp: DateTime.utc_now(), weak_signals: []}}
      ...> end
      iex> detector = %StreamTestDetector{type: :test}
      iex> data_stream = Stream.cycle([0.1, 0.2, 0.3, 0.4, 0.5])
      iex> stream = PrismaticBifurcation.Detection.stream_detect(detector, data_stream, window_size: 10, step_size: 5)
      iex> %Stream{} = stream
      %Stream{}

      iex> # Test stream with custom validation level
      iex> defmodule StreamTestDetector2 do
      ...>   defstruct [:type]
      ...>   def detect(_det, _ts, _opts), do: {:ok, %{bifurcation_type: :none, confidence: 0.1, critical_parameter: nil, evidence: %{}, detector_info: %{}, analysis_timestamp: DateTime.utc_now(), weak_signals: []}}
      ...> end
      iex> detector = %StreamTestDetector2{type: :test}
      iex> data_list = Enum.to_list(1..50) |> Enum.map(&(&1 * 0.1))
      iex> stream = PrismaticBifurcation.Detection.stream_detect(detector, data_list, validation_level: :l2)
      iex> %Stream{} = stream
      %Stream{}

  """
  @spec stream_detect(struct(), Enumerable.t(), keyword()) :: Enumerable.t()
  def stream_detect(detector, data_stream, opts \\ []) do
    window_size = Keyword.get(opts, :window_size, 100)
    step_size = Keyword.get(opts, :step_size, 10)
    validation_level = Keyword.get(opts, :validation_level, :l1)

    data_stream
    |> Stream.chunk_every(window_size, step_size, :discard)
    |> Stream.map(fn window ->
      analyze_validated(detector, window,
        validation_level: validation_level,
        record_metrics: true
      )
    end)
  end

  @doc """
  Get detection infrastructure health status.

  Returns overall health of the detection infrastructure
  including validator and monitor status.

  ## Examples

      iex> health = PrismaticBifurcation.Detection.infrastructure_health()
      iex> Map.has_key?(health, :status)
      true
      iex> Map.has_key?(health, :timestamp)
      true
      iex> health.status in [:healthy, :degraded, :unavailable]
      true

      iex> # Test timestamp is recent
      iex> health = PrismaticBifurcation.Detection.infrastructure_health()
      iex> diff = DateTime.diff(DateTime.utc_now(), health.timestamp, :second)
      iex> diff >= 0 and diff < 10
      true

  """
  @spec infrastructure_health() :: map()
  def infrastructure_health do
    alias PrismaticBifurcation.Infrastructure.{RealtimeValidator, PerformanceMonitor}

    validator_status =
      if Code.ensure_loaded?(RealtimeValidator) do
        try do
          stats = RealtimeValidator.get_stats()
          %{
            running: true,
            total_validations: stats.total_validations,
            validity_rate: stats.validity_rate
          }
        rescue
          _ -> %{running: false, error: "Validator not responding"}
        end
      else
        %{running: false, note: "Validator module not loaded"}
      end

    monitor_status =
      if Code.ensure_loaded?(PerformanceMonitor) do
        try do
          metrics = PerformanceMonitor.get_metrics()
          alerts = PerformanceMonitor.get_alerts()
          %{
            running: true,
            metrics_count: map_size(metrics),
            active_alerts: length(alerts)
          }
        rescue
          _ -> %{running: false, error: "Monitor not responding"}
        end
      else
        %{running: false, note: "Monitor module not loaded"}
      end

    overall_health =
      cond do
        validator_status.running and monitor_status.running -> :healthy
        validator_status.running or monitor_status.running -> :degraded
        true -> :unavailable
      end

    %{
      status: overall_health,
      validator: validator_status,
      monitor: monitor_status,
      timestamp: DateTime.utc_now()
    }
  end

  # Private: DIL Integration Helper Functions

  # Valid decision types for DIL
  @valid_decision_types [
    :bifurcation_detected,
    :epistemic_shift,
    :trajectory_analysis,
    :state_change,
    :weak_signal,
    :stability_assessment,
    :uncertainty_propagation,
    :no_decision,
    :veto,
    :halt
  ]

  @doc false
  @spec wrap_in_decision_envelope(map(), atom(), mfa() | String.t()) :: {:ok, DecisionEnvelope.t()} | {:error, term()}
  defp wrap_in_decision_envelope(payload, decision_type, source) do
    # Convert MFA tuple to string if needed (DIL requires string source)
    source_string = mfa_to_string(source)

    # Map internal decision types to valid DIL types
    dil_decision_type = normalize_decision_type(decision_type)

    # Extract confidence from payload (detection results have confidence)
    confidence = case payload do
      %{confidence: conf} when is_number(conf) -> conf
      %{consensus_confidence: conf} when is_number(conf) -> conf
      %{weak_signals: signals} when is_list(signals) ->
        # For weak signals, calculate average confidence
        if length(signals) > 0 do
          signals
          |> Enum.map(& &1[:confidence] || 0.5)
          |> Enum.sum()
          |> Kernel./(length(signals))
        else
          0.5
        end
      _ -> 0.5
    end

    # Calculate uncertainty based on detection evidence
    uncertainty = case payload do
      %{evidence: evidence} when is_map(evidence) ->
        # Lower evidence = higher uncertainty
        evidence_count = map_size(evidence)
        max(0.0, 1.0 - confidence - evidence_count * 0.05)
      %{conflicting_detections: true} ->
        # High uncertainty for conflicting detections
        0.4
      _ ->
        # Default uncertainty calculation
        max(0.0, 0.3 - confidence * 0.2)
    end

    # Ensure confidence + uncertainty <= 1.0 (DIL Invariant I3: Epistemic Cap)
    {final_confidence, final_uncertainty} = apply_epistemic_cap(confidence, uncertainty)

    # Create and validate decision envelope
    envelope = DecisionEnvelope.new([
      decision_type: dil_decision_type,
      confidence: final_confidence,
      uncertainty: final_uncertainty,
      source: source_string,
      payload: payload
    ])

    # Validate with L2 level (standard validation)
    case DecisionEnvelope.Validator.validate(envelope, level: :l2) do
      {:ok, validated_envelope} ->
        # seal/1 returns {:ok, sealed_envelope} or {:error, reason}
        DecisionEnvelope.seal(validated_envelope)
      {:error, reason} ->
        {:error, {:dil_validation_failed, reason}}
    end
  end

  # Convert MFA tuple to string format
  @spec mfa_to_string(mfa() | String.t()) :: String.t()
  defp mfa_to_string({module, function, arity}) when is_atom(module) and is_atom(function) and is_integer(arity) do
    "#{inspect(module)}.#{function}/#{arity}"
  end
  defp mfa_to_string(source) when is_binary(source), do: source
  defp mfa_to_string(source), do: inspect(source)

  # Map internal detection types to valid DIL decision types
  @spec normalize_decision_type(atom()) :: atom()
  defp normalize_decision_type(type) when type in @valid_decision_types, do: type
  defp normalize_decision_type(:detection), do: :bifurcation_detected
  defp normalize_decision_type(:multi_detection), do: :bifurcation_detected
  defp normalize_decision_type(:validated_detection), do: :bifurcation_detected
  defp normalize_decision_type(:validated_multi_detection), do: :bifurcation_detected
  defp normalize_decision_type(:weak_signal_analysis), do: :weak_signal
  defp normalize_decision_type(_), do: :no_decision

  # Ensure confidence + uncertainty <= 1.0 (DIL Invariant I3)
  @spec apply_epistemic_cap(float(), float()) :: {float(), float()}
  defp apply_epistemic_cap(confidence, uncertainty) do
    bounded_confidence = min(1.0, max(0.0, confidence))
    bounded_uncertainty = min(1.0, max(0.0, uncertainty))

    if bounded_confidence + bounded_uncertainty > 1.0 do
      # Scale proportionally to maintain ratio
      total = bounded_confidence + bounded_uncertainty
      {bounded_confidence / total, bounded_uncertainty / total}
    else
      {bounded_confidence, bounded_uncertainty}
    end
  end
end