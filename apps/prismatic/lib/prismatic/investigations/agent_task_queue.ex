defmodule Prismatic.Investigations.AgentTaskQueue do
  @moduledoc """
  Per-agent task queue with FIFO ordering and priority scheduling.

  Manages task distribution to specialized agents with load balancing and
  priority-based execution. Each agent type has its own queue instance with
  independent concurrency limits.

  ## Features

  - **Priority Scheduling**: Tasks processed by priority (:high → :normal → :low)
  - **FIFO Ordering**: Within same priority, tasks processed in FIFO order
  - **Load Balancing**: Configurable max concurrent tasks per agent
  - **Metrics Tracking**: Total/completed/failed/running task counts
  - **Atomic Operations**: Thread-safe enqueue/dequeue with GenServer

  ## Usage

      # Start queue for specific agent type
      {:ok, pid} = AgentTaskQueue.start_link(agent_type: "email-intelligence-specialist")

      # Enqueue tasks with priority
      :ok = AgentTaskQueue.enqueue(
        "email-intelligence-specialist",
        %{prompt: "...", params: %{...}},
        "task-123",
        priority: :high
      )

      # Dequeue next ready task
      {:ok, task} = AgentTaskQueue.dequeue("email-intelligence-specialist")
      # => %{task: ..., task_id: "task-123", priority: :high}

      # Get queue status
      {:ok, status} = AgentTaskQueue.get_status("email-intelligence-specialist")
      # => %{
      #   agent_type: "email-intelligence-specialist",
      #   queued: 5,
      #   running: 3,
      #   max_concurrent: 3,
      #   metrics: %{total: 8, completed: 0, failed: 0}
      # }

  ## Integration with DAGExecutor

      # When DAGExecutor identifies ready nodes
      ready_nodes = DAGExecutor.get_ready_nodes(execution_state)

      Enum.each(ready_nodes, fn node_id ->
        agent_type = determine_agent_type(node_id)
        task = build_task_from_node(node_id)

        AgentTaskQueue.enqueue(agent_type, task, node_id, priority: :normal)
      end)
  """

  use GenServer
  require Logger

  @type agent_type :: String.t()
  @type task :: map()
  @type task_id :: String.t()
  @type priority :: :high | :normal | :low
  @type queue_state :: %{
          agent_type: agent_type(),
          high_priority: :queue.queue(),
          normal_priority: :queue.queue(),
          low_priority: :queue.queue(),
          running_tasks: MapSet.t(task_id()),
          max_concurrent: pos_integer(),
          metrics: %{
            total: non_neg_integer(),
            completed: non_neg_integer(),
            failed: non_neg_integer(),
            running: non_neg_integer()
          }
        }

  @default_max_concurrent 3

  ## Client API

  @doc """
  Start a task queue for a specific agent type.

  ## Options

  - `:agent_type` - Required. Agent type identifier (e.g., "email-intelligence-specialist")
  - `:max_concurrent` - Optional. Maximum concurrent tasks (default: 3)
  - `:name` - Optional. Registered name for the GenServer

  ## Examples

      {:ok, pid} = AgentTaskQueue.start_link(agent_type: "osint-engines-specialist")
      {:ok, pid} = AgentTaskQueue.start_link(
        agent_type: "risk-intelligence-commander",
        max_concurrent: 5,
        name: {:via, Registry, {QueueRegistry, "risk-intelligence-commander"}}
      )
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts) do
    _agent_type = Keyword.fetch!(opts, :agent_type)
    name = Keyword.get(opts, :name)

    if name do
      GenServer.start_link(__MODULE__, opts, name: name)
    else
      GenServer.start_link(__MODULE__, opts)
    end
  end

  @doc """
  Enqueue a task with priority.

  Tasks are processed by priority (high → normal → low), and within the same
  priority level, by FIFO order.

  ## Parameters

  - `agent_type` - Agent type identifier
  - `task` - Task data (map)
  - `task_id` - Unique task identifier
  - `opts` - Options keyword list
    - `:priority` - Task priority (:high | :normal | :low, default: :normal)

  ## Examples

      :ok = AgentTaskQueue.enqueue(
        "email-intelligence-specialist",
        %{prompt: "Analyze email", params: %{email: "test@example.com"}},
        "task-123",
        priority: :high
      )

  ## Returns

  - `:ok` - Task successfully enqueued
  - `{:error, :queue_not_found}` - Queue for agent type not started
  """
  @spec enqueue(agent_type(), task(), task_id(), keyword()) :: :ok | {:error, term()}
  def enqueue(agent_type, task, task_id, opts \\ []) do
    priority = Keyword.get(opts, :priority, :normal)

    unless priority in [:high, :normal, :low] do
      raise ArgumentError, "priority must be :high, :normal, or :low"
    end

    case Registry.lookup(Prismatic.Investigations.QueueRegistry, agent_type) do
      [{pid, _}] ->
        GenServer.call(pid, {:enqueue, task, task_id, priority}, 30_000)

      [] ->
        {:error, :queue_not_found}
    end
  end

  @doc """
  Dequeue next ready task (priority + FIFO order).

  Returns the next task respecting both priority ordering and concurrency limits.
  If max_concurrent tasks are already running, returns {:empty}.

  ## Examples

      {:ok, task_data} = AgentTaskQueue.dequeue("email-intelligence-specialist")
      # => %{task: %{...}, task_id: "task-123", priority: :high}

      {:empty} = AgentTaskQueue.dequeue("email-intelligence-specialist")
      # No tasks available or max concurrent reached

  ## Returns

  - `{:ok, %{task: task, task_id: task_id, priority: priority}}` - Task dequeued
  - `{:empty}` - No tasks available or max concurrent limit reached
  - `{:error, :queue_not_found}` - Queue for agent type not started
  """
  @spec dequeue(agent_type()) ::
          {:ok, %{task: task(), task_id: task_id(), priority: priority()}}
          | {:empty}
          | {:error, term()}
  def dequeue(agent_type) do
    case Registry.lookup(Prismatic.Investigations.QueueRegistry, agent_type) do
      [{pid, _}] ->
        GenServer.call(pid, :dequeue, 30_000)

      [] ->
        {:error, :queue_not_found}
    end
  end

  @doc """
  Mark task as completed.

  Removes task from running set and updates metrics.

  ## Examples

      :ok = AgentTaskQueue.mark_completed("email-intelligence-specialist", "task-123")
  """
  @spec mark_completed(agent_type(), task_id()) :: :ok | {:error, term()}
  def mark_completed(agent_type, task_id) do
    case Registry.lookup(Prismatic.Investigations.QueueRegistry, agent_type) do
      [{pid, _}] ->
        GenServer.cast(pid, {:mark_completed, task_id})
        :ok

      [] ->
        {:error, :queue_not_found}
    end
  end

  @doc """
  Mark task as failed.

  Removes task from running set and updates metrics.

  ## Examples

      :ok = AgentTaskQueue.mark_failed("email-intelligence-specialist", "task-123")
  """
  @spec mark_failed(agent_type(), task_id()) :: :ok | {:error, term()}
  def mark_failed(agent_type, task_id) do
    case Registry.lookup(Prismatic.Investigations.QueueRegistry, agent_type) do
      [{pid, _}] ->
        GenServer.cast(pid, {:mark_failed, task_id})
        :ok

      [] ->
        {:error, :queue_not_found}
    end
  end

  @doc """
  Get current queue status and metrics.

  ## Examples

      {:ok, status} = AgentTaskQueue.get_status("email-intelligence-specialist")
      # => %{
      #   agent_type: "email-intelligence-specialist",
      #   queued: 5,
      #   running: 3,
      #   max_concurrent: 3,
      #   metrics: %{total: 8, completed: 0, failed: 0, running: 3},
      #   priority_breakdown: %{high: 2, normal: 3, low: 0}
      # }
  """
  @spec get_status(agent_type()) :: {:ok, map()} | {:error, term()}
  def get_status(agent_type) do
    case Registry.lookup(Prismatic.Investigations.QueueRegistry, agent_type) do
      [{pid, _}] ->
        GenServer.call(pid, :get_status, 30_000)

      [] ->
        {:error, :queue_not_found}
    end
  end

  @doc """
  Set maximum concurrent tasks for agent.

  ## Examples

      :ok = AgentTaskQueue.set_max_concurrent("email-intelligence-specialist", 5)
  """
  @spec set_max_concurrent(agent_type(), pos_integer()) :: :ok | {:error, term()}
  def set_max_concurrent(agent_type, max_concurrent)
      when is_integer(max_concurrent) and max_concurrent > 0 do
    case Registry.lookup(Prismatic.Investigations.QueueRegistry, agent_type) do
      [{pid, _}] ->
        GenServer.call(pid, {:set_max_concurrent, max_concurrent}, 30_000)

      [] ->
        {:error, :queue_not_found}
    end
  end

  ## Server Callbacks

  @impl GenServer
  def init(opts) do
    agent_type = Keyword.fetch!(opts, :agent_type)
    max_concurrent = Keyword.get(opts, :max_concurrent, @default_max_concurrent)

    state = %{
      agent_type: agent_type,
      high_priority: :queue.new(),
      normal_priority: :queue.new(),
      low_priority: :queue.new(),
      running_tasks: MapSet.new(),
      max_concurrent: max_concurrent,
      metrics: %{
        total: 0,
        completed: 0,
        failed: 0,
        running: 0
      }
    }

    Logger.info(
      "AgentTaskQueue started for agent: #{agent_type}, max_concurrent: #{max_concurrent}"
    )

    {:ok, state}
  end

  @impl GenServer
  def handle_call({:enqueue, task, task_id, priority}, _from, state) do
    Logger.debug(
      "Enqueuing task #{task_id} with priority #{priority} for agent #{state.agent_type}"
    )

    queue_key =
      case priority do
        :high -> :high_priority
        :normal -> :normal_priority
        :low -> :low_priority
      end

    item = %{task: task, task_id: task_id, priority: priority}
    new_queue = :queue.in(item, Map.get(state, queue_key))
    new_state = Map.put(state, queue_key, new_queue)

    updated_state = update_in(new_state, [:metrics, :total], &(&1 + 1))

    {:reply, :ok, updated_state}
  end

  @impl GenServer
  def handle_call(:dequeue, _from, state) do
    # Check if we can dequeue (max_concurrent limit)
    running_count = MapSet.size(state.running_tasks)

    if running_count >= state.max_concurrent do
      Logger.debug(
        "Max concurrent reached for #{state.agent_type}: #{running_count}/#{state.max_concurrent}"
      )

      {:reply, {:empty}, state}
    else
      # Try to dequeue from high → normal → low priority
      case try_dequeue_from_priority(state, [:high_priority, :normal_priority, :low_priority]) do
        {:ok, item, new_state} ->
          # Add to running set
          updated_state = %{
            new_state
            | running_tasks: MapSet.put(new_state.running_tasks, item.task_id),
              metrics: Map.update!(new_state.metrics, :running, &(&1 + 1))
          }

          Logger.debug("Dequeued task #{item.task_id} from #{state.agent_type}")

          {:reply, {:ok, item}, updated_state}

        {:empty} ->
          {:reply, {:empty}, state}
      end
    end
  end

  @impl GenServer
  def handle_call(:get_status, _from, state) do
    queued =
      :queue.len(state.high_priority) +
        :queue.len(state.normal_priority) +
        :queue.len(state.low_priority)

    status = %{
      agent_type: state.agent_type,
      queued: queued,
      running: MapSet.size(state.running_tasks),
      max_concurrent: state.max_concurrent,
      metrics: state.metrics,
      priority_breakdown: %{
        high: :queue.len(state.high_priority),
        normal: :queue.len(state.normal_priority),
        low: :queue.len(state.low_priority)
      }
    }

    {:reply, {:ok, status}, state}
  end

  @impl GenServer
  def handle_call({:set_max_concurrent, max_concurrent}, _from, state) do
    Logger.info("Setting max_concurrent for #{state.agent_type}: #{max_concurrent}")
    {:reply, :ok, %{state | max_concurrent: max_concurrent}}
  end

  @impl GenServer
  def handle_cast({:mark_completed, task_id}, state) do
    Logger.debug("Marking task #{task_id} as completed for #{state.agent_type}")

    new_state = %{
      state
      | running_tasks: MapSet.delete(state.running_tasks, task_id),
        metrics: %{
          state.metrics
          | completed: state.metrics.completed + 1,
            running: max(0, state.metrics.running - 1)
        }
    }

    {:noreply, new_state}
  end

  @impl GenServer
  def handle_cast({:mark_failed, task_id}, state) do
    Logger.debug("Marking task #{task_id} as failed for #{state.agent_type}")

    new_state = %{
      state
      | running_tasks: MapSet.delete(state.running_tasks, task_id),
        metrics: %{
          state.metrics
          | failed: state.metrics.failed + 1,
            running: max(0, state.metrics.running - 1)
        }
    }

    {:noreply, new_state}
  end

  ## Private Functions

  defp try_dequeue_from_priority(_state, []), do: {:empty}

  defp try_dequeue_from_priority(state, [queue_key | rest_keys]) do
    queue = Map.get(state, queue_key)

    case :queue.out(queue) do
      {{:value, item}, new_queue} ->
        new_state = Map.put(state, queue_key, new_queue)
        {:ok, item, new_state}

      {:empty, _} ->
        try_dequeue_from_priority(state, rest_keys)
    end
  end
end
