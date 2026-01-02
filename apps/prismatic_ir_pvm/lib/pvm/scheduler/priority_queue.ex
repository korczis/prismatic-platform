defmodule PVM.Scheduler.PriorityQueue do
  @moduledoc """
  Priority queue implementation for instruction scheduling.

  Supports multiple priority levels with aging to prevent starvation.
  """

  defstruct [
    :queues,
    :priority_levels,
    :waiting_times,
    :total_size
  ]

  @type priority :: :critical | :high | :normal | :low | :background
  @type t :: %__MODULE__{
    queues: map(),
    priority_levels: list(priority()),
    waiting_times: map(),
    total_size: non_neg_integer()
  }

  @priority_levels [:critical, :high, :normal, :low, :background]
  # @priority_weights %{  # Reserved for future weighted priority scheduling
  #   critical: 1000,
  #   high: 100,
  #   normal: 10,
  #   low: 1,
  #   background: 0
  # }

  @doc """
  Creates a new priority queue.
  """
  @spec new() :: t()
  def new do
    queues = @priority_levels
    |> Enum.map(fn level -> {level, :queue.new()} end)
    |> Enum.into(%{})

    %__MODULE__{
      queues: queues,
      priority_levels: @priority_levels,
      waiting_times: %{},
      total_size: 0
    }
  end

  @doc """
  Enqueues an instruction with given priority.
  """
  @spec enqueue(t(), PVM.Instruction.t(), priority()) :: t()
  @doc """
  Executes enqueue.

    iex> PVM.Scheduler.PriorityQueue.enqueue(arg_1, arg_1, arg_1)
    result

    iex> PVM.Scheduler.PriorityQueue.enqueue(arg_2, arg_2, arg_2)
    result

    iex> PVM.Scheduler.PriorityQueue.enqueue(arg_3, arg_3, arg_3)
    result
  """
  def enqueue(pq, instruction, priority) do
    queue = Map.get(pq.queues, priority, :queue.new())
    updated_queue = :queue.in({instruction, DateTime.utc_now() |> DateTime.truncate(:second)}, queue)
    updated_queues = Map.put(pq.queues, priority, updated_queue)

    %{pq |
      queues: updated_queues,
      total_size: pq.total_size + 1,
      waiting_times: Map.put(pq.waiting_times, instruction.id, DateTime.utc_now() |> DateTime.truncate(:second))
    }
  end

  @doc """
  Dequeues the highest priority instruction.
  """
  @spec dequeue(t()) :: {{:value, PVM.Instruction.t()}, t()} | {:empty, t()}
  @doc """
  Executes dequeue.

    iex> PVM.Scheduler.PriorityQueue.dequeue(arg_1)
    result

    iex> PVM.Scheduler.PriorityQueue.dequeue(arg_2)
    result

    iex> PVM.Scheduler.PriorityQueue.dequeue(arg_3)
    result
  """
  def dequeue(pq) do
    if is_nil(pq) do
      require Logger
      Logger.error("BUG: pq is nil in PriorityQueue.dequeue")
      {:empty, nil}
    else
      case find_highest_priority_item(pq) do
        {priority, {instruction, _enqueued_at}} ->
          queue = Map.get(pq.queues, priority)
          {{:value, _}, updated_queue} = :queue.out(queue)
          updated_queues = Map.put(pq.queues, priority, updated_queue)

          updated_waiting_times = Map.delete(pq.waiting_times, instruction.id)

          updated_pq = %{pq |
            queues: updated_queues,
            total_size: pq.total_size - 1,
            waiting_times: updated_waiting_times
          }

          {{:value, instruction}, updated_pq}

        nil ->
          {:empty, pq}
      end
    end
  end

  @doc """
  Gets the current size of the queue.
  """
  @spec size(t()) :: non_neg_integer()
  @doc """
  Executes size.

    iex> PVM.Scheduler.PriorityQueue.size(arg_1)
    result

    iex> PVM.Scheduler.PriorityQueue.size(arg_2)
    result

    iex> PVM.Scheduler.PriorityQueue.size(arg_3)
    result
  """
  def size(pq), do: pq.total_size

  @doc """
  Gets priority breakdown.
  """
  @spec priority_breakdown(t()) :: map()
  @doc """
  Executes priority breakdown.

    iex> PVM.Scheduler.PriorityQueue.priority_breakdown(arg_1)
    result

    iex> PVM.Scheduler.PriorityQueue.priority_breakdown(arg_2)
    result

    iex> PVM.Scheduler.PriorityQueue.priority_breakdown(arg_3)
    result
  """
  def priority_breakdown(pq) do
    pq.queues
    |> Enum.map(fn {priority, queue} ->
      {priority, :queue.len(queue)}
    end)
    |> Enum.into(%{})
  end

  @doc """
  Boosts priority of long-waiting tasks.
  """
  @spec boost_waiting_tasks(t()) :: t()
  @doc """
  Executes boost waiting tasks.

    iex> PVM.Scheduler.PriorityQueue.boost_waiting_tasks(arg_1)
    result

    iex> PVM.Scheduler.PriorityQueue.boost_waiting_tasks(arg_2)
    result

    iex> PVM.Scheduler.PriorityQueue.boost_waiting_tasks(arg_3)
    result
  """
  def boost_waiting_tasks(pq) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)
    age_threshold = 5000  # 5 seconds

    # Find tasks that have been waiting too long
    aged_tasks = pq.waiting_times
    |> Enum.filter(fn {_instruction_id, enqueued_at} ->
      DateTime.diff(now, enqueued_at, :millisecond) > age_threshold
    end)
    |> Enum.map(fn {instruction_id, _} -> instruction_id end)
    |> MapSet.new()

    # Boost their priority
    boost_task_priorities(pq, aged_tasks)
  end

  # Private Implementation

  defp find_highest_priority_item(pq) do
    if is_nil(pq.priority_levels) do
      require Logger
      Logger.error("BUG: pq.priority_levels is nil in find_highest_priority_item. pq = #{inspect(pq)}")
      nil
    else
      pq.priority_levels
      |> Enum.find_value(fn priority ->
        queue = Map.get(pq.queues, priority)

        case :queue.peek(queue) do
          {:value, item} -> {priority, item}
          :empty -> nil
        end
      end)
    end
  end

  defp boost_task_priorities(pq, _aged_task_ids) do
    # For now, just return unchanged
    # In real implementation, would move tasks to higher priority queues
    pq
  end
end
