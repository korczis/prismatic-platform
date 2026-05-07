defmodule PrismaticIntelligenceFusion.Application do
  @moduledoc """
  OTP Application for the Intelligence Fusion Production Pipeline.

  Starts the supervision tree for session coordination, registry,
  PubSub integration, and all production pipeline components:

  - SessionRegistry: ETS-backed session management
  - SessionSupervisor: DynamicSupervisor for session coordinators
  - PubSubBridge: Cross-system event coordination
  - OsintAdapter: Real OSINT tool execution via ToolRegistry
  - DdIntegrator: DD entity correlation and creation
  - AcademyContextInjector: Learning case generation from findings
  - TrinityGateVerifier: Evidence chain and claim verification
  - KnowledgeGraphUpdater: KuzuDB live knowledge graph updates
  - TaskSupervisor: Async operation management
  """

  use Application

  alias PrismaticIntelligenceFusion.{
    SessionRegistry,
    SessionSupervisor,
    PubSubBridge,
    OsintAdapter,
    DdIntegrator,
    AcademyContextInjector,
    TrinityGateVerifier,
    KnowledgeGraphUpdater,
    ProductionHealthMonitor
  }

  require Logger

  @impl true
  def start(_type, _args) do
    Logger.info("Starting PrismaticIntelligenceFusion Production Pipeline")

    children = [
      # Task supervisor for async operations (start first for other components)
      {Task.Supervisor, name: PrismaticIntelligenceFusion.TaskSupervisor},

      # Session registry for managing active sessions
      {SessionRegistry, []},

      # Dynamic supervisor for session coordinator processes
      {SessionSupervisor, []},

      # PubSub bridge for cross-system event coordination
      {PubSubBridge, []},

      # Production Pipeline Components
      # OSINT adapter: connects to real ToolRegistry for production tool execution
      {OsintAdapter, []},

      # DD integrator: creates/correlates DD entities from OSINT findings
      {DdIntegrator, []},

      # Academy context injector: generates learning cases from intelligence discoveries
      {AcademyContextInjector, []},

      # Trinity Gate verifier: validates all intelligence claims and evidence chains
      {TrinityGateVerifier, []},

      # Knowledge graph updater: real-time KuzuDB updates for all fusion results
      {KnowledgeGraphUpdater, []},

      # Production health monitor: comprehensive monitoring and alerting for the fusion pipeline
      {ProductionHealthMonitor, []}
    ]

    opts = [strategy: :one_for_one, name: PrismaticIntelligenceFusion.Supervisor]

    case Supervisor.start_link(children, opts) do
      {:ok, pid} ->
        # Setup telemetry and attach handlers
        PrismaticIntelligenceFusion.Telemetry.attach_handlers()
        Logger.info("PrismaticIntelligenceFusion Production Pipeline started successfully")
        {:ok, pid}

      {:error, reason} = error ->
        Logger.error("Failed to start PrismaticIntelligenceFusion Production Pipeline: #{inspect(reason)}")
        error
    end
  end

  @impl true
  def stop(_state) do
    Logger.info("Stopping PrismaticIntelligenceFusion Production Pipeline")
    # Detach telemetry handlers
    PrismaticIntelligenceFusion.Telemetry.detach_handlers()
    :ok
  end
end
