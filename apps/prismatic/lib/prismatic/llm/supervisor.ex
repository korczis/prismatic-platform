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

  ## Examples

      # Start the supervisor (normally started by main application)
      {:ok, pid} = Prismatic.LLM.Supervisor.start_link([])

      # Check supervisor status
      children = Supervisor.which_children(Prismatic.LLM.Supervisor)
      # => [
      #   {Prismatic.LLM.ChatSessionSupervisor, #PID<0.123.0>, :supervisor, ...},
      #   {PrismaticWeb.LLM.MemoryManager, #PID<0.124.0>, :worker, ...},
      #   {PrismaticWeb.LLM.Orchestrator, #PID<0.125.0>, :worker, ...}
      # ]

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

      # 2. Orchestrator - Request coordination and load balancing
      {PrismaticWeb.LLM.Orchestrator, []},

      # 3. MemoryManager - Multi-tier memory management
      {PrismaticWeb.LLM.MemoryManager, []},

      # 4. ChatSessionSupervisor - Dynamic supervisor for chat sessions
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
