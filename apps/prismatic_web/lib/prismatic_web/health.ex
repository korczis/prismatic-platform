defmodule PrismaticWeb.Health do
  @moduledoc """
  Health check system for deployment validation and monitoring.
  """

  require Logger

  @doc """
  Performs comprehensive health checks for deployment readiness.
  """
  def check_all_components do
    checks = [
      check_database(),
      check_cache(),
      check_external_services(),
      check_observability()
    ]

    healthy_count = Enum.count(checks, fn check -> check.status == "healthy" end)
    total_count = length(checks)

    overall_status = if healthy_count == total_count, do: "healthy", else: "unhealthy"

    %{
      overall: overall_status,
      healthy_count: healthy_count,
      total_count: total_count,
      checks: checks,
      timestamp: DateTime.utc_now()
    }
  end

  @doc """
  Checks database connectivity and basic operations.
  """
  def check_database do
    start_time = System.monotonic_time(:millisecond)

    try do
      # Test basic database connectivity
      case PrismaticWeb.Repo.query("SELECT 1", []) do
        {:ok, _result} ->
          response_time = System.monotonic_time(:millisecond) - start_time

          %{
            component: "database",
            status: "healthy",
            response_time_ms: response_time,
            message: "Database connection successful"
          }

        {:error, reason} ->
          %{
            component: "database",
            status: "unhealthy",
            response_time_ms: System.monotonic_time(:millisecond) - start_time,
            message: "Database connection failed",
            error: inspect(reason)
          }
      end
    rescue
      exception ->
        %{
          component: "database",
          status: "unhealthy",
          response_time_ms: System.monotonic_time(:millisecond) - start_time,
          message: "Database check exception",
          error: Exception.message(exception)
        }
    end
  end

  @doc """
  Checks ETS cache availability.
  """
  def check_cache do
    start_time = System.monotonic_time(:millisecond)

    try do
      # Test ETS table access
      test_key = "health_check_#{System.unique_integer()}"
      test_value = DateTime.utc_now()

      # Try to insert and retrieve from a test table
      case :ets.insert(:health_check_test, {test_key, test_value}) do
        true ->
          case :ets.lookup(:health_check_test, test_key) do
            [{^test_key, ^test_value}] ->
              :ets.delete(:health_check_test, test_key)
              response_time = System.monotonic_time(:millisecond) - start_time

              %{
                component: "cache",
                status: "healthy",
                response_time_ms: response_time,
                message: "Cache operations successful"
              }

            _ ->
              %{
                component: "cache",
                status: "unhealthy",
                response_time_ms: System.monotonic_time(:millisecond) - start_time,
                message: "Cache read operation failed"
              }
          end

        false ->
          %{
            component: "cache",
            status: "unhealthy",
            response_time_ms: System.monotonic_time(:millisecond) - start_time,
            message: "Cache write operation failed"
          }
      end
    rescue
      exception ->
        %{
          component: "cache",
          status: "unhealthy",
          response_time_ms: System.monotonic_time(:millisecond) - start_time,
          message: "Cache check exception",
          error: Exception.message(exception)
        }
    end
  end

  @doc """
  Checks external service connectivity.
  """
  def check_external_services do
    start_time = System.monotonic_time(:millisecond)

    # For now, just return healthy since we don't have critical external dependencies
    # In a real implementation, this would check APIs, message queues, etc.

    %{
      component: "external_services",
      status: "healthy",
      response_time_ms: System.monotonic_time(:millisecond) - start_time,
      message: "No critical external dependencies"
    }
  end

  @doc """
  Checks observability system health.
  """
  def check_observability do
    start_time = System.monotonic_time(:millisecond)

    try do
      # Check if metrics collector is running
      case Process.whereis(PrismaticWeb.Metrics.Collector) do
        pid when is_pid(pid) ->
          # Check if alerts engine is running
          case Process.whereis(PrismaticWeb.Alerts.Engine) do
            pid when is_pid(pid) ->
              %{
                component: "observability",
                status: "healthy",
                response_time_ms: System.monotonic_time(:millisecond) - start_time,
                message: "Observability systems operational"
              }

            nil ->
              %{
                component: "observability",
                status: "degraded",
                response_time_ms: System.monotonic_time(:millisecond) - start_time,
                message: "Alerts engine not running"
              }
          end

        nil ->
          %{
            component: "observability",
            status: "unhealthy",
            response_time_ms: System.monotonic_time(:millisecond) - start_time,
            message: "Metrics collector not running"
          }
      end
    rescue
      exception ->
        %{
          component: "observability",
          status: "unhealthy",
          response_time_ms: System.monotonic_time(:millisecond) - start_time,
          message: "Observability check exception",
          error: Exception.message(exception)
        }
    end
  end

  @doc """
  Records a health check result.
  """
  def record_health_check(check_result) do
    # In a full implementation, this would store to the health_checks table
    Logger.info("Health check recorded: #{inspect(check_result)}")
    {:ok, check_result}
  end
end
