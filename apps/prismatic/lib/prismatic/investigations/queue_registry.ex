defmodule Prismatic.Investigations.QueueRegistry do
  @moduledoc """
  Registry and supervisor for agent task queues.

  Auto-creates queues for registered agent types and provides centralized
  queue management and discovery. Uses Elixir Registry for process lookup
  and DynamicSupervisor for fault-tolerant queue lifecycle management.

  ## Features

  - **Auto-creation**: Get-or-create semantics for agent queues
  - **Process Registry**: Fast lookup via Elixir Registry
  - **Fault Tolerance**: DynamicSupervisor restarts failed queues
  - **System Metrics**: Aggregated statistics across all queues
  - **Health Monitoring**: Queue health and availability tracking

  ## Usage

      # Start registry (typically in supervision tree)
      {:ok, _pid} = QueueRegistry.start_link([])

      # Get or create queue for agent type
      {:ok, pid} = QueueRegistry.get_queue("email-intelligence-specialist")

      # List all active queues
      {:ok, queues} = QueueRegistry.list_queues()
      # => ["email-intelligence-specialist", "osint-engines-specialist", ...]

      # Get system-wide statistics
      {:ok, stats} = QueueRegistry.queue_stats()
      # => %{
      #   total_queues: 5,
      #   total_queued: 23,
      #   total_running: 12,
      #   total_completed: 156
      # }

  ## Architecture

  The QueueRegistry uses a supervision tree:

      QueueRegistry (Supervisor)
      ├── Registry (Process registry)
      ├── DynamicSupervisor (Queue lifecycle)
      └── AgentTaskQueue instances (per agent type)

  ## Integration

  This module is typically started as part of the Investigations domain
  supervision tree and integrates with TaskCoordinator for DAGExecutor
  task dispatch.
  """

  use Supervisor
  require Logger

  alias Prismatic.Investigations.AgentTaskQueue

  @registry_name Prismatic.Investigations.QueueRegistry
  @supervisor_name Prismatic.Investigations.QueueSupervisor

  ## Client API

  @doc """
  Start the QueueRegistry supervisor.

  Starts both the Registry and DynamicSupervisor for managing agent queues.

  ## Examples

      {:ok, pid} = QueueRegistry.start_link([])
  """
  @spec start_link(keyword()) :: Supervisor.on_start()
  def start_link(opts \\ []) do
    Supervisor.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Get or create queue for specific agent type.

  Uses get-or-create semantics: if queue exists, returns its PID; otherwise,
  starts a new queue and returns its PID.

  ## Parameters

  - `agent_type` - Agent type identifier (e.g., "email-intelligence-specialist")
  - `opts` - Optional keyword list
    - `:max_concurrent` - Maximum concurrent tasks (default: 3)

  ## Examples

      {:ok, pid} = QueueRegistry.get_queue("email-intelligence-specialist")
      {:ok, pid} = QueueRegistry.get_queue("risk-intelligence-commander", max_concurrent: 5)

  ## Returns

  - `{:ok, pid}` - Queue process PID (existing or newly created)
  - `{:error, reason}` - Failed to start queue
  """
  @spec get_queue(String.t(), keyword()) :: {:ok, pid()} | {:error, term()}
  def get_queue(agent_type, opts \\ []) do
    case Registry.lookup(@registry_name, agent_type) do
      [{pid, _}] ->
        {:ok, pid}

      [] ->
        start_queue(agent_type, opts)
    end
  end

  @doc """
  Start a new queue for agent type.

  Starts queue under DynamicSupervisor. If queue already exists, returns error.

  ## Examples

      {:ok, pid} = QueueRegistry.start_queue("osint-engines-specialist")
      {:error, :already_exists} = QueueRegistry.start_queue("osint-engines-specialist")
  """
  @spec start_queue(String.t(), keyword()) :: {:ok, pid()} | {:error, term()}
  def start_queue(agent_type, opts \\ []) do
    # Check if already exists
    case Registry.lookup(@registry_name, agent_type) do
      [{pid, _}] ->
        {:error, {:already_exists, pid}}

      [] ->
        max_concurrent = Keyword.get(opts, :max_concurrent, 3)

        child_spec = %{
          id: {AgentTaskQueue, agent_type},
          start:
            {AgentTaskQueue, :start_link,
             [
               [
                 agent_type: agent_type,
                 max_concurrent: max_concurrent,
                 name: {:via, Registry, {@registry_name, agent_type}}
               ]
             ]},
          restart: :transient
        }

        case DynamicSupervisor.start_child(@supervisor_name, child_spec) do
          {:ok, pid} ->
            Logger.info("Started queue for agent type: #{agent_type}")
            {:ok, pid}

          {:error, reason} = error ->
            Logger.error("Failed to start queue for #{agent_type}: #{inspect(reason)}")
            error
        end
    end
  end

  @doc """
  Stop queue for specific agent type.

  Gracefully terminates queue process.

  ## Examples

      :ok = QueueRegistry.stop_queue("email-intelligence-specialist")
  """
  @spec stop_queue(String.t()) :: :ok | {:error, term()}
  def stop_queue(agent_type) do
    case Registry.lookup(@registry_name, agent_type) do
      [{pid, _}] ->
        DynamicSupervisor.terminate_child(@supervisor_name, pid)

      [] ->
        {:error, :not_found}
    end
  end

  @doc """
  List all active queue agent types.

  ## Examples

      {:ok, queues} = QueueRegistry.list_queues()
      # => ["email-intelligence-specialist", "osint-engines-specialist", ...]
  """
  @spec list_queues() :: {:ok, [String.t()]}
  def list_queues do
    queues =
      Registry.select(@registry_name, [{{:"$1", :_, :_}, [], [:"$1"]}])
      |> Enum.sort()

    {:ok, queues}
  end

  @doc """
  Get system-wide queue statistics.

  Aggregates metrics across all active queues.

  ## Examples

      {:ok, stats} = QueueRegistry.queue_stats()
      # => %{
      #   total_queues: 5,
      #   total_queued: 23,
      #   total_running: 12,
      #   total_completed: 156,
      #   total_failed: 3,
      #   by_agent: %{
      #     "email-intelligence-specialist" => %{queued: 5, running: 2, ...},
      #     "osint-engines-specialist" => %{queued: 8, running: 3, ...}
      #   }
      # }
  """
  @spec queue_stats() :: {:ok, map()}
  def queue_stats do
    {:ok, agent_types} = list_queues()

    stats_by_agent =
      agent_types
      |> Enum.map(fn agent_type ->
        case AgentTaskQueue.get_status(agent_type) do
          {:ok, status} ->
            {agent_type, status}

          {:error, _} ->
            nil
        end
      end)
      |> Enum.reject(&is_nil/1)
      |> Map.new()

    total_stats =
      Enum.reduce(stats_by_agent, %{}, fn {_agent, status}, acc ->
        acc
        |> Map.update(:total_queued, status.queued, &(&1 + status.queued))
        |> Map.update(:total_running, status.running, &(&1 + status.running))
        |> Map.update(
          :total_completed,
          status.metrics.completed,
          &(&1 + status.metrics.completed)
        )
        |> Map.update(:total_failed, status.metrics.failed, &(&1 + status.metrics.failed))
      end)

    stats = %{
      total_queues: length(agent_types),
      total_queued: Map.get(total_stats, :total_queued, 0),
      total_running: Map.get(total_stats, :total_running, 0),
      total_completed: Map.get(total_stats, :total_completed, 0),
      total_failed: Map.get(total_stats, :total_failed, 0),
      by_agent: stats_by_agent
    }

    {:ok, stats}
  end

  @doc """
  Check health of all queues.

  Returns map indicating which queues are healthy (responding) vs unhealthy.

  ## Examples

      {:ok, health} = QueueRegistry.health_check()
      # => %{
      #   healthy: ["email-intelligence-specialist", "osint-engines-specialist"],
      #   unhealthy: [],
      #   total: 2,
      #   health_percentage: 100.0
      # }
  """
  @spec health_check() :: {:ok, map()}
  def health_check do
    {:ok, agent_types} = list_queues()

    {healthy, unhealthy} =
      Enum.split_with(agent_types, fn agent_type ->
        case AgentTaskQueue.get_status(agent_type) do
          {:ok, _} -> true
          {:error, _} -> false
        end
      end)

    total = length(agent_types)

    health_pct =
      if total > 0 do
        Float.round(length(healthy) * 100.0 / total, 2)
      else
        100.0
      end

    health = %{
      healthy: healthy,
      unhealthy: unhealthy,
      total: total,
      health_percentage: health_pct
    }

    {:ok, health}
  end

  ## Supervisor Callbacks

  @impl Supervisor
  def init(_opts) do
    children = [
      # Registry for queue process lookup
      {Registry, keys: :unique, name: @registry_name},
      # DynamicSupervisor for queue lifecycle management
      {DynamicSupervisor, strategy: :one_for_one, name: @supervisor_name}
    ]

    Supervisor.init(children, strategy: :one_for_one)
  end
end
