defmodule Prismatic.MCP.PoolTelemetry do
  @moduledoc """
  Telemetry handler for MCP Connection Pool metrics.

  Provides comprehensive metrics collection and LiveDashboard integration
  for monitoring pool performance and health.

  ## Metrics Collected

  - **pool.workers.total** - Total number of workers
  - **pool.workers.busy** - Number of busy workers
  - **pool.workers.idle** - Number of idle workers
  - **pool.utilization** - Pool utilization percentage
  - **pool.queue.length** - Requests waiting in queue
  - **pool.request.duration** - Request execution time
  - **pool.request.count** - Total requests processed
  - **pool.request.success_rate** - Success rate

  ## LiveDashboard Integration

  Add to your Phoenix endpoint:

      live_dashboard "/dashboard",
        metrics: PrismaticWeb.Telemetry,
        additional_pages: [
          mcp_pool: Prismatic.MCP.PoolTelemetry.dashboard_page()
        ]

  ## Usage

      # Attach handlers on application start
      Prismatic.MCP.PoolTelemetry.attach()

      # Get current metrics
      Prismatic.MCP.PoolTelemetry.get_metrics()

  """

  require Logger

  @events [
    [:prismatic, :mcp, :connection_pool, :pool_started],
    [:prismatic, :mcp, :connection_pool, :worker_started],
    [:prismatic, :mcp, :connection_pool, :worker_stopped],
    [:prismatic, :mcp, :connection_pool, :worker_failed],
    [:prismatic, :mcp, :connection_pool, :request_dispatched],
    [:prismatic, :mcp, :connection_pool, :request_queued],
    [:prismatic, :mcp, :connection_pool, :request_completed],
    [:prismatic, :mcp, :connection_pool, :health_check]
  ]

  @doc """
  Attach telemetry handlers for MCP connection pool events.

  Call this during application startup.
  """
  @spec attach() :: :ok
  def attach do
    :telemetry.attach_many(
      "mcp-connection-pool-handler",
      @events,
      &handle_event/4,
      nil
    )

    Logger.info("[MCP.PoolTelemetry] Telemetry handlers attached")
    :ok
  end

  @doc """
  Detach telemetry handlers.
  """
  @spec detach() :: :ok | {:error, :not_found}
  def detach do
    :telemetry.detach("mcp-connection-pool-handler")
  end

  @doc """
  Get current pool metrics.

  Returns aggregated metrics from the connection pool.
  """
  @spec get_metrics() :: map()
  def get_metrics do
    try do
      Prismatic.MCP.ConnectionPool.get_pool_stats()
    rescue
      _ -> %{error: :pool_unavailable}
    end
  end

  @doc """
  Get Telemetry.Metrics definitions for LiveDashboard.

  Use with Phoenix.LiveDashboard metrics configuration.
  """
  @spec metrics() :: [Telemetry.Metrics.t()]
  def metrics do
    import Telemetry.Metrics

    [
      # Pool size metrics
      last_value("prismatic.mcp.connection_pool.pool_started.workers",
        description: "Total workers in pool"
      ),
      last_value("prismatic.mcp.connection_pool.health_check.total_workers",
        description: "Current total workers"
      ),
      last_value("prismatic.mcp.connection_pool.health_check.busy_workers",
        description: "Currently busy workers"
      ),
      last_value("prismatic.mcp.connection_pool.health_check.idle_workers",
        description: "Currently idle workers"
      ),
      last_value("prismatic.mcp.connection_pool.health_check.utilization",
        description: "Pool utilization (0.0-1.0)"
      ),

      # Queue metrics
      last_value("prismatic.mcp.connection_pool.health_check.total_queued",
        description: "Requests waiting in queue"
      ),
      counter("prismatic.mcp.connection_pool.request_queued.queue_length",
        description: "Requests queued",
        tags: [:priority]
      ),

      # Request metrics
      counter("prismatic.mcp.connection_pool.request_completed.count",
        description: "Total requests completed"
      ),
      summary("prismatic.mcp.connection_pool.request_completed.duration_ms",
        description: "Request duration in milliseconds",
        unit: :millisecond
      ),
      distribution("prismatic.mcp.connection_pool.request_dispatched.queue_wait_ms",
        description: "Time spent in queue",
        unit: :millisecond,
        buckets: [1, 5, 10, 25, 50, 100, 250, 500, 1000]
      ),

      # Worker metrics
      counter("prismatic.mcp.connection_pool.worker_started.count",
        description: "Workers started"
      ),
      counter("prismatic.mcp.connection_pool.worker_stopped.count",
        description: "Workers stopped"
      ),
      counter("prismatic.mcp.connection_pool.worker_failed.count",
        description: "Worker failures"
      ),

      # Success rate
      last_value("prismatic.mcp.connection_pool.health_check.success_rate",
        description: "Request success rate"
      ),

      # Latency percentiles
      last_value("prismatic.mcp.connection_pool.health_check.avg_latency_ms",
        description: "Average request latency"
      ),
      last_value("prismatic.mcp.connection_pool.health_check.p99_latency_ms",
        description: "P99 request latency"
      )
    ]
  end

  @doc """
  Dashboard page configuration for LiveDashboard.

  Returns configuration for additional LiveDashboard page.
  """
  def dashboard_page do
    {Phoenix.LiveDashboard.PageBuilder,
     %{
       module: __MODULE__,
       name: "MCP Pool",
       icon: :chart_bar,
       refresh: 5
     }}
  end

  ## Telemetry Event Handlers

  def handle_event(
        [:prismatic, :mcp, :connection_pool, :pool_started],
        measurements,
        _metadata,
        _config
      ) do
    Logger.info("[MCP.PoolTelemetry] Pool started with #{measurements.workers} workers")
    update_gauge(:pool_workers_total, measurements.workers)
  end

  def handle_event(
        [:prismatic, :mcp, :connection_pool, :worker_started],
        measurements,
        _metadata,
        _config
      ) do
    update_gauge(:pool_workers_total, measurements.total_workers)
    increment_counter(:workers_started)
  end

  def handle_event(
        [:prismatic, :mcp, :connection_pool, :worker_stopped],
        measurements,
        _metadata,
        _config
      ) do
    update_gauge(:pool_workers_total, measurements.total_workers)
    increment_counter(:workers_stopped)
  end

  def handle_event(
        [:prismatic, :mcp, :connection_pool, :worker_failed],
        measurements,
        metadata,
        _config
      ) do
    update_gauge(:pool_workers_total, measurements.total_workers)
    increment_counter(:worker_failures)
    Logger.warning("[MCP.PoolTelemetry] Worker failed: #{inspect(Map.get(metadata, :reason))}")
  end

  def handle_event(
        [:prismatic, :mcp, :connection_pool, :request_dispatched],
        measurements,
        _metadata,
        _config
      ) do
    record_histogram(:queue_wait_ms, measurements.queue_wait_ms)
    increment_counter(:requests_dispatched)
  end

  def handle_event(
        [:prismatic, :mcp, :connection_pool, :request_queued],
        measurements,
        metadata,
        _config
      ) do
    update_gauge(:queue_length, measurements.queue_length)

    Logger.debug(
      "[MCP.PoolTelemetry] Request queued (priority: #{Map.get(metadata, :priority)}, queue: #{measurements.queue_length})"
    )
  end

  def handle_event(
        [:prismatic, :mcp, :connection_pool, :request_completed],
        measurements,
        metadata,
        _config
      ) do
    record_histogram(:request_duration_ms, measurements.duration_ms)
    increment_counter(:requests_completed)

    if Map.get(metadata, :success) do
      increment_counter(:requests_succeeded)
    else
      increment_counter(:requests_failed)
    end
  end

  def handle_event(
        [:prismatic, :mcp, :connection_pool, :health_check],
        measurements,
        _metadata,
        _config
      ) do
    update_gauge(:pool_workers_total, measurements.total_workers)
    update_gauge(:pool_workers_busy, measurements.busy_workers)
    update_gauge(:pool_workers_idle, measurements.idle_workers)
    update_gauge(:pool_utilization, measurements.utilization)
    update_gauge(:pool_queue_total, measurements.total_queued)
    update_gauge(:pool_success_rate, measurements.success_rate)
    update_gauge(:pool_avg_latency_ms, measurements.avg_latency_ms)
    update_gauge(:pool_p99_latency_ms, measurements.p99_latency_ms)
  end

  ## Private Helpers - ETS-based metrics storage

  defp ensure_metrics_table do
    case :ets.whereis(:mcp_pool_metrics) do
      :undefined ->
        :ets.new(:mcp_pool_metrics, [:set, :public, :named_table])

      _ ->
        :ok
    end
  rescue
    ArgumentError -> :ok
  end

  defp update_gauge(name, value) do
    ensure_metrics_table()
    :ets.insert(:mcp_pool_metrics, {name, value, System.monotonic_time()})
  rescue
    _ -> :ok
  end

  defp increment_counter(name) do
    ensure_metrics_table()

    :ets.update_counter(:mcp_pool_metrics, name, {2, 1}, {name, 0, System.monotonic_time()})
  rescue
    _ -> :ok
  end

  defp record_histogram(name, value) do
    ensure_metrics_table()

    # Store last 1000 values for histogram
    key = {name, :histogram}

    existing =
      case :ets.lookup(:mcp_pool_metrics, key) do
        [{^key, values, _}] -> values
        [] -> []
      end

    updated = [value | Enum.take(existing, 999)]
    :ets.insert(:mcp_pool_metrics, {key, updated, System.monotonic_time()})
  rescue
    _ -> :ok
  end

  @doc """
  Get all stored metrics from ETS.

  Returns a map of metric names to their current values.
  """
  @spec get_stored_metrics() :: map()
  def get_stored_metrics do
    ensure_metrics_table()

    :ets.tab2list(:mcp_pool_metrics)
    |> Enum.map(fn
      {{name, :histogram}, values, _timestamp} ->
        {name, calculate_histogram_stats(values)}

      {name, value, _timestamp} ->
        {name, value}
    end)
    |> Enum.into(%{})
  rescue
    _ -> %{}
  end

  defp calculate_histogram_stats([]), do: %{count: 0, avg: 0, min: 0, max: 0, p50: 0, p99: 0}

  defp calculate_histogram_stats(values) do
    sorted = Enum.sort(values)
    count = length(sorted)
    sum = Enum.sum(values)

    %{
      count: count,
      avg: Float.round(sum / count, 2),
      min: List.first(sorted),
      max: List.last(sorted),
      p50: Enum.at(sorted, div(count, 2), 0),
      p99: Enum.at(sorted, trunc(count * 0.99), 0)
    }
  end

  @doc """
  Generate a summary report of pool performance.

  Returns formatted string suitable for logging or display.
  """
  @spec summary_report() :: String.t()
  def summary_report do
    metrics = get_metrics()
    stored = get_stored_metrics()

    """
    ================================================================================
    MCP CONNECTION POOL SUMMARY
    ================================================================================

    POOL STATUS
    -----------
    Total Workers:     #{Map.get(metrics, :total_workers) || "N/A"}
    Busy Workers:      #{Map.get(metrics, :busy_workers) || "N/A"}
    Idle Workers:      #{Map.get(metrics, :idle_workers) || "N/A"}
    Utilization:       #{format_percentage(Map.get(metrics, :utilization))}

    QUEUE STATUS
    ------------
    Critical Queue:    #{get_in(metrics, [:queue_length, :critical]) || 0}
    High Queue:        #{get_in(metrics, [:queue_length, :high]) || 0}
    Normal Queue:      #{get_in(metrics, [:queue_length, :normal]) || 0}
    Low Queue:         #{get_in(metrics, [:queue_length, :low]) || 0}
    Total Queued:      #{Map.get(metrics, :total_queued) || 0}

    PERFORMANCE
    -----------
    Avg Latency:       #{Map.get(metrics, :avg_latency_ms) || 0}ms
    P99 Latency:       #{Map.get(metrics, :p99_latency_ms) || 0}ms
    Success Rate:      #{format_percentage(Map.get(metrics, :success_rate))}

    COUNTERS
    --------
    Requests Completed: #{Map.get(metrics, :completed_requests) || 0}
    Requests Failed:    #{Map.get(metrics, :failed_requests) || 0}
    Worker Failures:    #{Map.get(stored, :worker_failures) || 0}

    ================================================================================
    """
  end

  defp format_percentage(nil), do: "N/A"
  defp format_percentage(value) when is_float(value), do: "#{Float.round(value * 100, 1)}%"
  defp format_percentage(value), do: "#{value}%"
end
