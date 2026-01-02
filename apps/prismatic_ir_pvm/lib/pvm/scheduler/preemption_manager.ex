defmodule PVM.Scheduler.PreemptionManager do
  @moduledoc """
  Cooperative preemption management for long-running tasks.

  Monitors task execution times and triggers preemption when tasks
  exceed their quantum to ensure fairness and responsiveness.
  """

  defstruct [
    :quantum_ms,
    :executing_tasks,
    :preemption_points,
    :preemption_count
  ]

  @type t :: %__MODULE__{
    quantum_ms: pos_integer(),
    executing_tasks: map(),
    preemption_points: map(),
    preemption_count: non_neg_integer()
  }

  @default_quantum_ms 100

  @doc """
  Creates a new preemption manager.
  """
  @spec new(map()) :: t()
  @doc """
  Executes new.

    iex> PVM.Scheduler.PreemptionManager.new(arg_1)
    result

    iex> PVM.Scheduler.PreemptionManager.new(arg_2)
    result

    iex> PVM.Scheduler.PreemptionManager.new(arg_3)
    result
  """
  def new(config \\ %{}) do
    quantum_ms = Map.get(config, :quantum_ms, @default_quantum_ms)

    %__MODULE__{
      quantum_ms: quantum_ms,
      executing_tasks: %{},
      preemption_points: %{},
      preemption_count: 0
    }
  end

  @doc """
  Records the start of task execution.
  """
  @spec start_execution(t(), term(), PVM.Instruction.t()) :: t()
  @doc """
  Starts execution given pm and given worker id and given instruction.

    iex> PVM.Scheduler.PreemptionManager.start_execution(arg_1, "id_1", arg_1)
    result

    iex> PVM.Scheduler.PreemptionManager.start_execution(arg_2, "id_2", arg_2)
    result

    iex> PVM.Scheduler.PreemptionManager.start_execution(arg_3, "id_3", arg_3)
    result
  """
  def start_execution(pm, worker_id, instruction) do
    execution_info = %{
      instruction_id: instruction.id,
      started_at: System.monotonic_time(:millisecond),
      preempted: false
    }

    %{pm | executing_tasks: Map.put(pm.executing_tasks, worker_id, execution_info)}
  end

  @doc """
  Records the end of task execution.
  """
  @spec end_execution(t(), term()) :: t()
  @doc """
  Executes end execution.

    iex> PVM.Scheduler.PreemptionManager.end_execution(arg_1, "id_1")
    result

    iex> PVM.Scheduler.PreemptionManager.end_execution(arg_2, "id_2")
    result

    iex> PVM.Scheduler.PreemptionManager.end_execution(arg_3, "id_3")
    result
  """
  def end_execution(pm, worker_id) do
    %{pm | executing_tasks: Map.delete(pm.executing_tasks, worker_id)}
  end

  @doc """
  Checks if a task should be preempted.
  """
  @spec should_preempt?(t(), term()) :: boolean()
  def should_preempt?(pm, worker_id) do
    case Map.get(pm.executing_tasks, worker_id) do
      nil ->
        false

      execution_info ->
        elapsed_ms = System.monotonic_time(:millisecond) - execution_info.started_at
        elapsed_ms > pm.quantum_ms
    end
  end

  @doc """
  Triggers preemption for a task.
  """
  @spec trigger_preemption(t(), term()) :: t()
  @doc """
  Executes trigger preemption.

    iex> PVM.Scheduler.PreemptionManager.trigger_preemption(arg_1, "id_1")
    result

    iex> PVM.Scheduler.PreemptionManager.trigger_preemption(arg_2, "id_2")
    result

    iex> PVM.Scheduler.PreemptionManager.trigger_preemption(arg_3, "id_3")
    result
  """
  def trigger_preemption(pm, worker_id) do
    updated_tasks = Map.update(pm.executing_tasks, worker_id, %{}, fn task ->
      Map.put(task, :preempted, true)
    end)

    %{pm |
      executing_tasks: updated_tasks,
      preemption_count: pm.preemption_count + 1
    }
  end

  @doc """
  Gets preemption statistics.
  """
  @spec get_stats(t()) :: map()
  @doc """
  Gets stats given pm.

    iex> PVM.Scheduler.PreemptionManager.get_stats(arg_1)
    {:ok, result}

    iex> PVM.Scheduler.PreemptionManager.get_stats(arg_2)
    {:ok, result}

    iex> PVM.Scheduler.PreemptionManager.get_stats(arg_3)
    {:ok, result}
  """
  def get_stats(pm) do
    %{
      quantum_ms: pm.quantum_ms,
      active_executions: map_size(pm.executing_tasks),
      total_preemptions: pm.preemption_count,
      preemption_points_count: map_size(pm.preemption_points)
    }
  end
end
