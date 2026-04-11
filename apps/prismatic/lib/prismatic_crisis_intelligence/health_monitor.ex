defmodule PrismaticCrisisIntelligence.HealthMonitor do
  @moduledoc """
  Monitors health of all Crisis Intelligence Pipeline components.

  The HealthMonitor is a GenServer that performs periodic health checks on all 16
  pipeline subsystems, tracks component availability over time, and determines
  overall system health status. It is the primary observability mechanism for the
  Crisis Intelligence Pipeline, providing both real-time health queries and
  scheduled background probing.

  ## Architecture

  The monitor maintains a map of `t:component_health/0` structs, one per monitored
  component. Each health check probes whether the component's registered process
  is alive via `Process.whereis/1` + `Process.alive?/1`. The check runs on a
  configurable interval (default: 30_000ms) using
  `Process.send_after/3` for scheduling.

  ## Health State Machine

  Each component transitions through health states based on consecutive check failures:

      :unknown ──(process alive)──> :healthy
      :healthy ──(process dead)───> :unknown  (1 failure)
      :unknown ──(process dead)───> :degraded (2 consecutive failures)
      :degraded ─(process dead)───> :unhealthy (5+ consecutive failures)
      any state ─(process alive)──> :healthy  (failures reset to 0)

  The overall pipeline status is derived from individual component statuses:

    * `:healthy` - All components report `:healthy`
    * `:degraded` - At least one component is `:unhealthy`
    * `:partial` - Mixed health states (some healthy, some degraded/unknown)
    * `:unknown` - All components are in `:unknown` state (e.g., right after startup)

  ## Monitored Components

  The following 16 components are tracked:

    * `:intelligence_stream` - Primary data ingestion stream
    * `:feed_aggregator` - Multi-source feed aggregation
    * `:source_coordinator` - Source management and coordination
    * `:crisis_predictor` - Predictive crisis analysis
    * `:threat_correlator` - Cross-source threat correlation
    * `:context_analyzer` - Contextual enrichment engine
    * `:scenario_generator` - Crisis scenario generation
    * `:scenario_matcher` - Scenario pattern matching
    * `:scenario_evolution` - Scenario evolution tracking
    * `:response_orchestrator` - Response action coordination
    * `:briefing_generator` - Intelligence briefing synthesis
    * `:alert_dispatcher` - Alert delivery system
    * `:crisis_system_bridge` - Bridge to PrismaticCrisis system
    * `:power_graph_integration` - PowerGraph knowledge graph integration
    * `:academy_integration` - Academy learning platform integration
    * `:metrics_collector` - Metrics aggregation (this pipeline's own collector)

  ## Usage Examples

      # Start the health monitor (typically done by the supervision tree)
      {:ok, pid} = PrismaticCrisisIntelligence.HealthMonitor.start_link()

      # Get overall pipeline health with percentage
      {:ok, health} = HealthMonitor.get_health()
      # => {:ok, %{
      #   overall_status: :healthy,
      #   healthy: 16,
      #   total: 16,
      #   health_percentage: 100.0,
      #   components: %{...},
      #   uptime_seconds: 3600
      # }}

      # Check a specific component on-demand (triggers immediate probe)
      {:ok, component} = HealthMonitor.check_component(:feed_aggregator)
      # => {:ok, %{name: :feed_aggregator, status: :healthy, last_check: ~U[...], ...}}

      # Get monitor operational status
      {:ok, status} = HealthMonitor.get_status()

  ## Integration Patterns

    * **Telemetry** - Emits `[:prismatic, :crisis_intelligence, :health_monitor, :started]`
      on startup for external monitoring hooks.
    * **Dashboard** - Pipeline dashboards query `get_health/1` to render component
      status grids and overall health percentage.
    * **Alerting** - External alerting systems can poll `get_health/1` and trigger
      notifications when `overall_status` degrades from `:healthy`.

  ## Performance Characteristics

    * Health checks are lightweight: `Process.whereis/1` + `Process.alive?/1` per component.
    * Full check cycle for all 16 components completes in microseconds.
    * Background checks are non-blocking; the monitor remains responsive to queries
      between check cycles.
    * Memory footprint is constant regardless of uptime (no historical data stored).

  ## Configuration

  Options accepted via `start_link/1`:

    * `:name` - Process registration name. Defaults to `#{inspect(__MODULE__)}`.
    * `:check_interval_ms` - Milliseconds between health check cycles.
      Defaults to `30_000`.

  ## Related Modules

    * `PrismaticCrisisIntelligence.MetricsCollector` - Metrics aggregation
    * `PrismaticCrisisIntelligence.AlertDispatcher` - Alert delivery
    * `PrismaticCrisisIntelligence.IntelligenceStream` - Primary data pipeline
  """

  use GenServer

  require Logger

  @default_check_interval 30_000

  @type component_health :: %{
          name: atom(),
          status: :healthy | :degraded | :unhealthy | :unknown,
          last_check: DateTime.t() | nil,
          consecutive_failures: non_neg_integer(),
          details: map()
        }

  @type state :: %{
          components: %{atom() => component_health()},
          check_interval_ms: non_neg_integer(),
          started_at: DateTime.t()
        }

  @components [
    :intelligence_stream,
    :feed_aggregator,
    :source_coordinator,
    :crisis_predictor,
    :threat_correlator,
    :context_analyzer,
    :scenario_generator,
    :scenario_matcher,
    :scenario_evolution,
    :response_orchestrator,
    :briefing_generator,
    :alert_dispatcher,
    :crisis_system_bridge,
    :power_graph_integration,
    :academy_integration,
    :metrics_collector
  ]

  # Client API

  @doc """
  Starts the HealthMonitor GenServer and links it to the calling process.

  On startup, all monitored components are initialized with `:unknown` status
  and a background health check cycle is scheduled according to the configured
  interval.

  ## Parameters

    * `opts` - Keyword list of options:
      * `:name` - Process registration name. Defaults to `#{inspect(__MODULE__)}`.
      * `:check_interval_ms` - Milliseconds between check cycles.
        Defaults to `30_000`.

  ## Return Values

    * `{:ok, pid}` - The monitor started successfully.
    * `{:error, {:already_started, pid}}` - A monitor with this name is already running.
    * `{:error, reason}` - Startup failed for another reason.

  ## Examples

      # Start with defaults
      {:ok, pid} = HealthMonitor.start_link()

      # Start with faster check interval for testing
      {:ok, pid} = HealthMonitor.start_link(name: :test_monitor, check_interval_ms: 1_000)
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Returns the comprehensive health status of the entire pipeline.

  Aggregates individual component health states into an overall status with
  a health percentage. This is a synchronous call providing a consistent
  point-in-time snapshot of all 16 monitored components.

  ## Parameters

    * `server` - The GenServer reference. Defaults to `#{inspect(__MODULE__)}`.

  ## Return Values

    * `{:ok, health}` - A map containing:
      * `:overall_status` - One of `:healthy`, `:degraded`, `:partial`, or `:unknown`.
      * `:healthy` - Count of components currently in `:healthy` state.
      * `:total` - Total number of monitored components.
      * `:health_percentage` - Float percentage of healthy components (0.0 to 100.0).
      * `:components` - Map of component name to `t:component_health/0`.
      * `:uptime_seconds` - Seconds since the monitor was started.

  ## Examples

      {:ok, health} = HealthMonitor.get_health()
      health.overall_status
      # => :healthy

      health.health_percentage
      # => 100.0
  """
  @spec get_health(GenServer.server()) :: {:ok, map()}
  def get_health(server \\ __MODULE__) do
    GenServer.call(server, :get_health, 15_000)
  end

  @doc """
  Performs an on-demand health check for a specific component and returns the result.

  Unlike the scheduled background checks, this triggers an immediate probe of
  the specified component's process liveness. The component's health state in
  the monitor is updated as a side-effect.

  ## Parameters

    * `server` - The GenServer reference. Defaults to `#{inspect(__MODULE__)}`.
    * `component_name` - Atom identifying the component (e.g., `:feed_aggregator`).
      Must be one of the 16 registered component names.

  ## Return Values

    * `{:ok, component_health}` - The updated `t:component_health/0` after the check.
    * `{:error, :unknown_component}` - The component name is not in the monitored set.

  ## Examples

      # Check a known component
      {:ok, health} = HealthMonitor.check_component(:crisis_predictor)
      health.status
      # => :healthy

      # Unknown component returns error
      {:error, :unknown_component} = HealthMonitor.check_component(:nonexistent)
  """
  @spec check_component(GenServer.server(), atom()) :: {:ok, component_health()}
  def check_component(server \\ __MODULE__, component_name) do
    GenServer.call(server, {:check_component, component_name}, 15_000)
  end

  @doc """
  Returns the operational status of the HealthMonitor process itself.

  Provides metadata about the monitor rather than the components it tracks.
  Useful for verifying the monitor is running and inspecting its configuration.

  ## Parameters

    * `server` - The GenServer reference. Defaults to `#{inspect(__MODULE__)}`.

  ## Return Values

    * `{:ok, status}` - A map with:
      * `:component_count` - Number of components being monitored.
      * `:check_interval_ms` - Current health check interval in milliseconds.
      * `:uptime_seconds` - Seconds since the monitor was started.

  ## Examples

      {:ok, status} = HealthMonitor.get_status()
      # => {:ok, %{component_count: 16, check_interval_ms: 30_000, uptime_seconds: 7200}}
  """
  @spec get_status(GenServer.server()) :: {:ok, map()}
  def get_status(server \\ __MODULE__) do
    GenServer.call(server, :get_status, 15_000)
  end

  # Server Callbacks

  @impl true
  def init(opts) do
    Logger.info("HealthMonitor started")

    :telemetry.execute(
      [:prismatic, :crisis_intelligence, :health_monitor, :started],
      %{system_time: System.system_time()},
      %{}
    )

    check_interval = Keyword.get(opts, :check_interval_ms, @default_check_interval)

    components =
      @components
      |> Enum.map(fn name ->
        {name,
         %{
           name: name,
           status: :unknown,
           last_check: nil,
           consecutive_failures: 0,
           details: %{}
         }}
      end)
      |> Map.new()

    schedule_health_check(check_interval)

    state = %{
      components: components,
      check_interval_ms: check_interval,
      started_at: DateTime.utc_now()
    }

    {:ok, state}
  end

  @impl true
  def handle_call(:get_health, _from, state) do
    healthy_count = Enum.count(state.components, fn {_k, v} -> v.status == :healthy end)
    total = map_size(state.components)

    health = %{
      overall_status: determine_overall_status(state.components),
      healthy: healthy_count,
      total: total,
      health_percentage:
        if(total > 0, do: Float.round(healthy_count / total * 100, 1), else: 0.0),
      components: state.components,
      uptime_seconds: DateTime.diff(DateTime.utc_now(), state.started_at)
    }

    {:reply, {:ok, health}, state}
  end

  def handle_call({:check_component, component_name}, _from, state) do
    case Map.get(state.components, component_name) do
      nil ->
        {:reply, {:error, :unknown_component}, state}

      component ->
        updated = perform_health_check(component)
        new_components = Map.put(state.components, component_name, updated)
        {:reply, {:ok, updated}, %{state | components: new_components}}
    end
  end

  def handle_call(:get_status, _from, state) do
    status = %{
      component_count: map_size(state.components),
      check_interval_ms: state.check_interval_ms,
      uptime_seconds: DateTime.diff(DateTime.utc_now(), state.started_at)
    }

    {:reply, {:ok, status}, state}
  end

  @impl true
  def handle_info(:run_health_checks, state) do
    new_components =
      state.components
      |> Enum.map(fn {name, component} -> {name, perform_health_check(component)} end)
      |> Map.new()

    schedule_health_check(state.check_interval_ms)
    {:noreply, %{state | components: new_components}}
  end

  def handle_info(msg, state) do
    Logger.debug("HealthMonitor received unexpected message: #{inspect(msg)}")
    {:noreply, state}
  end

  # Private Functions

  defp perform_health_check(component) do
    module = component_to_module(component.name)

    case check_process_alive(module) do
      true ->
        %{component | status: :healthy, last_check: DateTime.utc_now(), consecutive_failures: 0}

      false ->
        failures = component.consecutive_failures + 1

        status =
          cond do
            failures >= 5 -> :unhealthy
            failures >= 2 -> :degraded
            true -> :unknown
          end

        %{
          component
          | status: status,
            last_check: DateTime.utc_now(),
            consecutive_failures: failures
        }
    end
  end

  defp check_process_alive(module) do
    case Process.whereis(module) do
      nil -> false
      pid -> Process.alive?(pid)
    end
  end

  defp component_to_module(:intelligence_stream),
    do: PrismaticCrisisIntelligence.IntelligenceStream

  defp component_to_module(:feed_aggregator), do: PrismaticCrisisIntelligence.FeedAggregator
  defp component_to_module(:source_coordinator), do: PrismaticCrisisIntelligence.SourceCoordinator
  defp component_to_module(:crisis_predictor), do: PrismaticCrisisIntelligence.CrisisPredictor
  defp component_to_module(:threat_correlator), do: PrismaticCrisisIntelligence.ThreatCorrelator
  defp component_to_module(:context_analyzer), do: PrismaticCrisisIntelligence.ContextAnalyzer
  defp component_to_module(:scenario_generator), do: PrismaticCrisisIntelligence.ScenarioGenerator
  defp component_to_module(:scenario_matcher), do: PrismaticCrisisIntelligence.ScenarioMatcher
  defp component_to_module(:scenario_evolution), do: PrismaticCrisisIntelligence.ScenarioEvolution

  defp component_to_module(:response_orchestrator),
    do: PrismaticCrisisIntelligence.ResponseOrchestrator

  defp component_to_module(:briefing_generator), do: PrismaticCrisisIntelligence.BriefingGenerator
  defp component_to_module(:alert_dispatcher), do: PrismaticCrisisIntelligence.AlertDispatcher

  defp component_to_module(:crisis_system_bridge),
    do: PrismaticCrisisIntelligence.CrisisSystemBridge

  defp component_to_module(:power_graph_integration),
    do: PrismaticCrisisIntelligence.PowerGraphIntegration

  defp component_to_module(:academy_integration),
    do: PrismaticCrisisIntelligence.AcademyIntegration

  defp component_to_module(:metrics_collector), do: PrismaticCrisisIntelligence.MetricsCollector

  defp determine_overall_status(components) do
    statuses = components |> Map.values() |> Enum.map(& &1.status)

    cond do
      Enum.any?(statuses, &(&1 == :unhealthy)) -> :degraded
      Enum.all?(statuses, &(&1 == :healthy)) -> :healthy
      Enum.all?(statuses, &(&1 == :unknown)) -> :unknown
      true -> :partial
    end
  end

  defp schedule_health_check(interval) do
    Process.send_after(self(), :run_health_checks, interval)
  end
end
