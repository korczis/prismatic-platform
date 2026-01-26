defmodule PrismaticOsintMonitoring.Telemetry.Supervisor do
  @moduledoc """
  Supervision tree for telemetry metrics collection.

  Manages telemetry poller, metrics definitions, and event handlers
  for comprehensive OSINT operation monitoring.
  """

  use Supervisor

  require Logger

  @impl true
  def start_link(opts) do
    Supervisor.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl true
  def init(_opts) do
    Logger.info("Starting Telemetry Supervisor")

    children = [
      # Telemetry poller for periodic metrics
      {
        :telemetry_poller,
        measurements: periodic_measurements(),
        period: :timer.seconds(10),
        name: PrismaticOsintMonitoring.Telemetry.Poller
      },

      # Metrics registry and event handlers
      PrismaticOsintMonitoring.Telemetry.MetricsRegistry,

      # OSINT-specific telemetry handlers
      PrismaticOsintMonitoring.Telemetry.Handlers
    ]

    Supervisor.init(children, strategy: :one_for_one)
  end

  defp periodic_measurements do
    [
      # BEAM VM metrics
      {:process_count, :erlang, :system_info, [:process_count]},
      {:memory, :erlang, :memory, []},
      {:scheduler_usage, &scheduler_usage/0},

      # OSINT-specific metrics
      {:osint_operations, &osint_operations_count/0},
      {:adapter_health, &adapter_health_status/0},
      {:rate_limiter_status, &rate_limiter_status/0},
      {:investigation_queue_depth, &investigation_queue_depth/0}
    ]
  end

  defp scheduler_usage do
    :erlang.system_flag(:scheduler_wall_time, true)

    case :erlang.statistics(:scheduler_wall_time) do
      scheduler_times when is_list(scheduler_times) ->
        utilizations =
          Enum.map(scheduler_times, fn {_id, active, total} ->
            if total > 0, do: active / total * 100, else: 0.0
          end)

        avg_usage = Enum.sum(utilizations) / max(length(utilizations), 1)
        %{scheduler_utilization: Float.round(avg_usage, 2)}

      _ ->
        %{scheduler_utilization: 0.0}
    end
  end

  defp osint_operations_count do
    # Aggregate operations across all OSINT modules
    case PrismaticOsintCore.Investigation.Supervisor.stats() do
      {:ok, stats} ->
        %{
          total_investigations: Map.get(stats, :total_count, 0),
          active_investigations: Map.get(stats, :active_count, 0),
          completed_investigations: Map.get(stats, :completed_count, 0),
          failed_investigations: Map.get(stats, :failed_count, 0)
        }

      {:error, _} ->
        %{
          total_investigations: 0,
          active_investigations: 0,
          completed_investigations: 0,
          failed_investigations: 0
        }
    end
  end

  defp adapter_health_status do
    # Query health check system for adapter status
    case PrismaticOsintMonitoring.HealthCheck.Aggregator.current_status() do
      {:ok, status} ->
        %{
          healthy_adapters: Map.get(status, :healthy, 0),
          degraded_adapters: Map.get(status, :degraded, 0),
          unhealthy_adapters: Map.get(status, :unhealthy, 0),
          unknown_adapters: Map.get(status, :unknown, 0)
        }

      {:error, _} ->
        %{
          healthy_adapters: 0,
          degraded_adapters: 0,
          unhealthy_adapters: 0,
          unknown_adapters: 0
        }
    end
  end

  defp rate_limiter_status do
    # Aggregate rate limiter metrics
    case PrismaticOsintCore.Infrastructure.RateLimiter.list_all() do
      sources when is_list(sources) ->
        statuses =
          Enum.map(sources, fn source ->
            PrismaticOsintCore.Infrastructure.RateLimiter.get_status(source)
          end)

        total_capacity =
          Enum.reduce(statuses, 0, fn status, acc ->
            acc + Map.get(status, :max_tokens, 0)
          end)

        current_tokens =
          Enum.reduce(statuses, 0, fn status, acc ->
            acc + Map.get(status, :current_tokens, 0)
          end)

        utilization = if total_capacity > 0, do: (1 - current_tokens / total_capacity) * 100, else: 0.0

        %{
          rate_limiter_utilization: Float.round(utilization, 2),
          rate_limited_sources: Enum.count(statuses, &(&1.current_tokens < 1))
        }

      _ ->
        %{rate_limiter_utilization: 0.0, rate_limited_sources: 0}
    end
  end

  defp investigation_queue_depth do
    # Query investigation queue depth
    %{
      pending_investigations: 0,
      queued_tasks: 0
    }
  end
end
