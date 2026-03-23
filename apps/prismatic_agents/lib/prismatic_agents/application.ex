# TACH:EXEMPT - Statistics update only
defmodule PrismaticAgents.Application do
  @moduledoc """
  OTP Application for the Prismatic Agents system.

  Starts the supervision tree with:
  - Agent Registry (Elixir Registry)
  - Dynamic Supervisor for agent processes
  - PubSub for agent coordination (unique name to avoid conflicts)
  - Capability Discovery & Routing system (35x flexibility)
  - Health Monitor GenServer
  - Telemetry event handlers and MetricsCollector

  ## Supervision Tree

  ```
  PrismaticAgents.Supervisor
  ├── Registry (PrismaticAgents.Registry)
  ├── DynamicSupervisor (PrismaticAgents.DynamicSupervisor)
  ├── Phoenix.PubSub (PrismaticAgents.PubSub)
  ├── Telemetry.MetricsCollector (Metrics aggregation)
  ├── Capability.Supervisor (Agent Marketplace)
  │   ├── Capability.Registry
  │   └── Capability.Router
  ├── Mycelium (Mycelial network coordination)
  ├── Health.Monitor
  ├── Coordination.Orchestrator
  ├── SupremeCoordination.TacticalCommand
  ├── Coordination.TaskRouter
  ├── McpCoordinator
  └── Integration.Supervisor (Consolidated Integration Layer)
      ├── Integration.EventBus (Persistent event routing)
      ├── Integration.UnifiedTelemetry (OTLP-ready metrics)
      └── Integration.Gateway (Circuit-breaker API)
  ```
  """

  use Application

  require Logger

  @impl true
  @spec start(term(), term()) :: term()
  def start(_type, _args) do
    # Use new ProductGate for application gating
    if not PrismaticKernel.ProductGate.should_start?(:prismatic_agents) do
      mode = PrismaticKernel.ProductGate.mode_description()
      Logger.warning("[PrismaticAgents] Skipping PrismaticAgents startup - Running in #{mode}")
      Logger.info("[PrismaticAgents] Starting noop supervisor to satisfy OTP Application contract")
      {:ok, pid} = Supervisor.start_link([], strategy: :one_for_one, name: PrismaticAgents.NoopSupervisor)
      {:ok, pid}
    else
      # ARCHER SUPREME HAWKEYE_MODE: Additional check for backward compatibility
      if System.get_env("PRISMATIC_MODE") == "hawkeye" do
        Logger.info("HAWKEYE_MODE: Skipping PrismaticAgents - not needed for Visitor Intelligence")
        # Return minimal supervisor instead of :ignore to keep Mix happy
        Supervisor.start_link([], strategy: :one_for_one, name: PrismaticAgents.Supervisor)
      else
      Logger.info("Starting Prismatic Agents system with Horde distributed ecosystem...")

    children = [
      # Horde distributed ecosystem (NEW - ARCHER SUPREME Horde Integration)
      {Horde.Registry, [name: PrismaticAgents.Ecosystem.DistributedRegistry, keys: :unique]},
      {Horde.DynamicSupervisor, [name: PrismaticAgents.Ecosystem.DistributedSupervisor, strategy: :one_for_one]},

      # Distributed evolution coordinator
      PrismaticAgents.Evolution.DistributedEvolution,

      # Legacy systems for compatibility
      # Registry for agent process lookup
      {Registry, keys: :unique, name: PrismaticAgents.Registry},

      # DynamicSupervisor for spawning agent processes
      {DynamicSupervisor, name: PrismaticAgents.DynamicSupervisor, strategy: :one_for_one},

      # PubSub for agent coordination with UNIQUE name to avoid conflicts
      {Phoenix.PubSub, name: PrismaticAgents.PubSub},

      # Telemetry MetricsCollector (must start before components emit events)
      PrismaticAgents.Telemetry.MetricsCollector,

      # Capability Discovery & Routing system (ARCHER SUPREME - 35x flexibility)
      # Enables dynamic agent marketplace with <1 hour setup for new agents
      PrismaticAgents.Capability.Supervisor,

      # Mycelial network coordination
      PrismaticAgents.Mycelium,

      # Health monitoring system
      PrismaticAgents.Health.Monitor,

      # Agent coordination systems (PLAT-2008/2009)
      PrismaticAgents.Coordination.Orchestrator,
      PrismaticAgents.SupremeCoordination.TacticalCommand,

      # Task coordination and routing
      PrismaticAgents.Coordination.TaskRouter,

      # MCP-Agent Coordinator (ARCHER SUPREME Full Integration)
      PrismaticAgents.McpCoordinator,

      # MISSION LIMA: Agent Runtime Components (P0 CRITICAL)
      # Agent Factory for spawning 1,085+ AIAD agents
      PrismaticAgents.Runtime.Factory,

      # Execution Engine for high-performance task dispatch
      PrismaticAgents.Runtime.ExecutionEngine,

      # Lifecycle Manager for comprehensive agent management
      PrismaticAgents.Runtime.LifecycleManager,

      # Telemetry handlers setup (after MetricsCollector is running)
      {Task, fn -> setup_telemetry() end},

      # Consolidated Integration Layer (Event Bus + Unified Telemetry + API Gateway)
      # Uses rest_for_one internally; subsystems configurable via :integration app env
      PrismaticAgents.Integration.Supervisor
    ]

    opts = [strategy: :one_for_one, name: PrismaticAgents.Supervisor]

      case Supervisor.start_link(children, opts) do
        {:ok, pid} ->
          Logger.info("Prismatic Agents system started successfully")
          {:ok, pid}

        {:error, reason} ->
          Logger.error("Failed to start Prismatic Agents system: #{inspect(reason)}")
          {:error, reason}
      end
      end
    end
  end

  @impl true
  @spec stop(term()) :: term()
  def stop(_state) do
    Logger.info("Stopping Prismatic Agents system...")
    :ok
  end

  defp setup_telemetry do
    # Attach the comprehensive telemetry handler
    PrismaticAgents.Telemetry.Handler.attach()

    # Attach legacy telemetry handlers for capability system
    :telemetry.attach_many(
      "prismatic-agents-capability-telemetry",
      [
        # Capability system telemetry
        [:prismatic_agents, :capability_registry, :started],
        [:prismatic_agents, :capability_registry, :agent_registered],
        [:prismatic_agents, :capability_registry, :execution_recorded],
        [:prismatic_agents, :capability_router, :route]
      ],
      &__MODULE__.handle_telemetry_event/4,
      nil
    )

    Logger.info("Telemetry handlers attached for agent system")
  end

  @doc false
  def handle_telemetry_event(event_name, measurements, metadata, _config) do
    # Log telemetry events (can be extended for metrics collection)
    Logger.debug(
      "Telemetry event: #{inspect(event_name)} | " <>
      "Measurements: #{inspect(measurements)} | " <>
      "Metadata: #{inspect(metadata)}"
    )
  end
end
