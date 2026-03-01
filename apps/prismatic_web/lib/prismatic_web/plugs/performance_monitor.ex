defmodule PrismaticWeb.Plugs.PerformanceMonitor do
  @moduledoc """
  Performance monitoring plug for enterprise-scale applications.

  Tracks request metrics, response times, and system performance
  for real-time monitoring and alerting.
  """

  @behaviour Plug

  import Plug.Conn

  require Logger

  @impl true
  def init(opts) do
    # Create ETS table at init time instead of checking on every request
    ensure_metrics_table()
    opts
  end

  defp ensure_metrics_table do
    case :ets.whereis(:performance_metrics) do
      :undefined ->
        :ets.new(:performance_metrics, [:public, :named_table, {:write_concurrency, true}])
        initialize_metrics()

      _table ->
        :ok
    end
  end

  @spec call(term(), term()) :: term()
  @impl true
  def call(conn, _opts) do
    start_time = System.monotonic_time(:millisecond)

    conn
    |> register_before_send(&measure_response_time(&1, start_time))
    |> put_private(:performance_start_time, start_time)
  end

  defp measure_response_time(conn, start_time) do
    end_time = System.monotonic_time(:millisecond)
    duration = end_time - start_time

    # Track performance metrics
    track_performance_metrics(conn, duration)

    # Log slow requests
    # 2 seconds threshold
    if duration > 2_000 do
      Logger.warning(
        "Slow request detected: #{conn.method} #{conn.request_path} - #{duration}ms",
        request_id: conn.assigns[:request_id],
        duration: duration,
        status: conn.status
      )
    end

    conn
  end

  defp track_performance_metrics(conn, duration) do
    # Send telemetry events for monitoring
    :telemetry.execute(
      [:prismatic_web, :request, :duration],
      %{duration: duration},
      %{
        method: conn.method,
        path: conn.request_path,
        status: conn.status,
        user_agent: conn |> get_req_header("user-agent") |> List.first()
      }
    )

    # Update ETS metrics for real-time dashboards
    update_realtime_metrics(conn, duration)
  end

  defp update_realtime_metrics(conn, duration) do
    # ETS table is created at init time - just update metrics
    # Increment request counter
    :ets.update_counter(:performance_metrics, :total_requests, 1, {:total_requests, 0})

    # Update average response time
    update_average_response_time(duration)

    # Track status codes
    status_key = "status_#{conn.status}"
    :ets.update_counter(:performance_metrics, status_key, 1, {status_key, 0})

    # Track endpoint performance
    endpoint_key = "endpoint_#{conn.request_path}"
    :ets.update_counter(:performance_metrics, endpoint_key, 1, {endpoint_key, 0})
  end

  defp initialize_metrics do
    default_metrics = [
      {:total_requests, 0},
      {:average_response_time, 0},
      {:total_response_time, 0},
      {:status_200, 0},
      {:status_404, 0},
      {:status_500, 0},
      {:concurrent_connections, 0}
    ]

    Enum.each(default_metrics, fn metric ->
      :ets.insert(:performance_metrics, metric)
    end)
  end

  defp update_average_response_time(duration) do
    case :ets.lookup(:performance_metrics, :total_response_time) do
      [{:total_response_time, total_time}] ->
        [{:total_requests, total_requests}] = :ets.lookup(:performance_metrics, :total_requests)
        new_total = total_time + duration
        new_average = if total_requests > 0, do: div(new_total, total_requests), else: duration

        :ets.insert(:performance_metrics, {:total_response_time, new_total})
        :ets.insert(:performance_metrics, {:average_response_time, new_average})

      [] ->
        :ets.insert(:performance_metrics, {:total_response_time, duration})
        :ets.insert(:performance_metrics, {:average_response_time, duration})
    end
  end
end
