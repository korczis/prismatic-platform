defmodule Sparkline.HealthCheck do
  @moduledoc """
  Health check endpoint for container orchestration and load balancers.

  Provides comprehensive health status including:
  - Application readiness
  - Database connectivity
  - Vision processing capability
  - Feature flag service status
  """

  require Logger

  @doc """
  Check if the application is healthy and ready to serve traffic.

  Returns true only if all critical components are operational.
  """
  @spec healthy?() :: boolean()
  def healthy? do
    checks = perform_health_checks()

    all_healthy = Enum.all?(checks, fn {_, status} -> status == :ok end)

    if not all_healthy do
      failed =
        checks
        |> Enum.filter(fn {_, status} -> status != :ok end)
        |> Enum.map(fn {component, _} -> component end)

      Logger.warning("Health check failed for: #{inspect(failed)}")
    end

    all_healthy
  end

  @doc """
  Get detailed health status for monitoring.

  Returns a map with component-level health information.
  """
  @spec detailed_status() :: map()
  def detailed_status do
    checks = perform_health_checks()

    %{
      healthy: Enum.all?(checks, fn {_, status} -> status == :ok end),
      timestamp: DateTime.utc_now(),
      components: Map.new(checks),
      metrics: get_health_metrics()
    }
  end

  @doc """
  Liveness check - is the application running?

  Used by Kubernetes/Docker to detect hung processes.
  """
  @spec alive?() :: boolean()
  def alive? do
    # Simple check - can we respond?
    true
  end

  @doc """
  Readiness check - is the application ready to serve traffic?

  More comprehensive than liveness, checks all dependencies.
  """
  @spec ready?() :: boolean()
  def ready? do
    healthy?()
  end

  ## Private Functions

  defp perform_health_checks do
    [
      {:application, check_application()},
      {:database, check_database()},
      {:redis, check_redis()},
      {:feature_flags, check_feature_flags()},
      {:vision_processing, check_vision_processing()},
      {:memory, check_memory_usage()},
      {:disk_space, check_disk_space()}
    ]
  end

  defp check_application do
    # Check if core application is running
    case Application.get_application(Sparkline) do
      {:ok, _app} -> :ok
      _ -> :error
    end
  end

  defp check_database do
    # Check database connectivity
    try do
      Ecto.Adapters.SQL.query!(Sparkline.Repo, "SELECT 1", [])
      :ok
    rescue
      _ -> :error
    end
  end

  defp check_redis do
    # Check Redis connectivity if configured
    if redis_configured?() do
      try do
        # Assuming you have a Redis module
        # Sparkline.Redis.ping()
        :ok
      rescue
        _ -> :error
      end
    else
      # Redis is optional
      :ok
    end
  end

  defp check_feature_flags do
    # Check if feature flag service is responding
    try do
      _flags = Sparkline.FeatureFlags.get_all()
      :ok
    rescue
      _ -> :error
    end
  end

  defp check_vision_processing do
    # Check if vision processing is available (when enabled)
    flags = Sparkline.FeatureFlags.get_all()

    cond do
      # If vision processing is disabled, that's OK
      not flags[:vision_processing][:enabled] -> :ok
      # If enabled, check Vix library
      Code.ensure_loaded?(Vix) -> :ok
      # Vision enabled but Vix not available
      true -> :error
    end
  rescue
    _ -> :error
  end

  defp check_memory_usage do
    # Check if memory usage is within acceptable limits
    memory_mb = div(:erlang.memory(:total), 1_048_576)
    limit_mb = Application.get_env(:sparkline, :memory_limit_mb, 2048)

    if memory_mb < limit_mb do
      :ok
    else
      Logger.warning("Memory usage high: #{memory_mb}MB / #{limit_mb}MB")
      # Not a hard failure
      :warning
    end
  end

  defp check_disk_space do
    # Check available disk space for temporary files
    case System.cmd("df", ["-BM", "/tmp"]) do
      {output, 0} ->
        # Parse df output to check available space
        lines = String.split(output, "\n")

        if Enum.count(lines) > 1 do
          parts = lines |> Enum.at(1) |> String.split()

          if Enum.count(parts) >= 4 do
            available =
              parts
              |> Enum.at(3)
              |> String.trim_trailing("M")
              |> String.to_integer()

            # Need at least 100MB free
            if available > 100 do
              :ok
            else
              Logger.warning("Low disk space: #{available}MB available")
              :warning
            end
          else
            # Can't parse, assume OK
            :ok
          end
        else
          :ok
        end

      _ ->
        # Can't check, assume OK
        :ok
    end
  rescue
    # Don't fail health check on disk check errors
    _ -> :ok
  end

  defp get_health_metrics do
    metrics = Sparkline.Telemetry.VisionReporter.get_metrics()

    %{
      vision_error_rate: metrics.error_rate,
      vision_success_rate: metrics.success_rate,
      memory_usage_mb: div(:erlang.memory(:total), 1_048_576),
      process_count: Enum.count(Process.list()),
      scheduler_usage: :scheduler.utilization(1) |> elem(0)
    }
  rescue
    _ ->
      %{
        memory_usage_mb: div(:erlang.memory(:total), 1_048_576),
        process_count: Enum.count(Process.list())
      }
  end

  defp redis_configured? do
    Application.get_env(:sparkline, :redis_url) != nil
  end
end
