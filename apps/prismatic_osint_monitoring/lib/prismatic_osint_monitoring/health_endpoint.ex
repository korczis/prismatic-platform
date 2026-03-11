defmodule PrismaticOsintMonitoring.HealthEndpoint do
  @moduledoc """
  Production health check HTTP endpoint for OSINT services.

  Provides standardized health check responses for load balancers,
  Kubernetes probes, and monitoring systems.

  ## Endpoints

  - `GET /health` - Basic liveness probe (returns 200 if process alive)
  - `GET /health/ready` - Readiness probe (checks all dependencies)
  - `GET /health/detailed` - Detailed health with per-service status
  - `GET /health/circuit-breakers` - Circuit breaker status for all services
  - `GET /health/quotas` - API quota usage across all sources
  - `GET /health/metrics` - Key operational metrics

  ## Response Format

  ```json
  {
    "status": "healthy",
    "timestamp": "2026-01-28T10:00:00Z",
    "version": "1.0.0",
    "services": {
      "circuit_breakers": {"status": "healthy", "open": 0, "total": 17},
      "rate_limiters": {"status": "healthy"},
      "health_checks": {"status": "healthy", "healthy": 120, "degraded": 0},
      "alerting": {"status": "healthy"}
    },
    "uptime_seconds": 86400
  }
  ```

  ## Kubernetes Probes

  ```yaml
  livenessProbe:
    httpGet:
      path: /health
      port: 9569
    initialDelaySeconds: 30
    periodSeconds: 10

  readinessProbe:
    httpGet:
      path: /health/ready
      port: 9569
    initialDelaySeconds: 60
    periodSeconds: 30
  ```

  ## Configuration

      config :prismatic_osint_monitoring,
        health_endpoint_port: 9569,
        health_check_timeout: 5_000
  """

  use GenServer

  require Logger

  @default_port 9569
  @start_time System.system_time(:second)

  defmodule Response do
    @moduledoc false

    @type health_status :: :healthy | :degraded | :unhealthy

    @type t :: %__MODULE__{
            status: health_status(),
            timestamp: String.t(),
            version: String.t(),
            uptime_seconds: non_neg_integer(),
            services: map(),
            checks: map()
          }

    defstruct [
      :status,
      :timestamp,
      :version,
      :uptime_seconds,
      :services,
      :checks
    ]
  end

  # Client API

  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Basic liveness check - is the system alive?
  """
  @spec liveness() :: {:ok, map()}
  def liveness do
    {:ok,
     %{
       status: :healthy,
       timestamp: DateTime.utc_now() |> DateTime.to_iso8601(),
       uptime_seconds: System.system_time(:second) - @start_time
     }}
  end

  @doc """
  Readiness check - is the system ready to serve traffic?
  """
  @spec readiness() :: {:ok, map()} | {:error, map()}
  def readiness do
    checks = %{
      supervisor: check_supervisor_alive(),
      circuit_breaker_registry: check_circuit_breaker_registry(),
      monitoring: check_monitoring_alive(),
      ets_tables: check_ets_tables()
    }

    all_pass = Enum.all?(checks, fn {_, status} -> status == :ok end)

    if all_pass do
      {:ok,
       %{
         status: :ready,
         timestamp: DateTime.utc_now() |> DateTime.to_iso8601(),
         checks: checks
       }}
    else
      {:error,
       %{
         status: :not_ready,
         timestamp: DateTime.utc_now() |> DateTime.to_iso8601(),
         checks: checks
       }}
    end
  end

  @doc """
  Detailed health check with per-service status.
  """
  @spec detailed() :: {:ok, map()}
  def detailed do
    timestamp = DateTime.utc_now() |> DateTime.to_iso8601()

    services = %{
      osint_core: check_osint_core(),
      circuit_breakers: check_circuit_breakers_health(),
      rate_limiting: check_rate_limiting_health(),
      health_checks: check_health_aggregator(),
      alerting: check_alerting_health(),
      monitoring: check_monitoring_health()
    }

    overall_status = determine_overall_status(services)

    {:ok,
     %{
       status: overall_status,
       timestamp: timestamp,
       version: "1.0.0",
       uptime_seconds: System.system_time(:second) - @start_time,
       services: services,
       node: node(),
       otp_release: :erlang.system_info(:otp_release) |> to_string(),
       beam_memory_mb: Float.round(:erlang.memory(:total) / 1_048_576, 1),
       process_count: :erlang.system_info(:process_count)
     }}
  end

  @doc """
  Circuit breaker status for all registered services.
  """
  @spec circuit_breaker_status() :: {:ok, map()}
  def circuit_breaker_status do
    breakers =
      if Code.ensure_loaded?(PrismaticOsintCore.CircuitBreakerSupervisor) do
        try do
          PrismaticOsintCore.CircuitBreakerSupervisor.health_check()
        catch
          _, _ -> %{}
        end
      else
        %{}
      end

    open_count = Enum.count(breakers, fn {_, status} -> status == :open end)
    half_open_count = Enum.count(breakers, fn {_, status} -> status == :half_open end)
    closed_count = Enum.count(breakers, fn {_, status} -> status == :closed end)

    status =
      cond do
        open_count > map_size(breakers) / 2 -> :unhealthy
        open_count > 0 -> :degraded
        true -> :healthy
      end

    {:ok,
     %{
       status: status,
       total: map_size(breakers),
       open: open_count,
       half_open: half_open_count,
       closed: closed_count,
       services: breakers,
       timestamp: DateTime.utc_now() |> DateTime.to_iso8601()
     }}
  end

  @doc """
  API quota usage across all sources.
  """
  @spec quota_status() :: {:ok, map()}
  def quota_status do
    quotas =
      if Code.ensure_loaded?(PrismaticOsintCore.Infrastructure.QuotaManager) do
        case PrismaticOsintCore.Infrastructure.QuotaManager.all_statuses() do
          {:ok, statuses} -> statuses
          _ -> %{}
        end
      else
        %{}
      end

    {:ok,
     %{
       sources: quotas,
       total_sources: map_size(quotas),
       timestamp: DateTime.utc_now() |> DateTime.to_iso8601()
     }}
  end

  @doc """
  Key operational metrics.
  """
  @spec operational_metrics() :: {:ok, map()}
  def operational_metrics do
    memory = :erlang.memory()

    {:ok,
     %{
       beam: %{
         total_memory_mb: Float.round(Map.get(memory, :total) / 1_048_576, 1),
         process_memory_mb: Float.round(Map.get(memory, :processes) / 1_048_576, 1),
         ets_memory_mb: Float.round(Map.get(memory, :ets) / 1_048_576, 1),
         atom_memory_mb: Float.round(Map.get(memory, :atom) / 1_048_576, 1),
         binary_memory_mb: Float.round(Map.get(memory, :binary) / 1_048_576, 1),
         process_count: :erlang.system_info(:process_count),
         process_limit: :erlang.system_info(:process_limit),
         scheduler_count: :erlang.system_info(:schedulers_online),
         uptime_seconds: System.system_time(:second) - @start_time
       },
       timestamp: DateTime.utc_now() |> DateTime.to_iso8601()
     }}
  end

  # Server Callbacks

  @impl true
  def init(_opts) do
    port =
      Application.get_env(:prismatic_osint_monitoring, :health_endpoint_port, @default_port)

    Logger.debug("[HealthEndpoint] Initialized (port config: #{port})")

    {:ok, %{port: port}}
  end

  # Private Health Check Functions

  defp check_supervisor_alive do
    case Process.whereis(PrismaticOsintCore.Supervisor) do
      pid when is_pid(pid) -> :ok
      nil -> :error
    end
  end

  defp check_circuit_breaker_registry do
    case Process.whereis(PrismaticOsintCore.CircuitBreakerRegistry) do
      pid when is_pid(pid) -> :ok
      nil -> :error
    end
  end

  defp check_monitoring_alive do
    case Process.whereis(PrismaticOsintMonitoring.Supervisor) do
      pid when is_pid(pid) -> :ok
      nil -> :error
    end
  end

  defp check_ets_tables do
    tables = [
      :circuit_breaker_cache,
      :circuit_breakers
    ]

    missing =
      Enum.filter(tables, fn table ->
        :ets.whereis(table) == :undefined
      end)

    if missing == [] do
      :ok
    else
      :warn
    end
  end

  defp check_osint_core do
    case Process.whereis(PrismaticOsintCore.Supervisor) do
      pid when is_pid(pid) -> %{status: :healthy, pid: inspect(pid)}
      nil -> %{status: :unhealthy, reason: "Supervisor not running"}
    end
  end

  defp check_circuit_breakers_health do
    case circuit_breaker_status() do
      {:ok, cb_status} ->
        %{
          status: cb_status.status,
          open: cb_status.open,
          total: cb_status.total
        }
    end
  end

  defp check_rate_limiting_health do
    case Process.whereis(PrismaticOsintCore.RateLimiter.Registry) do
      pid when is_pid(pid) -> %{status: :healthy}
      nil -> %{status: :degraded, reason: "Rate limiter registry not available"}
    end
  end

  defp check_health_aggregator do
    if Process.whereis(PrismaticOsintMonitoring.HealthCheck.Aggregator) do
      case PrismaticOsintMonitoring.HealthCheck.Aggregator.current_status() do
        {:ok, status} ->
          overall =
            cond do
              status.unhealthy > 0 -> :degraded
              status.degraded > 0 -> :degraded
              true -> :healthy
            end

          %{
            status: overall,
            healthy: status.healthy,
            degraded: status.degraded,
            unhealthy: status.unhealthy,
            total: status.total
          }

        _ ->
          %{status: :unknown}
      end
    else
      %{status: :unknown, reason: "Aggregator not running"}
    end
  end

  defp check_alerting_health do
    case Process.whereis(PrismaticOsintMonitoring.AlertManager) do
      pid when is_pid(pid) -> %{status: :healthy}
      nil -> %{status: :degraded, reason: "Alert manager not running"}
    end
  end

  defp check_monitoring_health do
    components = [
      {PrismaticOsintMonitoring.Telemetry.MetricsRegistry, "metrics_registry"},
      {PrismaticOsintMonitoring.PrometheusExporter, "prometheus_exporter"},
      {PrismaticOsintMonitoring.HealthCheck.Scheduler, "health_scheduler"}
    ]

    statuses =
      Enum.map(components, fn {mod, name} ->
        case Process.whereis(mod) do
          pid when is_pid(pid) -> {name, :healthy}
          nil -> {name, :not_running}
        end
      end)
      |> Map.new()

    healthy_count = Enum.count(statuses, fn {_, v} -> v == :healthy end)

    overall =
      cond do
        healthy_count == map_size(statuses) -> :healthy
        healthy_count > 0 -> :degraded
        true -> :unhealthy
      end

    Map.put(statuses, :status, overall)
  end

  defp determine_overall_status(services) do
    statuses =
      Enum.map(services, fn {_, service_info} ->
        case service_info do
          %{status: status} -> status
          _ -> :unknown
        end
      end)

    cond do
      :unhealthy in statuses -> :unhealthy
      :degraded in statuses -> :degraded
      Enum.all?(statuses, &(&1 == :healthy)) -> :healthy
      true -> :degraded
    end
  end
end
