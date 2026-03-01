defmodule PrismaticTelemetry.PrometheusReporter do
  @moduledoc """
  Prometheus metrics reporter for Prismatic Platform telemetry data.

  Exports comprehensive platform metrics to Prometheus for monitoring, alerting,
  and visualization with Grafana dashboards. Provides standardized metric naming
  and labeling conventions for operational observability.

  ## Features

  - **All Platform Metrics** - Exports system, Phoenix, database, storage, API, agent, and business metrics
  - **Custom Histograms** - Performance-optimized bucket configurations for latency tracking
  - **Label Standardization** - Consistent labeling across all metric types
  - **Memory Efficiency** - Optimized for high-cardinality metrics without memory bloat
  - **Auto-Discovery** - Automatically exports all metrics defined in PrismaticTelemetry.Metrics
  """

  use GenServer
  require Logger

  alias PrismaticTelemetry.Metrics

  # Conditional alias - only if TelemetryMetricsPrometheus is available
  if Code.ensure_loaded?(TelemetryMetricsPrometheus.Core) do
    alias TelemetryMetricsPrometheus.Core
  end

  @prometheus_port 9568
  @metrics_path "/metrics"
  @update_interval 5_000  # 5 seconds

  # ============================================================================
  # Public API
  # ============================================================================

  @doc """
  Start the Prometheus metrics reporter.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Get the current Prometheus metrics endpoint URL.
  """
  @spec metrics_url() :: String.t()
  def metrics_url do
    port = Application.get_env(:prismatic_telemetry, :prometheus_port, @prometheus_port)
    "http://localhost:#{port}#{@metrics_path}"
  end

  @doc """
  Get current metrics registry statistics.
  """
  @spec registry_stats() :: map()
  def registry_stats do
    GenServer.call(__MODULE__, :get_registry_stats)
  end

  @doc """
  Force metrics export/update.
  """
  @spec force_export() :: :ok
  def force_export do
    GenServer.cast(__MODULE__, :force_export)
  end

  # ============================================================================
  # GenServer Implementation
  # ============================================================================

  @impl true
  @spec init(keyword()) :: {:ok, map()} | {:stop, term()}
  def init(opts) do
    # Configure Prometheus metrics
    port = Keyword.get(opts, :port, @prometheus_port)
    metrics_path = Keyword.get(opts, :path, @metrics_path)

    # Get all platform metrics
    platform_metrics = get_enhanced_metrics()

    # Start Prometheus Core with all metrics (if available)
    prometheus_result = try do
      case Code.ensure_loaded(TelemetryMetricsPrometheus.Core) do
        {:module, core_module} ->
          if function_exported?(core_module, :init, 1) do
            apply(core_module, :init, [[
              metrics: platform_metrics,
              port: port,
              path: metrics_path,
              protocol: :http,
              validation: :disabled
            ]])
          else
            :ok
          end

        {:error, _reason} ->
          :ok
      end
    rescue
      _ -> :ok
    end

    case prometheus_result do
      :ok ->
        PrismaticTelemetry.info("Prometheus reporter started", %{
          port: port,
          path: metrics_path,
          metrics_count: length(platform_metrics),
          url: "http://localhost:#{port}#{metrics_path}"
        })

        # Schedule periodic updates
        schedule_update()

        {:ok, %{
          port: port,
          path: metrics_path,
          metrics_count: length(platform_metrics),
          last_export: System.monotonic_time(:millisecond),
          export_count: 0
        }}

      {:error, reason} ->
        PrismaticTelemetry.error("Failed to initialize Prometheus reporter", %{
          error: reason,
          port: port,
          path: metrics_path
        })

        {:stop, reason}
    end
  end

  @impl true
  @spec handle_call(term(), GenServer.from(), map()) :: {:reply, term(), map()}
  def handle_call(:get_registry_stats, _from, state) do
    stats = %{
      port: state.port,
      path: state.path,
      metrics_count: state.metrics_count,
      last_export: state.last_export,
      export_count: state.export_count,
      uptime_ms: System.monotonic_time(:millisecond) - state.last_export,
      metrics_url: metrics_url()
    }

    {:reply, stats, state}
  end

  @impl true
  @spec handle_cast(term(), map()) :: {:noreply, map()}
  def handle_cast(:force_export, state) do
    new_state = perform_metrics_export(state)
    {:noreply, new_state}
  end

  @impl true
  @spec handle_info(term(), map()) :: {:noreply, map()}
  def handle_info(:update_metrics, state) do
    new_state = perform_metrics_export(state)
    schedule_update()
    {:noreply, new_state}
  end

  @impl true
  @spec terminate(term(), map()) :: :ok
  def terminate(_reason, _state) do
    PrismaticTelemetry.info("Prometheus reporter stopped", %{})
    :ok
  end

  # ============================================================================
  # Metrics Export
  # ============================================================================

  @spec perform_metrics_export(map()) :: map()
  defp perform_metrics_export(state) do
    start_time = System.monotonic_time(:millisecond)

    try do
      # Force telemetry events for current system state
      emit_current_system_metrics()

      # Update export statistics
      export_time = System.monotonic_time(:millisecond)
      duration = export_time - start_time

      PrismaticTelemetry.debug("Prometheus metrics exported", %{
        duration_ms: duration,
        export_count: state.export_count + 1
      })

      %{state |
        last_export: export_time,
        export_count: state.export_count + 1
      }

    rescue
      error ->
        PrismaticTelemetry.warning("Prometheus metrics export failed", %{
          error: Exception.message(error),
          export_count: state.export_count
        })

        state
    end
  end

  @spec emit_current_system_metrics() :: :ok
  defp emit_current_system_metrics do
    # Emit current system state as telemetry events for Prometheus export

    # VM Memory
    memory = :erlang.memory()
    :telemetry.execute([:vm, :memory], memory, %{source: :prometheus_export})

    # VM System counts
    system_counts = %{
      process_count: :erlang.system_info(:process_count),
      port_count: :erlang.system_info(:port_count),
      atom_count: :erlang.system_info(:atom_count)
    }
    :telemetry.execute([:vm, :system_counts], system_counts, %{source: :prometheus_export})

    # Health status
    health_status = PrismaticTelemetry.health()
    health_value = if health_status == :healthy, do: 1, else: 0
    :telemetry.execute([:prismatic, :telemetry, :health], %{status: health_value}, %{source: :prometheus_export})

    # Platform statistics
    :telemetry.execute([:prismatic, :telemetry, :stats], %{timestamp: System.system_time()}, %{source: :prometheus_export})
  end

  @spec schedule_update() :: reference()
  defp schedule_update do
    Process.send_after(self(), :update_metrics, @update_interval)
  end

  # ============================================================================
  # Enhanced Metrics Configuration
  # ============================================================================

  @spec get_enhanced_metrics() :: [Telemetry.Metrics.t()]
  defp get_enhanced_metrics do
    base_metrics = Metrics.all()
    enhanced_metrics = additional_prometheus_metrics()

    base_metrics ++ enhanced_metrics
  end

  @spec additional_prometheus_metrics() :: [Telemetry.Metrics.t()]
  defp additional_prometheus_metrics do
    import Telemetry.Metrics

    [
      # Enhanced system health metrics
      last_value("prismatic.telemetry.health.status",
        description: "Prismatic Platform health status (1=healthy, 0=unhealthy)"
      ),

      # Enhanced performance monitoring
      distribution("prismatic.phoenix.endpoint.stop.duration",
        description: "Phoenix endpoint response time distribution",
        unit: {:native, :millisecond},
        buckets: [1, 5, 10, 25, 50, 100, 250, 500, 1000, 2500, 5000, 10000],
        tags: [:method, :status]
      ),

      distribution("prismatic.phoenix.live_view.mount.duration",
        description: "LiveView mount time distribution",
        unit: {:native, :millisecond},
        buckets: [10, 25, 50, 100, 150, 250, 500, 1000, 2500],
        tags: [:view]
      ),

      distribution("prismatic.phoenix.live_view.handle_event.duration",
        description: "LiveView event handling time distribution",
        unit: {:native, :millisecond},
        buckets: [1, 5, 10, 25, 50, 100, 250, 500, 1000],
        tags: [:view, :event]
      ),

      # Agent execution metrics
      counter("prismatic.agent.execution.total",
        description: "Total agent executions",
        tags: [:agent_type, :command, :status]
      ),

      distribution("prismatic.agent.execution.duration",
        description: "Agent execution time distribution",
        unit: :millisecond,
        buckets: [100, 250, 500, 1000, 2500, 5000, 10000, 30000, 60000],
        tags: [:agent_type, :command]
      ),

      # OSINT tool metrics
      counter("prismatic.osint.tool.execution.total",
        description: "Total OSINT tool executions",
        tags: [:tool, :category, :status]
      ),

      distribution("prismatic.osint.tool.execution.duration",
        description: "OSINT tool execution time distribution",
        unit: :millisecond,
        buckets: [1000, 2500, 5000, 10000, 30000, 60000, 120000, 300000],
        tags: [:tool, :category]
      ),

      # API Gateway metrics
      counter("prismatic.api.request.total",
        description: "Total API requests",
        tags: [:method, :endpoint, :status]
      ),

      distribution("prismatic.api.request.duration",
        description: "API request duration distribution",
        unit: :millisecond,
        buckets: [1, 5, 10, 25, 50, 100, 250, 500, 1000, 2500],
        tags: [:method, :endpoint]
      ),

      # Database performance
      distribution("prismatic.repo.query.total_time",
        description: "Database query time distribution",
        unit: {:native, :millisecond},
        buckets: [0.5, 1, 2, 5, 10, 25, 50, 100, 250, 500, 1000],
        tags: [:source, :command]
      ),

      # Storage adapter performance
      counter("prismatic.storage.operation.total",
        description: "Total storage operations",
        tags: [:adapter, :operation, :result]
      ),

      distribution("prismatic.storage.operation.duration",
        description: "Storage operation duration distribution",
        unit: :millisecond,
        buckets: [1, 5, 10, 25, 50, 100, 250, 500, 1000],
        tags: [:adapter, :operation]
      ),

      # Memory and resource tracking
      last_value("vm.memory.total", unit: {:byte, :megabyte}),
      last_value("vm.memory.processes", unit: {:byte, :megabyte}),
      last_value("vm.memory.system", unit: {:byte, :megabyte}),
      last_value("vm.memory.binary", unit: {:byte, :megabyte}),
      last_value("vm.memory.ets", unit: {:byte, :megabyte}),

      last_value("vm.system_counts.process_count"),
      last_value("vm.system_counts.port_count"),
      last_value("vm.system_counts.atom_count")
    ]
  end
end