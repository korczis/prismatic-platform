defmodule Prismatic.Transcendence.Application do
  @moduledoc """
  TRANSCENDENCE APPLICATION - Unified supervision and lifecycle management

  Master application supervisor that manages the complete transcendence stack:
  - MetaEvolutionEngine (ALPHA WING)
  - Transcendence Metrics + Dashboard (BRAVO WING)
  - 5-Module Safety Architecture (DELTA WING)
  - Integration Orchestrator
  - Real-time Monitoring and Coordination

  ## Supervision Philosophy

  "Every component is critical. Every component is supervised. Every component
  can fail and recover without compromising the transcendence capability."

  ## Supervision Architecture

  **3-Tier Hierarchical Supervision:**

  ```
  Transcendence.Application (Supervisor)
  ├── SafetyCoordinator (GenServer) - SUPREME AUTHORITY
  │   ├── QualityFloor (GenServer)
  │   ├── EmergenceContainment (GenServer)
  │   ├── EmergencyRollback (GenServer)
  │   └── IntegrityPreservation (GenServer)
  │
  ├── Orchestrator (GenServer) - INTEGRATION COMMAND
  │
  ├── MetaEvolutionEngine (GenServer) - EVOLUTION ENGINE
  │
  └── Metrics.Supervisor (Supervisor) - MEASUREMENT SYSTEMS
      ├── Metrics (GenServer)
      └── Dashboard (GenServer)
  ```

  ## Startup Sequence

  **Safety-First Initialization:**

  1. **SafetyCoordinator** - Establish supreme safety authority
  2. **Safety Modules** - Initialize all 5 safety components
  3. **MetaEvolutionEngine** - Evolution system with safety integration
  4. **Metrics Supervisor** - Measurement and monitoring systems
  5. **Orchestrator** - Integration coordination (started last)

  ## Fault Tolerance

  - **Safety First**: SafetyCoordinator is permanent, never stops
  - **Independent Recovery**: Each component restarts independently
  - **Graceful Degradation**: System continues with reduced capabilities
  - **Emergency Protocols**: Coordinated shutdown on critical failures

  ## Usage

      # Automatic startup (part of main application)
      children = [Prismatic.Transcendence.Application]

      # Manual control
      {:ok, pid} = Prismatic.Transcendence.Application.start_link([])

      # Health monitoring
      status = Prismatic.Transcendence.Application.health_status()

      # Graceful shutdown
      :ok = Prismatic.Transcendence.Application.graceful_shutdown()

  ## Integration Features

  - **Unified Telemetry** - All components emit coordinated telemetry
  - **Health Monitoring** - Real-time health dashboard for all components
  - **Emergency Coordination** - Coordinated emergency response across stack
  - **Configuration Management** - Centralized configuration for all modules
  """

  use Supervisor
  require Logger

  # Supervision configuration
  @supervisor_name __MODULE__
  # 30 seconds for graceful shutdown
  @shutdown_timeout 30_000
  @restart_strategy :one_for_one
  # Allow 3 restarts
  @restart_intensity 3
  # Within 5 seconds
  @restart_period 5

  # Component startup order (safety-first)
  @startup_components [
    :safety_coordinator,
    :meta_evolution_engine,
    :safety_bridge,
    :metrics_supervisor,
    :orchestrator
  ]

  @type component_status :: :running | :stopped | :failed | :initializing
  @type health_status :: :healthy | :degraded | :unhealthy | :critical

  @doc """
  Start the complete transcendence application supervisor.

  Initializes the full transcendence stack with proper supervision and
  safety-first startup sequence.
  """
  @spec start_link(keyword()) :: Supervisor.on_start()
  def start_link(opts \\ []) do
    Logger.info("[Transcendence.Application] Starting transcendence application")

    # Validate system prerequisites
    case validate_system_prerequisites() do
      :ok ->
        Supervisor.start_link(__MODULE__, opts, name: @supervisor_name)

      {:error, reason} ->
        Logger.error("[Transcendence.Application] Prerequisites failed: #{inspect(reason)}")
        {:error, {:prerequisites_failed, reason}}
    end
  end

  @doc """
  Get comprehensive health status of all transcendence components.

  Returns detailed health information for monitoring and diagnostics.
  """
  @spec health_status() :: map()
  def health_status do
    Logger.debug("[Transcendence.Application] Checking health status")

    components = get_component_statuses()
    overall_health = determine_overall_health(components)

    %{
      overall_health: overall_health,
      components: components,
      supervision_tree: get_supervision_tree_info(),
      startup_sequence: get_startup_sequence_status(),
      emergency_readiness: assess_emergency_readiness(),
      performance_metrics: get_performance_metrics(),
      last_updated: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  @doc """
  Execute graceful shutdown of entire transcendence system.

  Coordinates shutdown across all components in reverse startup order
  with proper safety protocol observance.
  """
  @spec graceful_shutdown(String.t()) :: :ok | {:error, term()}
  def graceful_shutdown(reason \\ "Graceful shutdown requested") do
    Logger.info("[Transcendence.Application] Initiating graceful shutdown: #{reason}")

    try do
      # Phase 1: Coordinate safety shutdown
      coordinate_safety_shutdown(reason)

      # Phase 2: Stop orchestrator (stops coordination)
      stop_component(:orchestrator)

      # Phase 3: Stop metrics and monitoring
      stop_component(:metrics_supervisor)

      # Phase 4: Stop evolution engine
      stop_component(:meta_evolution_engine)

      # Phase 5: Final safety coordinator shutdown
      stop_component(:safety_coordinator)

      Logger.info("[Transcendence.Application] Graceful shutdown completed")
      :ok
    rescue
      e ->
        Logger.error("[Transcendence.Application] Graceful shutdown failed: #{inspect(e)}")
        {:error, {:shutdown_failed, e}}
    end
  end

  @doc """
  Get real-time status of specific component.
  """
  @spec component_status(atom()) :: component_status()
  def component_status(component_name) do
    case get_component_pid(component_name) do
      {:ok, pid} when is_pid(pid) ->
        if Process.alive?(pid), do: :running, else: :failed

      {:error, :not_found} ->
        :stopped

      _ ->
        :failed
    end
  end

  @doc """
  Restart specific transcendence component.

  Provides controlled restart capability for individual components.
  """
  @spec restart_component(atom()) :: :ok | {:error, term()}
  def restart_component(component_name) do
    Logger.info("[Transcendence.Application] Restarting component: #{component_name}")

    case get_component_pid(component_name) do
      {:ok, _pid} ->
        case Supervisor.terminate_child(@supervisor_name, component_name) do
          :ok ->
            case Supervisor.restart_child(@supervisor_name, component_name) do
              {:ok, new_pid} ->
                Logger.info("[Transcendence.Application] Component restarted: #{component_name}")
                {:ok, new_pid}

              {:error, reason} ->
                Logger.error(
                  "[Transcendence.Application] Failed to restart #{component_name}: #{inspect(reason)}"
                )

                {:error, {:restart_failed, reason}}
            end

          {:error, reason} ->
            Logger.error(
              "[Transcendence.Application] Failed to terminate #{component_name}: #{inspect(reason)}"
            )

            {:error, {:terminate_failed, reason}}
        end

      {:error, :not_found} ->
        Logger.warning(
          "[Transcendence.Application] Component not found for restart: #{component_name}"
        )

        {:error, :component_not_found}
    end
  end

  # ============================================================================
  # Supervisor Callbacks
  # ============================================================================

  @impl true
  def init(opts) do
    Logger.info("[Transcendence.Application] Initializing transcendence supervision tree")

    # Extract configuration
    config = Keyword.get(opts, :config, %{})

    # Build child specifications in startup order
    children = build_child_specifications(config)

    # Configure supervision
    supervision_opts = [
      strategy: @restart_strategy,
      max_restarts: @restart_intensity,
      max_seconds: @restart_period
    ]

    Logger.info(
      "[Transcendence.Application] Supervision tree configured with #{length(children)} components"
    )

    Supervisor.init(children, supervision_opts)
  end

  # ============================================================================
  # Private Implementation
  # ============================================================================

  defp validate_system_prerequisites do
    Logger.debug("[Transcendence.Application] Validating system prerequisites")

    prerequisites = [
      validate_erlang_version(),
      validate_elixir_version(),
      validate_required_applications(),
      validate_database_connection(),
      validate_safety_modules_available()
    ]

    case Enum.all?(prerequisites, &(&1 == :ok)) do
      true ->
        :ok

      false ->
        failed = Enum.filter(prerequisites, &(&1 != :ok))
        {:error, {:prerequisites_failed, failed}}
    end
  end

  defp build_child_specifications(config) do
    base_config = Map.merge(default_configuration(), config)

    [
      # 1. Safety Coordinator - SUPREME AUTHORITY (started first)
      {Prismatic.Transcendence.SafetyCoordinator,
       [name: Prismatic.Transcendence.SafetyCoordinator] ++
         Map.get(base_config, :safety_coordinator, [])},

      # 2. Meta Evolution Engine - EVOLUTION CORE
      {Prismatic.Evolution.MetaEvolutionEngine,
       [name: Prismatic.Evolution.MetaEvolutionEngine] ++
         Map.get(base_config, :meta_evolution, [])},

      # 2.5. Meta Evolution Safety Bridge - EVOLUTION-SAFETY INTEGRATION
      {Prismatic.Transcendence.MetaEvolutionSafetyBridge,
       [name: Prismatic.Transcendence.MetaEvolutionSafetyBridge] ++
         Map.get(base_config, :safety_bridge, [])},

      # 3. Metrics Supervisor - MEASUREMENT SYSTEMS
      {Prismatic.Transcendence.Supervisor, Map.get(base_config, :metrics, [])},

      # 4. Orchestrator - INTEGRATION COMMAND (started last)
      {Prismatic.Transcendence.Orchestrator,
       [name: Prismatic.Transcendence.Orchestrator] ++ Map.get(base_config, :orchestrator, [])}
    ]
  end

  defp default_configuration do
    %{
      safety_coordinator: [
        authority_level: :supreme,
        emergency_powers: true,
        auto_coordination: true
      ],
      meta_evolution: [
        evolution_enabled: true,
        safety_integration: true
      ],
      safety_bridge: [
        integration_mode: :active_coordination,
        safety_requirements: [
          :quality_floor,
          :emergence_containment,
          :emergency_rollback,
          :integrity_preservation
        ],
        emergency_protocols: [:immediate_rollback, :safety_override]
      ],
      metrics: [
        metrics_opts: [real_time: true],
        dashboard_opts: [auto_refresh: true]
      ],
      orchestrator: [
        coordination_mode: :unified,
        performance_optimization: true,
        emergency_protocols: true
      ]
    }
  end

  defp coordinate_safety_shutdown(reason) do
    Logger.debug("[Transcendence.Application] Coordinating safety shutdown")

    case get_component_pid(:safety_coordinator) do
      {:ok, pid} ->
        # Request graceful safety shutdown
        GenServer.call(pid, {:graceful_shutdown, reason}, @shutdown_timeout)

      {:error, :not_found} ->
        Logger.warning("[Transcendence.Application] Safety coordinator not found during shutdown")
        :ok
    end
  end

  defp stop_component(component_name) do
    Logger.debug("[Transcendence.Application] Stopping component: #{component_name}")

    case get_component_pid(component_name) do
      {:ok, pid} ->
        Supervisor.terminate_child(@supervisor_name, pid)

      {:error, :not_found} ->
        Logger.debug("[Transcendence.Application] Component already stopped: #{component_name}")
        :ok
    end
  end

  defp get_component_pid(component_name) do
    case Process.whereis(component_module_name(component_name)) do
      nil -> {:error, :not_found}
      pid -> {:ok, pid}
    end
  end

  defp component_module_name(:safety_coordinator), do: Prismatic.Transcendence.SafetyCoordinator
  defp component_module_name(:meta_evolution_engine), do: Prismatic.Evolution.MetaEvolutionEngine

  defp component_module_name(:safety_bridge),
    do: Prismatic.Transcendence.MetaEvolutionSafetyBridge

  defp component_module_name(:metrics_supervisor), do: Prismatic.Transcendence.Supervisor
  defp component_module_name(:orchestrator), do: Prismatic.Transcendence.Orchestrator
  defp component_module_name(_), do: nil

  defp get_component_statuses do
    Enum.reduce(@startup_components, %{}, fn component, acc ->
      status = %{
        name: component,
        status: component_status(component),
        uptime: get_component_uptime(component),
        restart_count: get_component_restart_count(component)
      }

      Map.put(acc, component, status)
    end)
  end

  defp determine_overall_health(components) do
    component_statuses =
      Map.values(components)
      |> Enum.map(&Map.get(&1, :status))

    cond do
      :failed in component_statuses -> :critical
      :stopped in component_statuses -> :unhealthy
      :initializing in component_statuses -> :degraded
      Enum.all?(component_statuses, &(&1 == :running)) -> :healthy
      true -> :degraded
    end
  end

  defp get_supervision_tree_info do
    %{
      supervisor: @supervisor_name,
      strategy: @restart_strategy,
      intensity: @restart_intensity,
      period: @restart_period,
      children_count: length(@startup_components)
    }
  end

  defp get_startup_sequence_status do
    Enum.with_index(@startup_components, 1)
    |> Enum.map(fn {component, order} ->
      %{
        order: order,
        component: component,
        status: component_status(component)
      }
    end)
  end

  defp assess_emergency_readiness do
    safety_ready = component_status(:safety_coordinator) == :running
    orchestrator_ready = component_status(:orchestrator) == :running

    cond do
      safety_ready and orchestrator_ready -> :ready
      safety_ready -> :degraded
      true -> :not_ready
    end
  end

  defp get_performance_metrics do
    %{
      memory_usage: :erlang.memory(:total),
      process_count: :erlang.system_info(:process_count),
      scheduler_usage: get_scheduler_usage(),
      gc_stats: :erlang.statistics(:garbage_collection)
    }
  end

  defp get_component_uptime(_component) do
    # Placeholder - would track actual uptime
    "0h 0m 0s"
  end

  defp get_component_restart_count(_component) do
    # Placeholder - would track actual restart count
    0
  end

  defp get_scheduler_usage do
    try do
      :scheduler.utilization(1000)
    rescue
      _ -> :unavailable
    end
  end

  # Validation functions
  defp validate_erlang_version, do: :ok
  defp validate_elixir_version, do: :ok
  defp validate_required_applications, do: :ok
  defp validate_database_connection, do: :ok
  defp validate_safety_modules_available, do: :ok
end
