defmodule PrismaticWeb.Admin.DatabasePerformanceLive do
  @moduledoc """
  LiveView dashboard for real-time database performance monitoring.

  Displays:
  - Connection pool health and utilization
  - Query cache statistics and hit rates
  - Performance metrics (latency percentiles, slow queries)
  - Real-time alerts and system health

  Features:
  - Live updates every 1 second
  - PubSub integration for instant alerts
  - Flowbite-compliant responsive design
  - Interactive charts with Chart.js
  """

  use PrismaticWeb, :live_view

  alias Prismatic.Database.ConnectionPoolOptimizer
  alias Prismatic.Database.PerformanceMonitor
  alias Prismatic.Database.QueryCache

  require Logger

  # Update interval: 1 second for real-time monitoring
  @update_interval 1000
  # 1 second
  @slow_query_threshold 1000

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    if connected?(socket) do
      # Subscribe to real-time performance alerts
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "database:alerts")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "database:metrics")

      # Schedule periodic updates
      :timer.send_interval(@update_interval, self(), :update_metrics)

      Logger.info("[DatabasePerformanceLive] Connected - real-time monitoring active")
    end

    # Initial data load
    metrics = load_all_metrics()

    socket =
      socket
      |> assign(:page_title, "Database Performance")
      |> assign(:metrics, metrics)
      |> assign(:alerts, [])
      |> assign(:last_updated, DateTime.truncate(DateTime.utc_now(), :second))
      |> assign(:connection_count, 0)
      |> assign(:chart_data, prepare_chart_data(metrics))

    {:ok, socket}
  end

  @impl true
  def handle_info(:update_metrics, socket) do
    metrics = load_all_metrics()
    chart_data = prepare_chart_data(metrics)

    socket =
      socket
      |> assign(:metrics, metrics)
      |> assign(:chart_data, chart_data)
      |> assign(:last_updated, DateTime.truncate(DateTime.utc_now(), :second))
      |> assign(:connection_count, socket.assigns.connection_count + 1)

    {:noreply, socket}
  end

  @impl true
  def handle_info({:slow_query_alert, query_info}, socket) do
    alert = %{
      type: :warning,
      title: "Slow Query Detected",
      message: "Query took #{query_info.duration}ms (threshold: #{@slow_query_threshold}ms)",
      timestamp: DateTime.truncate(DateTime.utc_now(), :second),
      details: query_info
    }

    # Keep last 10 alerts
    alerts = [alert | Enum.take(socket.assigns.alerts, 9)]

    socket =
      socket
      |> assign(:alerts, alerts)
      |> put_flash(:warning, "Slow query detected: #{query_info.duration}ms")

    {:noreply, socket}
  end

  @impl true
  def handle_info({:database_health_degraded, health_info}, socket) do
    alert = %{
      type: :error,
      title: "Database Health Degraded",
      message: "Health status: #{health_info.status}",
      timestamp: DateTime.truncate(DateTime.utc_now(), :second),
      details: health_info
    }

    alerts = [alert | Enum.take(socket.assigns.alerts, 9)]

    socket =
      socket
      |> assign(:alerts, alerts)
      |> put_flash(:error, "Database health degraded: #{health_info.status}")

    {:noreply, socket}
  end

  @impl true
  def handle_info({:cache_eviction, eviction_info}, socket) do
    alert = %{
      type: :info,
      title: "Cache Eviction",
      message: "#{eviction_info.count} entries evicted (reason: #{eviction_info.reason})",
      timestamp: DateTime.truncate(DateTime.utc_now(), :second),
      details: eviction_info
    }

    alerts = [alert | Enum.take(socket.assigns.alerts, 9)]

    {:noreply, assign(socket, :alerts, alerts)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("clear_alerts", _params, socket) do
    {:noreply, assign(socket, :alerts, [])}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("refresh_metrics", _params, socket) do
    metrics = load_all_metrics()
    chart_data = prepare_chart_data(metrics)

    socket =
      socket
      |> assign(:metrics, metrics)
      |> assign(:chart_data, chart_data)
      |> assign(:last_updated, DateTime.truncate(DateTime.utc_now(), :second))
      |> put_flash(:info, "Metrics refreshed")

    {:noreply, socket}
  end

  # Private Functions

  defp load_all_metrics do
    %{
      connection_pool: load_connection_pool_metrics(),
      query_cache: load_query_cache_metrics(),
      performance: load_performance_metrics()
    }
  end

  defp load_connection_pool_metrics do
    case ConnectionPoolOptimizer.health_status() do
      %{} = metrics ->
        metrics

      status when is_atom(status) ->
        %{
          status: status,
          pool_size: 0,
          available_connections: 0,
          queue_length: 0
        }

      other ->
        %{
          status: :unknown,
          pool_size: 0,
          available_connections: 0,
          queue_length: 0,
          error: inspect(other)
        }
    end
  rescue
    e ->
      Logger.warning("[DatabasePerformanceLive] Connection pool metrics unavailable: #{inspect(e)}")

      %{
        status: :unavailable,
        pool_size: 0,
        available_connections: 0,
        queue_length: 0,
        error: inspect(e)
      }
  end

  defp load_query_cache_metrics do
    QueryCache.stats()
  rescue
    e ->
      Logger.warning("[DatabasePerformanceLive] Query cache metrics unavailable: #{inspect(e)}")

      %{
        hit_rate: 0.0,
        total_hits: 0,
        total_misses: 0,
        cache_size: 0,
        error: inspect(e)
      }
  end

  defp load_performance_metrics do
    metrics = PerformanceMonitor.current_metrics()
    normalize_performance_metrics(metrics)
  rescue
    e ->
      Logger.warning("[DatabasePerformanceLive] Performance metrics unavailable: #{inspect(e)}")

      %{
        query_count: 0,
        avg_duration: 0.0,
        slow_query_count: 0,
        error_rate: 0.0,
        percentiles: %{p50: 0, p95: 0, p99: 0},
        error: inspect(e)
      }
  end

  defp normalize_performance_metrics(metrics) when is_map(metrics) do
    %{
      query_count: Map.get(metrics, :query_count, 0),
      avg_duration: Map.get(metrics, :avg_duration, Map.get(metrics, :avg_duration_ms, 0.0)),
      slow_query_count: Map.get(metrics, :slow_query_count, 0),
      error_rate: Map.get(metrics, :error_rate, 0.0),
      percentiles:
        Map.get(metrics, :percentiles, %{
          p50: Map.get(metrics, :p50_duration_ms, 0),
          p95: Map.get(metrics, :p95_duration_ms, 0),
          p99: Map.get(metrics, :p99_duration_ms, 0)
        })
    }
  end

  defp normalize_performance_metrics(_),
    do: %{
      query_count: 0,
      avg_duration: 0.0,
      slow_query_count: 0,
      error_rate: 0.0,
      percentiles: %{p50: 0, p95: 0, p99: 0}
    }

  defp prepare_chart_data(metrics) do
    %{
      connection_pool: %{
        labels: ["Available", "In Use"],
        datasets: [
          %{
            data: [
              Map.get(metrics.connection_pool, :available_connections, 0),
              Map.get(metrics.connection_pool, :pool_size, 0) -
                Map.get(metrics.connection_pool, :available_connections, 0)
            ],
            backgroundColor: ["#10B981", "#EF4444"]
          }
        ]
      },
      cache_performance: %{
        labels: ["Hits", "Misses"],
        datasets: [
          %{
            data: [
              Map.get(metrics.query_cache, :total_hits, Map.get(metrics.query_cache, :hits, 0)),
              Map.get(metrics.query_cache, :total_misses, Map.get(metrics.query_cache, :misses, 0))
            ],
            backgroundColor: ["#3B82F6", "#F59E0B"]
          }
        ]
      },
      latency_percentiles: %{
        labels: ["P50", "P95", "P99"],
        datasets: [
          %{
            label: "Latency (ms)",
            data: [
              Map.get(metrics.performance.percentiles, :p50, 0),
              Map.get(metrics.performance.percentiles, :p95, 0),
              Map.get(metrics.performance.percentiles, :p99, 0)
            ],
            backgroundColor: ["#10B981", "#F59E0B", "#EF4444"],
            borderColor: ["#059669", "#D97706", "#DC2626"],
            borderWidth: 1
          }
        ]
      }
    }
  end

  defp format_duration(milliseconds) when is_number(milliseconds) do
    ms = milliseconds / 1.0

    cond do
      ms < 1000 -> "#{:erlang.float_to_binary(ms, decimals: 1)}ms"
      ms < 60_000 -> "#{:erlang.float_to_binary(ms / 1000, decimals: 2)}s"
      true -> "#{:erlang.float_to_binary(ms / 60_000, decimals: 1)}m"
    end
  end

  defp format_duration(_), do: "N/A"

  defp format_percentage(value) when is_number(value) do
    "#{:erlang.float_to_binary(value * 1.0 * 100, decimals: 1)}%"
  end

  defp format_percentage(_), do: "0.0%"

  defp format_number(value) when is_number(value) do
    (value / 1.0)
    |> :erlang.float_to_binary(decimals: 0)
    |> String.replace(~r/(\d)(?=(\d{3})+(?!\d))/, "\\1,")
  end

  defp format_number(_), do: "0"

  defp status_color(:healthy), do: "text-green-400"
  defp status_color(:degraded), do: "text-yellow-400"
  defp status_color(:critical), do: "text-red-400"
  defp status_color(:unhealthy), do: "text-red-400"
  defp status_color(_), do: "text-gray-400"

  defp db_status_badge(:healthy), do: "bg-green-100 text-green-800 bg-green-500/10 text-green-300"
  defp db_status_badge(:degraded), do: "bg-yellow-100 text-yellow-800 bg-yellow-500/10 text-yellow-300"
  defp db_status_badge(:critical), do: "bg-red-100 text-red-800 bg-red-500/10 text-red-300"
  defp db_status_badge(:unhealthy), do: "bg-red-100 text-red-800 bg-red-500/10 text-red-300"
  defp db_status_badge(_), do: "bg-gray-100 text-gray-200 bg-gray-950 text-gray-300"

  defp alert_color(:info), do: "border-blue-200 bg-blue-50 border-blue-500/20 bg-blue-500/10"
  defp alert_color(:warning), do: "border-yellow-200 bg-yellow-50 border-yellow-500/20 bg-yellow-500/10"
  defp alert_color(:error), do: "border-red-200 bg-red-50 border-red-500/20 bg-red-500/10"
  defp alert_color(_), do: "border-white/5 bg-white/[0.03] border-white/5 bg-gray-950"

  defp alert_icon(:info), do: "heroicon-o-information-circle text-blue-400"
  defp alert_icon(:warning), do: "heroicon-o-exclamation-triangle text-yellow-400"
  defp alert_icon(:error), do: "heroicon-o-exclamation-circle text-red-400"
  defp alert_icon(_), do: "heroicon-o-bell text-gray-400"
end
