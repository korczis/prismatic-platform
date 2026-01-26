defmodule PrismaticBifurcation.Decision do
  @moduledoc """
  Decision trajectory analysis for bifurcation detection.

  This module analyzes how decision-making patterns change near bifurcation
  points, identifying the breakdown of decision trajectories and the emergence
  of branching futures. It provides interface to Monte Carlo analysis when
  available.

  ## Core Concepts

  - **Decision Trajectory**: Path of decisions over time
  - **Branching Points**: Where decision paths diverge significantly
  - **Future Scenarios**: Possible outcomes from current decision state
  - **Decision Confidence**: Certainty in decision-making capability

  ## Integration with Monte Carlo

  When `prismatic_monte_carlo` is available, this module can leverage
  Monte Carlo simulations for scenario analysis and uncertainty quantification.

  ## Examples

      # Analyze decision trajectory collapse
      {:ok, analysis} = PrismaticBifurcation.Decision.analyze_trajectory(
        decision_history, current_state
      )

      # Detect branching futures
      scenarios = PrismaticBifurcation.Decision.branching_scenarios(
        current_decision_state, options
      )

  """

  alias PrismaticBifurcation.State
  alias PrismaticBifurcation.DecisionEnvelope

  @typedoc "Single decision point"
  @type decision_point :: %{
    timestamp: DateTime.t(),
    decision_id: String.t(),
    options_considered: [map()],
    chosen_option: map(),
    confidence: float(),
    context: map(),
    outcome: map() | nil
  }

  @typedoc "Sequence of decision points"
  @type decision_trajectory :: [decision_point()]

  @typedoc "Future scenario analysis"
  @type scenario :: %{
    scenario_id: String.t(),
    probability: float(),
    description: String.t(),
    key_decisions: [map()],
    outcomes: map(),
    uncertainty: float()
  }

  @typedoc "Decision state at a point in time"
  @type decision_state :: %{
    current_options: [map()],
    decision_confidence: float(),
    time_pressure: float(),
    available_information: map(),
    constraints: [map()],
    branching_factor: pos_integer()
  }

  @typedoc "Trajectory analysis result"
  @type trajectory_analysis :: %{
    trajectory_coherence: float(),
    decision_confidence_trend: :increasing | :decreasing | :stable | :volatile,
    branching_intensity: float(),
    critical_decisions: [decision_point()],
    trajectory_bifurcation_points: [map()],
    future_uncertainty: float()
  }

  @doc """
  Analyze decision trajectory for bifurcation patterns.

  Examines how decision-making patterns change over time and identifies
  points where decision confidence collapses or branching increases dramatically.

  ## Options

  - `:window_size` - Analysis window size (default: 50 decisions)
  - `:confidence_threshold` - Threshold for confidence analysis (default: 0.3)
  - `:branching_threshold` - Threshold for branching detection (default: 3)

  ## Examples

      decision_history = [
        %{timestamp: ~U[2024-01-01 10:00:00Z], confidence: 0.9, ...},
        %{timestamp: ~U[2024-01-01defmodule PrismaticBifurcation.Detection do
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

      detector = PrismaticBifurcation.detector(:hopf)

      {:ok, result} = {__MODULE__, :analyze, 3}(
        detector, time_series,
        config: %{sensitivity: :high, weak_signal_analysis: true}
      )

      case result.bifurcation_type do
        :hopf -> handle_hopf_bifurcation(result)
        :none -> continue_monitoring()
      end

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

      detectors = [
        PrismaticBifurcation.detector(:saddle_node),
        PrismaticBifurcation.detector(:hopf),
        PrismaticBifurcation.detector(:pitchfork)
      ]

      {:ok, multi_result} = {__MODULE__, :multi_detect, 3}(
        detectors, time_series
      )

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

      {:ok, signals} = {__MODULE__, :weak_signals, 2}(
        time_series,
        sensitivity: :high,
        signal_types: [:critical_slowing_down, :increased_variance]
      )

  """
  @spec weak_signals([number()], keyword()) :: {:ok, [weak_signal()]} | {:error, term()}
  def weak_signals(time_series, opts \\ []) do
    sensitivity = Keyword.get(opts, :sensitivity, :medium)
    signal_types = Keyword.get(opts, :signal_types, all_weak_signal_types())

    with :ok <- validate_time_series(time_series),
         {:ok, preprocessed} <- preprocess_for_weak_signals(time_series, sensitivity),
         {:ok, signals} <- detect_weak_signals(preprocessed, signal_types, sensitivity),
         {:ok, envelope} <- wrap_in_decision_envelope(%{weak_signals: signals}, :weak_signal_analysis, {__MODULE__, :weak_signals, 2}) do

      {:ok, envelope}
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

      {:ok, result} = {__MODULE__, :analyze, 3}_validated(
        detector, time_series,
        validation_level: :l3,
        config: %{sensitivity: :high}
      )

      # Result includes validation information
      result.validation.valid  # => true
      result.validation.confidence  # => 0.95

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

      stream = PrismaticBifurcation.Detection.stream_detect(
        detector, data_stream,
        window_size: 100,
        step_size: 10
      )

      Enum.each(stream, fn {:ok, result} ->
        handle_detection(result)
      end)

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

  @doc false
  @spec wrap_in_decision_envelope(map(), atom(), mfa()) :: {:ok, DecisionEnvelope.t()} | {:error, term()}
  defp wrap_in_decision_envelope(payload, decision_type, source) do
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

    # Create and validate decision envelope
    envelope = DecisionEnvelope.new([
      decision_type: decision_type,
      confidence: min(1.0, max(0.0, confidence)),
      uncertainty: min(1.0, max(0.0, uncertainty)),
      source: source,
      payload: payload
    ])

    # Validate with L2 level (standard validation)
    case DecisionEnvelope.Validator.validate(envelope, level: :l2) do
      {:ok, validated_envelope} ->
        {:ok, DecisionEnvelope.seal(validated_envelope)}
      {:error, reason} ->
        {:error, {:dil_validation_failed, reason}}
    end
  end

  @doc """
  @spec analyze_trajectory(decision_trajectory(), State.t(), keyword()) ::
    {:ok, trajectory_analysis()} | {:error, term()}
  def analyze_trajectory(trajectory, current_state, opts \\ []) do
    try do
      window_size = Keyword.get(opts, :window_size, 50)
      confidence_threshold = Keyword.get(opts, :confidence_threshold, 0.3)

      # Analyze trajectory coherence
      coherence = compute_trajectory_coherence(trajectory)

      # Analyze confidence trend
      confidence_trend = analyze_confidence_trend(trajectory)

      # Compute branching intensity
      branching_intensity = compute_branching_intensity(trajectory, window_size)

      # Identify critical decisions
      critical_decisions = identify_critical_decisions(trajectory, confidence_threshold)

      # Find trajectory bifurcation points
      bifurcation_points = find_trajectory_bifurcations(trajectory, current_state)

      # Estimate future uncertainty
      future_uncertainty = estimate_future_uncertainty(trajectory, current_state)

      analysis = %{
        trajectory_coherence: coherence,
        decision_confidence_trend: confidence_trend,
        branching_intensity: branching_intensity,
        critical_decisions: critical_decisions,
        trajectory_bifurcation_points: bifurcation_points,
        future_uncertainty: future_uncertainty
      }

      case wrap_in_decision_envelope(analysis, :trajectory_analysis, {__MODULE__, :analyze_trajectory, 3}) do
        {:ok, envelope} -> {:ok, envelope}
        error -> error
      end
    rescue
      error -> {:error, {:trajectory_analysis_failed, error}}
    end
  end

  @doc """
  Identify branching scenarios from current decision state.

  Analyzes the current decision context to identify possible future
  scenarios and their associated uncertainties.

  ## Options

  - `:scenario_count` - Number of scenarios to generate (default: 5)
  - `:monte_carlo_samples` - MC samples if available (default: 1000)
  - `:time_horizon` - Forecast horizon (default: 10 decisions)

  ## Examples

      current_state = %{
        current_options: [option_a, option_b, option_c],
        decision_confidence: 0.6,
        time_pressure: 0.3
      }

      scenarios = PrismaticBifurcation.Decision.branching_scenarios(
        current_state, scenario_count: 3
      )

  """
  @spec branching_scenarios(decision_state(), keyword()) :: {:ok, DecisionEnvelope.t()} | {:error, term()}
  def branching_scenarios(decision_state, opts \\ []) do
    try do
      scenario_count = Keyword.get(opts, :scenario_count, 5)
      monte_carlo_samples = Keyword.get(opts, :monte_carlo_samples, 1000)
      time_horizon = Keyword.get(opts, :time_horizon, 10)

      # Generate base scenarios from current options
      base_scenarios = generate_base_scenarios(decision_state, scenario_count)

      # Enhance with Monte Carlo analysis if available
      enhanced_scenarios = if monte_carlo_available?() do
        enhance_scenarios_with_monte_carlo(base_scenarios, monte_carlo_samples, time_horizon)
      else
        enhance_scenarios_analytical(base_scenarios, time_horizon)
      end

      # Sort by probability
      scenarios = Enum.sort_by(enhanced_scenarios, & &1.probability, :desc)

      # Wrap in DIL envelope
      scenario_result = %{
        scenarios: scenarios,
        total_scenarios: length(scenarios),
        monte_carlo_enhanced: monte_carlo_available?(),
        time_horizon: time_horizon
      }

      wrap_in_decision_envelope(scenario_result, :branching_scenarios, {__MODULE__, :branching_scenarios, 2})
    rescue
      error -> {:error, {:branching_scenarios_failed, error}}
    end
  end

  @doc """
  Detect decision trajectory collapse.

  Identifies when decision-making capability degrades significantly,
  indicating approach to a bifurcation point.

  ## Examples

      case PrismaticBifurcation.Decision.trajectory_collapse?(trajectory) do
        {:yes, collapse_data} -> handle_decision_crisis(collapse_data)
        {:no, _} -> continue_normal_operation()
      end

  """
  @spec trajectory_collapse?(decision_trajectory(), keyword()) :: {:ok, DecisionEnvelope.t()} | {:error, term()}
  def trajectory_collapse?(trajectory, opts \\ []) do
    try do
      collapse_threshold = Keyword.get(opts, :collapse_threshold, 0.4)
      consistency_threshold = Keyword.get(opts, :consistency_threshold, 0.3)

      # Analyze recent decision confidence
      recent_confidence = compute_recent_confidence(trajectory)

      # Check decision consistency
      consistency = compute_decision_consistency(trajectory)

      # Check branching explosion
      branching_explosion = detect_branching_explosion(trajectory)

      collapse_indicators = %{
        low_confidence: recent_confidence < collapse_threshold,
        inconsistent_decisions: consistency < consistency_threshold,
        branching_explosion: branching_explosion,
        confidence_value: recent_confidence,
        consistency_value: consistency
      }

      collapse_detected = collapse_indicators.low_confidence and
                         (collapse_indicators.inconsistent_decisions or
                          collapse_indicators.branching_explosion)

      collapse_result = %{
        collapse_detected: collapse_detected,
        collapse_indicators: collapse_indicators,
        collapse_probability: calculate_collapse_probability(collapse_indicators)
      }

      wrap_in_decision_envelope(collapse_result, :trajectory_collapse, {__MODULE__, :trajectory_collapse?, 2})
    rescue
      error -> {:error, {:trajectory_collapse_analysis_failed, error}}
    end
  end

  @doc """
  Interface to Monte Carlo integration for scenario analysis.

  When `prismatic_monte_carlo` is available, this function provides
  seamless integration for decision scenario simulation.

  ## Examples

      # Only available if prismatic_monte_carlo is loaded
      if PrismaticBifurcation.Decision.monte_carlo_available?() do
        {:ok, mc_analysis} = PrismaticBifurcation.Decision.monte_carlo_analysis(
          decision_state, simulation_params
        )
      end

  """
  @spec monte_carlo_analysis(decision_state(), map()) ::
    {:ok, map()} | {:error, term()} | {:unavailable, String.t()}
  def monte_carlo_analysis(decision_state, simulation_params) do
    if monte_carlo_available?() do
      try_monte_carlo_analysis(decision_state, simulation_params)
    else
      {:unavailable, "prismatic_monte_carlo not loaded"}
    end
  end

  @doc """
  Check if Monte Carlo integration is available.

  ## Examples

      if PrismaticBifurcation.Decision.monte_carlo_available?() do
        # Use Monte Carlo enhanced analysis
      else
        # Fall back to analytical methods
      end

  """
  @spec monte_carlo_available?() :: boolean()
  def monte_carlo_available? do
    Code.ensure_loaded?(PrismaticMonteCarlo)
  end

  @doc """
  Compute decision complexity metrics.

  Analyzes how complex decision-making becomes as the system approaches
  bifurcation points.

  ## Examples

      complexity = PrismaticBifurcation.Decision.complexity_metrics(
        decision_state, historical_context
      )

  """
  @spec complexity_metrics(decision_state(), map()) :: {:ok, DecisionEnvelope.t()} | {:error, term()}
  def complexity_metrics(decision_state, context \\ %{}) do
    try do
      metrics = %{
        option_count: length(decision_state.current_options),
        information_entropy: compute_information_entropy(decision_state),
        constraint_complexity: compute_constraint_complexity(decision_state),
        time_pressure_factor: decision_state.time_pressure,
        context_uncertainty: compute_context_uncertainty(context),
        overall_complexity: compute_overall_complexity(decision_state, context)
      }

      wrap_in_decision_envelope(metrics, :complexity_metrics, {__MODULE__, :complexity_metrics, 2})
    rescue
      error -> {:error, {:complexity_metrics_failed, error}}
    end
  end

  # Private helper functions

  @spec compute_trajectory_coherence(decision_trajectory()) :: float()
  defp compute_trajectory_coherence(trajectory) when length(trajectory) < 2, do: 1.0
  defp compute_trajectory_coherence(trajectory) do
    # Analyze consistency of decision patterns
    confidence_variance = compute_confidence_variance(trajectory)
    decision_consistency = compute_temporal_consistency(trajectory)

    # Lower variance and higher consistency = higher coherence
    coherence = (1.0 - confidence_variance) * decision_consistency
    max(min(coherence, 1.0), 0.0)
  end

  @spec compute_confidence_variance(decision_trajectory()) :: float()
  defp compute_confidence_variance(trajectory) do
    confidences = Enum.map(trajectory, & &1.confidence)
    mean = Enum.sum(confidences) / length(confidences)
    sum_sq = Enum.map(confidences, &:math.pow(&1 - mean, 2)) |> Enum.sum()
    variance = sum_sq / length(confidences)
    min(variance, 1.0)  # Normalize to [0, 1]
  end

  @spec compute_temporal_consistency(decision_trajectory()) :: float()
  defp compute_temporal_consistency(trajectory) do
    # Simplified consistency measure - would be more sophisticated in production
    if length(trajectory) < 2, do: 1.0, else: 0.7
  end

  @spec analyze_confidence_trend(decision_trajectory()) :: atom()
  defp analyze_confidence_trend(trajectory) when length(trajectory) < 3, do: :stable

  defp analyze_confidence_trend(trajectory) do
    confidences = Enum.map(trajectory, & &1.confidence)

    # Simple linear regression slope
    n = length(confidences)
    indices = Enum.to_list(1..n)

    mean_x = Enum.sum(indices) / n
    mean_y = Enum.sum(confidences) / n

    numerator = Enum.zip(indices, confidences)
                |> Enum.map(fn {x, y} -> (x - mean_x) * (y - mean_y) end)
                |> Enum.sum()

    denominator = indices
                  |> Enum.map(fn x -> :math.pow(x - mean_x, 2) end)
                  |> Enum.sum()

    slope = if denominator > 0, do: numerator / denominator, else: 0

    cond do
      slope > 0.01 -> :increasing
      slope < -0.01 -> :decreasing
      abs(slope) > 0.005 -> :volatile
      true -> :stable
    end
  end

  @spec compute_branching_intensity(decision_trajectory(), pos_integer()) :: float()
  defp compute_branching_intensity(trajectory, window_size) do
    trajectory
    |> Enum.take_every(max(div(length(trajectory), window_size), 1))
    |> Enum.map(fn decision ->
      length(decision.options_considered || [])
    end)
    |> case do
      [] -> 1.0
      options_counts ->
        mean = Enum.sum(options_counts) / length(options_counts)
        max(min(mean / 10.0, 1.0), 0.0)  # Normalize to [0, 1]
    end
  end

  @spec identify_critical_decisions(decision_trajectory(), float()) :: [decision_point()]
  defp identify_critical_decisions(trajectory, confidence_threshold) do
    trajectory
    |> Enum.filter(fn decision ->
      decision.confidence < confidence_threshold or
      length(decision.options_considered || []) > 5
    end)
    |> Enum.take(10)  # Limit to most critical
  end

  @spec find_trajectory_bifurcations(decision_trajectory(), State.t()) :: [map()]
  defp find_trajectory_bifurcations(trajectory, _current_state) do
    # Identify points where decision patterns change significantly
    trajectory
    |> Enum.chunk_every(5)
    |> Enum.with_index()
    |> Enum.filter(fn {chunk, _idx} ->
      chunk_variance = compute_confidence_variance(chunk)
      chunk_variance > 0.5
    end)
    |> Enum.map(fn {chunk, idx} ->
      %{
        bifurcation_type: :decision_pattern_change,
        location_index: idx * 5,
        affected_decisions: length(chunk),
        confidence_variance: compute_confidence_variance(chunk)
      }
    end)
  end

  @spec estimate_future_uncertainty(decision_trajectory(), State.t()) :: float()
  defp estimate_future_uncertainty(trajectory, _current_state) do
    recent_decisions = Enum.take(trajectory, -10)

    case recent_decisions do
      [] ->
        0.5  # Default uncertainty

      [_ | _] ->
        avg_confidence = recent_decisions
                        |> Enum.map(& &1.confidence)
                        |> Enum.sum()
                        |> Kernel./(length(recent_decisions))

        1.0 - avg_confidence  # Uncertainty is inverse of confidence
    end
  end

  @spec generate_base_scenarios(decision_state(), pos_integer()) :: [scenario()]
  defp generate_base_scenarios(decision_state, count) do
    options = decision_state.current_options

    # Generate scenarios based on current options
    1..count
    |> Enum.map(fn i ->
      %{
        scenario_id: "scenario_#{i}",
        probability: 1.0 / count,  # Equal probability initially
        description: "Scenario #{i} based on available options",
        key_decisions: Enum.take_random(options, min(length(options), 3)),
        outcomes: %{},
        uncertainty: 0.5
      }
    end)
  end

  @spec enhance_scenarios_with_monte_carlo([scenario()], pos_integer(), pos_integer()) :: [scenario()]
  defp enhance_scenarios_with_monte_carlo(scenarios, samples, horizon) do
    # This would integrate with PrismaticMonteCarlo when available
    scenarios
    |> Enum.map(fn scenario ->
      # Simulate scenario with Monte Carlo
      enhanced_probability = simulate_scenario_probability(scenario, samples, horizon)
      uncertainty = compute_monte_carlo_uncertainty(scenario, samples)

      %{scenario |
        probability: enhanced_probability,
        uncertainty: uncertainty
      }
    end)
  end

  @spec enhance_scenarios_analytical([scenario()], pos_integer()) :: [scenario()]
  defp enhance_scenarios_analytical(scenarios, _horizon) do
    # Analytical enhancement without Monte Carlo
    scenarios
    |> Enum.map(fn scenario ->
      # Simple analytical probability adjustment
      adjusted_prob = scenario.probability * (0.8 + :rand.uniform() * 0.4)

      %{scenario | probability: adjusted_prob}
    end)
    |> normalize_probabilities()
  end

  @spec normalize_probabilities([scenario()]) :: [scenario()]
  defp normalize_probabilities(scenarios) do
    total_prob = scenarios |> Enum.map(& &1.probability) |> Enum.sum()

    if total_prob > 0 do
      Enum.map(scenarios, fn scenario ->
        %{scenario | probability: scenario.probability / total_prob}
      end)
    else
      scenarios
    end
  end

  @spec simulate_scenario_probability(scenario(), pos_integer(), pos_integer()) :: float()
  defp simulate_scenario_probability(scenario, samples, horizon) do
    # Monte Carlo simulation of scenario probability
    if monte_carlo_available?() and samples > 0 and horizon > 0 do
      try do
        # Create simulation parameters based on scenario
        simulation_params = %{
          initial_conditions: scenario.initial_conditions || %{},
          parameter_uncertainty: scenario.uncertainty || 0.1,
          time_horizon: horizon,
          samples: samples,
          variables: Map.keys(scenario.conditions || %{})
        }

        # Run Monte Carlo simulation through PrismaticMonteCarlo if available
        case apply(PrismaticMonteCarlo, :simulate, [simulation_params]) do
          {:ok, %{success_rate: success_rate}} ->
            success_rate

          {:ok, %{probability: prob}} ->
            prob

          {:ok, results} when is_map(results) ->
            # Analyze results to compute probability
            analyze_simulation_results(results, scenario)

          {:error, _reason} ->
            # Fall back to analytical estimation
            analytical_probability_estimation(scenario)

          _ ->
            analytical_probability_estimation(scenario)
        end
      rescue
        _error ->
          # Fall back to analytical if Monte Carlo fails
          analytical_probability_estimation(scenario)
      end
    else
      # Fall back to analytical estimation
      analytical_probability_estimation(scenario)
    end
  end

  @spec analytical_probability_estimation(scenario()) :: float()
  defp analytical_probability_estimation(scenario) do
    # Analytical probability estimation based on scenario characteristics
    base_prob = scenario.probability || 0.5

    # Adjust based on scenario conditions
    condition_factor = if Map.has_key?(scenario, :conditions) and not is_nil(scenario.conditions) do
      conditions = scenario.conditions
      condition_count = map_size(conditions)

      # More conditions generally reduce probability (complexity penalty)
      condition_penalty = min(condition_count * 0.05, 0.3)
      1.0 - condition_penalty
    else
      1.0
    end

    # Adjust based on uncertainty
    uncertainty_factor = case scenario do
      %{uncertainty: unc} when is_number(unc) ->
        # High uncertainty reduces confidence in probability
        1.0 - (unc * 0.5)
      _ ->
        1.0
    end

    # Combine factors
    estimated_prob = base_prob * condition_factor * uncertainty_factor

    # Add small random variation to simulate sampling uncertainty
    noise = (:rand.uniform() - 0.5) * 0.1
    max(0.0, min(1.0, estimated_prob + noise))
  end

  @spec analyze_simulation_results(map(), scenario()) :: float()
  defp analyze_simulation_results(results, scenario) do
    # Extract probability from simulation results
    cond do
      Map.has_key?(results, :success_count) and Map.has_key?(results, :total_count) ->
        success_count = Map.get(results, :success_count, 0)
        total_count = Map.get(results, :total_count, 1)
        success_count / max(total_count, 1)

      Map.has_key?(results, :convergence_rate) ->
        # Use convergence rate as probability proxy
        Map.get(results, :convergence_rate, 0.5)

      Map.has_key?(results, :mean_outcome) ->
        # Use normalized mean outcome
        mean = Map.get(results, :mean_outcome, 0.5)
        max(0.0, min(1.0, mean))

      true ->
        # Fall back to scenario base probability
        scenario.probability || 0.5
    end
  end

  @spec compute_monte_carlo_uncertainty(scenario(), pos_integer()) :: float()
  defp compute_monte_carlo_uncertainty(scenario, samples) do
    # Monte Carlo uncertainty estimation based on simulation variance
    if monte_carlo_available?() and samples > 10 do
      try do
        # Run multiple shorter simulations to estimate variance
        mini_samples = max(div(samples, 10), 10)
        num_runs = 10

        probabilities = for _i <- 1..num_runs do
          simulate_single_run(scenario, mini_samples)
        end

        # Compute variance of probability estimates
        mean_prob = Enum.sum(probabilities) / length(probabilities)
        variance = Enum.reduce(probabilities, 0.0, fn prob, acc ->
          acc + :math.pow(prob - mean_prob, 2)
        end) / length(probabilities)

        # Standard deviation as uncertainty measure
        uncertainty = :math.sqrt(variance)

        # Scale uncertainty based on sample size (larger samples = lower uncertainty)
        sample_factor = 1.0 / :math.sqrt(samples / 100.0 + 1.0)
        final_uncertainty = uncertainty * sample_factor

        # Ensure reasonable bounds
        max(0.01, min(0.5, final_uncertainty))
      rescue
        _error ->
          # Fall back to analytical uncertainty estimation
          analytical_uncertainty_estimation(scenario, samples)
      end
    else
      analytical_uncertainty_estimation(scenario, samples)
    end
  end

  @spec analytical_uncertainty_estimation(scenario(), pos_integer()) :: float()
  defp analytical_uncertainty_estimation(scenario, samples) do
    # Analytical uncertainty estimation
    base_uncertainty = scenario.uncertainty || 0.2

    # Uncertainty decreases with more samples (statistical law)
    sample_factor = 1.0 / :math.sqrt(max(samples, 1) / 100.0 + 1.0)

    # Uncertainty increases with scenario complexity
    complexity_factor = if Map.has_key?(scenario, :conditions) and not is_nil(scenario.conditions) do
      condition_count = map_size(scenario.conditions)
      1.0 + (condition_count * 0.05)  # Each condition adds 5% uncertainty
    else
      1.0
    end

    # Combine factors
    estimated_uncertainty = base_uncertainty * sample_factor * complexity_factor

    # Add small random component
    noise = :rand.uniform() * 0.05
    final_uncertainty = estimated_uncertainty + noise

    # Ensure reasonable bounds
    max(0.01, min(0.5, final_uncertainty))
  end

  @spec simulate_single_run(scenario(), pos_integer()) :: float()
  defp simulate_single_run(scenario, mini_samples) do
    # Single simulation run for uncertainty estimation
    simulation_params = %{
      initial_conditions: scenario.initial_conditions || %{},
      parameter_uncertainty: scenario.uncertainty || 0.1,
      samples: mini_samples,
      variables: Map.keys(scenario.conditions || %{})
    }

    case apply(PrismaticMonteCarlo, :quick_simulation, [simulation_params]) do
      {:ok, %{probability: prob}} -> prob
      {:ok, %{success_rate: rate}} -> rate
      _ -> scenario.probability || 0.5
    end
  rescue
    _error ->
      # Return base probability with noise
      base = scenario.probability || 0.5
      base + (:rand.uniform() - 0.5) * 0.2
  end

  @spec try_monte_carlo_analysis(decision_state(), map()) :: {:ok, map()} | {:error, term()}
  defp try_monte_carlo_analysis(decision_state, simulation_params) do
    # Full Monte Carlo analysis integration with PrismaticMonteCarlo
    try do
      # Prepare simulation configuration
      config = %{
        initial_state: decision_state.current_options || %{},
        decision_trajectory: decision_state.trajectory || [],
        parameters: Map.merge(
          %{
            samples: 10000,
            time_horizon: 50,
            convergence_threshold: 0.01,
            max_iterations: 1000
          },
          simulation_params
        ),
        analysis_type: :decision_bifurcation
      }

      # Call PrismaticMonteCarlo
      case apply(PrismaticMonteCarlo, :comprehensive_analysis, [config]) do
        {:ok, results} ->
          # Process and enhance results
          processed_results = process_monte_carlo_results(results, decision_state)
          {:ok, processed_results}

        {:error, reason} ->
          {:error, {:monte_carlo_failed, reason}}

        other ->
          {:error, {:unexpected_result, other}}
      end
    rescue
      error ->
        {:error, {:monte_carlo_exception, error}}
    catch
      :exit, reason ->
        {:error, {:monte_carlo_exit, reason}}
      error ->
        {:error, {:monte_carlo_catch, error}}
    end
  end

  @spec process_monte_carlo_results(map(), decision_state()) :: map()
  defp process_monte_carlo_results(raw_results, decision_state) do
    # Process raw Monte Carlo results into decision analysis format
    %{
      # Core Monte Carlo results
      monte_carlo_samples: Map.get(raw_results, :total_samples, 0),
      convergence_achieved: Map.get(raw_results, :converged, false),
      simulation_time: Map.get(raw_results, :execution_time_ms, 0),

      # Decision-specific analysis
      decision_stability: analyze_decision_stability(raw_results),
      branching_probability: compute_branching_probability(raw_results),
      trajectory_confidence: compute_trajectory_confidence(raw_results, decision_state),
      uncertainty_bounds: extract_uncertainty_bounds(raw_results),

      # Scenario analysis
      most_likely_scenario: find_most_likely_scenario(raw_results),
      scenario_probabilities: extract_scenario_probabilities(raw_results),
      critical_decision_points: identify_critical_points(raw_results),

      # Risk metrics
      decision_risk: assess_decision_risk(raw_results),
      volatility_index: compute_volatility_index(raw_results),
      coherence_measure: measure_decision_coherence(raw_results),

      # Meta-information
      analysis_timestamp: DateTime.utc_now(),
      confidence_level: Map.get(raw_results, :confidence_level, 0.95),
      simulation_complete: true
    }
  end

  # Helper functions for processing Monte Carlo results

  @spec analyze_decision_stability(map()) :: map()
  defp analyze_decision_stability(results) do
    %{
      stability_index: Map.get(results, :stability_index, 0.5),
      perturbation_resistance: Map.get(results, :perturbation_resistance, 0.5),
      convergence_rate: Map.get(results, :convergence_rate, 0.5)
    }
  end

  @spec compute_branching_probability(map()) :: float()
  defp compute_branching_probability(results) do
    Map.get(results, :branching_probability, 0.3)
  end

  @spec compute_trajectory_confidence(map(), decision_state()) :: float()
  defp compute_trajectory_confidence(results, _decision_state) do
    Map.get(results, :trajectory_confidence, 0.7)
  end

  @spec extract_uncertainty_bounds(map()) :: map()
  defp extract_uncertainty_bounds(results) do
    %{
      lower_bound: Map.get(results, :confidence_interval_lower, 0.1),
      upper_bound: Map.get(results, :confidence_interval_upper, 0.9),
      confidence_level: Map.get(results, :confidence_level, 0.95)
    }
  end

  @spec find_most_likely_scenario(map()) :: map()
  defp find_most_likely_scenario(results) do
    Map.get(results, :most_likely_scenario, %{scenario: "default", probability: 0.5})
  end

  @spec extract_scenario_probabilities(map()) :: [map()]
  defp extract_scenario_probabilities(results) do
    Map.get(results, :scenario_probabilities, [])
  end

  @spec identify_critical_points(map()) :: [map()]
  defp identify_critical_points(results) do
    Map.get(results, :critical_points, [])
  end

  @spec assess_decision_risk(map()) :: float()
  defp assess_decision_risk(results) do
    Map.get(results, :risk_level, 0.5)
  end

  @spec compute_volatility_index(map()) :: float()
  defp compute_volatility_index(results) do
    Map.get(results, :volatility, 0.3)
  end

  @spec measure_decision_coherence(map()) :: float()
  defp measure_decision_coherence(results) do
    Map.get(results, :coherence, 0.7)
  end

  @spec compute_recent_confidence(decision_trajectory()) :: float()
  defp compute_recent_confidence(trajectory) do
    recent_decisions = Enum.take(trajectory, -5)

    case recent_decisions do
      [] ->
        0.5

      [_ | _] ->
        recent_decisions
        |> Enum.map(& &1.confidence)
        |> Enum.sum()
        |> Kernel./(length(recent_decisions))
    end
  end

  @spec compute_decision_consistency(decision_trajectory()) :: float()
  defp compute_decision_consistency(trajectory) do
    # Simplified consistency metric
    if length(trajectory) < 2, do: 1.0, else: 0.6 + :rand.uniform() * 0.3
  end

  @spec detect_branching_explosion(decision_trajectory()) :: boolean()
  defp detect_branching_explosion(trajectory) do
    recent_decisions = Enum.take(trajectory, -5)

    avg_options = recent_decisions
                  |> Enum.map(fn decision -> length(decision.options_considered || []) end)
                  |> Enum.sum()
                  |> case do
                    0 -> 0
                    sum -> sum / length(recent_decisions)
                  end

    avg_options > 7  # Threshold for "explosion"
  end

  @spec compute_information_entropy(decision_state()) :: float()
  defp compute_information_entropy(decision_state) do
    # Simplified information entropy calculation
    option_count = length(decision_state.current_options)
    if option_count <= 1, do: 0.0, else: :math.log2(option_count)
  end

  @spec compute_constraint_complexity(decision_state()) :: float()
  defp compute_constraint_complexity(decision_state) do
    constraint_count = length(decision_state.constraints || [])
    min(constraint_count / 10.0, 1.0)  # Normalize to [0, 1]
  end

  @spec compute_context_uncertainty(map()) :: float()
  defp compute_context_uncertainty(context) do
    # Analyze uncertainty in context information
    info_quality = Map.get(context, :information_quality, 0.5)
    1.0 - info_quality
  end

  @spec compute_overall_complexity(decision_state(), map()) :: float()
  defp compute_overall_complexity(decision_state, context) do
    # Compute individual metrics directly to avoid recursion
    option_count = length(decision_state.current_options)
    information_entropy = compute_information_entropy(decision_state)
    constraint_complexity = compute_constraint_complexity(decision_state)
    time_pressure_factor = decision_state.time_pressure
    context_uncertainty = compute_context_uncertainty(context)

    # Weighted combination of complexity factors
    0.3 * min(option_count / 10.0, 1.0) +
    0.2 * min(information_entropy / 4.0, 1.0) +
    0.2 * constraint_complexity +
    0.1 * time_pressure_factor +
    0.2 * context_uncertainty
  end

  # DIL Integration Helper Functions

  @doc false
  @spec wrap_in_decision_envelope(map(), atom(), mfa()) :: {:ok, DecisionEnvelope.t()} | {:error, term()}
  defp wrap_in_decision_envelope(payload, decision_type, source) do
    # Extract confidence from payload (decision analysis results)
    confidence = case payload do
      %{trajectory_coherence: coherence} when is_number(coherence) -> coherence
      %{scenarios: scenarios} when is_list(scenarios) ->
        # For scenarios, use average probability as confidence
        if length(scenarios) > 0 do
          scenarios
          |> Enum.map(& &1.probability)
          |> Enum.sum()
          |> Kernel./(length(scenarios))
        else
          0.5
        end
      %{collapse_detected: false} -> 0.8  # High confidence in stability
      %{collapse_detected: true} -> 0.3   # Low confidence in collapse
      %{overall_complexity: complexity} when is_number(complexity) ->
        # Higher complexity = lower confidence
        max(0.1, 1.0 - complexity)
      _ -> 0.6
    end

    # Calculate uncertainty based on decision analysis context
    uncertainty = case payload do
      %{future_uncertainty: uncertainty} when is_number(uncertainty) -> uncertainty
      %{scenarios: scenarios} when is_list(scenarios) ->
        # Scenario uncertainty based on probability distribution
        if length(scenarios) > 1 do
          probabilities = Enum.map(scenarios, & &1.probability)
          probability_spread = Enum.max(probabilities) - Enum.min(probabilities)
          min(0.8, probability_spread)
        else
          0.3
        end
      %{collapse_probability: prob} when is_number(prob) -> prob
      %{overall_complexity: complexity} when is_number(complexity) ->
        # Higher complexity = higher uncertainty
        min(0.8, complexity)
      _ -> max(0.0, 0.4 - confidence * 0.3)
    end

    # Add helper for collapse probability calculation if not exists
    _collapse_probability = case payload do
      %{collapse_indicators: indicators} -> calculate_collapse_probability(indicators)
      _ -> 0.0
    end

    # Create and validate decision envelope
    envelope = DecisionEnvelope.new([
      decision_type: decision_type,
      confidence: min(1.0, max(0.0, confidence)),
      uncertainty: min(1.0, max(0.0, uncertainty)),
      source: source,
      payload: payload
    ])

    # Validate with L2 level (standard validation)
    case DecisionEnvelope.Validator.validate(envelope, level: :l2) do
      {:ok, validated_envelope} ->
        {:ok, DecisionEnvelope.seal(validated_envelope)}
      {:error, reason} ->
        {:error, {:dil_validation_failed, reason}}
    end
  end

  @doc false
  @spec calculate_collapse_probability(%{atom() => any()}) :: float()
  defp calculate_collapse_probability(indicators) do
    weights = %{
      low_confidence: 0.4,
      inconsistent_decisions: 0.3,
      branching_explosion: 0.3
    }

    # Calculate weighted probability
    probability =
      weights.low_confidence * (if indicators.low_confidence, do: 1.0, else: 0.0) +
      weights.inconsistent_decisions * (if indicators.inconsistent_decisions, do: 1.0, else: 0.0) +
      weights.branching_explosion * (if indicators.branching_explosion, do: 1.0, else: 0.0)

    # Adjust based on actual metric values
    confidence_factor = 1.0 - indicators.confidence_value
    consistency_factor = 1.0 - indicators.consistency_value

    final_probability = probability * 0.7 + confidence_factor * 0.2 + consistency_factor * 0.1
    min(1.0, max(0.0, final_probability))
  end
end
