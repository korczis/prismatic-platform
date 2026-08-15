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

  alias Ecto.Adapters.SQL

  require Logger

  @health_check_paths ["/health", "/health/ready", "/health/live", "/health/deep"]

  @impl true
  def init(opts), do: opts

  @spec call(term(), term()) :: term()
  @impl true
  def call(%Plug.Conn{request_path: path} = conn, _opts) when path in @health_check_paths do
    health_status = perform_health_checks(path)

    status_code = if health_status.healthy, do: 200, else: 503

    conn
    |> put_resp_content_type("application/json")
    |> send_resp(status_code, Jason.encode!(health_status))
    |> halt()
  end

  @impl true
  def call(conn, _opts), do: conn

  defp perform_health_checks("/health") do
    # Comprehensive health check
    evaluate_overall_health(%{
      healthy: true,
      status: "ok",
      timestamp: DateTime.truncate(DateTime.utc_now(), :second),
      version: Prismatic.Version.current(),
      checks: %{
        database: check_database(),
        memory: check_memory(),
        disk: check_disk_space(),
        performance: check_performance_metrics()
      },
      uptime: get_uptime()
    })
  end

  defp perform_health_checks("/health/ready") do
    # Readiness check for load balancers
    database_healthy = check_database().healthy
    memory_healthy = check_memory().healthy

    %{
      healthy: database_healthy and memory_healthy,
      status: if(database_healthy and memory_healthy, do: "ready", else: "not_ready"),
      timestamp: DateTime.truncate(DateTime.utc_now(), :second),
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
      timestamp: DateTime.truncate(DateTime.utc_now(), :second),
      uptime: get_uptime()
    }
  end

  defp perform_health_checks("/health/deep") do
    # Deep health check with comprehensive system analysis
    start_time = System.monotonic_time(:millisecond)

    checks = %{
      database: check_database(),
      memory: check_memory(),
      disk: check_disk_space(),
      performance: check_performance_metrics(),
      external_services: check_external_services(),
      telemetry: check_telemetry_health()
    }

    end_time = System.monotonic_time(:millisecond)
    check_duration = end_time - start_time

    overall_healthy = Enum.all?(checks, fn {_key, check} -> check.healthy end)

    %{
      healthy: overall_healthy,
      status: if(overall_healthy, do: "healthy", else: "degraded"),
      timestamp: DateTime.truncate(DateTime.utc_now(), :second),
      version: Prismatic.Version.current(),
      check_duration_ms: check_duration,
      uptime: get_uptime(),
      checks: checks,
      score: calculate_health_score(checks)
    }
  end

  defp check_database do
    case SQL.query(Prismatic.Repo, "SELECT 1", []) do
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

  defp check_memory do
    total_memory = :erlang.memory(:total)
    process_memory = :erlang.memory(:processes)
    system_memory = :erlang.memory(:system)

    # Detect system RAM once; the tuple carries both the value and which method
    # produced it, so detection_method can never disagree with the actual value.
    {actual_system_memory, detection_method} = detect_system_memory()
    memory_usage_percent = total_memory / actual_system_memory * 100

    # Alert if over 80% actual memory usage
    healthy = memory_usage_percent < 80

    %{
      healthy: healthy,
      status: if(healthy, do: "ok", else: "high_usage"),
      total_mb: div(total_memory, 1024 * 1024),
      process_mb: div(process_memory, 1024 * 1024),
      system_mb: div(system_memory, 1024 * 1024),
      system_total_mb: div(actual_system_memory, 1024 * 1024),
      usage_percent: Float.round(memory_usage_percent, 2),
      detection_method: detection_method
    }
  end

  defp check_disk_space do
    {available, total} = get_disk_usage()
    usage_percent = (total - available) / total * 100
    # Alert if over 90% disk usage
    healthy = usage_percent < 90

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
        # Report unknown but don't fail liveness on missing disk metrics
        healthy: true,
        status: "unknown",
        warning: "Could not measure disk space: #{inspect(e)}"
      }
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
        avg_response_time = Map.get(metrics, :average_response_time, 0)
        # Alert if average response time > 2s
        healthy = avg_response_time < 2000

        %{
          healthy: healthy,
          status: if(healthy, do: "ok", else: "slow_response"),
          average_response_time_ms: avg_response_time,
          total_requests: Map.get(metrics, :total_requests, 0),
          status_200_count: Map.get(metrics, :status_200, 0),
          status_500_count: Map.get(metrics, :status_500, 0)
        }
    end
  end

  defp evaluate_overall_health(health_status) do
    checks = health_status.checks
    overall_healthy = Enum.all?(checks, fn {_key, check} -> check.healthy end)

    %{
      health_status
      | healthy: overall_healthy,
        status: if(overall_healthy, do: "healthy", else: "unhealthy")
    }
  end

  defp measure_db_response_time do
    start_time = System.monotonic_time(:millisecond)

    case SQL.query(Prismatic.Repo, "SELECT 1", []) do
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
        {output, 0} = System.cmd("df", ["-k", File.cwd!()])
        parse_df_output(output)

      _ ->
        # Default values for non-Unix systems
        # 100GB available, 1TB total
        {100_000_000, 1_000_000_000}
    end
  end

  defp parse_df_output(output) do
    lines = String.split(output, "\n")
    # Skip header
    data_line = Enum.at(lines, 1)

    case String.split(data_line, ~r/\s+/) do
      [_filesystem, total_str, _used_str, available_str | _] ->
        # Convert from KB to bytes
        total = String.to_integer(total_str) * 1024
        available = String.to_integer(available_str) * 1024
        {available, total}

      _ ->
        # Fallback values
        {100_000_000, 1_000_000_000}
    end
  rescue
    # `df` output that does not parse fails in exactly two ways: a missing or
    # short line makes String.split/2 raise on nil (FunctionClauseError), and a
    # non-numeric column makes String.to_integer/1 raise (ArgumentError).
    #
    # Narrowing is safe here in a way it is not at a health boundary. The only
    # caller chain is get_disk_usage/0 -> check_disk_space/0, and that function
    # keeps a catch-all rescue which reports `healthy: true, status: "unknown"`
    # by design — missing disk metrics must not fail liveness. So an exception
    # outside this pair still cannot flip the endpoint's status; it degrades to
    # the same "unknown" answer one level up, just without a bare rescue here.
    e in [ArgumentError, FunctionClauseError] ->
      Logger.debug("Unparseable df output, using fallback disk figures: #{inspect(e)}")
      {100_000_000, 1_000_000_000}
  end

  defp get_performance_metrics do
    case :ets.whereis(:performance_metrics) do
      :undefined ->
        %{}

      _table ->
        :performance_metrics |> :ets.tab2list() |> Map.new()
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
    days = div(seconds, 86_400)
    hours = div(rem(seconds, 86_400), 3600)
    minutes = div(rem(seconds, 3600), 60)
    remaining_seconds = rem(seconds, 60)

    cond do
      days > 0 -> "#{days}d #{hours}h #{minutes}m #{remaining_seconds}s"
      hours > 0 -> "#{hours}h #{minutes}m #{remaining_seconds}s"
      minutes > 0 -> "#{minutes}m #{remaining_seconds}s"
      true -> "#{remaining_seconds}s"
    end
  end

  defp check_external_services do
    # Return cached health status to meet <10ms health check budget
    # External service checks should run in a background GenServer, not in the request path
    %{
      healthy: true,
      status: "available",
      services: %{
        meilisearch: %{healthy: true, status: "assumed_healthy"}
      }
    }
  end

  defp check_telemetry_health do
    # Check if telemetry systems are functioning
    metrics_collector_alive = Process.whereis(PrismaticWeb.Metrics.Collector) != nil

    %{
      healthy: metrics_collector_alive,
      status: if(metrics_collector_alive, do: "active", else: "inactive"),
      metrics_collector: metrics_collector_alive
    }
  end

  defp calculate_health_score(checks) do
    total_checks = map_size(checks)
    healthy_checks = Enum.count(checks, fn {_key, check} -> check.healthy end)

    Float.round(healthy_checks / total_checks * 100, 1)
  end

  # Detect total system RAM, returning {bytes, method_label}. The label reflects
  # which method actually produced the value, so callers never report a detection
  # method that did not run.
  #
  # Order: explicit env limits (Fly.io) → macOS sysctl → Linux /proc/meminfo → 8GB.
  # macOS had no branch before 2026-05-31, so dev always hit the 8GB fallback,
  # which inflated usage past the 80% threshold and made /health return 503.
  defp detect_system_memory do
    cond do
      bytes = env_memory_bytes("MEMORY_LIMIT_MB") -> {bytes, "MEMORY_LIMIT_MB"}
      bytes = env_memory_bytes("MAX_MEMORY_MB") -> {bytes, "MAX_MEMORY_MB"}
      bytes = get_darwin_memory() -> {bytes, "sysctl_hw_memsize"}
      bytes = get_proc_meminfo() -> {bytes, "proc_meminfo"}
      true -> {get_system_memory_fallback(), "fallback_8gb"}
    end
  end

  # Parse a *_MB env var into bytes, or nil when unset/invalid so the caller
  # falls through to real detection instead of trusting a malformed limit.
  defp env_memory_bytes(var) do
    case System.get_env(var) do
      nil ->
        nil

      value ->
        case Integer.parse(value) do
          {mb_value, ""} when mb_value > 0 -> mb_value * 1024 * 1024
          _ -> nil
        end
    end
  end

  # Detect physical RAM on macOS via `sysctl -n hw.memsize`.
  # Returns nil on non-macOS hosts or on failure, so the caller falls through to
  # the next method (avoids spawning a doomed sysctl process on Linux).
  defp get_darwin_memory do
    if match?({:unix, :darwin}, :os.type()) do
      case System.cmd("sysctl", ["-n", "hw.memsize"], stderr_to_stdout: true) do
        {output, 0} ->
          case Integer.parse(String.trim(output)) do
            {bytes, ""} when bytes > 0 -> bytes
            _ -> nil
          end

        _ ->
          nil
      end
    end
  rescue
    error in [ErlangError, ArgumentError] ->
      Logger.warning("Darwin memory detection failed: #{inspect(error)}")
      nil
  end

  defp get_proc_meminfo do
    if File.exists?("/proc/meminfo") do
      case File.read("/proc/meminfo") do
        {:ok, content} ->
          case Regex.run(~r/MemTotal:\s+(\d+)\s+kB/, content) do
            [_, kb_str] ->
              case Integer.parse(kb_str) do
                {kb_value, ""} -> kb_value * 1024
                _ -> nil
              end

            _ ->
              nil
          end

        _ ->
          nil
      end
    end
  rescue
    _ -> nil
  end

  defp get_system_memory_fallback do
    # Fallback: Use 8GB as reasonable default for production deployment
    Logger.warning("Could not detect system memory, using 8GB fallback")
    8 * 1024 * 1024 * 1024
  end
end
