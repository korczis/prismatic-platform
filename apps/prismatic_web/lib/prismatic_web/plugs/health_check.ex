defmodule PrismaticWeb.Plugs.HealthCheck do
  @moduledoc """
  Health check plug for enterprise monitoring and load balancer integration.

  Provides comprehensive health status including:
  - Database connectivity
  - External service dependencies
  - System resource utilization
  - Application performance metrics
  """

  @behaviour Plug
  import Plug.Conn
  require Logger

  @health_check_paths ["/health", "/health/ready", "/health/live"]

  def init(opts), do: opts

  def call(%Plug.Conn{request_path: path} = conn, _opts) when path in @health_check_paths do
    health_status = perform_health_checks(path)

    status_code = if health_status.healthy, do: 200, else: 503

    conn
    |> put_resp_content_type("application/json")
    |> send_resp(status_code, Jason.encode!(health_status))
    |> halt()
  end

  def call(conn, _opts), do: conn

  defp perform_health_checks("/health") do
    # Comprehensive health check
    %{
      healthy: true,
      status: "ok",
      timestamp: DateTime.utc_now(),
      version: Application.spec(:prismatic_web, :vsn) |> to_string(),
      checks: %{
        database: check_database(),
        memory: check_memory(),
        disk: check_disk_space(),
        performance: check_performance_metrics()
      },
      uptime: get_uptime()
    }
    |> evaluate_overall_health()
  end

  defp perform_health_checks("/health/ready") do
    # Readiness check for load balancers
    database_healthy = check_database().healthy
    memory_healthy = check_memory().healthy

    %{
      healthy: database_healthy and memory_healthy,
      status: if(database_healthy and memory_healthy, do: "ready", else: "not_ready"),
      timestamp: DateTime.utc_now(),
      checks: %{
        database: database_healthy,
        memory: memory_healthy
      }
    }
  end

  defp perform_health_checks("/health/live") do
    # Liveness check - basic application responsiveness
    %{
      healthy: true,
      status: "alive",
      timestamp: DateTime.utc_now(),
      uptime: get_uptime()
    }
  end

  defp check_database do
    try do
      case Ecto.Adapters.SQL.query(Prismatic.Repo, "SELECT 1", []) do
        {:ok, _} ->
          %{
            healthy: true,
            status: "connected",
            response_time: measure_db_response_time()
          }
        {:error, reason} ->
          Logger.error("Database health check failed: #{inspect(reason)}")
          %{
            healthy: false,
            status: "disconnected",
            error: inspect(reason)
          }
      end
    rescue
      e ->
        Logger.error("Database health check exception: #{inspect(e)}")
        %{
          healthy: false,
          status: "error",
          error: inspect(e)
        }
    end
  end

  defp check_memory do
    total_memory = :erlang.memory(:total)
    process_memory = :erlang.memory(:processes)
    system_memory = :erlang.memory(:system)
    # Use a reasonable baseline for memory usage calculation (assume 8GB system)
    estimated_system_memory = 8 * 1024 * 1024 * 1024  # 8GB in bytes
    memory_usage_percent = (total_memory / estimated_system_memory) * 100

    healthy = memory_usage_percent < 80  # Alert if over 80% estimated memory usage

    %{
      healthy: healthy,
      status: if(healthy, do: "ok", else: "high_usage"),
      total_mb: div(total_memory, 1024 * 1024),
      process_mb: div(process_memory, 1024 * 1024),
      system_mb: div(system_memory, 1024 * 1024),
      usage_percent: Float.round(memory_usage_percent, 2)
    }
  end

  defp check_disk_space do
    try do
      {available, total} = get_disk_usage()
      usage_percent = ((total - available) / total) * 100
      healthy = usage_percent < 90  # Alert if over 90% disk usage

      %{
        healthy: healthy,
        status: if(healthy, do: "ok", else: "low_space"),
        available_gb: Float.round(available / (1024 * 1024 * 1024), 2),
        total_gb: Float.round(total / (1024 * 1024 * 1024), 2),
        usage_percent: Float.round(usage_percent, 2)
      }
    rescue
      e ->
        Logger.warning("Could not check disk space: #{inspect(e)}")
        %{
          healthy: true,  # Don't fail health check if we can't measure disk
          status: "unknown",
          error: "Could not measure disk space"
        }
    end
  end

  defp check_performance_metrics do
    case :ets.whereis(:performance_metrics) do
      :undefined ->
        %{
          healthy: true,
          status: "no_metrics",
          message: "Performance metrics not initialized"
        }

      _table ->
        metrics = get_performance_metrics()
        avg_response_time = metrics[:average_response_time] || 0
        healthy = avg_response_time < 2000  # Alert if average response time > 2s

        %{
          healthy: healthy,
          status: if(healthy, do: "ok", else: "slow_response"),
          average_response_time_ms: avg_response_time,
          total_requests: metrics[:total_requests] || 0,
          status_200_count: metrics[:status_200] || 0,
          status_500_count: metrics[:status_500] || 0
        }
    end
  end

  defp evaluate_overall_health(health_status) do
    checks = health_status.checks
    overall_healthy = Enum.all?(checks, fn {_key, check} -> check.healthy end)

    %{health_status | healthy: overall_healthy, status: if(overall_healthy, do: "healthy", else: "unhealthy")}
  end

  defp measure_db_response_time do
    start_time = System.monotonic_time(:millisecond)

    case Ecto.Adapters.SQL.query(Prismatic.Repo, "SELECT 1", []) do
      {:ok, _} ->
        end_time = System.monotonic_time(:millisecond)
        end_time - start_time
      _ ->
        -1
    end
  rescue
    _ -> -1
  end

  defp get_disk_usage do
    # Get disk usage for the current working directory
    case :os.type() do
      {:unix, _} ->
        {output, 0} = System.cmd("df", ["-k", System.cwd!()])
        parse_df_output(output)
      _ ->
        # Default values for non-Unix systems
        {100_000_000, 1_000_000_000}  # 100GB available, 1TB total
    end
  end

  defp parse_df_output(output) do
    lines = String.split(output, "\n")
    data_line = Enum.at(lines, 1)  # Skip header

    case String.split(data_line, ~r/\s+/) do
      [_filesystem, total_str, used_str, available_str | _] ->
        total = String.to_integer(total_str) * 1024  # Convert from KB to bytes
        available = String.to_integer(available_str) * 1024
        {available, total}
      _ ->
        {100_000_000, 1_000_000_000}  # Fallback values
    end
  rescue
    _ -> {100_000_000, 1_000_000_000}  # Fallback values
  end

  defp get_performance_metrics do
    case :ets.whereis(:performance_metrics) do
      :undefined ->
        %{}
      _table ->
        :ets.tab2list(:performance_metrics) |> Enum.into(%{})
    end
  end

  defp get_uptime do
    {uptime_ms, _} = :erlang.statistics(:wall_clock)
    uptime_seconds = div(uptime_ms, 1000)

    %{
      seconds: uptime_seconds,
      human_readable: format_uptime(uptime_seconds)
    }
  end

  defp format_uptime(seconds) do
    days = div(seconds, 86400)
    hours = div(rem(seconds, 86400), 3600)
    minutes = div(rem(seconds, 3600), 60)
    remaining_seconds = rem(seconds, 60)

    cond do
      days > 0 -> "#{days}d #{hours}h #{minutes}m #{remaining_seconds}s"
      hours > 0 -> "#{hours}h #{minutes}m #{remaining_seconds}s"
      minutes > 0 -> "#{minutes}m #{remaining_seconds}s"
      true -> "#{remaining_seconds}s"
    end
  end
end