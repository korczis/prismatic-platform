defmodule PrismaticTelemetry.PerformancePredictor do
  @moduledoc """
  GenServer for predictive performance analysis and failure detection.

  Uses statistical models and time series analysis to predict system performance
  degradation and potential failures before they occur. Provides early warning
  alerts and capacity planning insights.
  """

  use GenServer
  require Logger

  @type metric_data :: %{
          timestamp: DateTime.t(),
          value: float(),
          metadata: map()
        }

  @type prediction :: %{
          metric: atom(),
          current_value: float(),
          predicted_value: float(),
          confidence: float(),
          prediction_horizon: pos_integer(),
          alert_level: :info | :warning | :critical,
          recommendations: [String.t()]
        }

  @type model_state :: %{
          data_points: [metric_data()],
          trend_coefficient: float(),
          seasonal_patterns: map(),
          anomaly_threshold: float(),
          last_prediction: DateTime.t()
        }

  # Default configuration
  @default_config %{
    max_data_points: 1440,  # 24 hours of minute-level data
    prediction_horizon_minutes: 60,  # Predict 1 hour ahead
    update_interval_minutes: 5,
    min_data_points: 30,
    trend_sensitivity: 0.1,
    seasonal_window_hours: 24,
    alert_thresholds: %{
      warning: 0.8,  # 80% of capacity
      critical: 0.95  # 95% of capacity
    }
  }

  # Metrics to track and predict
  @tracked_metrics [
    :cpu_usage,
    :memory_usage,
    :disk_usage,
    :response_time,
    :error_rate,
    :request_volume,
    :queue_depth,
    :connection_count
  ]

  # ============================================================================
  # Public API
  # ============================================================================

  @spec start_link(keyword()) :: {:ok, pid()} | {:error, term()}
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @spec record_metric(atom(), float(), map()) :: :ok
  def record_metric(metric, value, metadata \\ %{}) do
    GenServer.cast(__MODULE__, {:record_metric, metric, value, metadata})
  end

  @spec get_prediction(atom()) :: {:ok, prediction()} | {:error, term()}
  def get_prediction(metric) do
    GenServer.call(__MODULE__, {:get_prediction, metric}, 5_000)
  end

  @spec get_all_predictions() :: [prediction()]
  def get_all_predictions do
    GenServer.call(__MODULE__, :get_all_predictions, 5_000)
  end

  @spec get_capacity_forecast(atom(), pos_integer()) :: {:ok, [prediction()]} | {:error, term()}
  def get_capacity_forecast(metric, horizon_hours \\ 24) do
    GenServer.call(__MODULE__, {:get_capacity_forecast, metric, horizon_hours}, 5_000)
  end

  @spec get_model_diagnostics(atom()) :: {:ok, map()} | {:error, term()}
  def get_model_diagnostics(metric) do
    GenServer.call(__MODULE__, {:get_model_diagnostics, metric}, 5_000)
  end

  @spec configure(map()) :: :ok
  def configure(config) do
    GenServer.cast(__MODULE__, {:configure, config})
  end

  # ============================================================================
  # GenServer Callbacks
  # ============================================================================

  @impl true
  def init(opts) do
    config = Map.merge(@default_config, Map.new(opts))

    # Initialize model state for each tracked metric
    models =
      @tracked_metrics
      |> Enum.map(fn metric ->
        {metric, %{
          data_points: [],
          trend_coefficient: 0.0,
          seasonal_patterns: %{},
          anomaly_threshold: 2.0,
          last_prediction: DateTime.utc_now()
        }}
      end)
      |> Enum.into(%{})

    state = %{
      config: config,
      models: models,
      predictions: %{},
      last_update: DateTime.utc_now()
    }

    # Schedule periodic model updates
    schedule_model_update(config.update_interval_minutes * 60_000)

    {:ok, state}
  end

  @impl true
  def handle_cast({:record_metric, metric, value, metadata}, state) do
    if metric in @tracked_metrics do
      new_state = update_model_data(state, metric, value, metadata)
      {:noreply, new_state}
    else
      Logger.warning("Unknown metric for prediction: #{inspect(metric)}")
      {:noreply, state}
    end
  end

  @impl true
  def handle_cast({:configure, config}, state) do
    new_config = Map.merge(state.config, config)
    Logger.info("PerformancePredictor configuration updated", new_config: new_config)
    {:noreply, %{state | config: new_config}}
  end

  @impl true
  def handle_call({:get_prediction, metric}, _from, state) do
    case Map.get(state.predictions, metric) do
      nil ->
        {:reply, {:error, :no_prediction_available}, state}
      prediction ->
        {:reply, {:ok, prediction}, state}
    end
  end

  @impl true
  def handle_call(:get_all_predictions, _from, state) do
    predictions = Map.values(state.predictions)
    {:reply, predictions, state}
  end

  @impl true
  def handle_call({:get_capacity_forecast, metric, horizon_hours}, _from, state) do
    case get_model(state, metric) do
      nil ->
        {:reply, {:error, :no_model_available}, state}
      model ->
        forecast = generate_capacity_forecast(model, metric, horizon_hours, state.config)
        {:reply, {:ok, forecast}, state}
    end
  end

  @impl true
  def handle_call({:get_model_diagnostics, metric}, _from, state) do
    case get_model(state, metric) do
      nil ->
        {:reply, {:error, :no_model_available}, state}
      model ->
        diagnostics = calculate_model_diagnostics(model, metric)
        {:reply, {:ok, diagnostics}, state}
    end
  end

  @impl true
  def handle_info(:update_models, state) do
    new_state = update_all_models(state)

    # Schedule next update
    schedule_model_update(state.config.update_interval_minutes * 60_000)

    {:noreply, new_state}
  end

  # ============================================================================
  # Private Implementation
  # ============================================================================

  @spec schedule_model_update(pos_integer()) :: reference()
  defp schedule_model_update(interval_ms) do
    Process.send_after(self(), :update_models, interval_ms)
  end

  @spec update_model_data(map(), atom(), float(), map()) :: map()
  defp update_model_data(state, metric, value, metadata) do
    model = get_model(state, metric) || %{
      data_points: [],
      trend_coefficient: 0.0,
      seasonal_patterns: %{},
      anomaly_threshold: 2.0,
      last_prediction: DateTime.utc_now()
    }

    data_point = %{
      timestamp: DateTime.utc_now(),
      value: value,
      metadata: metadata
    }

    # Add new data point and maintain window size
    updated_data_points =
      [data_point | model.data_points]
      |> Enum.take(state.config.max_data_points)

    updated_model = %{model | data_points: updated_data_points}
    updated_models = Map.put(state.models, metric, updated_model)

    %{state | models: updated_models}
  end

  @spec get_model(map(), atom()) :: model_state() | nil
  defp get_model(state, metric) do
    Map.get(state.models, metric)
  end

  @spec update_all_models(map()) :: map()
  defp update_all_models(state) do
    updated_models =
      state.models
      |> Enum.map(fn {metric, model} -> {metric, update_model(model, state.config)} end)
      |> Enum.into(%{})

    # Generate predictions for all models
    predictions =
      updated_models
      |> Enum.map(fn {metric, model} ->
        {metric, generate_prediction(model, metric, state.config)}
      end)
      |> Enum.filter(fn {_metric, prediction} -> prediction != nil end)
      |> Enum.into(%{})

    # Emit telemetry events for predictions
    emit_prediction_telemetry(predictions)

    %{state | models: updated_models, predictions: predictions, last_update: DateTime.utc_now()}
  end

  @spec update_model(model_state(), map()) :: model_state()
  defp update_model(model, config) do
    if length(model.data_points) >= config.min_data_points do
      model
      |> calculate_trend_coefficient(config)
      |> detect_seasonal_patterns(config)
      |> update_anomaly_threshold(config)
    else
      model
    end
  end

  @spec calculate_trend_coefficient(model_state(), map()) :: model_state()
  defp calculate_trend_coefficient(model, _config) do
    data_points = Enum.reverse(model.data_points)

    n = Enum.count(data_points)

    if n >= 10 do
      # Simple linear regression
      x_values = Enum.with_index(data_points, fn _, i -> i end)
      y_values = Enum.map(data_points, & &1.value)

      x_mean = Enum.sum(x_values) / n
      y_mean = Enum.sum(y_values) / n

      numerator =
        Enum.zip(x_values, y_values)
        |> Enum.map(fn {x, y} -> (x - x_mean) * (y - y_mean) end)
        |> Enum.sum()

      denominator =
        x_values
        |> Enum.map(fn x -> (x - x_mean) * (x - x_mean) end)
        |> Enum.sum()

      trend_coefficient = if denominator != 0, do: numerator / denominator, else: 0.0

      %{model | trend_coefficient: trend_coefficient}
    else
      model
    end
  end

  @spec detect_seasonal_patterns(model_state(), map()) :: model_state()
  defp detect_seasonal_patterns(model, _config) do
    # Detect hourly patterns
    hourly_patterns =
      model.data_points
      |> Enum.group_by(fn point -> point.timestamp.hour end)
      |> Enum.map(fn {hour, points} ->
        avg_value = points |> Enum.map(& &1.value) |> Enum.sum() |> (&(&1 / length(points))).()
        {hour, avg_value}
      end)
      |> Enum.into(%{})

    # Detect daily patterns
    daily_patterns =
      model.data_points
      |> Enum.group_by(fn point -> Date.day_of_week(point.timestamp) end)
      |> Enum.map(fn {day, points} ->
        avg_value = points |> Enum.map(& &1.value) |> Enum.sum() |> (&(&1 / length(points))).()
        {day, avg_value}
      end)
      |> Enum.into(%{})

    seasonal_patterns = %{
      hourly: hourly_patterns,
      daily: daily_patterns
    }

    %{model | seasonal_patterns: seasonal_patterns}
  end

  @spec update_anomaly_threshold(model_state(), map()) :: model_state()
  defp update_anomaly_threshold(model, _config) do
    if length(model.data_points) >= 30 do
      values = Enum.map(model.data_points, & &1.value)
      mean = Enum.sum(values) / length(values)
      variance = Enum.sum(Enum.map(values, fn v -> (v - mean) * (v - mean) end)) / length(values)
      std_dev = :math.sqrt(variance)

      # Use 2 standard deviations as anomaly threshold
      anomaly_threshold = std_dev * 2

      %{model | anomaly_threshold: anomaly_threshold}
    else
      model
    end
  end

  @spec generate_prediction(model_state(), atom(), map()) :: prediction() | nil
  defp generate_prediction(model, metric, config) do
    if length(model.data_points) >= config.min_data_points do
      current_data = List.first(model.data_points)
      current_value = current_data.value

      # Apply trend prediction
      trend_prediction = current_value + (model.trend_coefficient * config.prediction_horizon_minutes)

      # Apply seasonal adjustment
      now = DateTime.utc_now()
      future_time = DateTime.add(now, config.prediction_horizon_minutes, :minute)
      seasonal_factor = get_seasonal_factor(model.seasonal_patterns, future_time)

      predicted_value = trend_prediction * seasonal_factor

      # Calculate confidence based on recent prediction accuracy
      confidence = calculate_prediction_confidence(model, config)

      # Determine alert level
      alert_level = determine_alert_level(predicted_value, config)

      # Generate recommendations
      recommendations = generate_recommendations(metric, current_value, predicted_value, alert_level)

      %{
        metric: metric,
        current_value: current_value,
        predicted_value: predicted_value,
        confidence: confidence,
        prediction_horizon: config.prediction_horizon_minutes,
        alert_level: alert_level,
        recommendations: recommendations,
        generated_at: DateTime.utc_now()
      }
    else
      nil
    end
  end

  @spec get_seasonal_factor(map(), DateTime.t()) :: float()
  defp get_seasonal_factor(seasonal_patterns, datetime) do
    hourly_factor = Map.get(seasonal_patterns.hourly || %{}, datetime.hour, 1.0)
    daily_factor = Map.get(seasonal_patterns.daily || %{}, Date.day_of_week(datetime), 1.0)

    # Combine factors (simple average for now)
    (hourly_factor + daily_factor) / 2.0
  end

  @spec calculate_prediction_confidence(model_state(), map()) :: float()
  defp calculate_prediction_confidence(model, _config) do
    # Simple confidence based on data availability and trend stability
    data_points_factor = min(length(model.data_points) / 100, 1.0)
    trend_stability_factor = max(0.0, 1.0 - abs(model.trend_coefficient))

    (data_points_factor + trend_stability_factor) / 2.0
  end

  @spec determine_alert_level(float(), map()) :: :info | :warning | :critical
  defp determine_alert_level(predicted_value, config) do
    thresholds = config.alert_thresholds

    cond do
      predicted_value >= thresholds.critical -> :critical
      predicted_value >= thresholds.warning -> :warning
      true -> :info
    end
  end

  @spec generate_recommendations(atom(), float(), float(), atom()) :: [String.t()]
  defp generate_recommendations(metric, current_value, predicted_value, alert_level) do
    base_recommendations = case alert_level do
      :critical ->
        ["Immediate action required - predicted value exceeds critical threshold"]
      :warning ->
        ["Monitor closely - predicted value approaching warning threshold"]
      :info ->
        ["No immediate action required"]
    end

    metric_specific = case metric do
      :cpu_usage ->
        if predicted_value > 80, do: ["Consider scaling CPU resources"], else: []
      :memory_usage ->
        if predicted_value > 80, do: ["Consider increasing memory allocation"], else: []
      :disk_usage ->
        if predicted_value > 80, do: ["Consider disk cleanup or expansion"], else: []
      :response_time ->
        if predicted_value > current_value * 1.5, do: ["Investigate response time degradation"], else: []
      :error_rate ->
        if predicted_value > current_value * 1.2, do: ["Investigate potential system issues"], else: []
      _ ->
        []
    end

    base_recommendations ++ metric_specific
  end

  @spec generate_capacity_forecast(model_state(), atom(), pos_integer(), map()) :: [prediction()]
  defp generate_capacity_forecast(model, metric, horizon_hours, config) do
    if length(model.data_points) >= config.min_data_points do
      intervals = horizon_hours * 4  # 15-minute intervals

      Enum.map(1..intervals, fn i ->
        minutes_ahead = i * 15
        future_time = DateTime.add(DateTime.utc_now(), minutes_ahead, :minute)

        current_value = List.first(model.data_points).value
        trend_prediction = current_value + (model.trend_coefficient * minutes_ahead)
        seasonal_factor = get_seasonal_factor(model.seasonal_patterns, future_time)
        predicted_value = trend_prediction * seasonal_factor

        confidence = calculate_prediction_confidence(model, config)
        alert_level = determine_alert_level(predicted_value, config)

        %{
          metric: metric,
          current_value: current_value,
          predicted_value: predicted_value,
          confidence: confidence,
          prediction_horizon: minutes_ahead,
          alert_level: alert_level,
          recommendations: [],
          generated_at: DateTime.utc_now(),
          forecast_time: future_time
        }
      end)
    else
      []
    end
  end

  @spec calculate_model_diagnostics(model_state(), atom()) :: map()
  defp calculate_model_diagnostics(model, metric) do
    data_count = length(model.data_points)

    recent_values = model.data_points |> Enum.take(10) |> Enum.map(& &1.value)
    avg_recent = if recent_values != [], do: Enum.sum(recent_values) / length(recent_values), else: 0

    %{
      metric: metric,
      data_points_count: data_count,
      trend_coefficient: model.trend_coefficient,
      anomaly_threshold: model.anomaly_threshold,
      last_prediction: model.last_prediction,
      recent_average: avg_recent,
      seasonal_patterns_detected: map_size(model.seasonal_patterns),
      model_health: if(data_count >= 30, do: :healthy, else: :insufficient_data)
    }
  end

  @spec emit_prediction_telemetry(map()) :: :ok
  defp emit_prediction_telemetry(predictions) do
    Enum.each(predictions, fn {metric, prediction} ->
      :telemetry.execute(
        [:prismatic, :performance_predictor, :prediction_generated],
        %{
          current_value: prediction.current_value,
          predicted_value: prediction.predicted_value,
          confidence: prediction.confidence
        },
        %{
          metric: metric,
          alert_level: prediction.alert_level,
          prediction_horizon: prediction.prediction_horizon
        }
      )

      # Emit alert if critical
      if prediction.alert_level == :critical do
        PrismaticTelemetry.debug("Critical performance prediction", %{
          metric: metric,
          current_value: prediction.current_value,
          predicted_value: prediction.predicted_value,
          recommendations: prediction.recommendations
        })
      end
    end)

    :ok
  end
end
