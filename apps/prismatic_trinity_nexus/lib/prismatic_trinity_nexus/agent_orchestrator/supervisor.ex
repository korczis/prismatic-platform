defmodule PrismaticTrinityNexus.AgentOrchestrator.Supervisor do
  @moduledoc """
  Supervision tree for the Agent Orchestrator subsystem.

  Manages:
  - Main Agent Orchestrator GenServer
  - Agent pool supervisors for each domain
  - Agent health monitoring processes
  - Task distribution coordinators
  - Cross-domain communication bridges
  """

  use Supervisor

  def start_link(init_arg) do
    Supervisor.start_link(__MODULE__, init_arg, name: __MODULE__)
  end

  @impl true
  def init(_init_arg) do
    children = [
      # Main Agent Orchestrator coordinator
      PrismaticTrinityNexus.AgentOrchestrator,

      # Agent pool supervisors for dynamic agent spawning
      {DynamicSupervisor, name: AgentOrchestrator.DynamicAgentSupervisor, strategy: :one_for_one},

      # Agent health monitor
      PrismaticTrinityNexus.AgentOrchestrator.HealthMonitor,

      # Task distribution coordinator
      PrismaticTrinityNexus.AgentOrchestrator.TaskDistributor,

      # Cross-domain communication bridge
      PrismaticTrinityNexus.AgentOrchestrator.DomainBridge,

      # Agent metrics collector
      PrismaticTrinityNexus.AgentOrchestrator.MetricsCollector
    ]

    Supervisor.init(children, strategy: :one_for_one)
  end
end
