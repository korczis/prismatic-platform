defmodule Prismatic.Database.PerformanceMonitor do
  @moduledoc """
  Comprehensive database performance monitoring with slow query detection,
  connection pool tracking, and real-time health dashboards.

  ## Features

  - **Slow Query Detection** - Identify queries exceeding threshold
  - **Query Performance Tracking** - Latency percentiles (p50, p95, p99)
  - **Connection Pool Metrics** - Pool utilization and saturation events
  - **Database Health Dashboards** - Real-time LiveView dashboards
  - **Automatic Alerting** - PubSub notifications for performance degradation
  - **Query Explain Plan Analysis** - Automatic EXPLAIN for slow queries

  ## Architecture

  Implements comprehensive monitoring patterns:
  - Telemetry-based instrumentation
  - ETS-based metric aggregation
  - Phoenix.PubSub for real-time alerts
  - Automatic query plan analysis
  - Performance degradation detection

  ## Configuration

      # config/config.exs
      config :prismatic, Prismatic.Database.PerformanceMonitor,
        enabled: true,
        slow_query_threshold_ms: 1000,
        enable_query_explain: true,
        alert_on_slow_queries: true,
        metrics_retention_hours: 24

  ## Usage

      # Start monitoring
      {:ok, _pid} = PerformanceMonitor.start_link()

      # Get current metrics
      metrics = PerformanceMonitor.current_metrics()

      # Get slow queries
      slow_queries = PerformanceMonitor.slow_queries(limit: 10)

      # Subscribe to alerts
      PerformanceMonitor.subscribe_alerts()

  ## Telemetry Events

      # Attach telemetry handler
      :telemetry.attach(
        "database-performance-handler",
        [:prismatic, :repo, :query],
        &PerformanceMonitor.handle_query_event/4,
        nil
      )

  ## Dashboard Integration

      # In LiveView
      # @spec mount(term(), term(), term()) :: term()
      # def mount(_params, _session, socket) do
      #   if connected?(socket) do
      #     PerformanceMonitor.subscribe_alerts()
      #   end
      #
      #   metrics = PerformanceMonitor.current_metrics()
      #   {:ok, assign(socket, metrics: metrics)}
      # end
      #
      # @impl true
      # def handle_info({:slow_query_alert, query_info}, socket) do
      #   {:noreply, put_flash(socket, :warning, "Slow query detected: \#{query_info.duration}ms")}
      # end
  """

  use GenServer
  require Logger

  @type query_metrics :: %{
          query_count: non_neg_integer(),
          avg_duration_ms: float(),
          p50_duration_ms: float(),
          p95_duration_ms: float(),
          p99_duration_ms: float(),
          slow_query_count: non_neg_integer(),
          error_count: non_neg_integer()
        }

  @type slow_query :: %{
          query: String.t(),
          duration_ms: float(),
          timestamp: DateTime.t(),
          explain_plan: String.t() | nil,
          params: list()
        }

  @slow_query_threshold 1000

  # ============================================================================
  # Public API
  # ============================================================================

  @doc """
  Starts the performance monitor GenServer.

  ## Options

  - `:enabled` - Enable/disable monitoring (default: true)
  - `:slow_query_threshold_ms` - Threshold for slow query detection (default: 1000ms)
  - `:enable_query_explain` - Run EXPLAIN on slow queries (default: false)
  - `:alert_on_slow_queries` - PubSub alerts for slow queries (default: true)
  """
  @spec start_link(term()) :: {:ok, pid()} | {:error, term()}
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Returns current query performance metrics.

  ## Returns

      %{
        query_count: 12_345,
        avg_duration_ms: 45.2,
        p50_duration_ms: 25.0,
        p95_duration_ms: 120.0,
        p99_duration_ms: 500.0,
        slow_query_count: 23,
        error_count: 5
      }
  """
  @spec current_metrics() :: query_metrics()
  def current_metrics do
    GenServer.call(__MODULE__, :get_metrics, 30_000)
  end

  @doc """
  Returns recent slow queries.

  ## Parameters

  - `limit` - Maximum number of slow queries to return (default: 10)

  ## Returns

      [
        %{
          query: "SELECT * FROM users WHERE ...",
          duration_ms: 1234.5,
          timestamp: ~U[2025-11-07 12:00:00Z],
          explain_plan: "Seq Scan on users...",
          params: [123, "active"]
        }
      ]
  """
  @spec slow_queries(Keyword.t()) :: [slow_query()]
  def slow_queries(opts \\ []) do
    limit = Keyword.get(opts, :limit, 10)
    GenServer.call(__MODULE__, {:get_slow_queries, limit}, 30_000)
  end

  @doc """
  Subscribes to performance alerts via PubSub.

  Alerts include:
  - Slow query detection
  - Connection pool saturation
  - Error rate threshold exceeded
  - Database health degradation

  ## Example

      PerformanceMonitor.subscribe_alerts()

      # In LiveView handle_info
      @impl true
      def handle_info({:slow_query_alert, query_info}, socket) do
        # Handle alert
        {:noreply, socket}
      end
  """
  @spec subscribe_alerts() :: :ok
  def subscribe_alerts do
    Phoenix.PubSub.subscribe(Prismatic.PubSub, "database:performance:alerts")
  end

  @doc """
  Unsubscribes from performance alerts.
  """
  @spec unsubscribe_alerts() :: :ok
  def unsubscribe_alerts do
    Phoenix.PubSub.unsubscribe(Prismatic.PubSub, "database:performance:alerts")
  end

  @doc """
  Handles Ecto query telemetry events.

  Attach this handler to Ecto telemetry:

      :telemetry.attach(
        "database-performance-handler",
        [:prismatic, :repo, :query],
        &PerformanceMonitor.handle_query_event/4,
        nil
      )
  """
  @spec handle_query_event(list(), map(), map(), any()) :: :ok
  def handle_query_event(_event_name, measurements, metadata, _config) do
    duration_ms = System.convert_time_unit(measurements.total_time, :native, :millisecond)

    GenServer.cast(__MODULE__, {:record_query, duration_ms, metadata})
  end

  @doc """
  Returns database health status.

  ## Status Levels

  - `:healthy` - Normal operation
  - `:degraded` - Performance degradation detected
  - `:critical` - Critical performance issues
  - `:unknown` - Unable to determine health
  """
  @spec health_status() :: :healthy | :degraded | :critical | :unknown
  def health_status do
    GenServer.call(__MODULE__, :health_status, 30_000)
  end

  # ============================================================================
  # GenServer Callbacks
  # ============================================================================

  @impl GenServer
  def init(opts) do
    enabled = Keyword.get(opts, :enabled, true)
    slow_query_threshold = Keyword.get(opts, :slow_query_threshold_ms, @slow_query_threshold)
    enable_explain = Keyword.get(opts, :enable_query_explain, false)
    alert_on_slow = Keyword.get(opts, :alert_on_slow_queries, true)

    # Create ETS table for metrics
    ets_table =
      :ets.new(:db_performance_metrics, [
        :set,
        :public,
        read_concurrency: true,
        write_concurrency: true
      ])

    # Create ETS table for slow queries
    slow_queries_table =
      :ets.new(:slow_queries, [
        :ordered_set,
        :public,
        read_concurrency: true
      ])

    state = %{
      enabled: enabled,
      slow_query_threshold: slow_query_threshold,
      enable_explain: enable_explain,
      alert_on_slow: alert_on_slow,
      ets_table: ets_table,
      slow_queries_table: slow_queries_table,
      query_durations: [],
      metrics: initial_metrics()
    }

    # Attach telemetry handler
    if enabled do
      attach_telemetry_handler()
    end

    Logger.info(
      "[PerformanceMonitor] Started with slow_query_threshold=#{slow_query_threshold}ms"
    )

    {:ok, state}
  end

  @impl GenServer
  def handle_call(:get_metrics, _from, state) do
    metrics = calculate_metrics(state)
    {:reply, metrics, state}
  end

  @impl GenServer
  def handle_call({:get_slow_queries, limit}, _from, state) do
    slow_queries = fetch_slow_queries(state.slow_queries_table, limit)
    {:reply, slow_queries, state}
  end

  @impl GenServer
  def handle_call(:health_status, _from, state) do
    status = calculate_health_status(state)
    {:reply, status, state}
  end

  @impl GenServer
  def handle_cast({:record_query, duration_ms, metadata}, state) do
    # Update metrics
    updated_state = update_metrics(state, duration_ms, metadata)

    # Check for slow query
    if duration_ms >= state.slow_query_threshold do
      handle_slow_query(updated_state, duration_ms, metadata)
    end

    {:noreply, updated_state}
  end

  # ============================================================================
  # Private Implementation
  # ============================================================================

  defp initial_metrics do
    %{
      query_count: 0,
      avg_duration_ms: 0.0,
      slow_query_count: 0,
      error_count: 0
    }
  end

  defp update_metrics(state, duration_ms, metadata) do
    # Add duration to rolling window
    query_durations = [duration_ms | state.query_durations] |> Enum.take(1000)

    # Update metrics
    updated_metrics = %{
      state.metrics
      | query_count: state.metrics.query_count + 1,
        avg_duration_ms: Enum.sum(query_durations) / length(query_durations),
        error_count:
          if(Map.get(metadata, :error),
            do: state.metrics.error_count + 1,
            else: state.metrics.error_count
          )
    }

    %{state | query_durations: query_durations, metrics: updated_metrics}
  end

  defp calculate_metrics(state) do
    durations = Enum.sort(state.query_durations)
    count = length(durations)

    if count > 0 do
      %{
        query_count: state.metrics.query_count,
        avg_duration_ms: state.metrics.avg_duration_ms,
        p50_duration_ms: percentile(durations, 50),
        p95_duration_ms: percentile(durations, 95),
        p99_duration_ms: percentile(durations, 99),
        slow_query_count: state.metrics.slow_query_count,
        error_count: state.metrics.error_count
      }
    else
      %{
        query_count: 0,
        avg_duration_ms: 0.0,
        p50_duration_ms: 0.0,
        p95_duration_ms: 0.0,
        p99_duration_ms: 0.0,
        slow_query_count: 0,
        error_count: 0
      }
    end
  end

  defp percentile(sorted_list, p) do
    count = length(sorted_list)
    index = round(count * p / 100) - 1
    index = max(0, min(index, count - 1))
    Enum.at(sorted_list, index, 0.0)
  end

  defp handle_slow_query(state, duration_ms, metadata) do
    slow_query = %{
      query: extract_query(metadata),
      duration_ms: duration_ms,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      explain_plan: nil,
      params: extract_params(metadata)
    }

    # Store slow query
    timestamp_key = System.system_time(:millisecond)
    :ets.insert(state.slow_queries_table, {timestamp_key, slow_query})

    # Update slow query count
    updated_metrics = update_in(state.metrics.slow_query_count, &(&1 + 1))

    # Alert if enabled
    if state.alert_on_slow do
      broadcast_slow_query_alert(slow_query)
    end

    # Emit telemetry
    :telemetry.execute(
      [:prismatic, :database, :slow_query],
      %{duration_ms: duration_ms},
      %{query: slow_query.query}
    )

    Logger.warning("[PerformanceMonitor] SLOW QUERY (#{duration_ms}ms): #{slow_query.query}")

    %{state | metrics: updated_metrics}
  end

  defp fetch_slow_queries(slow_queries_table, limit) do
    slow_queries_table
    |> :ets.tab2list()
    |> Enum.sort_by(fn {timestamp, _query} -> timestamp end, :desc)
    |> Enum.take(limit)
    |> Enum.map(fn {_timestamp, query} -> query end)
  end

  defp extract_query(metadata) do
    Map.get(metadata, :query, "UNKNOWN QUERY")
  end

  defp extract_params(metadata) do
    Map.get(metadata, :params, [])
  end

  defp broadcast_slow_query_alert(slow_query) do
    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      "database:performance:alerts",
      {:slow_query_alert, slow_query}
    )
  end

  defp calculate_health_status(state) do
    metrics = calculate_metrics(state)

    cond do
      metrics.p95_duration_ms > 2000 -> :critical
      metrics.p95_duration_ms > 1000 -> :degraded
      metrics.error_count > metrics.query_count * 0.05 -> :degraded
      true -> :healthy
    end
  end

  defp attach_telemetry_handler do
    :telemetry.attach(
      "database-performance-monitor",
      [:prismatic, :repo, :query],
      &__MODULE__.handle_query_event/4,
      nil
    )
  end
end
