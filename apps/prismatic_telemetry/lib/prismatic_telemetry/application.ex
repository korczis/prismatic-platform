defmodule PrismaticTelemetry.Application do
  @moduledoc """
  OTP Application for PrismaticTelemetry.

  Starts the telemetry supervision tree, configures structured logging,
  and sets up telemetry handlers for platform-wide observability.
  """

  use Application

  @impl true
  def start(_type, _args) do
    # Configure structured logging
    PrismaticTelemetry.StructuredLogger.configure()

    children = [
      # Telemetry supervisor for metrics collection
      {PrismaticTelemetry.MetricsSupervisor, []},

      # Periodic telemetry poller
      {
        :telemetry_poller,
        measurements: periodic_measurements(),
        period: 10_000,  # 10 seconds
        name: PrismaticTelemetry.Poller
      }
    ]

    opts = [strategy: :one_for_one, name: PrismaticTelemetry.Supervisor]
    Supervisor.start_link(children, opts)
  end

  @impl true
  def stop(_state) do
    # Clean up telemetry handlers
    :telemetry.detach(:structured_logger)
    :telemetry.detach(:error_tracker)
    :ok
  end

  # ============================================================================
  # Periodic Measurements
  # ============================================================================

  @spec periodic_measurements() :: [tuple()]
  defp periodic_measurements do
    [
      # VM measurements
      {__MODULE__, :dispatch_vm_memory, []},
      {__MODULE__, :dispatch_vm_system_counts, []},
      {__MODULE__, :dispatch_vm_statistics, []},

      # Application measurements
      {__MODULE__, :dispatch_telemetry_stats, []},
      {__MODULE__, :dispatch_health_check, []}
    ]
  end

  @doc false
  @spec dispatch_vm_memory() :: :ok
  def dispatch_vm_memory do
    measurements = :erlang.memory() |> Enum.into(%{})

    :telemetry.execute(
      [:vm, :memory],
      measurements,
      %{source: :poller}
    )
  end

  @doc false
  @spec dispatch_vm_system_counts() :: :ok
  def dispatch_vm_system_counts do
    measurements = %{
      process_count: :erlang.system_info(:process_count),
      port_count: :erlang.system_info(:port_count),
      atom_count: :erlang.system_info(:atom_count)
    }

    :telemetry.execute(
      [:vm, :system_counts],
      measurements,
      %{source: :poller}
    )
  end

  @doc false
  @spec dispatch_vm_statistics() :: :ok
  def dispatch_vm_statistics do
    {wall_clock_time, _} = :erlang.statistics(:wall_clock)
    run_queue = :erlang.statistics(:run_queue)

    measurements = %{
      uptime_ms: wall_clock_time,
      run_queue: run_queue
    }

    :telemetry.execute(
      [:vm, :statistics],
      measurements,
      %{source: :poller}
    )
  end

  @doc false
  @spec dispatch_telemetry_stats() :: :ok
  def dispatch_telemetry_stats do
    handlers = :telemetry.list_handlers([:prismatic])
    handler_count = length(handlers)

    measurements = %{
      handler_count: handler_count
    }

    :telemetry.execute(
      [:prismatic, :telemetry, :stats],
      measurements,
      %{source: :poller, handlers: handler_count}
    )
  end

  @doc false
  @spec dispatch_health_check() :: :ok
  def dispatch_health_check do
    health_status = PrismaticTelemetry.health()

    health_value = case health_status do
      :healthy -> 1
      :unhealthy -> 0
    end

    measurements = %{
      status_value: health_value,
      timestamp: System.system_time()
    }

    :telemetry.execute(
      [:prismatic, :telemetry, :health],
      measurements,
      %{status: health_status, source: :poller}
    )
  end
end
