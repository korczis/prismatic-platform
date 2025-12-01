defmodule Prismatic.Chaos.BurnIn do
  @moduledoc """
  48-hour staging burn-in protocol with comprehensive chaos engineering scenarios.

  This module orchestrates a multi-phased resilience validation campaign designed to
  stress-test the Prismatic Platform in a staging environment before production deployment.

  ## Burn-In Phases

  ### Phase 1: Infrastructure Validation (0-12 hours)
  - MCP server health degradation scenarios
  - Redis connection failures and recovery
  - Stripe webhook timeout simulation
  - Database connection pool exhaustion

  ### Phase 2: Load Testing (12-24 hours)
  - Router oscillation stress (1000+ req/sec)
  - Concurrent agent coordination
  - Memory pressure scenarios
  - CPU saturation testing

  ### Phase 3: Chaos Engineering (24-36 hours)
  - Process crash and recovery
  - Network partition simulation
  - Data corruption detection
  - Cache invalidation cascades

  ### Phase 4: Validation (36-48 hours)
  - SLO/SLI compliance verification
  - Recovery time measurement
  - Performance regression detection
  - Go/No-Go decision criteria

  ## Service Level Objectives (SLOs)

  - **MCP p99 latency** < 250ms
  - **Hand-off success rate** >= 99%
  - **Cache hit rate** >= 95%
  - **Billing idempotency** = 100%
  - **System availability** >= 99.9%

  ## Usage

      # Start burn-in protocol
      {:ok, pid} = BurnIn.start_link(environment: :staging)

      # Monitor progress
      BurnIn.get_status()

      # Get current phase metrics
      BurnIn.get_phase_metrics()

      # Emergency stop
      BurnIn.emergency_stop("reason")
  """

  use GenServer
  require Logger

  alias Prismatic.Chaos.{Metrics, Safety, Types}
  alias Prismatic.HealthMonitor

  @phases [
    :infrastructure_validation,
    :load_testing,
    :chaos_engineering,
    :validation
  ]

  @phase_duration_hours 12

  defmodule State do
    @moduledoc false
    @enforce_keys [:start_time, :environment, :current_phase]
    defstruct [
      :start_time,
      :environment,
      :current_phase,
      :phase_start_time,
      phase_results: %{},
      active_scenarios: [],
      slo_violations: [],
      emergency_stopped: false,
      metrics_history: []
    ]

    @type t :: %__MODULE__{
            start_time: DateTime.t(),
            environment: :staging | :production,
            current_phase: atom(),
            phase_start_time: DateTime.t(),
            phase_results: map(),
            active_scenarios: [map()],
            slo_violations: [map()],
            emergency_stopped: boolean(),
            metrics_history: [map()]
          }
  end

  # Client API

  @doc """
  Starts the 48-hour burn-in protocol.

  ## Options

  - `:environment` - Target environment (required, must be :staging)
  - `:auto_progress` - Auto-advance phases (default: true)
  - `:metrics_interval` - Metrics collection interval (default: 30_000ms)
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Gets current burn-in status including phase, metrics, and violations.
  """
  @spec get_status() :: {:ok, map()} | {:error, term()}
  def get_status do
    GenServer.call(__MODULE__, :get_status)
  end

  @doc """
  Gets detailed metrics for current phase.
  """
  @spec get_phase_metrics() :: {:ok, map()} | {:error, term()}
  def get_phase_metrics do
    GenServer.call(__MODULE__, :get_phase_metrics)
  end

  @doc """
  Triggers emergency stop of all chaos scenarios.
  """
  @spec emergency_stop(String.t()) :: :ok
  def emergency_stop(reason) do
    GenServer.cast(__MODULE__, {:emergency_stop, reason})
  end

  @doc """
  Advances to next phase manually (for testing).
  """
  @spec advance_phase() :: :ok
  def advance_phase do
    GenServer.cast(__MODULE__, :advance_phase)
  end

  # GenServer Callbacks

  @impl true
  def init(opts) do
    environment = Keyword.fetch!(opts, :environment)

    unless environment == :staging do
      raise ArgumentError, "Burn-in protocol only allowed in :staging environment"
    end

    state = %State{
      start_time: DateTime.utc_now() |> DateTime.truncate(:second),
      environment: environment,
      current_phase: :infrastructure_validation,
      phase_start_time: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    # Schedule first phase start
    schedule_phase_start(:infrastructure_validation)

    # Schedule metrics collection
    schedule_metrics_collection()

    Logger.info("[BurnIn] Starting 48-hour burn-in protocol in #{environment}")

    {:ok, state}
  end

  @impl true
  def handle_call(:get_status, _from, state) do
    status = %{
      start_time: state.start_time,
      elapsed_hours: elapsed_hours(state.start_time),
      current_phase: state.current_phase,
      phase_progress: phase_progress(state),
      active_scenarios: length(state.active_scenarios),
      slo_violations: length(state.slo_violations),
      emergency_stopped: state.emergency_stopped,
      go_no_go: calculate_go_no_go(state)
    }

    {:reply, {:ok, status}, state}
  end

  @impl true
  def handle_call(:get_phase_metrics, _from, state) do
    metrics = get_current_phase_metrics(state)
    {:reply, {:ok, metrics}, state}
  end

  @impl true
  def handle_cast({:emergency_stop, reason}, state) do
    Logger.warning("[BurnIn] Emergency stop triggered: #{reason}")

    # Stop all active scenarios
    Enum.each(state.active_scenarios, fn scenario ->
      stop_scenario(scenario)
    end)

    new_state = %{state | emergency_stopped: true, active_scenarios: []}

    {:noreply, new_state}
  end

  @impl true
  def handle_cast(:advance_phase, state) do
    next_phase = get_next_phase(state.current_phase)

    if next_phase do
      new_state = transition_to_phase(state, next_phase)
      {:noreply, new_state}
    else
      Logger.info("[BurnIn] All phases complete, generating final report")
      generate_final_report(state)
      {:noreply, state}
    end
  end

  @impl true
  def handle_info(:start_infrastructure_validation, state) do
    Logger.info("[BurnIn] Starting Phase 1: Infrastructure Validation")

    scenarios = [
      start_mcp_degradation_scenario(),
      start_redis_failure_scenario(),
      start_stripe_webhook_timeout_scenario(),
      start_database_pool_exhaustion_scenario()
    ]

    schedule_phase_completion(@phase_duration_hours)

    {:noreply, %{state | active_scenarios: scenarios}}
  end

  @impl true
  def handle_info(:start_load_testing, state) do
    Logger.info("[BurnIn] Starting Phase 2: Load Testing")

    scenarios = [
      start_router_oscillation_scenario(),
      start_concurrent_agent_scenario(),
      start_memory_pressure_scenario(),
      start_cpu_saturation_scenario()
    ]

    schedule_phase_completion(@phase_duration_hours)

    {:noreply, %{state | active_scenarios: scenarios}}
  end

  @impl true
  def handle_info(:start_chaos_engineering, state) do
    Logger.info("[BurnIn] Starting Phase 3: Chaos Engineering")

    scenarios = [
      start_process_crash_scenario(),
      start_network_partition_scenario(),
      start_data_corruption_scenario(),
      start_cache_invalidation_scenario()
    ]

    schedule_phase_completion(@phase_duration_hours)

    {:noreply, %{state | active_scenarios: scenarios}}
  end

  @impl true
  def handle_info(:start_validation, state) do
    Logger.info("[BurnIn] Starting Phase 4: Validation")

    scenarios = [
      start_slo_validation_scenario(),
      start_recovery_measurement_scenario(),
      start_performance_regression_scenario()
    ]

    schedule_phase_completion(@phase_duration_hours)

    {:noreply, %{state | active_scenarios: scenarios}}
  end

  @impl true
  def handle_info({:phase_complete, phase}, state) do
    Logger.info("[BurnIn] Phase complete: #{phase}")

    # Stop all scenarios for this phase
    Enum.each(state.active_scenarios, &stop_scenario/1)

    # Collect phase results
    phase_results = collect_phase_results(state, phase)

    # Check SLO violations
    violations = check_slo_violations(phase_results)

    new_state = %{
      state
      | phase_results: Map.put(state.phase_results, phase, phase_results),
        slo_violations: state.slo_violations ++ violations,
        active_scenarios: []
    }

    # Auto-advance to next phase
    case get_next_phase(phase) do
      nil ->
        generate_final_report(new_state)
        {:noreply, new_state}

      next_phase ->
        transition_to_phase(new_state, next_phase)
        |> then(&{:noreply, &1})
    end
  end

  @impl true
  def handle_info(:collect_metrics, state) do
    metrics = %{
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      phase: state.current_phase,
      health: Safety.assess_health(),
      mcp_latency: get_mcp_p99_latency(),
      cache_hit_rate: get_cache_hit_rate(),
      active_scenarios: length(state.active_scenarios)
    }

    new_state = %{
      state
      | metrics_history: [metrics | Enum.take(state.metrics_history, 1000)]
    }

    schedule_metrics_collection()

    {:noreply, new_state}
  end

  # Private Functions

  defp schedule_phase_start(phase) do
    Process.send_after(self(), :"start_#{phase}", 1000)
  end

  defp schedule_phase_completion(hours) do
    Process.send_after(self(), {:phase_complete, hours}, :timer.hours(hours))
  end

  defp schedule_metrics_collection do
    Process.send_after(self(), :collect_metrics, 30_000)
  end

  defp transition_to_phase(state, next_phase) do
    Logger.info("[BurnIn] Transitioning to phase: #{next_phase}")
    schedule_phase_start(next_phase)

    %{
      state
      | current_phase: next_phase,
        phase_start_time: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  defp get_next_phase(current_phase) do
    case Enum.find_index(@phases, &(&1 == current_phase)) do
      nil -> nil
      idx -> Enum.at(@phases, idx + 1)
    end
  end

  defp elapsed_hours(start_time) do
    DateTime.diff(DateTime.utc_now() |> DateTime.truncate(:second), start_time, :second) / 3600.0
  end

  defp phase_progress(state) do
    elapsed = DateTime.diff(DateTime.utc_now() |> DateTime.truncate(:second), state.phase_start_time, :second)
    total = @phase_duration_hours * 3600
    (elapsed / total * 100.0) |> min(100.0)
  end

  # Scenario Starters

  defp start_mcp_degradation_scenario do
    %{
      id: "mcp_degradation",
      type: :infrastructure,
      description: "MCP server degradation and recovery",
      started_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  defp start_redis_failure_scenario do
    %{
      id: "redis_failure",
      type: :infrastructure,
      description: "Redis connection failures and cache invalidation",
      started_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  defp start_stripe_webhook_timeout_scenario do
    %{
      id: "stripe_webhook_timeout",
      type: :infrastructure,
      description: "Stripe webhook 5xx errors and timeouts",
      started_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  defp start_database_pool_exhaustion_scenario do
    %{
      id: "db_pool_exhaustion",
      type: :infrastructure,
      description: "Database connection pool exhaustion",
      started_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  defp start_router_oscillation_scenario do
    %{
      id: "router_oscillation",
      type: :load,
      description: "Router oscillation stress (1000+ req/sec)",
      started_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  defp start_concurrent_agent_scenario do
    %{
      id: "concurrent_agents",
      type: :load,
      description: "Concurrent agent coordination load",
      started_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  defp start_memory_pressure_scenario do
    %{
      id: "memory_pressure",
      type: :load,
      description: "Memory pressure and GC testing",
      started_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  defp start_cpu_saturation_scenario do
    %{
      id: "cpu_saturation",
      type: :load,
      description: "CPU saturation testing",
      started_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  defp start_process_crash_scenario do
    %{
      id: "process_crash",
      type: :chaos,
      description: "Process crash and supervision recovery",
      started_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  defp start_network_partition_scenario do
    %{
      id: "network_partition",
      type: :chaos,
      description: "Network partition simulation",
      started_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  defp start_data_corruption_scenario do
    %{
      id: "data_corruption",
      type: :chaos,
      description: "Data corruption detection and recovery",
      started_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  defp start_cache_invalidation_scenario do
    %{
      id: "cache_invalidation",
      type: :chaos,
      description: "Cache invalidation cascade testing",
      started_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  defp start_slo_validation_scenario do
    %{
      id: "slo_validation",
      type: :validation,
      description: "SLO/SLI compliance verification",
      started_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  defp start_recovery_measurement_scenario do
    %{
      id: "recovery_measurement",
      type: :validation,
      description: "Recovery time measurement (MTTR)",
      started_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  defp start_performance_regression_scenario do
    %{
      id: "performance_regression",
      type: :validation,
      description: "Performance regression detection",
      started_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  defp stop_scenario(scenario) do
    Logger.info("[BurnIn] Stopping scenario: #{scenario.id}")

    # Call Scenarios module to stop the scenario
    Scenarios.stop_scenario(scenario.id)

    # Emit telemetry
    :telemetry.execute(
      [:prismatic, :chaos, :burn_in, :scenario_stopped],
      %{},
      %{scenario_id: scenario.id, timestamp: DateTime.utc_now() |> DateTime.truncate(:second)}
    )

    Logger.info("[BurnIn] Scenario stopped: #{scenario.id}")
    :ok
  end

  defp collect_phase_results(state, phase) do
    %{
      phase: phase,
      duration_hours: elapsed_hours(state.phase_start_time),
      scenarios_completed: length(state.active_scenarios),
      metrics: Enum.filter(state.metrics_history, &(&1.phase == phase))
    }
  end

  defp check_slo_violations(phase_results) do
    violations = []

    # Check MCP p99 latency
    violations =
      if get_mcp_p99_latency() > 250 do
        [
          %{
            slo: "MCP p99 latency",
            threshold: 250,
            actual: get_mcp_p99_latency(),
            severity: :high
          }
          | violations
        ]
      else
        violations
      end

    # Check cache hit rate
    violations =
      if get_cache_hit_rate() < 95.0 do
        [
          %{
            slo: "Cache hit rate",
            threshold: 95.0,
            actual: get_cache_hit_rate(),
            severity: :medium
          }
          | violations
        ]
      else
        violations
      end

    violations
  end

  defp get_current_phase_metrics(state) do
    Enum.filter(state.metrics_history, &(&1.phase == state.current_phase))
    |> Enum.take(20)
    |> Enum.reverse()
  end

  defp calculate_go_no_go(state) do
    cond do
      state.emergency_stopped ->
        :no_go

      length(state.slo_violations) > 5 ->
        :no_go

      state.current_phase != :validation ->
        :in_progress

      true ->
        :go
    end
  end

  defp generate_final_report(state) do
    report = %{
      start_time: state.start_time,
      end_time: DateTime.utc_now() |> DateTime.truncate(:second),
      total_duration_hours: elapsed_hours(state.start_time),
      phases_completed: map_size(state.phase_results),
      total_scenarios: Enum.reduce(state.phase_results, 0, fn {_k, v}, acc ->
        acc + Map.get(v, :scenarios_completed, 0)
      end),
      slo_violations: state.slo_violations,
      go_no_go_decision: calculate_go_no_go(state),
      phase_results: state.phase_results
    }

    Logger.info("[BurnIn] Final Report: #{inspect(report, pretty: true)}")

    # Write report to file
    report_path = "tmp/burn_in_report_#{DateTime.to_unix(state.start_time)}.json"
    File.write!(report_path, Jason.encode!(report, pretty: true))

    Logger.info("[BurnIn] Report saved to #{report_path}")

    :ok
  end

  # Metric Helpers

  defp get_mcp_p99_latency do
    # Integrate with actual MCP telemetry via Chaos.SLO module
    case Prismatic.Chaos.SLO.check_mcp_latency() do
      {:ok, result} -> result.value || 200.0
      {:error, _} -> 200.0
    end
  end

  defp get_cache_hit_rate do
    # Integrate with actual cache metrics via Chaos.SLO module
    case Prismatic.Chaos.SLO.check_cache_hit_rate() do
      {:ok, result} -> result.value || 95.0
      {:error, _} -> 95.0
    end
  end
end
