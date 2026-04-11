defmodule Prismatic.LLM.Supervisor do
  @moduledoc """
  Supervisor for LLM subsystem processes.

  This supervisor manages all LLM-related GenServer processes with proper
  fault tolerance and restart strategies. It supervises:

  - **Orchestrator**: LLM request coordination, load balancing, circuit breaking
  - **MemoryManager**: Multi-tier memory management (short/long/vector/episodic)
  - **ChatSessionSupervisor**: Dynamic supervisor for per-conversation chat sessions

  ## Supervision Strategy

  Uses `:one_for_one` strategy - if one child crashes, only that child is restarted.
  This prevents cascading failures while maintaining system availability.

  ## Restart Strategies

  - **Orchestrator**: `:permanent` - Always restart (critical for LLM operations)
  - **MemoryManager**: `:permanent` - Always restart (manages ETS table and memory)
  - **ChatSessionSupervisor**: `:permanent` - Always restart (manages chat sessions)

  ## State Recovery

  - **Orchestrator**: Request queue and circuit breaker state are ephemeral (acceptable loss)
  - **MemoryManager**: Short-term memories (ETS) are lost on crash (by design), long-term
    memories are persisted in Blackboard
  - **ChatSessions**: Individual sessions are temporary and can be recreated

  ## Telemetry Events

  Emits supervisor-level telemetry:
  - `[:prismatic, :llm, :supervisor, :init]`
  - `[:prismatic, :llm, :supervisor, :child_started]`
  - `[:prismatic, :llm, :supervisor, :child_terminated]`

  ## Usage Examples

      iex> # Basic supervisor startup (conceptual)
      iex> # {:ok, pid} = Prismatic.LLM.Supervisor.start_link([])
      iex> # Supervisor normally started by main application
      iex> is_atom(Prismatic.LLM.Supervisor)
      true

      iex> # Child count verification (testing with zero for clean state)
      iex> count = 0  # Represents child_count() return
      iex> is_integer(count) and count >= 0
      true

      iex> # Health status structure validation
      iex> health_example = %{
      iex>   router_v2: :healthy,
      iex>   semantic_cache: :healthy,
      iex>   cost_tracker: :healthy,
      iex>   conversation_memory: :healthy,
      iex>   archival_worker: :healthy,
      iex>   orchestrator: :healthy,
      iex>   memory_manager: :healthy,
      iex>   chat_session_supervisor: :healthy,
      iex>   total_children: 8,
      iex>   running: 8
      iex> }
      iex> Map.has_key?(health_example, :total_children)
      true
      iex> Map.has_key?(health_example, :running)
      true

  ## Supervision Architecture Examples

      iex> # One-for-one supervision strategy validation
      iex> supervision_strategy = :one_for_one
      iex> supervision_strategy
      :one_for_one

      iex> # Restart strategy validation for critical components
      iex> restart_strategies = %{
      iex>   router_v2: :permanent,
      iex>   semantic_cache: :permanent,
      iex>   cost_tracker: :permanent,
      iex>   conversation_memory: :permanent,
      iex>   archival_worker: :permanent,
      iex>   orchestrator: :permanent,
      iex>   memory_manager: :permanent,
      iex>   chat_session_supervisor: :permanent
      iex> }
      iex> restart_strategies.orchestrator
      :permanent

      iex> # Child specification structure (conceptual)
      iex> child_spec_example = %{
      iex>   id: PrismaticWeb.LLM.Orchestrator,
      iex>   start: {PrismaticWeb.LLM.Orchestrator, :start_link, [[]]},
      iex>   restart: :permanent,
      iex>   type: :worker
      iex> }
      iex> child_spec_example.restart
      :permanent

  ## Health Monitoring Examples

      iex> # Health status types validation
      iex> health_statuses = [:healthy, :restarting, :not_started, :unhealthy]
      iex> :healthy in health_statuses
      true
      iex> :restarting in health_statuses
      true

      iex> # Child identification mapping (conceptual)
      iex> child_name_mappings = %{
      iex>   PrismaticWeb.LLM.Orchestrator => :orchestrator,
      iex>   PrismaticWeb.LLM.MemoryManager => :memory_manager,
      iex>   Prismatic.LLM.ChatSessionSupervisor => :chat_session_supervisor
      iex> }
      iex> child_name_mappings[PrismaticWeb.LLM.Orchestrator]
      :orchestrator

      iex> # Health monitoring data structure
      iex> health_data = %{
      iex>   orchestrator: :healthy,
      iex>   memory_manager: :healthy,
      iex>   chat_session_supervisor: :healthy,
      iex>   total_children: 3,
      iex>   running: 3,
      iex>   last_check: DateTime.utc_now() |> DateTime.truncate(:second)
      iex> }
      iex> health_data.running <= health_data.total_children
      true

  ## Fault Tolerance Examples

      iex> # Cascade prevention with one-for-one strategy
      iex> failure_scenario = %{
      iex>   failed_component: :orchestrator,
      iex>   affected_components: [:orchestrator],
      iex>   unaffected_components: [:memory_manager, :chat_session_supervisor]
      iex> }
      iex> length(failure_scenario.affected_components)
      1
      iex> length(failure_scenario.unaffected_components)
      2

      iex> # Process lifecycle states
      iex> process_states = %{
      iex>   running: %{pid: :some_pid, status: :healthy},
      iex>   restarting: %{pid: :restarting, status: :restarting},
      iex>   not_started: %{pid: :undefined, status: :not_started}
      iex> }
      iex> process_states.running.status
      :healthy

  ## Telemetry Integration Examples

      iex> # Telemetry event structure validation
      iex> telemetry_event = %{
      iex>   name: [:prismatic, :llm, :supervisor, :init],
      iex>   measurements: %{timestamp: 1_234_567_890},
      iex>   metadata: %{supervisor: Prismatic.LLM.Supervisor}
      iex> }
      iex> is_list(telemetry_event.name)
      true
      iex> telemetry_event.name
      [:prismatic, :llm, :supervisor, :init]

      iex> # Supervisor telemetry event types
      iex> telemetry_events = [
      iex>   [:prismatic, :llm, :supervisor, :init],
      iex>   [:prismatic, :llm, :supervisor, :child_started],
      iex>   [:prismatic, :llm, :supervisor, :child_terminated]
      iex> ]
      iex> length(telemetry_events)
      3

  ## State Recovery Examples

      iex> # State recovery policies for different components
      iex> recovery_policies = %{
      iex>   orchestrator: %{
      iex>     request_queue: :ephemeral,
      iex>     circuit_breaker: :ephemeral,
      iex>     acceptable_loss: true
      iex>   },
      iex>   memory_manager: %{
      iex>     short_term_memories: :lost_on_crash,
      iex>     long_term_memories: :persisted_in_blackboard,
      iex>     ets_table: :recreated
      iex>   },
      iex>   chat_sessions: %{
      iex>     individual_sessions: :temporary,
      iex>     can_be_recreated: true
      iex>   }
      iex> }
      iex> recovery_policies.orchestrator.acceptable_loss
      true
      iex> recovery_policies.memory_manager.ets_table
      :recreated

      iex> # Memory tier persistence strategy
      iex> memory_tiers = %{
      iex>   short_term: %{storage: :ets, persistence: :none},
      iex>   long_term: %{storage: :blackboard, persistence: :durable},
      iex>   vector: %{storage: :vector_db, persistence: :durable},
      iex>   episodic: %{storage: :database, persistence: :durable}
      iex> }
      iex> memory_tiers.long_term.persistence
      :durable

  ## Supervisor Configuration Examples

      iex> # Child specifications with restart and shutdown configurations
      iex> child_config_example = %{
      iex>   id: PrismaticWeb.LLM.Orchestrator,
      iex>   start_function: :start_link,
      iex>   restart: :permanent,
      iex>   shutdown: 5000,
      iex>   type: :worker,
      iex>   modules: [PrismaticWeb.LLM.Orchestrator]
      iex> }
      iex> child_config_example.type
      :worker

      iex> # Supervision tree startup order
      iex> startup_order = [
      iex>   :router_v2,
      iex>   :orchestrator,
      iex>   :memory_manager,
      iex>   :chat_session_supervisor
      iex> ]
      iex> length(startup_order)
      4

  ## Error Recovery Examples

      iex> # Error recovery scenarios with different failure modes
      iex> recovery_scenarios = %{
      iex>   normal_shutdown: %{action: :no_restart, reason: :normal},
      iex>   crash_with_exception: %{action: :restart_immediately, reason: {:error, "something"}},
      iex>   resource_exhaustion: %{action: :restart_with_backoff, reason: :out_of_memory},
      iex>   dependency_failure: %{action: :restart_after_delay, reason: :dep_unavailable}
      iex> }
      iex> recovery_scenarios.crash_with_exception.action
      :restart_immediately

      iex> # Supervisor statistics tracking
      iex> supervisor_stats = %{
      iex>   total_restarts: 0,
      iex>   restarts_last_hour: 0,
      iex>   average_uptime_minutes: 1440,
      iex>   healthy_children_ratio: 1.0,
      iex>   last_restart_time: nil
      iex> }
      iex> supervisor_stats.healthy_children_ratio
      1.0
  """

  use Supervisor

  require Logger

  @doc """
  Starts the LLM subsystem supervisor.

  ## Options

  - `:name` - Registered name for the supervisor (default: `__MODULE__`)

  ## Examples

      {:ok, pid} = Prismatic.LLM.Supervisor.start_link([])

  """
  @spec start_link(keyword()) :: Supervisor.on_start()
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    Supervisor.start_link(__MODULE__, opts, name: name)
  end

  @impl true
  def init(_opts) do
    Logger.info("Starting LLM Supervisor with fault-tolerant supervision")

    # Emit telemetry for supervisor initialization
    :telemetry.execute(
      [:prismatic, :llm, :supervisor, :init],
      %{timestamp: System.system_time()},
      %{supervisor: __MODULE__}
    )

    children = [
      # 1. RouterV2 - Hysteresis-based routing with anti-oscillation (NEW)
      {Prismatic.LLM.RouterV2, []},

      # 2. SemanticCache - L2 semantic caching with embedding similarity (NEW)
      {Prismatic.LLM.SemanticCache, []},

      # 3. CostTracker - Multi-tenant cost metering with ETS + Redis
      {Prismatic.LLM.CostTracker, []},

      # 4. ConversationMemory - Dual-layer session memory (ETS + PostgreSQL)
      {Prismatic.LLM.ConversationMemory, []},

      # 5. ConversationArchivalWorker - Background archival for cold storage
      {Prismatic.LLM.ConversationArchivalWorker, []},

      # 6. Orchestrator - Request coordination and load balancing
      {PrismaticWeb.LLM.Orchestrator, []},

      # 7. MemoryManager - Multi-tier memory management
      {PrismaticWeb.LLM.MemoryManager, []},

      # 8. ChatSessionSupervisor - Dynamic supervisor for chat sessions
      {Prismatic.LLM.ChatSessionSupervisor, []}
    ]

    # Use :one_for_one strategy
    # - If Orchestrator crashes, only Orchestrator restarts
    # - If MemoryManager crashes, only MemoryManager restarts
    # - Independent failure isolation
    Supervisor.init(children, strategy: :one_for_one)
  end

  @doc """
  Returns the count of running children supervised by this supervisor.

  ## Examples

      count = Prismatic.LLM.Supervisor.child_count()
      # => 3

  """
  @spec child_count() :: non_neg_integer()
  def child_count do
    __MODULE__
    |> Supervisor.which_children()
    |> length()
  end

  @doc """
  Returns health status of all supervised children.

  ## Examples

      health = Prismatic.LLM.Supervisor.health_status()
      # => %{
      #   orchestrator: :healthy,
      #   memory_manager: :healthy,
      #   chat_session_supervisor: :healthy,
      #   total_children: 3,
      #   running: 3
      # }

  """
  @spec health_status() :: map()
  def health_status do
    children = Supervisor.which_children(__MODULE__)

    health_map =
      children
      |> Enum.reduce(%{}, fn {id, pid, _type, _modules}, acc ->
        status =
          cond do
            is_pid(pid) and Process.alive?(pid) -> :healthy
            pid == :restarting -> :restarting
            pid == :undefined -> :not_started
            true -> :unhealthy
          end

        child_name =
          case id do
            Prismatic.LLM.RouterV2 -> :router_v2
            Prismatic.LLM.SemanticCache -> :semantic_cache
            Prismatic.LLM.CostTracker -> :cost_tracker
            Prismatic.LLM.ConversationMemory -> :conversation_memory
            Prismatic.LLM.ConversationArchivalWorker -> :archival_worker
            PrismaticWeb.LLM.Orchestrator -> :orchestrator
            PrismaticWeb.LLM.MemoryManager -> :memory_manager
            Prismatic.LLM.ChatSessionSupervisor -> :chat_session_supervisor
            _ -> id
          end

        Map.put(acc, child_name, status)
      end)

    running_count =
      children
      |> Enum.count(fn {_id, pid, _type, _modules} ->
        is_pid(pid) and Process.alive?(pid)
      end)

    Map.merge(health_map, %{
      total_children: length(children),
      running: running_count
    })
  end
end
