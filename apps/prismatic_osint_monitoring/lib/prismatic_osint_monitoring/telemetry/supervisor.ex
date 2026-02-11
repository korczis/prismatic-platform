defmodule PrismaticOsintMonitoring.Telemetry.Supervisor do
  @moduledoc """
  Supervision tree for telemetry metrics collection.

  Manages telemetry poller, metrics definitions, and event handlers
  for comprehensive OSINT operation monitoring.
  """

  use Supervisor

  require Logger

  def start_link(opts) do
    Supervisor.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl true
  def init(_opts) do
    Logger.debug("Starting Telemetry Supervisor")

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
      :memory,
      :total_run_queue_lengths,
      # Scheduler usage via MFA tuple (telemetry_poller 1.3.0 compatible)
      {__MODULE__, :emit_scheduler_usage, []},

      # OSINT-specific metrics via MFA tuples
      {__MODULE__, :emit_osint_operations, []},
      {__MODULE__, :emit_adapter_health, []},
      {__MODULE__, :emit_rate_limiter_status, []},
      {__MODULE__, :emit_investigation_queue_depth, []}
    ]
  end

  @doc """
  Emits scheduler utilization metrics via telemetry.
  Called by telemetry_poller as MFA tuple.
  """
  def emit_scheduler_usage do
    :erlang.system_flag(:scheduler_wall_time, true)

    utilization =
      case :erlang.statistics(:scheduler_wall_time) do
        scheduler_times when is_list(scheduler_times) ->
          utilizations =
            Enum.map(scheduler_times, fn {_id, active, total} ->
              if total > 0, do: active / total * 100, else: 0.0
            end)

          Enum.sum(utilizations) / max(length(utilizations), 1)

        _ ->
          0.0
      end

    :telemetry.execute(
      [:prismatic, :osint, :vm, :scheduler],
      %{utilization: Float.round(utilization, 2)},
      %{}
    )
  end

  @doc """
  Emits OSINT operations count metrics via telemetry.
  Called by telemetry_poller as MFA tuple.
  """
  def emit_osint_operations do
    measurements = osint_operations_count()

    :telemetry.execute(
      [:prismatic, :osint, :investigations],
      measurements,
      %{}
    )
  end

  @doc """
  Emits adapter health status metrics via telemetry.
  Called by telemetry_poller as MFA tuple.
  """
  def emit_adapter_health do
    measurements = adapter_health_status()

    :telemetry.execute(
      [:prismatic, :osint, :adapters, :health],
      measurements,
      %{}
    )
  end

  @doc """
  Emits rate limiter status metrics via telemetry.
  Called by telemetry_poller as MFA tuple.
  """
  def emit_rate_limiter_status do
    measurements = rate_limiter_status()

    :telemetry.execute(
      [:prismatic, :osint, :rate_limiter],
      measurements,
      %{}
    )
  end

  @doc """
  Emits investigation queue depth metrics via telemetry.
  Called by telemetry_poller as MFA tuple.
  """
  def emit_investigation_queue_depth do
    measurements = investigation_queue_depth()

    :telemetry.execute(
      [:prismatic, :osint, :investigation_queue],
      measurements,
      %{}
    )
  end

  defp osint_operations_count do
    # PrismaticOsintCore.Investigation.Supervisor.stats/0 is not available.
    # Return safe defaults until the function is implemented.
    %{
      total_investigations: 0,
      active_investigations: 0,
      completed_investigations: 0,
      failed_investigations: 0
    }
  end

  defp adapter_health_status do
    if Process.whereis(PrismaticOsintMonitoring.HealthCheck.Aggregator) do
      case PrismaticOsintMonitoring.HealthCheck.Aggregator.current_status() do
        {:ok, status} ->
          %{
            healthy_adapters: Map.get(status, :healthy, 0),
            degraded_adapters: Map.get(status, :degraded, 0),
            unhealthy_adapters: Map.get(status, :unhealthy, 0),
            unknown_adapters: Map.get(status, :unknown, 0)
          }

        {:error, _} ->
          adapter_health_defaults()
      end
    else
      adapter_health_defaults()
    end
  end

  defp adapter_health_defaults do
    %{
      healthy_adapters: 0,
      degraded_adapters: 0,
      unhealthy_adapters: 0,
      unknown_adapters: 0
    }
  end

  defp rate_limiter_status do
    if Process.whereis(PrismaticOsintCore.Infrastructure.RateLimiter) do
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

          utilization =
            if total_capacity > 0, do: (1 - current_tokens / total_capacity) * 100, else: 0.0

          %{
            rate_limiter_utilization: Float.round(utilization, 2),
            rate_limited_sources: Enum.count(statuses, &(&1.current_tokens < 1))
          }

        _ ->
          rate_limiter_defaults()
      end
    else
      rate_limiter_defaults()
    end
  end

  defp rate_limiter_defaults do
    %{rate_limiter_utilization: 0.0, rate_limited_sources: 0}
  end

  defp investigation_queue_depth do
    # Query investigation queue depth
    %{
      pending_investigations: 0,
      queued_tasks: 0
    }
  end
end
