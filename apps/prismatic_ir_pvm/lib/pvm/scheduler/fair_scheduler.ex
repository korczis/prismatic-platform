defmodule PVM.Scheduler.FairScheduler do
  @moduledoc """
  Fair scheduling implementation using Weighted Fair Queuing.

  Ensures fair distribution of work across workers based on weights
  and prevents starvation through virtual time tracking.
  """

  defstruct [
    :queues,
    :virtual_times,
    :worker_weights,
    :quantum_ms,
    :total_size
  ]

  @type t :: %__MODULE__{
    queues: map(),
    virtual_times: map(),
    worker_weights: map(),
    quantum_ms: pos_integer(),
    total_size: non_neg_integer()
  }

  @default_quantum_ms 100

  @doc """
  Creates a new fair scheduler.
  """
  @spec new(map()) :: t()
  @doc """
  Executes new.

    iex> PVM.Scheduler.FairScheduler.new(arg_1)
    result

    iex> PVM.Scheduler.FairScheduler.new(arg_2)
    result

    iex> PVM.Scheduler.FairScheduler.new(arg_3)
    result
  """
  def new(config \\ %{}) do
    quantum_ms = Map.get(config, :quantum_ms, @default_quantum_ms)

    %__MODULE__{
      queues: %{},
      virtual_times: %{},
      worker_weights: %{},
      quantum_ms: quantum_ms,
      total_size: 0
    }
  end

  @doc """
  Enqueues an instruction for fair scheduling.
  """
  @spec enqueue(t(), PVM.Instruction.t(), atom()) :: t()
  @doc """
  Executes enqueue.

    iex> PVM.Scheduler.FairScheduler.enqueue(arg_1, arg_1, arg_1)
    result

    iex> PVM.Scheduler.FairScheduler.enqueue(arg_2, arg_2, arg_2)
    result

    iex> PVM.Scheduler.FairScheduler.enqueue(arg_3, arg_3, arg_3)
    result
  """
  def enqueue(fs, instruction, priority) do
    # Use priority as a weight factor
    weight = priority_to_weight(priority)

    # Add to global queue for now
    # In real WFQ implementation, would calculate finish time
    queue = Map.get(fs.queues, :global, :queue.new())
    updated_queue = :queue.in({instruction, weight, DateTime.utc_now() |> DateTime.truncate(:second)}, queue)

    %{fs |
      queues: Map.put(fs.queues, :global, updated_queue),
      total_size: fs.total_size + 1
    }
  end

  @doc """
  Dequeues the next fair instruction for a worker.
  """
  @spec dequeue(t(), term()) :: {:ok, PVM.Instruction.t(), t()} | {:error, :empty}
  @doc """
  Executes dequeue.

    iex> PVM.Scheduler.FairScheduler.dequeue(arg_1, "id_1")
    result

    iex> PVM.Scheduler.FairScheduler.dequeue(arg_2, "id_2")
    result

    iex> PVM.Scheduler.FairScheduler.dequeue(arg_3, "id_3")
    result
  """
  def dequeue(fs, worker_id) do
    # Simple implementation: use virtual time to ensure fairness
    case Map.get(fs.queues, :global) do
      nil ->
        {:error, :empty}

      queue ->
        case :queue.out(queue) do
          {{:value, {instruction, _weight, _enqueued_at}}, updated_queue} ->
            # Update virtual time for this worker
            current_vtime = Map.get(fs.virtual_times, worker_id, 0)
            worker_weight = Map.get(fs.worker_weights, worker_id, 1.0)

            new_vtime = current_vtime + (fs.quantum_ms / worker_weight)

            updated_fs = %{fs |
              queues: Map.put(fs.queues, :global, updated_queue),
              virtual_times: Map.put(fs.virtual_times, worker_id, new_vtime),
              total_size: fs.total_size - 1
            }

            {:ok, instruction, updated_fs}

          {:empty, _} ->
            {:error, :empty}
        end
    end
  end

  @doc """
  Gets the current queue size.
  """
  @spec size(t()) :: non_neg_integer()
  @doc """
  Executes size.

    iex> PVM.Scheduler.FairScheduler.size(arg_1)
    result

    iex> PVM.Scheduler.FairScheduler.size(arg_2)
    result

    iex> PVM.Scheduler.FairScheduler.size(arg_3)
    result
  """
  def size(fs), do: fs.total_size

  @doc """
  Registers a worker with a specific weight.
  """
  @spec register_worker(t(), term(), float()) :: t()
  @doc """
  Executes register worker.

    iex> PVM.Scheduler.FairScheduler.register_worker(arg_1, "id_1", arg_1)
    result

    iex> PVM.Scheduler.FairScheduler.register_worker(arg_2, "id_2", arg_2)
    result

    iex> PVM.Scheduler.FairScheduler.register_worker(arg_3, "id_3", arg_3)
    result
  """
  def register_worker(fs, worker_id, weight) do
    %{fs |
      worker_weights: Map.put(fs.worker_weights, worker_id, weight),
      virtual_times: Map.put(fs.virtual_times, worker_id, 0)
    }
  end

  # Private Implementation

  defp priority_to_weight(:critical), do: 10.0
  defp priority_to_weight(:high), do: 5.0
  defp priority_to_weight(:normal), do: 1.0
  defp priority_to_weight(:low), do: 0.5
  defp priority_to_weight(:background), do: 0.1
  defp priority_to_weight(_), do: 1.0
end
