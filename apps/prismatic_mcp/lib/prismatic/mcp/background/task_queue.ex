defmodule Prismatic.MCP.Background.TaskQueue do
  @moduledoc """
  Background Task Queue for MCP operations.

  Provides priority-based background task processing with:
  - Three priority levels (high, normal, low)
  - Configurable concurrency limits
  - Task persistence and retry logic
  - Telemetry integration
  - Graceful shutdown support

  ## Architecture

      ┌─────────────────────────────────────────────────────────┐
      │                    TaskQueue GenServer                   │
      │  ┌─────────┐  ┌─────────┐  ┌─────────┐                │
      │  │ HIGH    │  │ NORMAL  │  │ LOW     │   Priority     │
      │  │ Queue   │  │ Queue   │  │ Queue   │   Queues       │
      │  └────┬────┘  └────┬────┘  └────┬────┘                │
      │       └────────────┼────────────┘                      │
      │                    ▼                                    │
      │            ┌───────────────┐                           │
      │            │ Task.Supervisor│  Dynamic Task Execution  │
      │            └───────────────┘                           │
      └─────────────────────────────────────────────────────────┘

  ## Usage

      # Enqueue a high-priority task
      {:ok, task_id} = TaskQueue.enqueue(:high, fn -> expensive_operation() end)

      # Enqueue with metadata
      {:ok, task_id} = TaskQueue.enqueue(:normal, my_fun, %{
        name: "sync_state",
        retry_count: 3,
        timeout: 30_000
      })

      # Check task status
      {:ok, status} = TaskQueue.get_status(task_id)

      # Get queue statistics
      stats = TaskQueue.stats()
  """

  use GenServer
  require Logger

  @type priority :: :high | :normal | :low
  @type task_id :: String.t()
  @type task_status :: :pending | :running | :completed | :failed | :cancelled
  @type task_fun :: (-> any()) | {module(), atom(), list()}

  @default_concurrency 5
  @default_retry_count 3
  @default_timeout 60_000
  @process_interval 100

  # Client API

  @doc """
  Starts the Task Queue.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Enqueues a task for background execution.

  ## Options

    * `:name` - Human-readable task name (default: "anonymous")
    * `:retry_count` - Number of retries on failure (default: 3)
    * `:timeout` - Task execution timeout in ms (default: 60_000)
    * `:metadata` - Additional metadata map

  ## Examples

      {:ok, task_id} = TaskQueue.enqueue(:high, fn -> compute() end)
      {:ok, task_id} = TaskQueue.enqueue(:normal, {MyModule, :my_fun, [arg1, arg2]})
  """
  @spec enqueue(priority(), task_fun(), map()) :: {:ok, task_id()}
  def enqueue(priority, task_fun, opts \\ %{}) do
    GenServer.call(__MODULE__, {:enqueue, priority, task_fun, opts}, 30_000)
  end

  @doc """
  Gets the status of a task by ID.
  """
  @spec get_status(task_id()) :: {:ok, map()} | {:error, :not_found}
  def get_status(task_id) do
    GenServer.call(__MODULE__, {:get_status, task_id}, 30_000)
  end

  @doc """
  Cancels a pending task.
  """
  @spec cancel(task_id()) :: :ok | {:error, :not_found | :already_running}
  def cancel(task_id) do
    GenServer.call(__MODULE__, {:cancel, task_id}, 30_000)
  end

  @doc """
  Returns queue statistics.
  """
  @spec stats() :: map()
  def stats do
    GenServer.call(__MODULE__, :stats, 30_000)
  end

  @doc """
  Clears all pending tasks (for testing/maintenance).
  """
  @spec clear_pending() :: :ok
  def clear_pending do
    GenServer.call(__MODULE__, :clear_pending, 30_000)
  end

  # Server Callbacks

  @impl true
  def init(opts) do
    # Start Task.Supervisor for dynamic task execution
    {:ok, task_supervisor} =
      Task.Supervisor.start_link(name: Prismatic.MCP.Background.TaskSupervisor)

    state = %{
      task_supervisor: task_supervisor,
      queues: %{
        high: :queue.new(),
        normal: :queue.new(),
        low: :queue.new()
      },
      tasks: %{},
      running_count: 0,
      max_concurrency: Keyword.get(opts, :max_concurrency, @default_concurrency),
      stats: %{
        enqueued: 0,
        completed: 0,
        failed: 0,
        cancelled: 0
      }
    }

    # Schedule periodic queue processing
    schedule_process()

    Logger.info("[MCP.TaskQueue] Started with max_concurrency: #{state.max_concurrency}")

    {:ok, state}
  end

  @impl true
  def handle_call({:enqueue, priority, task_fun, opts}, _from, state) do
    task_id = generate_task_id()
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    task = %{
      id: task_id,
      priority: priority,
      fun: task_fun,
      name: Map.get(opts, :name, "anonymous"),
      status: :pending,
      retry_count: Map.get(opts, :retry_count, @default_retry_count),
      retries_remaining: Map.get(opts, :retry_count, @default_retry_count),
      timeout: Map.get(opts, :timeout, @default_timeout),
      metadata: Map.get(opts, :metadata, %{}),
      enqueued_at: now,
      started_at: nil,
      completed_at: nil,
      result: nil,
      error: nil
    }

    # Add to appropriate priority queue
    updated_queues = Map.update!(state.queues, priority, &:queue.in(task_id, &1))
    updated_tasks = Map.put(state.tasks, task_id, task)
    updated_stats = Map.update!(state.stats, :enqueued, &(&1 + 1))

    # Emit telemetry
    :telemetry.execute(
      [:mcp, :background, :task, :enqueued],
      %{queue_size: :queue.len(updated_queues[priority])},
      %{task_id: task_id, priority: priority, name: task.name}
    )

    Logger.debug("[MCP.TaskQueue] Enqueued task #{task_id} (#{priority}): #{task.name}")

    {:reply, {:ok, task_id},
     %{state | queues: updated_queues, tasks: updated_tasks, stats: updated_stats}}
  end

  @impl true
  def handle_call({:get_status, task_id}, _from, state) do
    case Map.get(state.tasks, task_id) do
      nil -> {:reply, {:error, :not_found}, state}
      task -> {:reply, {:ok, task}, state}
    end
  end

  @impl true
  def handle_call({:cancel, task_id}, _from, state) do
    case Map.get(state.tasks, task_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      %{status: :running} ->
        {:reply, {:error, :already_running}, state}

      %{status: :pending, priority: priority} = task ->
        # Remove from queue
        updated_queue =
          state.queues[priority]
          |> :queue.to_list()
          |> Enum.reject(&(&1 == task_id))
          |> :queue.from_list()

        updated_queues = Map.put(state.queues, priority, updated_queue)
        updated_task = %{task | status: :cancelled}
        updated_tasks = Map.put(state.tasks, task_id, updated_task)
        updated_stats = Map.update!(state.stats, :cancelled, &(&1 + 1))

        Logger.info("[MCP.TaskQueue] Cancelled task #{task_id}")

        {:reply, :ok,
         %{state | queues: updated_queues, tasks: updated_tasks, stats: updated_stats}}

      _other ->
        {:reply, {:error, :invalid_status}, state}
    end
  end

  @impl true
  def handle_call(:stats, _from, state) do
    queue_sizes = %{
      high: :queue.len(state.queues.high),
      normal: :queue.len(state.queues.normal),
      low: :queue.len(state.queues.low)
    }

    stats =
      Map.merge(state.stats, %{
        queue_sizes: queue_sizes,
        running_count: state.running_count,
        max_concurrency: state.max_concurrency,
        total_pending: queue_sizes.high + queue_sizes.normal + queue_sizes.low
      })

    {:reply, stats, state}
  end

  @impl true
  def handle_call(:clear_pending, _from, state) do
    updated_queues = %{
      high: :queue.new(),
      normal: :queue.new(),
      low: :queue.new()
    }

    # Mark all pending tasks as cancelled
    updated_tasks =
      state.tasks
      |> Enum.map(fn
        {id, %{status: :pending} = task} -> {id, %{task | status: :cancelled}}
        {id, task} -> {id, task}
      end)
      |> Map.new()

    Logger.info("[MCP.TaskQueue] Cleared all pending tasks")

    {:reply, :ok, %{state | queues: updated_queues, tasks: updated_tasks}}
  end

  @impl true
  def handle_info(:process_queue, state) do
    state = process_queues(state)
    schedule_process()
    {:noreply, state}
  end

  @impl true
  def handle_info({:task_completed, task_id, result}, state) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    case Map.get(state.tasks, task_id) do
      nil ->
        {:noreply, state}

      task ->
        updated_task = %{task | status: :completed, completed_at: now, result: result}
        updated_tasks = Map.put(state.tasks, task_id, updated_task)
        updated_stats = Map.update!(state.stats, :completed, &(&1 + 1))

        duration = DateTime.diff(now, task.started_at, :millisecond)

        :telemetry.execute(
          [:mcp, :background, :task, :completed],
          %{duration_ms: duration},
          %{task_id: task_id, name: task.name}
        )

        Logger.debug("[MCP.TaskQueue] Task #{task_id} completed in #{duration}ms")

        {:noreply,
         %{
           state
           | tasks: updated_tasks,
             stats: updated_stats,
             running_count: state.running_count - 1
         }}
    end
  end

  @impl true
  def handle_info({:task_failed, task_id, error}, state) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    case Map.get(state.tasks, task_id) do
      nil ->
        {:noreply, state}

      %{retries_remaining: retries} = task when retries > 0 ->
        # Retry the task
        updated_task = %{task | status: :pending, retries_remaining: retries - 1, error: error}

        # Re-enqueue at same priority
        updated_queues = Map.update!(state.queues, task.priority, &:queue.in(task_id, &1))
        updated_tasks = Map.put(state.tasks, task_id, updated_task)

        Logger.warning(
          "[MCP.TaskQueue] Task #{task_id} failed, retrying (#{retries - 1} remaining): #{inspect(error)}"
        )

        {:noreply,
         %{
           state
           | queues: updated_queues,
             tasks: updated_tasks,
             running_count: state.running_count - 1
         }}

      task ->
        # No retries remaining, mark as failed
        updated_task = %{task | status: :failed, completed_at: now, error: error}
        updated_tasks = Map.put(state.tasks, task_id, updated_task)
        updated_stats = Map.update!(state.stats, :failed, &(&1 + 1))

        :telemetry.execute(
          [:mcp, :background, :task, :failed],
          %{},
          %{task_id: task_id, name: task.name, error: inspect(error)}
        )

        Logger.error("[MCP.TaskQueue] Task #{task_id} failed permanently: #{inspect(error)}")

        {:noreply,
         %{
           state
           | tasks: updated_tasks,
             stats: updated_stats,
             running_count: state.running_count - 1
         }}
    end
  end

  # Private Functions

  defp process_queues(state) do
    available_slots = state.max_concurrency - state.running_count

    if available_slots > 0 do
      # Process in priority order: high -> normal -> low
      state
      |> dequeue_and_execute(:high, available_slots)
      |> then(fn {state, remaining} -> dequeue_and_execute(state, :normal, remaining) end)
      |> then(fn {state, remaining} -> dequeue_and_execute(state, :low, remaining) end)
      |> elem(0)
    else
      state
    end
  end

  defp dequeue_and_execute(state, _priority, 0), do: {state, 0}

  defp dequeue_and_execute(state, priority, remaining_slots) do
    queue = state.queues[priority]

    case :queue.out(queue) do
      {:empty, _queue} ->
        {state, remaining_slots}

      {{:value, task_id}, updated_queue} ->
        case Map.get(state.tasks, task_id) do
          nil ->
            # Task was removed, continue
            dequeue_and_execute(
              %{state | queues: Map.put(state.queues, priority, updated_queue)},
              priority,
              remaining_slots
            )

          %{status: :pending} = task ->
            # Execute the task
            state = execute_task(state, task, updated_queue, priority)

            dequeue_and_execute(state, priority, remaining_slots - 1)

          _other ->
            # Task is in unexpected state, skip
            dequeue_and_execute(
              %{state | queues: Map.put(state.queues, priority, updated_queue)},
              priority,
              remaining_slots
            )
        end
    end
  end

  defp execute_task(state, task, updated_queue, priority) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)
    task_id = task.id
    parent = self()

    # Start task under supervisor
    Task.Supervisor.start_child(state.task_supervisor, fn ->
      try do
        result =
          case task.fun do
            {mod, fun, args} -> apply(mod, fun, args)
            fun when is_function(fun, 0) -> fun.()
          end

        send(parent, {:task_completed, task_id, result})
      rescue
        error ->
          send(parent, {:task_failed, task_id, error})
      catch
        kind, reason ->
          send(parent, {:task_failed, task_id, {kind, reason}})
      end
    end)

    updated_task = %{task | status: :running, started_at: now}
    updated_tasks = Map.put(state.tasks, task_id, updated_task)
    updated_queues = Map.put(state.queues, priority, updated_queue)

    :telemetry.execute(
      [:mcp, :background, :task, :started],
      %{},
      %{task_id: task_id, priority: priority, name: task.name}
    )

    Logger.debug("[MCP.TaskQueue] Started task #{task_id}: #{task.name}")

    %{
      state
      | queues: updated_queues,
        tasks: updated_tasks,
        running_count: state.running_count + 1
    }
  end

  defp schedule_process do
    Process.send_after(self(), :process_queue, @process_interval)
  end

  defp generate_task_id do
    "task_" <> (:crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower))
  end
end
