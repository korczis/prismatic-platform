defmodule Prismatic.Supervisors.RuntimeSupervisor do
  @moduledoc """
  Runtime Domain Supervisor - Agent Orchestration and Runtime Coordination Layer

  Manages all runtime coordination processes including agent orchestration,
  societies, investigations, visitor intelligence, and cross-domain integration.

  ## Supervised Children (in start order)

  ### Core Runtime
  1. **Task.Supervisor** - Background task execution
  2. **Prismatic.PubSub.Bridge** - PubSub bridge
  3. **PrismaticAgents.Orchestrator** - Agent orchestration system
  4. **Prismatic.Agents.Mendel** - Genetic agent evolution
  5. **Prismatic.Orchestration.UnifiedOrchestrator** - Strategic-Tactical command

  ### Registries
  6. **Prismatic.SocietyRegistry** - Society process registry
  7. **Prismatic.StackMode.Registry** - Stack-based conversation registry
  8. **Prismatic.AgentRegistry** - Agent process registry

  ### Cross-Domain Integration
  9. **Prismatic.StackMode.Supervisor** - Per-session FrameStack processes
  10. **Prismatic.CrossDomain.Supervisor** - Unified workflow engine
  11. **Prismatic.Investigations.Supervisor** - Epistemic investigation pipeline

  ### Runtime Processes (non-test)
  12. **Prismatic.Runtime.Coordinator** - Runtime coordination
  13. **Prismatic.Runtime.ReplayManager** - Event replay management

  ### Session and State Management
  14. **Prismatic.SessionContext.Store** - Dual-storage session context
  15. **Orchestration Job/Artifact Storage** - ETS tables initialization

  ### Societies Runtime
  16. **:society_registry** - Society lookup registry
  17. **Prismatic.Societies.Runtime.SocietySupervisor** - Society coordination
  18. **Prismatic.Societies.Runtime.Router** - Society routing
  19. **Prismatic.Societies.RepairQueue** - Society repair queue
  20. **Prismatic.Societies.RepairSociety** - Society repair system

  ### Agent Infrastructure
  21. **Prismatic.Agents.Registry** - Agent registry server
  22. **Prismatic.Agents.Supervisor** - Dynamic agent supervisor

  ## Supervision Strategy

  Uses `:one_for_one` strategy because:
  - Runtime components are largely independent
  - Agent failures shouldn't affect orchestration
  - Society failures shouldn't affect investigations

  ## Fault Isolation

  Isolates runtime failures from infrastructure and consciousness.
  If an agent crashes, only that agent restarts.

  ## Usage

      # Started automatically by Prismatic.Application
      {:ok, pid} = Prismatic.Supervisors.RuntimeSupervisor.start_link([])

      # Health check
      {:ok, health} = Prismatic.Supervisors.RuntimeSupervisor.health_check()

  """

  use Supervisor
  require Logger

  @doc """
  Starts the Runtime Supervisor.
  """
  @spec start_link(keyword()) :: Supervisor.on_start()
  def start_link(opts \\ []) do
    Supervisor.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Returns child specification for this supervisor.
  """
  def child_spec(opts) do
    %{
      id: __MODULE__,
      start: {__MODULE__, :start_link, [opts]},
      type: :supervisor,
      restart: :permanent,
      shutdown: 30_000
    }
  end

  @impl Supervisor
  def init(opts) do
    Logger.info("[RuntimeSupervisor] Starting runtime domain layer...")

    env = Keyword.get(opts, :env, Application.get_env(:prismatic, :env, :prod))

    children = build_children(env, opts)

    Logger.info("[RuntimeSupervisor] Initializing #{length(children)} runtime processes")

    # :one_for_one - Independent runtime components
    Supervisor.init(children,
      strategy: :one_for_one,
      max_restarts: 15,
      max_seconds: 60
    )
  end

  @doc """
  Performs health check on all runtime components.
  """
  @spec health_check() :: {:ok, map()} | {:error, term()}
  def health_check do
    case Process.whereis(__MODULE__) do
      nil ->
        {:error, :supervisor_not_running}

      pid ->
        children = Supervisor.which_children(pid)

        component_statuses =
          Enum.map(children, fn {id, child_pid, type, _modules} ->
            status =
              case child_pid do
                :undefined -> :stopped
                :restarting -> :restarting
                p when is_pid(p) -> if(Process.alive?(p), do: :running, else: :stopped)
              end

            %{id: id, pid: child_pid, type: type, status: status}
          end)

        running_count = Enum.count(component_statuses, &(&1.status == :running))
        total_count = length(component_statuses)

        overall_status =
          cond do
            running_count == total_count -> :healthy
            running_count >= total_count * 0.7 -> :degraded
            true -> :unhealthy
          end

        {:ok,
         %{
           status: overall_status,
           components: component_statuses,
           running: running_count,
           total: total_count,
           timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
         }}
    end
  end

  @doc """
  Returns agent count.
  """
  @spec agent_count() :: {:ok, non_neg_integer()} | {:error, term()}
  def agent_count do
    try do
      count = Prismatic.Agents.Supervisor.count_agents()
      {:ok, count}
    rescue
      e -> {:error, e}
    end
  end

  # Private Functions

  defp build_children(env, _opts) do
    children = [
      # Core Runtime Infrastructure
      {Task.Supervisor, name: Prismatic.TaskSupervisor},
      Prismatic.PubSub.Bridge,
      PrismaticAgents.Orchestrator,
      Prismatic.Agents.Mendel,
      Prismatic.Orchestration.UnifiedOrchestrator,

      # Registries
      {Registry, keys: :unique, name: Prismatic.SocietyRegistry},
      {Registry, keys: :unique, name: Prismatic.StackMode.Registry},
      {Registry, keys: :unique, name: Prismatic.AgentRegistry},

      # Stack Mode and Cross-Domain
      Prismatic.StackMode.Supervisor,
      Prismatic.CrossDomain.Supervisor,
      Prismatic.Investigations.Supervisor,

      # HAWKEYE: Visitor Intelligence
      {Prismatic.VisitorIntelligence.Supervisor,
       [
         workspace_id: "default",
         max_queue_size: 10_000,
         enrichment_enabled: true,
         inference_enabled: true
       ]},

      # Session Context Store
      Prismatic.SessionContext.Store,

      # Orchestration ETS Storage Initialization
      Supervisor.child_spec(
        {Task, fn -> Prismatic.Orchestration.Job.init_storage() end},
        id: :init_orchestration_jobs_storage
      ),
      Supervisor.child_spec(
        {Task, fn -> Prismatic.Orchestration.Artifact.init_storage() end},
        id: :init_orchestration_artifacts_storage
      ),

      # Societies Infrastructure
      Prismatic.Societies.RepairQueue,
      Prismatic.Societies.RepairSociety,
      {Registry, keys: :unique, name: :society_registry},
      Prismatic.Societies.Runtime.SocietySupervisor,
      Prismatic.Societies.Runtime.Router,

      # Agent Infrastructure
      Prismatic.Agents.Registry,
      Prismatic.Agents.Supervisor,

      # Error Intelligence - frontend/runtime error ingestion pipeline
      Prismatic.ErrorIntelligence.IngestionServer
    ]

    # Runtime Coordinator and DiskJanitor (non-test)
    children =
      if env != :test do
        children ++
          [
            Prismatic.Runtime.Coordinator,
            Prismatic.Runtime.ReplayManager,
            Prismatic.DiskJanitor
          ]
      else
        children
      end

    children
  end
end
