defmodule PrismaticTelemetry.Application do
  @moduledoc """
  OTP Application for PrismaticTelemetry.

  Starts the telemetry supervision tree, configures structured logging,
  and sets up telemetry handlers for platform-wide observability.
  """

  use Application

  @impl true
  def start(_type, _args) do
    # Logger formatter is configured globally in `config/config.exs` via
    # `Prismatic.Observability.format/4`. Do NOT reconfigure the :console
    # backend here — overriding it caused fallback-to-`:info <msg>` lines
    # whenever Jason encoding failed on metadata (PIDs, refs, raw timestamp
    # tuples). The canonical observability formatter handles all of those
    # cases uniformly.
    #
    # Install dedup filter for flooding patterns (logger_std_h.erl IO
    # failure recursion). Idempotent — safe across application restarts.
    PrismaticTelemetry.LogDedupFilter.install()

    children = [
      # Enterprise monitoring system
      {PrismaticTelemetry.EnterpriseMonitoring, []},

      # Alert management system
      {PrismaticTelemetry.AlertManager, []},

      # Crash-loop detector — sliding-window velocity gate over the "errors"
      # PubSub topic. Fires throttled alerts when a fingerprint repeats above
      # threshold, before cascading failures starve the beam scheduler.
      {PrismaticTelemetry.CrashLoopDetector, []},

      # Enhanced alerting system with intelligence and auto-remediation
      {PrismaticTelemetry.EnhancedAlerting, []},

      # Performance prediction system
      {PrismaticTelemetry.PerformancePredictor, []},

      # Comprehensive observability orchestrator
      {PrismaticTelemetry.ObservabilityOrchestrator, []},

      # Security monitoring system
      {PrismaticTelemetry.SecurityMonitor, []},

      # Quality gates monitor
      {PrismaticTelemetry.QualityGatesMonitor, []},

      # Platform-wide cross-app health aggregator (unified observability)
      {PrismaticTelemetry.PlatformHealthAggregator, []},

      # Telemetry supervisor for metrics collection
      {PrismaticTelemetry.MetricsSupervisor, []},

      # Prometheus metrics reporter
      {PrismaticTelemetry.PrometheusReporter, []},

      # Periodic telemetry poller
      {
        :telemetry_poller,
        measurements: periodic_measurements(),
        period: 10_000,  # 10 seconds
        name: PrismaticTelemetry.Poller
      },

      # ETS table size poller — emits [:prismatic, :cache, :size] events
      # for every live ETS table on a fixed interval. Centralized so each
      # cache gets size telemetry without per-cache opt-in.
      {PrismaticTelemetry.EtsSizePoller, []}
    ]

    opts = [strategy: :one_for_one, name: PrismaticTelemetry.Supervisor]

    case Supervisor.start_link(children, opts) do
      {:ok, pid} ->
        # Telemetry handler configuration disabled: compilation order dependency between
        # PrismaticTelemetry and consuming apps creates circular init. Handlers are
        # configured lazily by each consuming app via :telemetry.attach/4 instead.

        PrismaticTelemetry.info("Enterprise telemetry system started", %{
          supervisor_pid: pid,
          children: length(children)
        })

        {:ok, pid}

      {:error, reason} ->
        PrismaticTelemetry.error("Failed to start telemetry system", %{
          error: reason
        })

        {:error, reason}
    end
  end

  @impl true
  def stop(_state) do
    # Clean up telemetry handlers
    :telemetry.detach(:structured_logger)
    :telemetry.detach(:error_tracker)
    :telemetry.detach(:enterprise_monitoring)
    :telemetry.detach(:alert_management)
    :ok
  end

  # ============================================================================
  # Telemetry Handler Configuration
  # ============================================================================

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
      {__MODULE__, :dispatch_health_check, []},

      # Performance metrics for prediction
      {__MODULE__, :dispatch_performance_metrics, []}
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

  @doc false
  @spec dispatch_performance_metrics() :: :ok
  def dispatch_performance_metrics do
    memory = :erlang.memory()
    total_memory = Keyword.get(memory, :total)
    system_memory = Keyword.get(memory, :system)

    # Calculate CPU usage approximation from run queue
    run_queue = :erlang.statistics(:run_queue)
    cpu_usage = min(run_queue * 10.0, 100.0)  # Rough approximation

    # Memory usage percentage (simplified)
    memory_usage = (system_memory / total_memory) * 100.0

    # Feed metrics to PerformancePredictor
    PrismaticTelemetry.PerformancePredictor.record_metric(:cpu_usage, cpu_usage, %{source: :poller})
    PrismaticTelemetry.PerformancePredictor.record_metric(:memory_usage, memory_usage, %{source: :poller})

    # Emit telemetry events
    :telemetry.execute(
      [:prismatic, :performance, :metrics],
      %{cpu_usage: cpu_usage, memory_usage: memory_usage},
      %{source: :poller}
    )

    :ok
  end
end
