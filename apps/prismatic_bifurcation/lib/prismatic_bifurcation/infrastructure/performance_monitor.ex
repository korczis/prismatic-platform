defmodule PrismaticBifurcation.Infrastructure.PerformanceMonitor do
  @moduledoc """
  Performance Monitoring and Alerting for Bifurcation Detection Infrastructure.

  Provides comprehensive monitoring capabilities:
  - Real-time performance metrics collection
  - Threshold-based alerting
  - Performance regression detection
  - Resource utilization tracking
  - SLA compliance monitoring

  ## Metrics Collected

  - Detection latency (p50, p95, p99)
  - Throughput (detections/second)
  - Memory usage
  - Queue depths
  - Error rates
  - Validation success rates

  ## Alert Channels

  - Logger (default)
  - PubSub broadcasts
  - Custom callbacks
  - Phoenix.PubSub integration

  ## Examples

      # Start monitor
      {:ok, pid} = PerformanceMonitor.start_link(name: :bifurcation_monitor)

      # Record metric
      PerformanceMonitor.record_metric(:detection_latency, 150)

      # Set alert threshold
      PerformanceMonitor.set_threshold(:detection_latency_p99, 500, :warning)

      # Get current metrics
      metrics = PerformanceMonitor.get_metrics()

  """

  use GenServer
  require Logger

  @typedoc "Metric name"
  @type metric_name :: atom()

  @typedoc "Alert severity"
  @type severity :: :info | :warning | :critical | :emergency

  @typedoc "Alert definition"
  @type alert :: %{
          id: String.t(),
          metric: metric_name(),
          severity: severity(),
          threshold: number(),
          current_value: number(),
          message: String.t(),
          timestamp: DateTime.t(),
          acknowledged: boolean()
        }

  @typedoc "Metric statistics"
  @type metric_stats :: %{
          count: non_neg_integer(),
          sum: number(),
          min: number(),
          max: number(),
          mean: float(),
          p50: float(),
          p95: float(),
          p99: float(),
          last_value: number(),
          last_update: DateTime.t()
        }

  # Default thresholds
  @default_thresholds %{
    detection_latency_p99: {500, :warning},
    detection_latency_max: {1000, :critical},
    error_rate: {0.05, :warning},
    error_rate_critical: {0.1, :critical},
    memory_mb: {1024, :warning},
    queue_depth: {1000, :warning},
    validation_failure_rate: {0.1, :warning}
  }

  # Metric retention
  @max_metric_points 10000
  @aggregation_window_seconds 60

  # ============================================================================
  # Client API
  # ============================================================================

  @doc """
  Start the performance monitor GenServer.

  ## Options

  - `:name` - Process name (default: __MODULE__)
  - `:thresholds` - Custom alert thresholds
  - `:pubsub` - Phoenix.PubSub module for broadcasts
  - `:alert_topic` - Topic for alert broadcasts

  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Record a metric value.

  ## Examples

      PerformanceMonitor.record_metric(:detection_latency, 150)
      PerformanceMonitor.record_metric(:throughput, 42.5)

  """
  @spec record_metric(metric_name(), number(), keyword()) :: :ok
  def record_metric(metric, value, opts \\ []) do
    server = Keyword.get(opts, :server, __MODULE__)
    GenServer.cast(server, {:record_metric, metric, value, DateTime.utc_now()})
  end

  @doc """
  Record multiple metrics at once.

  More efficient than individual calls for batch updates.

  """
  @spec record_metrics(map(), keyword()) :: :ok
  def record_metrics(metrics_map, opts \\ []) do
    server = Keyword.get(opts, :server, __MODULE__)
    timestamp = DateTime.utc_now()
    GenServer.cast(server, {:record_metrics, metrics_map, timestamp})
  end

  @doc """
  Record a timed operation.

  Convenience function that measures execution time and records it.

  ## Examples

      result = PerformanceMonitor.time(:detection_latency, fn ->
        perform_detection(data)
      end)

  """
  @spec time(metric_name(), function(), keyword()) :: term()
  def time(metric, fun, opts \\ []) do
    start_time = System.monotonic_time(:microsecond)
    result = fun.()
    end_time = System.monotonic_time(:microsecond)

    duration_ms = (end_time - start_time) / 1000
    record_metric(metric, duration_ms, opts)

    result
  end

  @doc """
  Get current metrics summary.

  ## Options

  - `:metrics` - List of specific metrics to return
  - `:include_raw` - Include raw data points (default: false)

  """
  @spec get_metrics(keyword()) :: map()
  def get_metrics(opts \\ []) do
    server = Keyword.get(opts, :server, __MODULE__)
    GenServer.call(server, {:get_metrics, opts})
  end

  @doc """
  Get a specific metric's statistics.
  """
  @spec get_metric(metric_name(), keyword()) :: metric_stats() | nil
  def get_metric(metric, opts \\ []) do
    server = Keyword.get(opts, :server, __MODULE__)
    GenServer.call(server, {:get_metric, metric})
  end

  @doc """
  Set an alert threshold.

  ## Examples

      PerformanceMonitor.set_threshold(:detection_latency_p99, 500, :warning)
      PerformanceMonitor.set_threshold(:error_rate, 0.05, :critical)

  """
  @spec set_threshold(metric_name(), number(), severity(), keyword()) :: :ok
  def set_threshold(metric, threshold, severity, opts \\ []) do
    server = Keyword.get(opts, :server, __MODULE__)
    GenServer.call(server, {:set_threshold, metric, threshold, severity})
  end

  @doc """
  Get active alerts.

  Returns list of alerts that are currently triggered.

  """
  @spec get_alerts(keyword()) :: [alert()]
  def get_alerts(opts \\ []) do
    server = Keyword.get(opts, :server, __MODULE__)
    GenServer.call(server, :get_alerts)
  end

  @doc """
  Acknowledge an alert.

  Prevents repeated notifications for the same condition.

  """
  @spec acknowledge_alert(String.t(), keyword()) :: :ok | {:error, :not_found}
  def acknowledge_alert(alert_id, opts \\ []) do
    server = Keyword.get(opts, :server, __MODULE__)
    GenServer.call(server, {:acknowledge_alert, alert_id})
  end

  @doc """
  Register an alert callback.

  Callback is invoked when new alerts are triggered.

  """
  @spec register_alert_callback(function(), keyword()) :: :ok
  def register_alert_callback(callback, opts \\ []) do
    server = Keyword.get(opts, :server, __MODULE__)
    GenServer.call(server, {:register_callback, callback})
  end

  @doc """
  Get performance report.

  Generates a comprehensive performance report for the specified time range.

  """
  @spec get_report(keyword()) :: map()
  def get_report(opts \\ []) do
    server = Keyword.get(opts, :server, __MODULE__)
    GenServer.call(server, {:get_report, opts})
  end

  @doc """
  Reset all metrics.
  """
  @spec reset(keyword()) :: :ok
  def reset(opts \\ []) do
    server = Keyword.get(opts, :server, __MODULE__)
    GenServer.call(server, :reset)
  end

  # ============================================================================
  # GenServer Callbacks
  # ============================================================================

  @impl true
  def init(opts) do
    thresholds =
      Keyword.get(opts, :thresholds, %{})
      |> Map.merge(@default_thresholds)

    state = %{
      metrics: %{},
      thresholds: thresholds,
      alerts: [],
      alert_callbacks: [],
      pubsub: Keyword.get(opts, :pubsub),
      alert_topic: Keyword.get(opts, :alert_topic, "bifurcation:alerts"),
      start_time: DateTime.utc_now()
    }

    # Schedule periodic aggregation
    :timer.send_interval(@aggregation_window_seconds * 1000, :aggregate_metrics)

    {:ok, state}
  end

  @impl true
  def handle_cast({:record_metric, metric, value, timestamp}, state) do
    new_metrics = update_metric(state.metrics, metric, value, timestamp)

    # Check thresholds
    new_state = %{state | metrics: new_metrics}
    new_state = check_thresholds(new_state, metric, value)

    {:noreply, new_state}
  end

  @impl true
  def handle_cast({:record_metrics, metrics_map, timestamp}, state) do
    new_metrics =
      Enum.reduce(metrics_map, state.metrics, fn {metric, value}, acc ->
        update_metric(acc, metric, value, timestamp)
      end)

    # Check thresholds for all updated metrics
    new_state = %{state | metrics: new_metrics}

    new_state =
      Enum.reduce(metrics_map, new_state, fn {metric, value}, acc ->
        check_thresholds(acc, metric, value)
      end)

    {:noreply, new_state}
  end

  @impl true
  def handle_call({:get_metrics, opts}, _from, state) do
    requested_metrics = Keyword.get(opts, :metrics)
    include_raw = Keyword.get(opts, :include_raw, false)

    metrics =
      if requested_metrics do
        state.metrics
        |> Enum.filter(fn {k, _} -> k in requested_metrics end)
        |> Map.new()
      else
        state.metrics
      end

    summary =
      metrics
      |> Enum.map(fn {metric, data} ->
        stats = compute_stats(data, include_raw)
        {metric, stats}
      end)
      |> Map.new()

    {:reply, summary, state}
  end

  @impl true
  def handle_call({:get_metric, metric}, _from, state) do
    case Map.get(state.metrics, metric) do
      nil ->
        {:reply, nil, state}

      data ->
        stats = compute_stats(data, false)
        {:reply, stats, state}
    end
  end

  @impl true
  def handle_call({:set_threshold, metric, threshold, severity}, _from, state) do
    new_thresholds = Map.put(state.thresholds, metric, {threshold, severity})
    {:reply, :ok, %{state | thresholds: new_thresholds}}
  end

  @impl true
  def handle_call(:get_alerts, _from, state) do
    {:reply, state.alerts, state}
  end

  @impl true
  def handle_call({:acknowledge_alert, alert_id}, _from, state) do
    case Enum.find_index(state.alerts, fn a -> a.id == alert_id end) do
      nil ->
        {:reply, {:error, :not_found}, state}

      index ->
        new_alerts = List.update_at(state.alerts, index, fn a -> %{a | acknowledged: true} end)
        {:reply, :ok, %{state | alerts: new_alerts}}
    end
  end

  @impl true
  def handle_call({:register_callback, callback}, _from, state) do
    {:reply, :ok, %{state | alert_callbacks: [callback | state.alert_callbacks]}}
  end

  @impl true
  def handle_call({:get_report, opts}, _from, state) do
    time_range = Keyword.get(opts, :time_range, :all)

    report = generate_report(state, time_range)
    {:reply, report, state}
  end

  @impl true
  def handle_call(:reset, _from, state) do
    {:reply, :ok, %{state | metrics: %{}, alerts: []}}
  end

  @impl true
  def handle_info(:aggregate_metrics, state) do
    # Aggregate and prune old metrics
    now = DateTime.utc_now()

    new_metrics =
      state.metrics
      |> Enum.map(fn {metric, data} ->
        pruned = prune_old_data(data, now)
        {metric, pruned}
      end)
      |> Map.new()

    {:noreply, %{state | metrics: new_metrics}}
  end

  # ============================================================================
  # Private Implementation
  # ============================================================================

  defp update_metric(metrics, metric, value, timestamp) do
    data_point = %{value: value, timestamp: timestamp}

    Map.update(metrics, metric, [data_point], fn existing ->
      [data_point | existing]
      |> Enum.take(@max_metric_points)
    end)
  end

  defp compute_stats(data, include_raw) do
    values = Enum.map(data, & &1.value)
    count = length(values)

    if count == 0 do
      nil
    else
      sorted = Enum.sort(values)

      stats = %{
        count: count,
        sum: Enum.sum(values),
        min: List.first(sorted),
        max: List.last(sorted),
        mean: Enum.sum(values) / count,
        p50: percentile(sorted, 0.5),
        p95: percentile(sorted, 0.95),
        p99: percentile(sorted, 0.99),
        last_value: List.first(data).value,
        last_update: List.first(data).timestamp
      }

      if include_raw do
        Map.put(stats, :raw_data, data)
      else
        stats
      end
    end
  end

  defp percentile(sorted, p) do
    n = length(sorted)

    if n == 0 do
      0.0
    else
      k = (n - 1) * p
      f = floor(k)
      c = ceil(k)

      if f == c do
        Enum.at(sorted, f)
      else
        lower = Enum.at(sorted, f)
        upper = Enum.at(sorted, c)
        lower + (upper - lower) * (k - f)
      end
    end
  end

  defp check_thresholds(state, metric, value) do
    # Check various threshold variants
    thresholds_to_check = [
      {metric, Map.get(state.thresholds, metric)},
      {:"#{metric}_p99", Map.get(state.thresholds, :"#{metric}_p99")},
      {:"#{metric}_max", Map.get(state.thresholds, :"#{metric}_max")}
    ]

    Enum.reduce(thresholds_to_check, state, fn
      {_name, nil}, acc ->
        acc

      {name, {threshold, severity}}, acc ->
        # For percentile thresholds, compute the percentile
        check_value =
          case Atom.to_string(name) do
            s when binary_part(s, byte_size(s) - 4, 4) == "_p99" ->
              case Map.get(acc.metrics, metric) do
                nil ->
                  value

                data ->
                  values = data |> Enum.map(& &1.value) |> Enum.sort()
                  percentile(values, 0.99)
              end

            s when binary_part(s, byte_size(s) - 4, 4) == "_max" ->
              case Map.get(acc.metrics, metric) do
                nil ->
                  value

                data ->
                  data |> Enum.map(& &1.value) |> Enum.max()
              end

            _ ->
              value
          end

        if exceeds_threshold?(check_value, threshold) do
          create_alert(acc, name, severity, threshold, check_value)
        else
          # Clear existing alert if threshold no longer exceeded
          clear_alert(acc, name)
        end
    end)
  end

  defp exceeds_threshold?(value, threshold) when is_number(value) and is_number(threshold) do
    value > threshold
  end

  defp exceeds_threshold?(_, _), do: false

  defp create_alert(state, metric, severity, threshold, current_value) do
    alert_id = "#{metric}_#{System.system_time(:millisecond)}"

    # Check if similar alert already exists
    existing =
      Enum.find(state.alerts, fn a ->
        a.metric == metric and not a.acknowledged
      end)

    if existing do
      # Update existing alert
      new_alerts =
        Enum.map(state.alerts, fn a ->
          if a.id == existing.id do
            %{a | current_value: current_value, timestamp: DateTime.utc_now()}
          else
            a
          end
        end)

      %{state | alerts: new_alerts}
    else
      # Create new alert
      alert = %{
        id: alert_id,
        metric: metric,
        severity: severity,
        threshold: threshold,
        current_value: current_value,
        message: "#{metric} exceeded threshold: #{current_value} > #{threshold}",
        timestamp: DateTime.utc_now(),
        acknowledged: false
      }

      # Notify callbacks
      Enum.each(state.alert_callbacks, fn callback ->
        try do
          callback.(alert)
        rescue
          _ -> :ok
        end
      end)

      # Log alert
      log_alert(alert)

      # Broadcast via PubSub if configured
      if state.pubsub do
        Phoenix.PubSub.broadcast(state.pubsub, state.alert_topic, {:alert, alert})
      end

      %{state | alerts: [alert | state.alerts]}
    end
  end

  defp clear_alert(state, metric) do
    new_alerts =
      Enum.reject(state.alerts, fn a ->
        a.metric == metric and not a.acknowledged
      end)

    %{state | alerts: new_alerts}
  end

  defp log_alert(alert) do
    message = "[PerformanceMonitor] #{alert.severity}: #{alert.message}"

    case alert.severity do
      :emergency -> Logger.emergency(message)
      :critical -> Logger.error(message)
      :warning -> Logger.warning(message)
      :info -> Logger.info(message)
    end
  end

  defp prune_old_data(data, now) do
    # Keep data from last hour
    cutoff = DateTime.add(now, -3600, :second)

    Enum.filter(data, fn %{timestamp: ts} ->
      DateTime.compare(ts, cutoff) == :gt
    end)
    |> Enum.take(@max_metric_points)
  end

  defp generate_report(state, time_range) do
    now = DateTime.utc_now()
    uptime = DateTime.diff(now, state.start_time, :second)

    # Compute overall stats
    metric_summaries =
      state.metrics
      |> Enum.map(fn {metric, data} ->
        stats = compute_stats(filter_by_time_range(data, time_range, now), false)
        {metric, stats}
      end)
      |> Enum.reject(fn {_, s} -> is_nil(s) end)
      |> Map.new()

    # Alert summary
    alert_summary = %{
      total: length(state.alerts),
      by_severity:
        state.alerts
        |> Enum.group_by(& &1.severity)
        |> Enum.map(fn {sev, alerts} -> {sev, length(alerts)} end)
        |> Map.new(),
      acknowledged: Enum.count(state.alerts, & &1.acknowledged),
      unacknowledged: Enum.count(state.alerts, &(not &1.acknowledged))
    }

    %{
      generated_at: now,
      time_range: time_range,
      uptime_seconds: uptime,
      metrics: metric_summaries,
      alerts: alert_summary,
      thresholds: state.thresholds,
      health_status: compute_health_status(state)
    }
  end

  defp filter_by_time_range(data, :all, _now), do: data

  defp filter_by_time_range(data, {:last, seconds}, now) do
    cutoff = DateTime.add(now, -seconds, :second)

    Enum.filter(data, fn %{timestamp: ts} ->
      DateTime.compare(ts, cutoff) == :gt
    end)
  end

  defp filter_by_time_range(data, _unknown, _now), do: data

  defp compute_health_status(state) do
    unacked_alerts = Enum.count(state.alerts, &(not &1.acknowledged))

    critical_alerts =
      Enum.count(state.alerts, fn a ->
        not a.acknowledged and a.severity in [:critical, :emergency]
      end)

    cond do
      critical_alerts > 0 -> :critical
      unacked_alerts > 5 -> :degraded
      unacked_alerts > 0 -> :warning
      true -> :healthy
    end
  end
end
