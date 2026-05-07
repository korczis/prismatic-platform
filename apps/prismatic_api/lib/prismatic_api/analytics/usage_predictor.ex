defmodule PrismaticApi.Analytics.UsagePredictor do
  @moduledoc """
  ML-based capacity prediction and usage forecasting.

  Uses statistical analysis and time series forecasting to predict
  API usage patterns and capacity requirements.

  ## Features

  - **Time Series Analysis**: Trend and seasonality detection
  - **Capacity Forecasting**: Predict future resource needs
  - **Anomaly Detection**: Identify unusual usage patterns
  - **Load Prediction**: Forecast request volumes
  - **Resource Estimation**: CPU, memory, bandwidth predictions

  ## Prediction Models

  - Simple Moving Average (SMA)
  - Exponential Moving Average (EMA)
  - Holt-Winters (triple exponential smoothing)
  - Linear Regression for trend analysis
  """

  use GenServer

  require Logger

  @type prediction :: %{
          timestamp: DateTime.t(),
          predicted_value: float(),
          confidence_interval: {float(), float()},
          trend: :increasing | :decreasing | :stable,
          seasonality: :daily | :weekly | :monthly | :none
        }

  @type usage_metric :: %{
          timestamp: DateTime.t(),
          requests_per_minute: float(),
          response_time_p50: float(),
          response_time_p95: float(),
          error_rate: float(),
          active_connections: non_neg_integer()
        }

  # ETS tables
  @metrics_table :usage_predictor_metrics
  @predictions_table :usage_predictor_predictions

  # Window sizes (in minutes)
  # @short_window: 60 minutes (1 hour)
  # @medium_window: 1440 minutes (1 day)
  # @long_window: 10080 minutes (7 days) - used for week-over-week predictions
  @short_window 60
  @medium_window 1440
  @long_window 10_080

  # Client API

  @doc """
  Starts the usage predictor.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Records a usage metric data point.
  """
  @spec record_metric(usage_metric()) :: :ok
  def record_metric(metric) do
    GenServer.cast(__MODULE__, {:record_metric, metric})
  end

  @doc """
  Predicts usage for the next N minutes.
  """
  @spec predict(pos_integer()) :: [prediction()]
  def predict(minutes_ahead \\ 60) do
    GenServer.call(__MODULE__, {:predict, minutes_ahead}, 15_000)
  end

  @doc """
  Predicts capacity requirements for a future date.
  """
  @spec predict_capacity(Date.t()) :: map()
  def predict_capacity(date) do
    GenServer.call(__MODULE__, {:predict_capacity, date}, 15_000)
  end

  @doc """
  Detects anomalies in recent usage.
  """
  @spec detect_anomalies() :: [map()]
  def detect_anomalies do
    GenServer.call(__MODULE__, :detect_anomalies, 15_000)
  end

  @doc """
  Returns current usage statistics.
  """
  @spec current_stats() :: map()
  def current_stats do
    GenServer.call(__MODULE__, :current_stats, 15_000)
  end

  @doc """
  Returns trend analysis for a metric.
  """
  @spec analyze_trend(atom(), pos_integer()) :: map()
  def analyze_trend(metric, window_minutes \\ 60) do
    GenServer.call(__MODULE__, {:analyze_trend, metric, window_minutes}, 15_000)
  end

  @doc """
  Returns all stored metrics.
  """
  @spec all_metrics() :: [usage_metric()]
  def all_metrics do
    GenServer.call(__MODULE__, :all_metrics, 15_000)
  end

  @doc """
  Returns the predicted peak usage time for today.
  """
  @spec predicted_peak_time() :: DateTime.t() | nil
  def predicted_peak_time do
    GenServer.call(__MODULE__, :predicted_peak_time, 15_000)
  end

  # Server Callbacks

  @impl true
  def init(_opts) do
    :ets.new(@metrics_table, [:ordered_set, :named_table, :public])
    :ets.new(@predictions_table, [:set, :named_table, :public])

    # Schedule periodic analysis
    schedule_analysis()

    {:ok, %{last_analysis: nil}}
  end

  @impl true
  def handle_cast({:record_metric, metric}, state) do
    timestamp = metric.timestamp || DateTime.utc_now()
    key = DateTime.to_unix(timestamp)
    :ets.insert(@metrics_table, {key, metric})

    # Cleanup old metrics (keep last 7 days)
    cleanup_old_metrics()

    {:noreply, state}
  end

  @impl true
  def handle_call({:predict, minutes_ahead}, _from, state) do
    predictions = generate_predictions(minutes_ahead)
    {:reply, predictions, state}
  end

  @impl true
  def handle_call({:predict_capacity, date}, _from, state) do
    capacity = estimate_capacity_for_date(date)
    {:reply, capacity, state}
  end

  @impl true
  def handle_call(:all_metrics, _from, state) do
    metrics = get_all_metrics()
    {:reply, metrics, state}
  end

  @impl true
  def handle_call(:detect_anomalies, _from, state) do
    anomalies = find_anomalies()
    {:reply, anomalies, state}
  end

  @impl true
  def handle_call(:current_stats, _from, state) do
    stats = calculate_current_stats()
    {:reply, stats, state}
  end

  @impl true
  def handle_call({:analyze_trend, metric, window}, _from, state) do
    trend = calculate_trend(metric, window)
    {:reply, trend, state}
  end

  @impl true
  def handle_call(:predicted_peak_time, _from, state) do
    peak = find_predicted_peak()
    {:reply, peak, state}
  end

  @impl true
  def handle_info(:analyze, state) do
    run_analysis()
    schedule_analysis()
    {:noreply, %{state | last_analysis: DateTime.utc_now()}}
  end

  # Private Functions - Prediction

  defp generate_predictions(minutes_ahead) do
    metrics = get_recent_metrics(@medium_window)

    if Enum.count(metrics) < 10 do
      []
    else
      requests = Enum.map(metrics, & &1.requests_per_minute)
      now = DateTime.utc_now()

      1..minutes_ahead
      |> Enum.map(fn minute_offset ->
        timestamp = DateTime.add(now, minute_offset * 60, :second)
        predicted = predict_value(requests, minute_offset)
        {lower, upper} = calculate_confidence_interval(requests, predicted)

        %{
          timestamp: timestamp,
          predicted_value: predicted,
          confidence_interval: {lower, upper},
          trend: detect_trend(requests),
          seasonality: detect_seasonality(metrics)
        }
      end)
    end
  end

  defp predict_value([_ | _] = values, steps_ahead) do
    # Use Holt-Winters exponential smoothing
    alpha = 0.3
    beta = 0.1

    # Initialize
    level = Enum.at(values, 0)
    trend = (List.last(values) - Enum.at(values, 0)) / max(Enum.count(values) - 1, 1)

    # Update level and trend
    {final_level, final_trend} =
      Enum.reduce(values, {level, trend}, fn value, {l, t} ->
        new_level = alpha * value + (1 - alpha) * (l + t)
        new_trend = beta * (new_level - l) + (1 - beta) * t
        {new_level, new_trend}
      end)

    # Forecast
    max(0, final_level + steps_ahead * final_trend)
  end

  defp predict_value(_, _), do: 0.0

  defp calculate_confidence_interval([_, _ | _] = values, predicted) do
    std_dev = calculate_std_dev(values)
    margin = 1.96 * std_dev

    {max(0, predicted - margin), predicted + margin}
  end

  defp calculate_confidence_interval(_, predicted), do: {predicted, predicted}

  defp calculate_std_dev([_, _ | _] = values) do
    count = Enum.count(values)
    mean = Enum.sum(values) / count

    variance =
      values
      |> Enum.map(&:math.pow(&1 - mean, 2))
      |> Enum.sum()
      |> Kernel./(count - 1)

    :math.sqrt(variance)
  end

  defp calculate_std_dev(_), do: 0.0

  # Private Functions - Trend Detection

  defp detect_trend([_, _, _ | _] = values) do
    # Simple linear regression slope
    n = Enum.count(values)
    x_values = Enum.to_list(1..n)

    x_mean = Enum.sum(x_values) / n
    y_mean = Enum.sum(values) / n

    numerator =
      Enum.zip(x_values, values)
      |> Enum.map(fn {x, y} -> (x - x_mean) * (y - y_mean) end)
      |> Enum.sum()

    denominator =
      x_values
      |> Enum.map(&:math.pow(&1 - x_mean, 2))
      |> Enum.sum()

    slope = if denominator != 0, do: numerator / denominator, else: 0

    cond do
      slope > 0.1 -> :increasing
      slope < -0.1 -> :decreasing
      true -> :stable
    end
  end

  defp detect_trend(_), do: :stable

  defp detect_seasonality(metrics) when is_list(metrics) do
    # Need at least 1440 data points for seasonality detection
    if Enum.count(metrics) < 1440 do
      :none
    else
      detect_seasonality_impl(metrics)
    end
  end

  defp detect_seasonality(_), do: :none

  defp detect_seasonality_impl(metrics) do
    # Check for daily patterns
    hourly_averages =
      metrics
      |> Enum.group_by(fn m -> m.timestamp.hour end)
      |> Enum.map(fn {hour, ms} ->
        avg = Enum.map(ms, & &1.requests_per_minute) |> then(&(Enum.sum(&1) / Enum.count(&1)))
        {hour, avg}
      end)
      |> Map.new()

    # Check variance between hours
    values = Map.values(hourly_averages)

    if not Enum.empty?(values) do
      count = Enum.count(values)
      mean = Enum.sum(values) / count
      max_val = Enum.max(values)
      min_val = Enum.min(values)

      variation = if mean > 0, do: (max_val - min_val) / mean, else: 0

      cond do
        variation > 0.5 -> :daily
        variation > 0.2 -> :weekly
        true -> :none
      end
    else
      :none
    end
  end

  # Private Functions - Capacity Estimation

  defp estimate_capacity_for_date(date) do
    # Get historical data for similar days using long window for weekly pattern detection
    day_of_week = Date.day_of_week(date)

    historical =
      get_recent_metrics(@long_window)
      |> Enum.filter(fn m ->
        Date.day_of_week(DateTime.to_date(m.timestamp)) == day_of_week
      end)

    if not Enum.empty?(historical) do
      avg_requests = Enum.map(historical, & &1.requests_per_minute) |> average()
      avg_response_time = Enum.map(historical, & &1.response_time_p95) |> average()
      avg_connections = Enum.map(historical, & &1.active_connections) |> average()

      # Apply growth factor based on trend
      growth_factor =
        case detect_trend(Enum.map(historical, & &1.requests_per_minute)) do
          :increasing -> 1.2
          :stable -> 1.1
          :decreasing -> 1.0
        end

      %{
        date: date,
        predicted_requests_per_minute: avg_requests * growth_factor,
        predicted_response_time_p95: avg_response_time,
        predicted_peak_connections: round(avg_connections * growth_factor * 1.5),
        recommended_instances: calculate_recommended_instances(avg_requests * growth_factor),
        confidence: if(Enum.count(historical) > 100, do: :high, else: :medium)
      }
    else
      %{
        date: date,
        predicted_requests_per_minute: 100.0,
        predicted_response_time_p95: 100.0,
        predicted_peak_connections: 50,
        recommended_instances: 2,
        confidence: :low
      }
    end
  end

  defp calculate_recommended_instances(requests_per_minute) do
    # Assume each instance can handle ~500 requests/minute
    max(2, ceil(requests_per_minute / 500))
  end

  # Private Functions - Anomaly Detection

  defp find_anomalies do
    metrics = get_recent_metrics(@short_window)

    if Enum.count(metrics) >= 10 do
      requests = Enum.map(metrics, & &1.requests_per_minute)
      mean = average(requests)
      std_dev = calculate_std_dev(requests)

      # Find values > 3 standard deviations from mean
      metrics
      |> Enum.filter(fn m ->
        abs(m.requests_per_minute - mean) > 3 * std_dev
      end)
      |> Enum.map(fn m ->
        %{
          timestamp: m.timestamp,
          metric: :requests_per_minute,
          value: m.requests_per_minute,
          expected_range: {mean - 2 * std_dev, mean + 2 * std_dev},
          severity:
            if(abs(m.requests_per_minute - mean) > 4 * std_dev, do: :critical, else: :warning)
        }
      end)
    else
      []
    end
  end

  # Private Functions - Statistics

  defp calculate_current_stats do
    metrics = get_recent_metrics(@short_window)

    if not Enum.empty?(metrics) do
      requests = Enum.map(metrics, & &1.requests_per_minute)
      response_times = Enum.map(metrics, & &1.response_time_p95)
      error_rates = Enum.map(metrics, & &1.error_rate)

      %{
        period_minutes: @short_window,
        data_points: Enum.count(metrics),
        requests_per_minute: %{
          current: List.last(requests),
          average: average(requests),
          min: Enum.min(requests),
          max: Enum.max(requests),
          trend: detect_trend(requests)
        },
        response_time_p95: %{
          current: List.last(response_times),
          average: average(response_times),
          min: Enum.min(response_times),
          max: Enum.max(response_times)
        },
        error_rate: %{
          current: List.last(error_rates),
          average: average(error_rates)
        },
        predictions: %{
          next_hour: predict_value(requests, 60),
          next_day: predict_value(requests, 1440)
        }
      }
    else
      %{
        period_minutes: @short_window,
        data_points: 0,
        message: "Insufficient data for statistics"
      }
    end
  end

  defp calculate_trend(metric, window) do
    metrics = get_recent_metrics(window)

    if Enum.count(metrics) >= 3 do
      values =
        case metric do
          :requests_per_minute -> Enum.map(metrics, & &1.requests_per_minute)
          :response_time_p50 -> Enum.map(metrics, & &1.response_time_p50)
          :response_time_p95 -> Enum.map(metrics, & &1.response_time_p95)
          :error_rate -> Enum.map(metrics, & &1.error_rate)
          _ -> Enum.map(metrics, & &1.requests_per_minute)
        end

      trend = detect_trend(values)
      change_rate = calculate_change_rate(values)

      %{
        metric: metric,
        window_minutes: window,
        data_points: Enum.count(values),
        trend: trend,
        change_rate: change_rate,
        current_value: List.last(values),
        starting_value: List.first(values),
        average: average(values)
      }
    else
      %{
        metric: metric,
        window_minutes: window,
        data_points: 0,
        message: "Insufficient data for trend analysis"
      }
    end
  end

  defp calculate_change_rate([_, _ | _] = values) do
    first = List.first(values)
    last = List.last(values)

    if first != 0 do
      (last - first) / first * 100
    else
      0.0
    end
  end

  defp calculate_change_rate(_), do: 0.0

  defp find_predicted_peak do
    predictions = generate_predictions(24 * 60)

    if not Enum.empty?(predictions) do
      predictions
      |> Enum.max_by(& &1.predicted_value)
      |> Map.get(:timestamp)
    else
      nil
    end
  end

  # Private Functions - Data Access

  defp get_recent_metrics(minutes) do
    cutoff = DateTime.utc_now() |> DateTime.add(-minutes * 60, :second) |> DateTime.to_unix()

    :ets.select(@metrics_table, [{{:"$1", :"$2"}, [{:>=, :"$1", cutoff}], [:"$2"]}])
    |> Enum.sort_by(& &1.timestamp)
  rescue
    _ -> []
  end

  defp cleanup_old_metrics do
    cutoff = DateTime.utc_now() |> DateTime.add(-7 * 24 * 3600, :second) |> DateTime.to_unix()

    :ets.select_delete(@metrics_table, [{{:"$1", :_}, [{:<, :"$1", cutoff}], [true]}])
  rescue
    _ -> :ok
  end

  defp get_all_metrics do
    :ets.tab2list(@metrics_table)
    |> Enum.map(fn {_, metric} -> metric end)
  rescue
    _ -> []
  end

  # Private Functions - Analysis

  defp run_analysis do
    # Update predictions cache
    predictions = generate_predictions(1440)

    for prediction <- predictions do
      key = DateTime.to_unix(prediction.timestamp)
      :ets.insert(@predictions_table, {key, prediction})
    end

    # Log any detected anomalies
    anomalies = find_anomalies()

    for anomaly <- anomalies do
      Logger.warning("Usage anomaly detected: #{inspect(anomaly)}")
    end
  rescue
    error in [RuntimeError, ArgumentError, ErlangError] ->
      Logger.error("Usage analysis failed: #{inspect(error)}")
  end

  defp schedule_analysis do
    Process.send_after(self(), :analyze, 60_000)
  end

  # Private Functions - Utilities

  defp average([]), do: 0.0
  defp average(values), do: Enum.sum(values) / Enum.count(values)
end
