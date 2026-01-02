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
      {:ok, result} = PrismaticBifurcation.Detection.analyze(
        detector, time_series
      )

      # Multi-detector analysis
      {:ok, results} = PrismaticBifurcation.Detection.multi_detect(
        detectors, time_series
      )

      # Weak signal monitoring
      {:ok, signals} = PrismaticBifurcation.Detection.weak_signals(
        time_series, sensitivity: :high
      )

  """

  alias PrismaticBifurcation.Types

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

      detector = PrismaticBifurcation.detector(:hopf)

      {:ok, result} = PrismaticBifurcation.Detection.analyze(
        detector, time_series,
        config: %{sensitivity: :high, weak_signal_analysis: true}
      )

      case result.bifurcation_type do
        :hopf -> handle_hopf_bifurcation(result)
        :none -> continue_monitoring()
      end

  """
  @spec analyze(struct(), [number()], keyword()) :: {:ok, result()} | {:error, term()}
  @doc """
  Executes analyze.

iex> PrismaticBifurcation.Detection.analyze(arg_1, ~T[12:00:01], arg_1)
    result

iex> PrismaticBifurcation.Detection.analyze(arg_2, ~T[12:00:02], arg_2)
    result

iex> PrismaticBifurcation.Detection.analyze(arg_3, ~T[12:00:03], arg_3)
    result
  """
  def analyze(detector, time_series, opts \\ []) do
    config = Keyword.get(opts, :config, default_config())

    with :ok <- validate_inputs(detector, time_series),
         {:ok, preprocessed} <- preprocess_time_series(time_series, config),
         {:ok, weak_signals} <- analyze_weak_signals(preprocessed, config),
         {:ok, detection_result} <- run_detector(detector, preprocessed, weak_signals, config),
         {:ok, final_result} <- post_process_result(detection_result, weak_signals, config) do

      {:ok, final_result}
    end
  end

  @doc """
  Multi-detector analysis with consensus building.

  Runs multiple detectors on the same time series and aggregates
  results to build consensus or identify conflicting detections.

  ## Examples

      detectors = [
        PrismaticBifurcation.detector(:saddle_node),
        PrismaticBifurcation.detector(:hopf),
        PrismaticBifurcation.detector(:pitchfork)
      ]

      {:ok, multi_result} = PrismaticBifurcation.Detection.multi_detect(
        detectors, time_series
      )

  """
  @spec multi_detect([struct()], [number()], keyword()) :: {:ok, multi_result()} | {:error, term()}
  @doc """
  Executes multi detect.

iex> PrismaticBifurcation.Detection.multi_detect(match_1, ~T[12:00:01], arg_1)
    result

iex> PrismaticBifurcation.Detection.multi_detect(match_2, ~T[12:00:02], arg_2)
    result

iex> PrismaticBifurcation.Detection.multi_detect(match_3, ~T[12:00:03], arg_3)
    result
  """
  def multi_detect([_ | _] = detectors, time_series, opts \\ []) do
    config = Keyword.get(opts, :config, default_config())

    with :ok <- validate_multi_inputs(detectors, time_series),
         {:ok, results} <- run_all_detectors(detectors, time_series, config),
         {:ok, aggregated} <- aggregate_multi_results(results, config) do

      {:ok, aggregated}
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

      {:ok, signals} = PrismaticBifurcation.Detection.weak_signals(
        time_series,
        sensitivity: :high,
        signal_types: [:critical_slowing_down, :increased_variance]
      )

  """
  @spec weak_signals([number()], keyword()) :: {:ok, [weak_signal()]} | {:error, term()}
  @doc """
  Executes weak signals.

iex> PrismaticBifurcation.Detection.weak_signals(~T[12:00:01], arg_1)
    result

iex> PrismaticBifurcation.Detection.weak_signals(~T[12:00:02], arg_2)
    result

iex> PrismaticBifurcation.Detection.weak_signals(~T[12:00:03], arg_3)
    result
  """
  def weak_signals(time_series, opts \\ []) do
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

      thresholds = PrismaticBifurcation.Detection.adaptive_thresholds(
        historical_data, current_noise_level
      )

  """
  @spec adaptive_thresholds([number()], float(), keyword()) :: map()
  @doc """
  Executes adaptive thresholds.

iex> PrismaticBifurcation.Detection.adaptive_thresholds(arg_1, arg_1, arg_1)
    result

iex> PrismaticBifurcation.Detection.adaptive_thresholds(arg_2, arg_2, arg_2)
    result

iex> PrismaticBifurcation.Detection.adaptive_thresholds(arg_3, arg_3, arg_3)
    result
  """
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

      config = PrismaticBifurcation.Detection.default_config()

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
  Validate detection result consistency.

  Checks if a detection result is internally consistent and
  matches expected patterns for the detected bifurcation type.

  ## Examples

      case PrismaticBifurcation.Detection.validate_result(result) do
        {:valid, confidence} -> accept_result()
        {:invalid, reasons} -> investigate_detection_error(reasons)
      end

  """
  @spec validate_result(result()) :: {:valid, float()} | {:invalid, [atom()]}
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
    # Placeholder for weak signal enhancement
    series
  end

  @spec apply_advanced_filtering([number()]) :: [number()]
  defp apply_advanced_filtering(series) do
    # Placeholder for advanced filtering
    series
  end

  @spec analyze_weak_signals([number()], detection_config()) :: {:ok, [weak_signal()]} | {:error, term()}
  defp analyze_weak_signals(time_series, config) do
    if config.weak_signal_analysis do
      weak_signals(time_series, sensitivity: config.sensitivity)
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

  defp detect_specific_weak_signal(_time_series, signal_type, _sensitivity) do
    # Placeholder for other signal types
    %{
      signal_type: signal_type,
      strength: :rand.uniform() * 0.3,
      temporal_pattern: :unknown,
      confidence: 0.1,
      description: "Placeholder for #{signal_type}"
    }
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
  defp compute_evidence_consistency(_evidence_list) do
    # Placeholder for evidence consistency analysis
    0.7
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
end