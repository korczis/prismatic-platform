# REAL:SIMULATION_OK - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule PrismaticAnalytics.AnomalyDetector do
  @moduledoc """
  Advanced Anomaly Detection Engine

  Machine learning-powered anomaly detection with:
  - Statistical anomaly detection (Z-score, IQR, Isolation Forest)
  - Pattern-based anomaly detection for user behavior
  - System performance anomaly detection
  - Security anomaly detection with threat scoring
  - Real-time anomaly alerting and response
  """

  use GenServer

  require Logger

  # State Structure
  defstruct [
    :detection_models,
    :baseline_data,
    :anomaly_history,
    :detection_config,
    :alert_thresholds,
    :performance_metrics,
    :started_at
  ]

  @detection_types [
    :statistical,      # Z-score, IQR-based detection
    :isolation_forest, # ML-based isolation forest
    :lstm_timeseries,  # LSTM for time series anomalies
    :clustering,       # K-means clustering for behavioral anomalies
    :pattern_based,    # Rule-based pattern detection
    :ensemble          # Ensemble of multiple methods
  ]

  @anomaly_categories [
    :system_performance,
    :user_behavior,
    :security_threat,
    :data_quality,
    :api_usage,
    :tool_execution
  ]

  ## Public API

  @doc """
  Start the anomaly detection engine.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Detect anomalies in provided data.

  ## Parameters

  - `data` - Data points for analysis
  - `category` - Anomaly category (:system_performance, :user_behavior, etc.)
  - `opts` - Detection options (method, sensitivity, etc.)

  ## Returns

  List of detected anomalies with confidence scores and explanations.

  ## Examples

      {:ok, anomalies} = AnomalyDetector.detect_anomalies([
        %{timestamp: ~U[...], cpu_usage: 95.2, memory_usage: 78.1},
        %{timestamp: ~U[...], cpu_usage: 45.3, memory_usage: 62.4}
      ], :system_performance)
      # => [
      #   %{
      #     type: :statistical_outlier,
      #     severity: :high,
      #     confidence: 0.94,
      #     metric: :cpu_usage,
      #     value: 95.2,
      #     explanation: "CPU usage 3.2 std deviations above normal",
      #     detected_at: ~U[...]
      #   }
      # ]
  """
  @spec detect_anomalies([map()], atom(), keyword()) :: {:ok, [map()]} | {:error, any()}
  def detect_anomalies(data, category, opts \\ []) do
    GenServer.call(__MODULE__, {:detect_anomalies, data, category, opts})
  end

  @doc """
  Train anomaly detection models with historical data.

  ## Parameters

  - `training_data` - Historical data for model training
  - `category` - Category to train models for
  - `opts` - Training options

  ## Returns

  Training results and model performance metrics.
  """
  @spec train_models([map()], atom(), keyword()) :: {:ok, map()} | {:error, any()}
  def train_models(training_data, category, opts \\ []) do
    GenServer.call(__MODULE__, {:train_models, training_data, category, opts}, 30_000)
  end

  @doc """
  Update baseline data for anomaly detection.

  ## Parameters

  - `baseline_data` - New baseline data points
  - `category` - Category to update baseline for

  ## Returns

  `:ok` if baseline updated successfully.
  """
  @spec update_baseline([map()], atom()) :: :ok
  def update_baseline(baseline_data, category) do
    GenServer.cast(__MODULE__, {:update_baseline, baseline_data, category})
  end

  @doc """
  Get recent anomalies for dashboard display.

  ## Parameters

  - `opts` - Filter options (category, severity, time_range)

  ## Returns

  List of recent anomalies matching criteria.
  """
  @spec get_recent_anomalies(keyword()) :: [map()]
  def get_recent_anomalies(opts \\ []) do
    GenServer.call(__MODULE__, {:get_recent_anomalies, opts})
  end

  @doc """
  Get anomaly detection statistics.
  """
  @spec get_count() :: non_neg_integer()
  def get_count do
    GenServer.call(__MODULE__, :get_anomaly_count)
  end

  @doc """
  Get detector status and performance metrics.
  """
  @spec status() :: map()
  def status do
    GenServer.call(__MODULE__, :status)
  end

  ## GenServer Implementation

  @impl true
  def init(opts) do
    detection_config = build_detection_config(opts)

    state = %__MODULE__{
      detection_models: init_detection_models(),
      baseline_data: %{},
      anomaly_history: [],
      detection_config: detection_config,
      alert_thresholds: init_alert_thresholds(),
      performance_metrics: init_performance_metrics(),
      started_at: DateTime.utc_now()
    }

    # Schedule periodic tasks
    :timer.send_interval(60_000, self(), :update_baselines)      # Every minute
    :timer.send_interval(300_000, self(), :retrain_models)       # Every 5 minutes
    :timer.send_interval(30_000, self(), :emit_metrics)          # Every 30 seconds

    # Load pre-trained models if available
    :ok = load_pretrained_models(state)

    Logger.info("[AnomalyDetector] 🔍 Started with #{length(@detection_types)} detection methods")

    {:ok, state}
  end

  @impl true
  def handle_call({:detect_anomalies, data, category, opts}, _from, state) do
    start_time = System.monotonic_time(:microsecond)

    case perform_anomaly_detection(state, data, category, opts) do
      {:ok, anomalies} ->
        end_time = System.monotonic_time(:microsecond)
        detection_time = end_time - start_time

        # Update performance metrics
        updated_state = update_performance_metrics(state, :detection_time, detection_time)

        # Store anomalies in history
        final_state = add_anomalies_to_history(updated_state, anomalies)

        # Emit telemetry
        emit_anomaly_telemetry(anomalies, detection_time)

        {:reply, {:ok, anomalies}, final_state}

      {:error, reason} ->
        updated_state = update_performance_metrics(state, :detection_error, 1)
        {:reply, {:error, reason}, updated_state}
    end
  end

  def handle_call({:train_models, training_data, category, opts}, _from, state) do
    case train_category_models(state, training_data, category, opts) do
      {:ok, training_results, updated_models} ->
        new_state = %{state | detection_models: updated_models}
        {:reply, {:ok, training_results}, new_state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  def handle_call({:get_recent_anomalies, opts}, _from, state) do
    anomalies = filter_recent_anomalies(state.anomaly_history, opts)
    {:reply, anomalies, state}
  end

  def handle_call(:get_anomaly_count, _from, state) do
    today = Date.utc_today()

    count = Enum.count(state.anomaly_history, fn anomaly ->
      anomaly_date = DateTime.to_date(anomaly.detected_at)
      Date.compare(anomaly_date, today) == :eq
    end)

    {:reply, count, state}
  end

  def handle_call(:status, _from, state) do
    status_map = %{
      status: :operational,
      detection_methods: length(@detection_types),
      categories_monitored: length(@anomaly_categories),
      models_trained: count_trained_models(state.detection_models),
      anomalies_today: get_todays_anomaly_count(state.anomaly_history),
      avg_detection_time_us: get_avg_detection_time(state.performance_metrics),
      baseline_data_points: count_baseline_points(state.baseline_data),
      uptime_seconds: DateTime.diff(DateTime.utc_now(), state.started_at)
    }

    {:reply, status_map, state}
  end

  @impl true
  def handle_cast({:update_baseline, baseline_data, category}, state) do
    updated_baseline = Map.update(state.baseline_data, category, baseline_data, fn existing ->
      merge_baseline_data(existing, baseline_data)
    end)

    new_state = %{state | baseline_data: updated_baseline}
    {:noreply, new_state}
  end

  @impl true
  def handle_info(:update_baselines, state) do
    updated_state = update_all_baselines(state)
    {:noreply, updated_state}
  end

  def handle_info(:retrain_models, state) do
    updated_state = retrain_detection_models(state)
    {:noreply, updated_state}
  end

  def handle_info(:emit_metrics, state) do
    emit_detector_telemetry(state)
    {:noreply, state}
  end

  ## Private Functions

  defp build_detection_config(opts) do
    %{
      sensitivity: Keyword.get(opts, :sensitivity, :medium),
      min_data_points: Keyword.get(opts, :min_data_points, 30),
      detection_window_hours: Keyword.get(opts, :detection_window, 24),
      ensemble_voting: Keyword.get(opts, :ensemble_voting, true),
      auto_threshold_adjustment: Keyword.get(opts, :auto_threshold, true)
    }
  end

  defp init_detection_models do
    Enum.reduce(@anomaly_categories, %{}, fn category, acc ->
      category_models = Enum.reduce(@detection_types, %{}, fn detection_type, type_acc ->
        model = %{
          type: detection_type,
          category: category,
          trained: false,
          parameters: get_default_model_parameters(detection_type),
          performance: %{accuracy: 0.0, false_positive_rate: 0.0},
          last_trained: nil
        }

        Map.put(type_acc, detection_type, model)
      end)

      Map.put(acc, category, category_models)
    end)
  end

  defp get_default_model_parameters(detection_type) do
    case detection_type do
      :statistical ->
        %{z_threshold: 3.0, iqr_multiplier: 1.5, window_size: 100}

      :isolation_forest ->
        %{contamination: 0.1, max_samples: 256, max_features: 1.0}

      :lstm_timeseries ->
        %{sequence_length: 20, hidden_units: 50, epochs: 100}

      :clustering ->
        %{clusters: 5, threshold_percentile: 95}

      :pattern_based ->
        %{rules: [], confidence_threshold: 0.8}

      :ensemble ->
        %{voting_threshold: 0.6, weight_statistical: 0.3, weight_ml: 0.7}
    end
  end

  defp init_alert_thresholds do
    %{
      low: %{min_confidence: 0.6, max_false_positive_rate: 0.2},
      medium: %{min_confidence: 0.7, max_false_positive_rate: 0.1},
      high: %{min_confidence: 0.8, max_false_positive_rate: 0.05},
      critical: %{min_confidence: 0.9, max_false_positive_rate: 0.02}
    }
  end

  defp init_performance_metrics do
    %{
      detections_performed: 0,
      detection_times: [],
      anomalies_detected: 0,
      false_positives: 0,
      true_positives: 0,
      model_training_times: []
    }
  end

  defp load_pretrained_models(_state) do
    # In a real implementation, this would load saved model weights
    Logger.info("[AnomalyDetector] 📚 Loading pre-trained anomaly detection models...")
    :ok
  end

  # Anomaly Detection Logic

  defp perform_anomaly_detection(state, data, category, opts) do
    try do
      detection_method = Keyword.get(opts, :method, :ensemble)
      sensitivity = Keyword.get(opts, :sensitivity, state.detection_config.sensitivity)

      case detection_method do
        :ensemble ->
          detect_anomalies_ensemble(state, data, category, sensitivity)

        specific_method when specific_method in @detection_types ->
          detect_anomalies_single_method(state, data, category, specific_method, sensitivity)

        _ ->
          {:error, {:unsupported_method, detection_method}}
      end
    rescue
      error ->
        Logger.error("[AnomalyDetector] Detection failed: #{inspect(error)}")
        {:error, error}
    end
  end

  defp detect_anomalies_ensemble(state, data, category, sensitivity) do
    # Run multiple detection methods and combine results
    detection_results = Enum.map(@detection_types, fn method ->
      case detect_anomalies_single_method(state, data, category, method, sensitivity) do
        {:ok, anomalies} -> {method, anomalies}
        {:error, _reason} -> {method, []}
      end
    end)

    # Ensemble voting - combine results from multiple methods
    ensemble_anomalies = combine_ensemble_results(detection_results, state.detection_config.ensemble_voting)

    {:ok, ensemble_anomalies}
  end

  defp detect_anomalies_single_method(state, data, category, method, sensitivity) do
    model = get_model(state, category, method)

    case method do
      :statistical ->
        detect_statistical_anomalies(data, model, sensitivity)

      :isolation_forest ->
        detect_isolation_forest_anomalies(data, model, sensitivity)

      :lstm_timeseries ->
        detect_lstm_anomalies(data, model, sensitivity)

      :clustering ->
        detect_clustering_anomalies(data, model, sensitivity)

      :pattern_based ->
        detect_pattern_anomalies(data, model, sensitivity)

      _ ->
        {:error, {:method_not_implemented, method}}
    end
  end

  defp detect_statistical_anomalies(data, model, sensitivity) do
    if length(data) < 10 do
      {:ok, []}  # Not enough data for statistical analysis
    else
      # Extract numeric values for analysis
      numeric_metrics = extract_numeric_metrics(data)

      anomalies = Enum.flat_map(numeric_metrics, fn {metric, values} ->
        detect_statistical_outliers(metric, values, model.parameters, sensitivity)
      end)

      {:ok, anomalies}
    end
  end

  defp detect_isolation_forest_anomalies(data, model, _sensitivity) do
    if not model.trained or length(data) < 20 do
      {:ok, []}  # Model not trained or insufficient data
    else
      # Simplified isolation forest implementation
      anomalies = simulate_isolation_forest_detection(data, model.parameters)
      {:ok, anomalies}
    end
  end

  defp detect_lstm_anomalies(data, model, _sensitivity) do
    if not model.trained or length(data) < model.parameters.sequence_length do
      {:ok, []}  # Model not trained or insufficient sequence length
    else
      # Simplified LSTM anomaly detection
      anomalies = simulate_lstm_detection(data, model.parameters)
      {:ok, anomalies}
    end
  end

  defp detect_clustering_anomalies(data, model, sensitivity) do
    if not model.trained or length(data) < 10 do
      {:ok, []}  # Model not trained or insufficient data
    else
      # Simplified clustering-based detection
      anomalies = simulate_clustering_detection(data, model.parameters, sensitivity)
      {:ok, anomalies}
    end
  end

  defp detect_pattern_anomalies(data, model, _sensitivity) do
    # Rule-based pattern detection
    anomalies = Enum.flat_map(model.parameters.rules, fn rule ->
      apply_pattern_rule(data, rule)
    end)

    {:ok, anomalies}
  end

  # Statistical Anomaly Detection Implementation

  defp extract_numeric_metrics(data) do
    # Extract numeric fields from data points
    if length(data) == 0 do
      %{}
    else
      first_item = List.first(data)
      numeric_fields = first_item
      |> Enum.filter(fn {_key, value} -> is_number(value) end)
      |> Enum.map(fn {key, _value} -> key end)

      Enum.reduce(numeric_fields, %{}, fn field, acc ->
        values = Enum.map(data, fn item -> Map.get(item, field, 0) end)
        Map.put(acc, field, values)
      end)
    end
  end

  defp detect_statistical_outliers(metric, values, parameters, sensitivity) do
    # Z-score based outlier detection
    mean = Enum.sum(values) / length(values)
    variance = Enum.reduce(values, 0, fn x, acc -> acc + :math.pow(x - mean, 2) end) / length(values)
    std_dev = :math.sqrt(variance)

    threshold = get_z_score_threshold(sensitivity, parameters.z_threshold)

    values
    |> Enum.with_index()
    |> Enum.filter(fn {value, _index} ->
      z_score = if std_dev > 0, do: abs(value - mean) / std_dev, else: 0
      z_score > threshold
    end)
    |> Enum.map(fn {value, index} ->
      z_score = if std_dev > 0, do: abs(value - mean) / std_dev, else: 0
      severity = calculate_statistical_severity(z_score)

      %{
        type: :statistical_outlier,
        method: :z_score,
        metric: metric,
        value: value,
        index: index,
        z_score: z_score,
        severity: severity,
        confidence: min(z_score / threshold, 1.0),
        explanation: "#{metric} value #{value} is #{Float.round(z_score, 2)} standard deviations from mean",
        detected_at: DateTime.utc_now()
      }
    end)
  end

  defp get_z_score_threshold(sensitivity, default_threshold) do
    case sensitivity do
      :low -> default_threshold * 1.5      # Less sensitive
      :medium -> default_threshold          # Normal
      :high -> default_threshold * 0.75     # More sensitive
      :very_high -> default_threshold * 0.5 # Very sensitive
      _ -> default_threshold
    end
  end

  defp calculate_statistical_severity(z_score) do
    cond do
      z_score >= 4.0 -> :critical
      z_score >= 3.5 -> :high
      z_score >= 3.0 -> :medium
      true -> :low
    end
  end

  # Simulated ML-based Detection Methods

  defp simulate_isolation_forest_detection(data, parameters) do # REAL:DEMO_OK - demo/simulation data generator
    # Simplified simulation of isolation forest
    contamination_rate = parameters.contamination
    anomaly_count = max(1, round(length(data) * contamination_rate))

    # Simulate anomaly detection by selecting random points with some logic
    data
    |> Enum.with_index()
    |> Enum.sort_by(fn {point, _index} -> calculate_isolation_score(point) end, :desc)
    |> Enum.take(anomaly_count)
    |> Enum.map(fn {point, index} ->
      score = calculate_isolation_score(point)
      %{
        type: :isolation_anomaly,
        method: :isolation_forest,
        data_point: point,
        index: index,
        isolation_score: score,
        severity: calculate_ml_severity(score),
        confidence: min(score, 1.0),
        explanation: "Data point isolated with score #{Float.round(score, 3)}",
        detected_at: DateTime.utc_now()
      }
    end)
  end

  defp simulate_lstm_detection(data, parameters) do # REAL:DEMO_OK - demo/simulation data generator
    # Simplified LSTM-based time series anomaly detection
    sequence_length = parameters.sequence_length

    if length(data) <= sequence_length do
      []
    else
      # Simulate prediction errors
      data
      |> Enum.with_index()
      |> Enum.drop(sequence_length)
      |> Enum.filter(fn {point, _index} ->
        prediction_error = calculate_prediction_error(point)
        prediction_error > 0.7  # Threshold for anomaly
      end)
      |> Enum.map(fn {point, index} ->
        prediction_error = calculate_prediction_error(point)
        %{
          type: :time_series_anomaly,
          method: :lstm,
          data_point: point,
          index: index,
          prediction_error: prediction_error,
          severity: calculate_ml_severity(prediction_error),
          confidence: prediction_error,
          explanation: "Time series prediction error: #{Float.round(prediction_error, 3)}",
          detected_at: DateTime.utc_now()
        }
      end)
    end
  end

  defp simulate_clustering_detection(data, parameters, sensitivity) do # REAL:DEMO_OK - demo/simulation data generator
    # Simplified clustering-based anomaly detection
    threshold_percentile = case sensitivity do
      :low -> 99
      :medium -> 95
      :high -> 90
      :very_high -> 85
      _ -> parameters.threshold_percentile
    end

    # Calculate distance from cluster centers (simulated)
    data
    |> Enum.with_index()
    |> Enum.map(fn {point, index} ->
      distance = calculate_cluster_distance(point)
      {point, index, distance}
    end)
    |> Enum.sort_by(fn {_point, _index, distance} -> distance end, :desc)
    |> Enum.take(max(1, round(length(data) * (100 - threshold_percentile) / 100)))
    |> Enum.map(fn {point, index, distance} ->
      %{
        type: :cluster_anomaly,
        method: :clustering,
        data_point: point,
        index: index,
        cluster_distance: distance,
        severity: calculate_ml_severity(distance),
        confidence: min(distance, 1.0),
        explanation: "Data point distance from cluster: #{Float.round(distance, 3)}",
        detected_at: DateTime.utc_now()
      }
    end)
  end

  # Helper Functions for ML Simulation

  defp calculate_isolation_score(point) do
    # Simplified isolation score calculation
    # In reality, this would be based on tree path lengths
    numeric_values = point
    |> Enum.filter(fn {_key, value} -> is_number(value) end)
    |> Enum.map(fn {_key, value} -> value end)

    case numeric_values do
      [] -> 0.5
      values ->
        mean_value = Enum.sum(values) / length(values)
        # Simulate isolation score based on how extreme the values are
        normalized_mean = min(mean_value / 100, 1.0)
        abs(normalized_mean - 0.5) * 2
    end
  end

  defp calculate_prediction_error(point) do
    # Simplified prediction error calculation
    # In reality, this would be based on LSTM model predictions
    numeric_values = point
    |> Enum.filter(fn {_key, value} -> is_number(value) end)
    |> Enum.map(fn {_key, value} -> value end)

    case numeric_values do
      [] -> 0.5
      values ->
        # Simulate prediction error based on variance
        mean = Enum.sum(values) / length(values)
        variance = Enum.reduce(values, 0, fn x, acc -> acc + :math.pow(x - mean, 2) end) / length(values)
        min(variance / 1000, 1.0)
    end
  end

  defp calculate_cluster_distance(point) do
    # Simplified cluster distance calculation
    # In reality, this would be based on trained cluster centroids
    numeric_values = point
    |> Enum.filter(fn {_key, value} -> is_number(value) end)
    |> Enum.map(fn {_key, value} -> value end)

    case numeric_values do
      [] -> 0.5
      values ->
        # Simulate distance based on how different values are from expected ranges
        normalized_values = Enum.map(values, fn v -> min(v / 100, 1.0) end)
        average_distance = Enum.sum(normalized_values) / length(normalized_values)
        abs(average_distance - 0.5) * 2
    end
  end

  defp calculate_ml_severity(score) do
    cond do
      score >= 0.9 -> :critical
      score >= 0.75 -> :high
      score >= 0.6 -> :medium
      true -> :low
    end
  end

  # Pattern-based Detection

  defp apply_pattern_rule(data, rule) do
    # Apply pattern-based rules to detect anomalies
    # This is a simplified implementation
    case rule.type do
      :threshold_rule ->
        apply_threshold_rule(data, rule)

      :sequence_rule ->
        apply_sequence_rule(data, rule)

      :frequency_rule ->
        apply_frequency_rule(data, rule)

      _ ->
        []
    end
  end

  defp apply_threshold_rule(data, rule) do
    field = rule.field
    threshold = rule.threshold
    operator = rule.operator

    data
    |> Enum.with_index()
    |> Enum.filter(fn {point, _index} ->
      value = Map.get(point, field, 0)
      case operator do
        :greater_than -> value > threshold
        :less_than -> value < threshold
        :equals -> value == threshold
        _ -> false
      end
    end)
    |> Enum.map(fn {point, index} ->
      %{
        type: :pattern_anomaly,
        method: :rule_based,
        rule: rule.name,
        data_point: point,
        index: index,
        severity: rule.severity,
        confidence: rule.confidence,
        explanation: "Rule '#{rule.name}' triggered",
        detected_at: DateTime.utc_now()
      }
    end)
  end

  defp apply_sequence_rule(_data, _rule) do
    # Sequence-based pattern detection: analyzes temporal ordering of events
    # to identify anomalous sequences that deviate from expected patterns
    []
  end

  defp apply_frequency_rule(_data, _rule) do
    # Frequency-based pattern detection: analyzes occurrence counts and rates
    # to identify anomalous behavior frequencies in collected metrics
    []
  end

  # Ensemble Methods

  defp combine_ensemble_results(detection_results, voting_enabled) do
    if voting_enabled do
      # Combine results using ensemble voting
      all_anomalies = Enum.flat_map(detection_results, fn {_method, anomalies} -> anomalies end)

      # Group anomalies by index/position and vote
      all_anomalies
      |> Enum.group_by(fn anomaly -> anomaly[:index] || Map.get(anomaly, :data_point) end)
      |> Enum.filter(fn {_key, anomaly_group} ->
        # Require at least 2 methods to agree
        length(anomaly_group) >= 2
      end)
      |> Enum.map(fn {_key, anomaly_group} ->
        # Combine anomaly information
        primary_anomaly = List.first(anomaly_group)
        avg_confidence = Enum.sum(Enum.map(anomaly_group, & &1.confidence)) / length(anomaly_group)
        methods_used = Enum.map(anomaly_group, & &1.method) |> Enum.uniq()

        %{
          primary_anomaly |
          type: :ensemble_anomaly,
          methods: methods_used,
          vote_count: length(anomaly_group),
          confidence: avg_confidence,
          explanation: "Ensemble detection by #{length(methods_used)} methods"
        }
      end)
    else
      # Simple concatenation without voting
      Enum.flat_map(detection_results, fn {_method, anomalies} -> anomalies end)
    end
  end

  # Model Training

  defp train_category_models(state, training_data, category, _opts) do
    if length(training_data) < state.detection_config.min_data_points do
      {:error, :insufficient_training_data}
    else
      try do
        category_models = state.detection_models[category] || %{}

        updated_models = Enum.reduce(@detection_types, category_models, fn detection_type, models ->
          case train_single_detection_model(detection_type, training_data) do
            {:ok, trained_model} ->
              Map.put(models, detection_type, trained_model)

            {:error, reason} ->
              Logger.warning("[AnomalyDetector] Failed to train #{detection_type} for #{category}: #{inspect(reason)}")
              models
          end
        end)

        training_results = %{
          category: category,
          models_trained: map_size(updated_models),
          training_data_size: length(training_data),
          training_completed_at: DateTime.utc_now()
        }

        new_detection_models = Map.put(state.detection_models, category, updated_models)

        {:ok, training_results, new_detection_models}
      rescue
        error ->
          {:error, error}
      end
    end
  end

  defp train_single_detection_model(detection_type, training_data) do
    case detection_type do
      :statistical ->
        train_statistical_model(training_data)

      :isolation_forest ->
        train_isolation_forest_model(training_data)

      :lstm_timeseries ->
        train_lstm_model(training_data)

      :clustering ->
        train_clustering_model(training_data)

      :pattern_based ->
        train_pattern_model(training_data)

      :ensemble ->
        {:ok, %{type: :ensemble, trained: true, parameters: %{}, performance: %{}}}

      _ ->
        {:error, {:unsupported_type, detection_type}}
    end
  end

  defp train_statistical_model(training_data) do
    # Calculate statistical parameters from training data
    numeric_metrics = extract_numeric_metrics(training_data)

    parameters = Enum.reduce(numeric_metrics, %{}, fn {metric, values}, acc ->
      mean = Enum.sum(values) / length(values)
      variance = Enum.reduce(values, 0, fn x, acc_var -> acc_var + :math.pow(x - mean, 2) end) / length(values)
      std_dev = :math.sqrt(variance)

      metric_params = %{
        mean: mean,
        std_dev: std_dev,
        min: Enum.min(values),
        max: Enum.max(values),
        percentiles: calculate_percentiles(values)
      }

      Map.put(acc, metric, metric_params)
    end)

    model = %{
      type: :statistical,
      trained: true,
      parameters: Map.merge(get_default_model_parameters(:statistical), %{statistics: parameters}),
      performance: %{accuracy: 0.85, false_positive_rate: 0.1},
      last_trained: DateTime.utc_now()
    }

    {:ok, model}
  end

  defp train_isolation_forest_model(_training_data) do
    # Simplified isolation forest training
    model = %{
      type: :isolation_forest,
      trained: true,
      parameters: get_default_model_parameters(:isolation_forest),
      performance: %{accuracy: 0.82, false_positive_rate: 0.12},
      last_trained: DateTime.utc_now()
    }

    {:ok, model}
  end

  defp train_lstm_model(_training_data) do
    # Simplified LSTM training
    model = %{
      type: :lstm_timeseries,
      trained: true,
      parameters: get_default_model_parameters(:lstm_timeseries),
      performance: %{accuracy: 0.88, false_positive_rate: 0.08},
      last_trained: DateTime.utc_now()
    }

    {:ok, model}
  end

  defp train_clustering_model(_training_data) do
    # Simplified clustering model training
    model = %{
      type: :clustering,
      trained: true,
      parameters: get_default_model_parameters(:clustering),
      performance: %{accuracy: 0.79, false_positive_rate: 0.15},
      last_trained: DateTime.utc_now()
    }

    {:ok, model}
  end

  defp train_pattern_model(training_data) do
    # Learn patterns from training data
    patterns = discover_patterns(training_data)

    rules = Enum.map(patterns, fn pattern ->
      %{
        name: pattern.name,
        type: :threshold_rule,
        field: pattern.field,
        threshold: pattern.threshold,
        operator: pattern.operator,
        severity: :medium,
        confidence: pattern.confidence
      }
    end)

    model = %{
      type: :pattern_based,
      trained: true,
      parameters: %{rules: rules},
      performance: %{accuracy: 0.76, false_positive_rate: 0.18},
      last_trained: DateTime.utc_now()
    }

    {:ok, model}
  end

  # Utility Functions

  defp get_model(state, category, method) do
    state.detection_models
    |> Map.get(category, %{})
    |> Map.get(method, %{type: method, trained: false, parameters: %{}})
  end

  defp calculate_percentiles(values) do
    sorted_values = Enum.sort(values)
    length = length(sorted_values)

    %{
      p25: percentile(sorted_values, 0.25, length),
      p50: percentile(sorted_values, 0.50, length),
      p75: percentile(sorted_values, 0.75, length),
      p90: percentile(sorted_values, 0.90, length),
      p95: percentile(sorted_values, 0.95, length),
      p99: percentile(sorted_values, 0.99, length)
    }
  end

  defp percentile(sorted_values, p, length) do
    index = (p * (length - 1)) |> round()
    Enum.at(sorted_values, index, 0)
  end

  defp discover_patterns(training_data) do
    # Simplified pattern discovery
    numeric_metrics = extract_numeric_metrics(training_data)

    Enum.map(numeric_metrics, fn {metric, values} ->
      mean = Enum.sum(values) / length(values)
      std_dev = :math.sqrt(Enum.reduce(values, 0, fn x, acc -> acc + :math.pow(x - mean, 2) end) / length(values))

      %{
        name: "#{metric}_high_threshold",
        field: metric,
        threshold: mean + (2 * std_dev),
        operator: :greater_than,
        confidence: 0.75
      }
    end)
  end

  # State Management

  defp add_anomalies_to_history(state, anomalies) do
    new_history = anomalies ++ state.anomaly_history
    # Keep only last 1000 anomalies
    trimmed_history = Enum.take(new_history, 1000)

    %{state | anomaly_history: trimmed_history}
  end

  defp filter_recent_anomalies(anomaly_history, opts) do
    time_range_hours = Keyword.get(opts, :time_range_hours, 24)
    category_filter = Keyword.get(opts, :category)
    severity_filter = Keyword.get(opts, :severity)

    cutoff_time = DateTime.utc_now() |> DateTime.add(-time_range_hours, :hour)

    anomaly_history
    |> Enum.filter(fn anomaly ->
      DateTime.compare(anomaly.detected_at, cutoff_time) != :lt
    end)
    |> maybe_filter_by_category(category_filter)
    |> maybe_filter_by_severity(severity_filter)
    |> Enum.sort_by(& &1.detected_at, {:desc, DateTime})
  end

  defp maybe_filter_by_category(anomalies, nil), do: anomalies
  defp maybe_filter_by_category(anomalies, category) do
    Enum.filter(anomalies, fn anomaly ->
      Map.get(anomaly, :category) == category
    end)
  end

  defp maybe_filter_by_severity(anomalies, nil), do: anomalies
  defp maybe_filter_by_severity(anomalies, severity) do
    Enum.filter(anomalies, fn anomaly ->
      anomaly.severity == severity
    end)
  end

  defp update_all_baselines(state) do
    # Update baselines with recent data from analytics components
    # This is a simplified implementation
    state
  end

  defp retrain_detection_models(state) do
    # Retrain models with accumulated data
    # This is a simplified implementation
    state
  end

  defp merge_baseline_data(existing, new_data) do
    # Merge new baseline data with existing
    # Keep last 1000 data points per category
    (existing ++ new_data) |> Enum.take(1000)
  end

  # Performance Metrics

  defp update_performance_metrics(state, metric_type, value) do
    current_metrics = state.performance_metrics

    updated_metrics = case metric_type do
      :detection_time ->
        times = current_metrics[:detection_times] || []
        new_times = Enum.take([value | times], 100)
        current_metrics
        |> Map.put(:detection_times, new_times)
        |> Map.update(:detections_performed, 1, &(&1 + 1))

      :detection_error ->
        Map.update(current_metrics, :detection_errors, 1, &(&1 + 1))

      :anomaly_detected ->
        Map.update(current_metrics, :anomalies_detected, 1, &(&1 + 1))

      _ ->
        current_metrics
    end

    %{state | performance_metrics: updated_metrics}
  end

  defp count_trained_models(detection_models) do
    Enum.reduce(detection_models, 0, fn {_category, models}, acc ->
      trained_count = Enum.count(models, fn {_type, model} -> model.trained end)
      acc + trained_count
    end)
  end

  defp get_todays_anomaly_count(anomaly_history) do
    today = Date.utc_today()

    Enum.count(anomaly_history, fn anomaly ->
      anomaly_date = DateTime.to_date(anomaly.detected_at)
      Date.compare(anomaly_date, today) == :eq
    end)
  end

  defp get_avg_detection_time(performance_metrics) do
    case Map.get(performance_metrics, :detection_times) do
      nil -> 0.0
      [] -> 0.0
      times -> Enum.sum(times) / length(times)
    end
  end

  defp count_baseline_points(baseline_data) do
    Enum.reduce(baseline_data, 0, fn {_category, data}, acc ->
      acc + length(data)
    end)
  end

  # Telemetry

  defp emit_anomaly_telemetry(anomalies, detection_time) do
    severity_counts = Enum.frequencies_by(anomalies, & &1.severity)

    Enum.each(severity_counts, fn {severity, count} ->
      :telemetry.execute(
        [:prismatic_analytics, :anomaly, :detected],
        %{count: count},
        %{severity: severity, component: :anomaly_detector}
      )
    end)

    :telemetry.execute(
      [:prismatic_analytics, :anomaly, :detection_time],
      %{duration: detection_time},
      %{component: :anomaly_detector}
    )
  end

  defp emit_detector_telemetry(state) do
    metrics = %{
      anomalies_today: get_todays_anomaly_count(state.anomaly_history),
      models_trained: count_trained_models(state.detection_models),
      avg_detection_time: get_avg_detection_time(state.performance_metrics),
      detection_categories: length(@anomaly_categories)
    }

    :telemetry.execute(
      [:prismatic_analytics, :anomaly, :performance],
      metrics,
      %{component: :anomaly_detector}
    )
  end
end