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

  ## Examples

      iex> {:ok, pid} = PrismaticBifurcation.Infrastructure.PerformanceMonitor.start_link(name: :doctest_monitor_1)
      iex> is_pid(pid)
      true
      iex> GenServer.stop(pid)
      :ok

      iex> {:ok, pid} = PrismaticBifurcation.Infrastructure.PerformanceMonitor.start_link(
      ...>   name: :doctest_monitor_2,
      ...>   thresholds: %{custom_metric: {100, :warning}}
      ...> )
      iex> is_pid(pid)
      true
      iex> GenServer.stop(pid)
      :ok

  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Record a metric value.

  Records a single metric value with automatic timestamp. Uses async cast
  for high-throughput scenarios without blocking the caller.

  ## Parameters

  - `metric` - Atom identifying the metric (e.g., `:detection_latency`)
  - `value` - Numeric value to record
  - `opts` - Keyword options including `:server` for target process

  ## Examples

      # Basic metric recording
      iex> {:ok, pid} = PrismaticBifurcation.Infrastructure.PerformanceMonitor.start_link(name: :doctest_record_1)
      iex> :ok = PrismaticBifurcation.Infrastructure.PerformanceMonitor.record_metric(:detection_latency, 150, server: pid)
      iex> :timer.sleep(20)
      iex> metrics = PrismaticBifurcation.Infrastructure.PerformanceMonitor.get_metrics(server: pid)
      iex> Map.has_key?(metrics, :detection_latency)
      true
      iex> GenServer.stop(pid)
      :ok

      # Recording float values for throughput
      iex> {:ok, pid} = PrismaticBifurcation.Infrastructure.PerformanceMonitor.start_link(name: :doctest_record_2)
      iex> :ok = PrismaticBifurcation.Infrastructure.PerformanceMonitor.record_metric(:throughput, 42.5, server: pid)
      iex> :timer.sleep(20)
      iex> stats = PrismaticBifurcation.Infrastructure.PerformanceMonitor.get_metric(:throughput, server: pid)
      iex> stats.last_value
      42.5
      iex> GenServer.stop(pid)
      :ok

      # Multiple recordings accumulate
      iex> {:ok, pid} = PrismaticBifurcation.Infrastructure.PerformanceMonitor.start_link(name: :doctest_record_3)
      iex> for v <- [100, 200, 300], do: PrismaticBifurcation.Infrastructure.PerformanceMonitor.record_metric(:latency, v, server: pid)
      iex> :timer.sleep(50)
      iex> stats = PrismaticBifurcation.Infrastructure.PerformanceMonitor.get_metric(:latency, server: pid)
      iex> stats.count
      3
      iex> stats.mean
      200.0
      iex> GenServer.stop(pid)
      :ok

  """
  @spec record_metric(metric_name(), number(), keyword()) :: :ok
  def record_metric(metric, value, opts \\ []) do
    server = Keyword.get(opts, :server, __MODULE__)
    GenServer.cast(server, {:record_metric, metric, value, DateTime.utc_now()})
  end

  @doc """
  Record multiple metrics at once.

  More efficient than individual calls for batch updates. All metrics
  share the same timestamp for consistency in time-series analysis.

  ## Parameters

  - `metrics_map` - Map of metric_name => value pairs
  - `opts` - Keyword options including `:server`

  ## Examples

      # Batch recording multiple metrics
      iex> {:ok, pid} = PrismaticBifurcation.Infrastructure.PerformanceMonitor.start_link(name: :doctest_batch_1)
      iex> :ok = PrismaticBifurcation.Infrastructure.PerformanceMonitor.record_metrics(
      ...>   %{latency: 100, throughput: 50.0, memory_mb: 256},
      ...>   server: pid
      ...> )
      iex> :timer.sleep(30)
      iex> metrics = PrismaticBifurcation.Infrastructure.PerformanceMonitor.get_metrics(server: pid)
      iex> Map.keys(metrics) |> Enum.sort()
      [:latency, :memory_mb, :throughput]
      iex> GenServer.stop(pid)
      :ok

      # Verifying batch metrics have consistent timestamps
      iex> {:ok, pid} = PrismaticBifurcation.Infrastructure.PerformanceMonitor.start_link(name: :doctest_batch_2)
      iex> :ok = PrismaticBifurcation.Infrastructure.PerformanceMonitor.record_metrics(
      ...>   %{metric_a: 10, metric_b: 20},
      ...>   server: pid
      ...> )
      iex> :timer.sleep(30)
      iex> metrics = PrismaticBifurcation.Infrastructure.PerformanceMonitor.get_metrics(server: pid, include_raw: true)
      iex> ts_a = metrics.metric_a.raw_data |> hd() |> Map.get(:timestamp)
      iex> ts_b = metrics.metric_b.raw_data |> hd() |> Map.get(:timestamp)
      iex> DateTime.compare(ts_a, ts_b)
      :eq
      iex> GenServer.stop(pid)
      :ok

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
  Uses monotonic time for accurate measurement immune to system clock adjustments.

  ## Parameters

  - `metric` - Name for the timing metric
  - `fun` - Zero-arity function to time
  - `opts` - Keyword options including `:server`

  ## Returns

  The result of the timed function.

  ## Examples

      # Basic timing of an operation
      iex> {:ok, pid} = PrismaticBifurcation.Infrastructure.PerformanceMonitor.start_link(name: :doctest_time_1)
      iex> result = PrismaticBifurcation.Infrastructure.PerformanceMonitor.time(:my_op, fn ->
      ...>   :timer.sleep(10)
      ...>   {:computed, 42}
      ...> end, server: pid)
      iex> result
      {:computed, 42}
      iex> :timer.sleep(30)
      iex> stats = PrismaticBifurcation.Infrastructure.PerformanceMonitor.get_metric(:my_op, server: pid)
      iex> stats.last_value >= 10.0
      true
      iex> GenServer.stop(pid)
      :ok

      # Timing a pure computation
      iex> {:ok, pid} = PrismaticBifurcation.Infrastructure.PerformanceMonitor.start_link(name: :doctest_time_2)
      iex> result = PrismaticBifurcation.Infrastructure.PerformanceMonitor.time(:computation, fn ->
      ...>   Enum.sum(1..1000)
      ...> end, server: pid)
      iex> result
      500500
      iex> :timer.sleep(30)
      iex> stats = PrismaticBifurcation.Infrastructure.PerformanceMonitor.get_metric(:computation, server: pid)
      iex> stats.count
      1
      iex> GenServer.stop(pid)
      :ok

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

  Returns aggregated statistics for all or selected metrics. Includes
  count, sum, min, max, mean, and percentiles (p50, p95, p99).

  ## Options

  - `:metrics` - List of specific metrics to return (default: all)
  - `:include_raw` - Include raw data points (default: false)
  - `:server` - Target server process

  ## Examples

      # Get all metrics
      iex> {:ok, pid} = PrismaticBifurcation.Infrastructure.PerformanceMonitor.start_link(name: :doctest_get_all)
      iex> for v <- [10, 20, 30], do: PrismaticBifurcation.Infrastructure.PerformanceMonitor.record_metric(:test, v, server: pid)
      iex> :timer.sleep(50)
      iex> metrics = PrismaticBifurcation.Infrastructure.PerformanceMonitor.get_metrics(server: pid)
      iex> is_map(metrics)
      true
      iex> metrics.test.min
      10
      iex> metrics.test.max
      30
      iex> GenServer.stop(pid)
      :ok

      # Get specific metrics only
      iex> {:ok, pid} = PrismaticBifurcation.Infrastructure.PerformanceMonitor.start_link(name: :doctest_get_specific)
      iex> PrismaticBifurcation.Infrastructure.PerformanceMonitor.record_metric(:alpha, 1, server: pid)
      iex> PrismaticBifurcation.Infrastructure.PerformanceMonitor.record_metric(:beta, 2, server: pid)
      iex> :timer.sleep(30)
      iex> metrics = PrismaticBifurcation.Infrastructure.PerformanceMonitor.get_metrics(server: pid, metrics: [:alpha])
      iex> Map.keys(metrics)
      [:alpha]
      iex> GenServer.stop(pid)
      :ok

      # Include raw data points
      iex> {:ok, pid} = PrismaticBifurcation.Infrastructure.PerformanceMonitor.start_link(name: :doctest_get_raw)
      iex> PrismaticBifurcation.Infrastructure.PerformanceMonitor.record_metric(:raw_test, 100, server: pid)
      iex> :timer.sleep(30)
      iex> metrics = PrismaticBifurcation.Infrastructure.PerformanceMonitor.get_metrics(server: pid, include_raw: true)
      iex> is_list(metrics.raw_test.raw_data)
      true
      iex> length(metrics.raw_test.raw_data)
      1
      iex> GenServer.stop(pid)
      :ok

  """
  @spec get_metrics(keyword()) :: map()
  def get_metrics(opts \\ []) do
    server = Keyword.get(opts, :server, __MODULE__)
    GenServer.call(server, {:get_metrics, opts})
  end

  @doc """
  Get a specific metric's statistics.

  Returns detailed statistics for a single metric including count, sum,
  min, max, mean, and percentiles. Returns nil if metric doesn't exist.

  ## Parameters

  - `metric` - Name of the metric to retrieve
  - `opts` - Keyword options including `:server`

  ## Examples

      # Get statistics for existing metric
      iex> {:ok, pid} = PrismaticBifurcation.Infrastructure.PerformanceMonitor.start_link(name: :doctest_metric_1)
      iex> for v <- [5, 10, 15, 20, 25], do: PrismaticBifurcation.Infrastructure.PerformanceMonitor.record_metric(:latency, v, server: pid)
      iex> :timer.sleep(50)
      iex> stats = PrismaticBifurcation.Infrastructure.PerformanceMonitor.get_metric(:latency, server: pid)
      iex> stats.count
      5
      iex> stats.sum
      75
      iex> stats.mean
      15.0
      iex> stats.min
      5
      iex> stats.max
      25
      iex> GenServer.stop(pid)
      :ok

      # Non-existent metric returns nil
      iex> {:ok, pid} = PrismaticBifurcation.Infrastructure.PerformanceMonitor.start_link(name: :doctest_metric_2)
      iex> stats = PrismaticBifurcation.Infrastructure.PerformanceMonitor.get_metric(:nonexistent, server: pid)
      iex> is_nil(stats)
      true
      iex> GenServer.stop(pid)
      :ok

      # Percentile calculations
      iex> {:ok, pid} = PrismaticBifurcation.Infrastructure.PerformanceMonitor.start_link(name: :doctest_metric_3)
      iex> for v <- 1..100, do: PrismaticBifurcation.Infrastructure.PerformanceMonitor.record_metric(:perc, v, server: pid)
      iex> :timer.sleep(100)
      iex> stats = PrismaticBifurcation.Infrastructure.PerformanceMonitor.get_metric(:perc, server: pid)
      iex> stats.p50 == 50.5
      true
      iex> stats.p95 >= 95
      true
      iex> stats.p99 >= 99
      true
      iex> GenServer.stop(pid)
      :ok

  """
  @spec get_metric(metric_name(), keyword()) :: metric_stats() | nil
  def get_metric(metric, opts \\ []) do
    server = Keyword.get(opts, :server, __MODULE__)
    GenServer.call(server, {:get_metric, metric})
  end

  @doc """
  Set an alert threshold.

  Configures an alert threshold for a metric. When the metric exceeds
  the threshold, an alert is triggered with the specified severity.

  ## Parameters

  - `metric` - Name of the metric to monitor
  - `threshold` - Numeric threshold value
  - `severity` - Alert severity (:info, :warning, :critical, :emergency)
  - `opts` - Keyword options including `:server`

  ## Examples

      # Set warning threshold for latency
      iex> {:ok, pid} = PrismaticBifurcation.Infrastructure.PerformanceMonitor.start_link(name: :doctest_threshold_1)
      iex> :ok = PrismaticBifurcation.Infrastructure.PerformanceMonitor.set_threshold(:latency, 100, :warning, server: pid)
      iex> PrismaticBifurcation.Infrastructure.PerformanceMonitor.record_metric(:latency, 150, server: pid)
      iex> :timer.sleep(50)
      iex> alerts = PrismaticBifurcation.Infrastructure.PerformanceMonitor.get_alerts(server: pid)
      iex> length(alerts) > 0
      true
      iex> hd(alerts).severity
      :warning
      iex> GenServer.stop(pid)
      :ok

      # Set critical threshold for error rate
      iex> {:ok, pid} = PrismaticBifurcation.Infrastructure.PerformanceMonitor.start_link(name: :doctest_threshold_2)
      iex> :ok = PrismaticBifurcation.Infrastructure.PerformanceMonitor.set_threshold(:error_rate, 0.05, :critical, server: pid)
      iex> PrismaticBifurcation.Infrastructure.PerformanceMonitor.record_metric(:error_rate, 0.15, server: pid)
      iex> :timer.sleep(50)
      iex> alerts = PrismaticBifurcation.Infrastructure.PerformanceMonitor.get_alerts(server: pid)
      iex> hd(alerts).severity
      :critical
      iex> hd(alerts).threshold
      0.05
      iex> GenServer.stop(pid)
      :ok

      # No alert when below threshold
      iex> {:ok, pid} = PrismaticBifurcation.Infrastructure.PerformanceMonitor.start_link(name: :doctest_threshold_3)
      iex> :ok = PrismaticBifurcation.Infrastructure.PerformanceMonitor.set_threshold(:metric, 100, :warning, server: pid)
      iex> PrismaticBifurcation.Infrastructure.PerformanceMonitor.record_metric(:metric, 50, server: pid)
      iex> :timer.sleep(50)
      iex> alerts = PrismaticBifurcation.Infrastructure.PerformanceMonitor.get_alerts(server: pid)
      iex> Enum.any?(alerts, fn a -> a.metric == :metric end)
      false
      iex> GenServer.stop(pid)
      :ok

  """
  @spec set_threshold(metric_name(), number(), severity(), keyword()) :: :ok
  def set_threshold(metric, threshold, severity, opts \\ []) do
    server = Keyword.get(opts, :server, __MODULE__)
    GenServer.call(server, {:set_threshold, metric, threshold, severity})
  end

  @doc """
  Get active alerts.

  Returns list of alerts that are currently triggered. Includes both
  acknowledged and unacknowledged alerts.

  ## Parameters

  - `opts` - Keyword options including `:server`

  ## Examples

      # Empty alerts initially
      iex> {:ok, pid} = PrismaticBifurcation.Infrastructure.PerformanceMonitor.start_link(name: :doctest_alerts_1)
      iex> alerts = PrismaticBifurcation.Infrastructure.PerformanceMonitor.get_alerts(server: pid)
      iex> is_list(alerts)
      true
      iex> GenServer.stop(pid)
      :ok

      # Alerts triggered by threshold violations
      iex> {:ok, pid} = PrismaticBifurcation.Infrastructure.PerformanceMonitor.start_link(name: :doctest_alerts_2)
      iex> :ok = PrismaticBifurcation.Infrastructure.PerformanceMonitor.set_threshold(:cpu, 80, :warning, server: pid)
      iex> PrismaticBifurcation.Infrastructure.PerformanceMonitor.record_metric(:cpu, 95, server: pid)
      iex> :timer.sleep(50)
      iex> alerts = PrismaticBifurcation.Infrastructure.PerformanceMonitor.get_alerts(server: pid)
      iex> length(alerts)
      1
      iex> [alert] = alerts
      iex> alert.metric
      :cpu
      iex> alert.current_value
      95
      iex> alert.acknowledged
      false
      iex> GenServer.stop(pid)
      :ok

      # Alert structure contains all required fields
      iex> {:ok, pid} = PrismaticBifurcation.Infrastructure.PerformanceMonitor.start_link(name: :doctest_alerts_3)
      iex> :ok = PrismaticBifurcation.Infrastructure.PerformanceMonitor.set_threshold(:mem, 1000, :critical, server: pid)
      iex> PrismaticBifurcation.Infrastructure.PerformanceMonitor.record_metric(:mem, 2000, server: pid)
      iex> :timer.sleep(50)
      iex> [alert] = PrismaticBifurcation.Infrastructure.PerformanceMonitor.get_alerts(server: pid)
      iex> is_binary(alert.id)
      true
      iex> is_binary(alert.message)
      true
      iex> %DateTime{} = alert.timestamp
      iex> GenServer.stop(pid)
      :ok

  """
  @spec get_alerts(keyword()) :: [alert()]
  def get_alerts(opts \\ []) do
    server = Keyword.get(opts, :server, __MODULE__)
    GenServer.call(server, :get_alerts)
  end

  @doc """
  Acknowledge an alert.

  Marks an alert as acknowledged, preventing repeated notifications for the
  same condition. Acknowledged alerts are retained but won't trigger callbacks.

  ## Parameters

  - `alert_id` - String ID of the alert to acknowledge
  - `opts` - Keyword options including `:server`

  ## Returns

  - `:ok` - Alert successfully acknowledged
  - `{:error, :not_found}` - Alert ID does not exist

  ## Examples

      # Successfully acknowledge an alert
      iex> {:ok, pid} = PrismaticBifurcation.Infrastructure.PerformanceMonitor.start_link(name: :doctest_ack_1)
      iex> :ok = PrismaticBifurcation.Infrastructure.PerformanceMonitor.set_threshold(:disk, 90, :warning, server: pid)
      iex> PrismaticBifurcation.Infrastructure.PerformanceMonitor.record_metric(:disk, 95, server: pid)
      iex> :timer.sleep(50)
      iex> [alert] = PrismaticBifurcation.Infrastructure.PerformanceMonitor.get_alerts(server: pid)
      iex> alert.acknowledged
      false
      iex> :ok = PrismaticBifurcation.Infrastructure.PerformanceMonitor.acknowledge_alert(alert.id, server: pid)
      iex> [acked_alert] = PrismaticBifurcation.Infrastructure.PerformanceMonitor.get_alerts(server: pid)
      iex> acked_alert.acknowledged
      true
      iex> GenServer.stop(pid)
      :ok

      # Error for non-existent alert
      iex> {:ok, pid} = PrismaticBifurcation.Infrastructure.PerformanceMonitor.start_link(name: :doctest_ack_2)
      iex> result = PrismaticBifurcation.Infrastructure.PerformanceMonitor.acknowledge_alert("nonexistent_id", server: pid)
      iex> result
      {:error, :not_found}
      iex> GenServer.stop(pid)
      :ok

  """
  @spec acknowledge_alert(String.t(), keyword()) :: :ok | {:error, :not_found}
  def acknowledge_alert(alert_id, opts \\ []) do
    server = Keyword.get(opts, :server, __MODULE__)
    GenServer.call(server, {:acknowledge_alert, alert_id})
  end

  @doc """
  Register an alert callback.

  Callback is invoked when new alerts are triggered. Multiple callbacks
  can be registered and all will be invoked. Callbacks receive the alert
  map as their only argument.

  ## Parameters

  - `callback` - Function that receives alert map
  - `opts` - Keyword options including `:server`

  ## Examples

      # Register callback for alert notifications
      iex> {:ok, pid} = PrismaticBifurcation.Infrastructure.PerformanceMonitor.start_link(name: :doctest_callback_1)
      iex> test_pid = self()
      iex> callback = fn alert -> send(test_pid, {:alert, alert.metric}) end
      iex> :ok = PrismaticBifurcation.Infrastructure.PerformanceMonitor.register_alert_callback(callback, server: pid)
      iex> :ok = PrismaticBifurcation.Infrastructure.PerformanceMonitor.set_threshold(:network, 1000, :warning, server: pid)
      iex> PrismaticBifurcation.Infrastructure.PerformanceMonitor.record_metric(:network, 2000, server: pid)
      iex> receive do {:alert, metric} -> metric after 1000 -> :timeout end
      :network
      iex> GenServer.stop(pid)
      :ok

  """
  @spec register_alert_callback(function(), keyword()) :: :ok
  def register_alert_callback(callback, opts \\ []) do
    server = Keyword.get(opts, :server, __MODULE__)
    GenServer.call(server, {:register_callback, callback})
  end

  @doc """
  Get performance report.

  Generates a comprehensive performance report for the specified time range.
  Includes metric summaries, alert statistics, thresholds, and health status.

  ## Options

  - `:time_range` - `:all` or `{:last, seconds}` (default: `:all`)
  - `:server` - Target server process

  ## Examples

      # Generate full report
      iex> {:ok, pid} = PrismaticBifurcation.Infrastructure.PerformanceMonitor.start_link(name: :doctest_report_1)
      iex> for v <- [10, 20, 30], do: PrismaticBifurcation.Infrastructure.PerformanceMonitor.record_metric(:latency, v, server: pid)
      iex> :timer.sleep(50)
      iex> report = PrismaticBifurcation.Infrastructure.PerformanceMonitor.get_report(server: pid)
      iex> is_map(report)
      true
      iex> Map.has_key?(report, :generated_at)
      true
      iex> Map.has_key?(report, :metrics)
      true
      iex> Map.has_key?(report, :alerts)
      true
      iex> Map.has_key?(report, :health_status)
      true
      iex> Map.has_key?(report, :uptime_seconds)
      true
      iex> GenServer.stop(pid)
      :ok

      # Report with time range filter
      iex> {:ok, pid} = PrismaticBifurcation.Infrastructure.PerformanceMonitor.start_link(name: :doctest_report_2)
      iex> PrismaticBifurcation.Infrastructure.PerformanceMonitor.record_metric(:test, 100, server: pid)
      iex> :timer.sleep(30)
      iex> report = PrismaticBifurcation.Infrastructure.PerformanceMonitor.get_report(server: pid, time_range: {:last, 60})
      iex> report.time_range
      {:last, 60}
      iex> GenServer.stop(pid)
      :ok

      # Health status reflects alert severity
      iex> {:ok, pid} = PrismaticBifurcation.Infrastructure.PerformanceMonitor.start_link(name: :doctest_report_3)
      iex> report = PrismaticBifurcation.Infrastructure.PerformanceMonitor.get_report(server: pid)
      iex> report.health_status
      :healthy
      iex> GenServer.stop(pid)
      :ok

  """
  @spec get_report(keyword()) :: map()
  def get_report(opts \\ []) do
    server = Keyword.get(opts, :server, __MODULE__)
    GenServer.call(server, {:get_report, opts})
  end

  @doc """
  Reset all metrics.

  Clears all recorded metrics and alerts, returning the monitor to
  its initial state. Thresholds and callbacks are preserved.

  ## Parameters

  - `opts` - Keyword options including `:server`

  ## Examples

      # Reset clears all metrics
      iex> {:ok, pid} = PrismaticBifurcation.Infrastructure.PerformanceMonitor.start_link(name: :doctest_reset_1)
      iex> for v <- 1..10, do: PrismaticBifurcation.Infrastructure.PerformanceMonitor.record_metric(:test, v, server: pid)
      iex> :timer.sleep(50)
      iex> metrics_before = PrismaticBifurcation.Infrastructure.PerformanceMonitor.get_metrics(server: pid)
      iex> map_size(metrics_before) > 0
      true
      iex> :ok = PrismaticBifurcation.Infrastructure.PerformanceMonitor.reset(server: pid)
      iex> metrics_after = PrismaticBifurcation.Infrastructure.PerformanceMonitor.get_metrics(server: pid)
      iex> map_size(metrics_after)
      0
      iex> GenServer.stop(pid)
      :ok

      # Reset also clears alerts
      iex> {:ok, pid} = PrismaticBifurcation.Infrastructure.PerformanceMonitor.start_link(name: :doctest_reset_2)
      iex> :ok = PrismaticBifurcation.Infrastructure.PerformanceMonitor.set_threshold(:metric, 10, :warning, server: pid)
      iex> PrismaticBifurcation.Infrastructure.PerformanceMonitor.record_metric(:metric, 100, server: pid)
      iex> :timer.sleep(50)
      iex> alerts_before = PrismaticBifurcation.Infrastructure.PerformanceMonitor.get_alerts(server: pid)
      iex> length(alerts_before) > 0
      true
      iex> :ok = PrismaticBifurcation.Infrastructure.PerformanceMonitor.reset(server: pid)
      iex> alerts_after = PrismaticBifurcation.Infrastructure.PerformanceMonitor.get_alerts(server: pid)
      iex> length(alerts_after)
      0
      iex> GenServer.stop(pid)
      :ok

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
