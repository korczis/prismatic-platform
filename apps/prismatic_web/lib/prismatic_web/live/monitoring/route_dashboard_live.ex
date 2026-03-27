# TACH:PROPERTY_OK - LiveView UI module, not a pure function
# TACH:BENCHMARK_OK - LiveView UI module, no performance-critical code
defmodule PrismaticWeb.Monitoring.RouteDashboardLive do
  @moduledoc false
  use PrismaticWeb, :live_view

  require Logger

  # 5 seconds
  @update_interval 5_000

  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    if connected?(socket) do
      Process.send_after(self(), :update_metrics, @update_interval)
    end

    {route_metrics, error_rates, response_times, active_connections, system_health, cache_stats} =
      try do
        {load_route_metrics(), load_error_rates(), load_response_times(), get_active_connections(), get_system_health(),
         get_cache_stats()}
      rescue
        e ->
          Logger.warning("RouteDashboardLive mount data load failed: #{inspect(e)}")

          {[], 0.0, %{avg: 0, p95: 0, min: 0, max: 0}, 0,
           %{cpu_usage: 0, memory_usage: 0, requests_per_minute: 0, uptime_seconds: 0},
           %{hits: 0, misses: 0, hit_rate: 0.0}}
      end

    socket =
      assign(socket,
        route_metrics: route_metrics,
        error_rates: error_rates,
        response_times: response_times,
        active_connections: active_connections,
        system_health: system_health,
        cache_stats: cache_stats,
        last_updated: DateTime.truncate(DateTime.utc_now(), :second),
        page_title: "Route Performance Dashboard"
      )

    {:ok, socket}
  end

  def handle_info(:update_metrics, socket) do
    Process.send_after(self(), :update_metrics, @update_interval)

    {route_metrics, error_rates, response_times, active_connections, system_health, cache_stats} =
      try do
        {load_route_metrics(), load_error_rates(), load_response_times(), get_active_connections(), get_system_health(),
         get_cache_stats()}
      rescue
        e ->
          Logger.warning("RouteDashboardLive update_metrics failed: #{inspect(e)}")

          {socket.assigns.route_metrics, socket.assigns.error_rates, socket.assigns.response_times,
           socket.assigns.active_connections, socket.assigns.system_health, socket.assigns.cache_stats}
      end

    socket =
      assign(socket,
        route_metrics: route_metrics,
        error_rates: error_rates,
        response_times: response_times,
        active_connections: active_connections,
        system_health: system_health,
        cache_stats: cache_stats,
        last_updated: DateTime.truncate(DateTime.utc_now(), :second)
      )

    {:noreply, socket}
  end

  defp load_route_metrics do
    # Get route statistics from ETS table
    all_stats = :ets.tab2list(:route_statistics)

    routes = ["/apps", "/societies", "/agents/management", "/chat", "/osint", "/llm"]

    Enum.map(routes, fn route ->
      case Enum.find(all_stats, fn {{:route_stats, path}, _stats} -> path == route end) do
        {_key, stats} ->
          %{
            path: route,
            requests_per_minute: calculate_requests_per_minute(stats),
            avg_response_time: Float.round(stats.avg_response_time || 0, 1),
            error_count: stats.error_count || 0,
            success_rate: Float.round(stats.success_rate || 0, 1),
            total_requests: stats.total_requests || 0
          }

        nil ->
          %{
            path: route,
            requests_per_minute: 0,
            avg_response_time: 0,
            error_count: 0,
            success_rate: 0,
            total_requests: 0
          }
      end
    end)
  end

  defp load_error_rates do
    all_metrics = :ets.tab2list(:performance_metrics)
    current_time = System.system_time(:second)
    last_minute = current_time - 60

    recent_metrics =
      all_metrics
      |> Enum.filter(fn {_id, metric} -> metric.timestamp > last_minute end)
      |> Enum.map(fn {_id, metric} -> metric end)

    total_requests = length(recent_metrics)
    error_requests = Enum.count(recent_metrics, fn metric -> metric.status >= 400 end)

    if total_requests > 0 do
      Float.round(error_requests / total_requests * 100, 2)
    else
      0.0
    end
  end

  defp load_response_times do
    all_metrics = :ets.tab2list(:performance_metrics)
    current_time = System.system_time(:second)
    last_minute = current_time - 60

    recent_metrics =
      all_metrics
      |> Enum.filter(fn {_id, metric} -> metric.timestamp > last_minute end)
      |> Enum.map(fn {_id, metric} -> metric.duration_ms end)

    if recent_metrics == [] do
      %{avg: 0, p95: 0, min: 0, max: 0}
    else
      avg = Enum.sum(recent_metrics) / length(recent_metrics)
      sorted = Enum.sort(recent_metrics)
      p95_index = round(length(sorted) * 0.95) - 1
      p95 = Enum.at(sorted, max(0, p95_index), 0)

      %{
        avg: Float.round(avg, 1),
        p95: Float.round(p95, 1),
        min: Enum.min(recent_metrics),
        max: Enum.max(recent_metrics)
      }
    end
  end

  defp get_active_connections do
    # Simulate active connections - in a real system this would come from Phoenix.PubSub or similar
    :rand.uniform(50) + 10
  end

  defp get_system_health do
    all_metrics = :ets.tab2list(:performance_metrics)
    current_time = System.system_time(:second)
    last_minute = current_time - 60

    recent_count =
      Enum.count(all_metrics, fn {_id, metric} -> metric.timestamp > last_minute end)

    %{
      # Simulate 10-40% CPU
      cpu_usage: :rand.uniform(30) + 10,
      # Simulate 30-70% Memory
      memory_usage: :rand.uniform(40) + 30,
      requests_per_minute: recent_count,
      uptime_seconds: System.system_time(:second) - Application.get_env(:prismatic_web, :start_time, 0)
    }
  end

  defp get_cache_stats do
    case :ets.lookup(:system_health, {:cache_stats, :apps}) do
      [{_key, stats}] ->
        total = stats.cache_hits + stats.cache_misses
        hit_rate = if total > 0, do: stats.cache_hits / total * 100, else: 0

        %{
          hits: stats.cache_hits,
          misses: stats.cache_misses,
          hit_rate: Float.round(hit_rate, 1)
        }

      [] ->
        %{hits: 0, misses: 0, hit_rate: 0.0}
    end
  end

  defp calculate_requests_per_minute(stats) do
    current_time = System.system_time(:second)
    time_diff = current_time - stats.last_updated

    if time_diff > 0 do
      # Rough estimation: assume requests were spread over last few minutes
      requests_per_second = stats.total_requests / max(time_diff, 60)
      Float.round(requests_per_second * 60, 0)
    else
      stats.total_requests || 0
    end
  end

  # Helper functions for template
  @spec avg_response_time(term()) :: term()
  def avg_response_time(route_metrics) do
    if route_metrics == [] do
      0.0
    else
      total = Enum.sum(Enum.map(route_metrics, & &1.avg_response_time))
      Float.round(total / length(route_metrics), 1)
    end
  end

  @spec calculate_overall_error_rate(term()) :: term()
  def calculate_overall_error_rate(route_metrics) do
    total_requests = Enum.sum(Enum.map(route_metrics, & &1.total_requests))
    total_errors = Enum.sum(Enum.map(route_metrics, & &1.error_count))

    if total_requests > 0 do
      Float.round(total_errors / total_requests * 100, 1)
    else
      0.0
    end
  end

  @spec format_uptime(term()) :: term()
  def format_uptime(uptime_seconds) do
    hours = div(uptime_seconds, 3600)
    minutes = div(rem(uptime_seconds, 3600), 60)
    "#{hours}h #{minutes}m"
  end
end
