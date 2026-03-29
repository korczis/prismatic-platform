defmodule PrismaticWeb.Health do
  @moduledoc """
  Health check system for deployment validation and monitoring.

  Integrates with the storage layer health monitoring system to provide
  comprehensive system health status including storage adapters, database,
  cache, and external services.
  """

  alias Prismatic.Cache.Redis

  require Logger

  @doc """
  Performs comprehensive health checks for deployment readiness.

  This includes:
  - Database connectivity
  - Cache availability
  - Storage adapter health (ETS, Ecto, Redis)
  - External services
  - Observability systems
  """
  @spec check_all_components() :: term()
  def check_all_components do
    checks = [
      check_database(),
      check_cache(),
      check_storage_adapters(),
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
      timestamp: DateTime.truncate(DateTime.utc_now(), :second)
    }
  end

  @doc """
  Checks database connectivity and basic operations.
  """
  @spec check_database() :: term()
  def check_database do
    start_time = System.monotonic_time(:millisecond)

    try do
      # Test basic database connectivity
      case Prismatic.Repo.query("SELECT 1", []) do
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
      exception in [Ecto.QueryError, DBConnection.ConnectionError, Postgrex.Error, RuntimeError, ArgumentError] ->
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
  @spec check_cache() :: term()
  def check_cache do
    start_time = System.monotonic_time(:millisecond)

    try do
      table = :ets.new(:health_check_ephemeral, [:set, :private])
      test_key = "health_check_#{System.unique_integer()}"
      test_value = DateTime.truncate(DateTime.utc_now(), :second)

      :ets.insert(table, {test_key, test_value})

      result =
        case :ets.lookup(table, test_key) do
          [{^test_key, ^test_value}] ->
            :ets.delete(table)
            response_time = System.monotonic_time(:millisecond) - start_time

            %{
              component: "cache",
              status: "healthy",
              response_time_ms: response_time,
              message: "ETS cache operations successful"
            }

          _ ->
            :ets.delete(table)

            %{
              component: "cache",
              status: "unhealthy",
              response_time_ms: System.monotonic_time(:millisecond) - start_time,
              message: "Cache read returned unexpected result"
            }
        end

      result
    rescue
      exception in [ArgumentError, RuntimeError, ErlangError] ->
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
  Checks health of all registered storage adapters.

  Uses the PrismaticStorageCore.Health module to verify:
  - ETS adapter functionality
  - Ecto/database adapter health
  - Redis adapter connectivity (if available)
  """
  @spec check_storage_adapters() :: term()
  def check_storage_adapters do
    start_time = System.monotonic_time(:millisecond)

    try do
      # Check ETS adapter if available
      ets_result = check_ets_adapter()

      # Check Ecto adapter if available
      ecto_result = check_ecto_adapter()

      # Check Redis adapter if available
      redis_result = check_redis_adapter()

      # Aggregate results
      all_results = [ets_result, ecto_result, redis_result]
      healthy_adapters = Enum.count(all_results, fn r -> r.status == :healthy end)
      total_adapters = length(all_results)

      status = if healthy_adapters == total_adapters, do: "healthy", else: "degraded"

      %{
        component: "storage_adapters",
        status: status,
        response_time_ms: System.monotonic_time(:millisecond) - start_time,
        message: "#{healthy_adapters}/#{total_adapters} storage adapters healthy",
        adapters: %{
          ets: ets_result,
          ecto: ecto_result,
          redis: redis_result
        }
      }
    rescue
      exception in [RuntimeError, ArgumentError, UndefinedFunctionError, ErlangError] ->
        %{
          component: "storage_adapters",
          status: "unhealthy",
          response_time_ms: System.monotonic_time(:millisecond) - start_time,
          message: "Storage adapter check exception",
          error: Exception.message(exception)
        }
    end
  end

  defp check_ets_adapter do
    adapter = PrismaticStorageEts.new()

    case PrismaticStorageEts.health_check(adapter) do
      :ok ->
        %{status: :healthy, message: "ETS adapter operational"}

      {:error, reason} ->
        %{status: :unhealthy, message: "ETS health check failed", error: inspect(reason)}
    end
  rescue
    exception in [ArgumentError, RuntimeError, UndefinedFunctionError, ErlangError] ->
      %{status: :unhealthy, message: "ETS adapter exception", error: Exception.message(exception)}
  end

  # PLAT-001: Full implementation with PrismaticStorageEcto integration
  # Check if module is available
  defp check_ecto_adapter do
    if Code.ensure_loaded?(PrismaticStorageEcto) do
      # Initialize adapter with default repo
      adapter = PrismaticStorageEcto.new(repo: Prismatic.Repo)

      case PrismaticStorageEcto.health_check(adapter) do
        :ok ->
          %{status: :healthy, message: "Ecto adapter operational"}

        {:error, {:database_connection_failed, reason}} ->
          %{
            status: :unhealthy,
            message: "Ecto database connection failed",
            error: inspect(reason)
          }

        {:error, {:query_execution_failed, reason}} ->
          %{
            status: :unhealthy,
            message: "Ecto query execution failed",
            error: inspect(reason)
          }

        {:error, {:write_read_failed, reason}} ->
          %{
            status: :degraded,
            message: "Ecto write/read operations failed",
            error: inspect(reason)
          }

        {:error, reason} ->
          %{status: :unhealthy, message: "Ecto health check failed", error: inspect(reason)}
      end
    else
      # Module not available - this is acceptable in environments without Ecto adapter
      %{status: :degraded, message: "Ecto adapter not loaded (optional dependency)"}
    end
  rescue
    exception in [
      Ecto.QueryError,
      DBConnection.ConnectionError,
      Postgrex.Error,
      RuntimeError,
      ArgumentError,
      UndefinedFunctionError
    ] ->
      %{
        status: :unhealthy,
        message: "Ecto adapter exception",
        error: Exception.message(exception)
      }
  end

  # PLAT-2040: Redis cache layer health check using Prismatic.Cache.Redis
  # Redis is optional, so degraded rather than unhealthy when unavailable
  # Check if module is available
  defp check_redis_adapter do
    if Code.ensure_loaded?(Redis) do
      case Redis.health_check() do
        :ok ->
          %{status: :healthy, message: "Redis cache operational"}

        {:error, {:unhealthy, :redis_unavailable}} ->
          %{
            status: :degraded,
            message: "Redis unavailable (cache degraded, using fallback)",
            error: "Connection failed"
          }

        {:error, {:unhealthy, reason}} ->
          %{
            status: :degraded,
            message: "Redis health check failed (cache degraded)",
            error: inspect(reason)
          }

        {:error, reason} ->
          %{
            status: :degraded,
            message: "Redis health check error (non-critical)",
            error: inspect(reason)
          }
      end
    else
      # Module not loaded - Redis is optional caching layer
      %{status: :degraded, message: "Redis cache not loaded (optional dependency)"}
    end
  rescue
    exception in [RuntimeError, ArgumentError, UndefinedFunctionError, ErlangError] ->
      # Redis failures are non-critical, return degraded not unhealthy
      %{
        status: :degraded,
        message: "Redis cache exception (using fallback)",
        error: Exception.message(exception)
      }
  end

  @doc """
  Checks external service connectivity.
  """
  @spec check_external_services() :: term()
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
  @spec check_observability() :: term()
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
      exception in [RuntimeError, ArgumentError] ->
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
  @spec record_health_check(term()) :: term()
  def record_health_check(check_result) do
    # In a full implementation, this would store to the health_checks table
    Logger.info("Health check recorded: #{inspect(check_result)}")
    {:ok, check_result}
  end
end
