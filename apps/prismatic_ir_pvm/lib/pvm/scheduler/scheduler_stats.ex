defmodule PVM.Scheduler.SchedulerStats do
  @moduledoc """
  Statistics collection for scheduler performance monitoring.

  Tracks scheduling decisions, latencies, throughput, and effectiveness
  of different scheduling strategies.
  """

  defstruct [
    :schedule_count,
    :dequeue_count,
    :completion_count,
    :work_steal_attempts,
    :work_steal_successes,
    :total_schedule_time_us,
    :total_dequeue_time_us,
    :avg_schedule_latency_us,
    :avg_dequeue_latency_us,
    :min_schedule_latency_us,
    :max_schedule_latency_us,
    :min_dequeue_latency_us,
    :max_dequeue_latency_us,
    :batch_schedule_count,
    :started_at
  ]

  @type t :: %__MODULE__{
    schedule_count: non_neg_integer(),
    dequeue_count: non_neg_integer(),
    completion_count: non_neg_integer(),
    work_steal_attempts: non_neg_integer(),
    work_steal_successes: non_neg_integer(),
    total_schedule_time_us: non_neg_integer(),
    total_dequeue_time_us: non_neg_integer(),
    avg_schedule_latency_us: float(),
    avg_dequeue_latency_us: float(),
    min_schedule_latency_us: non_neg_integer() | nil,
    max_schedule_latency_us: non_neg_integer(),
    min_dequeue_latency_us: non_neg_integer() | nil,
    max_dequeue_latency_us: non_neg_integer(),
    batch_schedule_count: non_neg_integer(),
    started_at: DateTime.t()
  }

  @doc """
  Creates new scheduler statistics.
  """
  @spec new() :: t()
  def new do
    %__MODULE__{
      schedule_count: 0,
      dequeue_count: 0,
      completion_count: 0,
      work_steal_attempts: 0,
      work_steal_successes: 0,
      total_schedule_time_us: 0,
      total_dequeue_time_us: 0,
      avg_schedule_latency_us: 0.0,
      avg_dequeue_latency_us: 0.0,
      min_schedule_latency_us: nil,
      max_schedule_latency_us: 0,
      min_dequeue_latency_us: nil,
      max_dequeue_latency_us: 0,
      batch_schedule_count: 0,
      started_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  @doc """
  Records a schedule operation.
  """
  @spec record_schedule(t(), non_neg_integer()) :: t()
  @doc """
  Executes record schedule.

    iex> PVM.Scheduler.SchedulerStats.record_schedule(arg_1, arg_1)
    result

    iex> PVM.Scheduler.SchedulerStats.record_schedule(arg_2, arg_2)
    result

    iex> PVM.Scheduler.SchedulerStats.record_schedule(arg_3, arg_3)
    result
  """
  def record_schedule(stats, duration_us) do
    new_count = stats.schedule_count + 1
    new_total_time = stats.total_schedule_time_us + duration_us

    %{stats |
      schedule_count: new_count,
      total_schedule_time_us: new_total_time,
      avg_schedule_latency_us: new_total_time / new_count,
      min_schedule_latency_us: min(stats.min_schedule_latency_us || duration_us, duration_us),
      max_schedule_latency_us: max(stats.max_schedule_latency_us, duration_us)
    }
  end

  @doc """
  Records a batch schedule operation.
  """
  @spec record_batch_schedule(t(), non_neg_integer(), non_neg_integer()) :: t()
  @doc """
  Executes record batch schedule.

    iex> PVM.Scheduler.SchedulerStats.record_batch_schedule(arg_1, arg_1, arg_1)
    result

    iex> PVM.Scheduler.SchedulerStats.record_batch_schedule(arg_2, arg_2, arg_2)
    result

    iex> PVM.Scheduler.SchedulerStats.record_batch_schedule(arg_3, arg_3, arg_3)
    result
  """
  def record_batch_schedule(stats, batch_size, duration_us) do
    %{stats |
      batch_schedule_count: stats.batch_schedule_count + 1,
      schedule_count: stats.schedule_count + batch_size,
      total_schedule_time_us: stats.total_schedule_time_us + duration_us
    }
  end

  @doc """
  Records a dequeue operation.
  """
  @spec record_dequeue(t(), non_neg_integer()) :: t()
  @doc """
  Executes record dequeue.

    iex> PVM.Scheduler.SchedulerStats.record_dequeue(arg_1, arg_1)
    result

    iex> PVM.Scheduler.SchedulerStats.record_dequeue(arg_2, arg_2)
    result

    iex> PVM.Scheduler.SchedulerStats.record_dequeue(arg_3, arg_3)
    result
  """
  def record_dequeue(stats, duration_us) do
    new_count = stats.dequeue_count + 1
    new_total_time = stats.total_dequeue_time_us + duration_us

    %{stats |
      dequeue_count: new_count,
      total_dequeue_time_us: new_total_time,
      avg_dequeue_latency_us: new_total_time / new_count,
      min_dequeue_latency_us: min(stats.min_dequeue_latency_us || duration_us, duration_us),
      max_dequeue_latency_us: max(stats.max_dequeue_latency_us, duration_us)
    }
  end

  @doc """
  Records a task completion.
  """
  @spec record_completion(t(), PVM.Instruction.t()) :: t()
  @doc """
  Executes record completion.

    iex> PVM.Scheduler.SchedulerStats.record_completion(arg_1, arg_1)
    result

    iex> PVM.Scheduler.SchedulerStats.record_completion(arg_2, arg_2)
    result

    iex> PVM.Scheduler.SchedulerStats.record_completion(arg_3, arg_3)
    result
  """
  def record_completion(stats, _instruction) do
    %{stats | completion_count: stats.completion_count + 1}
  end

  @doc """
  Records a work-stealing attempt.
  """
  @spec record_work_steal(t(), boolean()) :: t()
  @doc """
  Executes record work steal.

    iex> PVM.Scheduler.SchedulerStats.record_work_steal(arg_1, arg_1)
    result

    iex> PVM.Scheduler.SchedulerStats.record_work_steal(arg_2, arg_2)
    result

    iex> PVM.Scheduler.SchedulerStats.record_work_steal(arg_3, arg_3)
    result
  """
  def record_work_steal(stats, success) do
    new_attempts = stats.work_steal_attempts + 1
    new_successes = if success, do: stats.work_steal_successes + 1, else: stats.work_steal_successes

    %{stats |
      work_steal_attempts: new_attempts,
      work_steal_successes: new_successes
    }
  end

  @doc """
  Gets current statistics.
  """
  @spec get_current(t()) :: map()
  @doc """
  Gets current given stats.

    iex> PVM.Scheduler.SchedulerStats.get_current(arg_1)
    {:ok, result}

    iex> PVM.Scheduler.SchedulerStats.get_current(arg_2)
    {:ok, result}

    iex> PVM.Scheduler.SchedulerStats.get_current(arg_3)
    {:ok, result}
  """
  def get_current(stats) do
    uptime_seconds = DateTime.diff(DateTime.utc_now() |> DateTime.truncate(:second), stats.started_at)

    throughput = if uptime_seconds > 0 do
      stats.completion_count / uptime_seconds
    else
      0
    end

    work_steal_success_rate = if stats.work_steal_attempts > 0 do
      stats.work_steal_successes / stats.work_steal_attempts
    else
      0.0
    end

    %{
      schedule_count: stats.schedule_count,
      dequeue_count: stats.dequeue_count,
      completion_count: stats.completion_count,
      batch_schedule_count: stats.batch_schedule_count,
      avg_schedule_latency_us: stats.avg_schedule_latency_us,
      avg_dequeue_latency_us: stats.avg_dequeue_latency_us,
      min_schedule_latency_us: stats.min_schedule_latency_us,
      max_schedule_latency_us: stats.max_schedule_latency_us,
      min_dequeue_latency_us: stats.min_dequeue_latency_us,
      max_dequeue_latency_us: stats.max_dequeue_latency_us,
      work_steal_attempts: stats.work_steal_attempts,
      work_steal_successes: stats.work_steal_successes,
      work_steal_success_rate: work_steal_success_rate,
      throughput_per_second: throughput,
      uptime_seconds: uptime_seconds
    }
  end

  @doc """
  Collects periodic statistics.
  """
  @spec collect_periodic_stats(t()) :: t()
  @doc """
  Executes collect periodic stats.

    iex> PVM.Scheduler.SchedulerStats.collect_periodic_stats(arg_1)
    result

    iex> PVM.Scheduler.SchedulerStats.collect_periodic_stats(arg_2)
    result

    iex> PVM.Scheduler.SchedulerStats.collect_periodic_stats(arg_3)
    result
  """
  def collect_periodic_stats(stats) do
    # For now, just return unchanged
    # In real implementation, would aggregate and store periodic snapshots
    stats
  end
end
