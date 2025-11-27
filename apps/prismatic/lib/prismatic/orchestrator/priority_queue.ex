defmodule Prismatic.Orchestrator.PriorityQueue do
  @moduledoc """
  Heap-based priority queue for efficient job scheduling with O(log n) operations.

  Implements a min-heap where jobs with higher priority (lower priority value)
  are dequeued first. Priority order: `:urgent` < `:high` < `:normal` < `:low`

  ## Features

  - **O(log n) insert** - Efficient job enqueueing
  - **O(log n) extract_min** - Get highest priority job
  - **O(1) peek** - View highest priority job without removing
  - **O(n) contains?** - Check if job exists
  - **Priority levels** - :urgent (0), :high (1), :normal (2), :low (3)

  ## Architecture

  Uses Erlang's `:gb_trees` for efficient heap operations with tuple-based priorities.

  ## Usage

      # Create new priority queue
      queue = PriorityQueue.new()

      # Insert jobs
      queue = PriorityQueue.insert(queue, job1)
      queue = PriorityQueue.insert(queue, job2)

      # Peek at highest priority job
      {:ok, job} = PriorityQueue.peek(queue)

      # Extract highest priority job
      {{:ok, job}, queue} = PriorityQueue.extract(queue)

      # Get queue size
      3 = PriorityQueue.size(queue)
  """

  alias Prismatic.Orchestrator.Job

  @type priority_level :: :urgent | :high | :normal | :low
  @type t :: :gb_trees.tree()

  @priority_values %{
    urgent: 0,
    high: 1,
    normal: 2,
    low: 3
  }

  @doc """
  Create a new empty priority queue.

  ## Examples

      iex> queue = PriorityQueue.new()
      iex> PriorityQueue.empty?(queue)
      true
  """
  @spec new() :: t()
  def new do
    :gb_trees.empty()
  end

  @doc """
  Insert a job into the priority queue.

  Priority order (highest to lowest): :urgent, :high, :normal, :low
  Within same priority, FIFO order is maintained using created_at timestamp.

  ## Parameters

  - `queue` - Priority queue
  - `job` - Job struct to insert

  ## Returns

  Updated priority queue.

  ## Examples

      iex> queue = PriorityQueue.new()
      iex> job = Job.new("sess-123", 1, :ir_analysis, %{}, priority: :high)
      iex> queue = PriorityQueue.insert(queue, job)
      iex> PriorityQueue.size(queue)
      1
  """
  @spec insert(t(), Job.t()) :: t()
  def insert(queue, %Job{} = job) do
    priority_value = get_priority_value(job.priority)
    # Use tuple {priority, timestamp, job_id} as key for FIFO within same priority
    timestamp_us = DateTime.to_unix(job.created_at, :microsecond)
    key = {priority_value, timestamp_us, job.id}

    :gb_trees.insert(key, job, queue)
  end

  @doc """
  Extract (remove and return) the highest priority job.

  ## Parameters

  - `queue` - Priority queue

  ## Returns

  `{{:ok, job}, updated_queue}` if queue not empty, `{{:error, :empty}, queue}` if empty.

  ## Examples

      iex> queue = PriorityQueue.new()
      iex> job = Job.new("sess-123", 1, :ir_analysis, %{}, priority: :urgent)
      iex> queue = PriorityQueue.insert(queue, job)
      iex> {{:ok, extracted_job}, queue} = PriorityQueue.extract(queue)
      iex> extracted_job.id == job.id
      true
      iex> PriorityQueue.empty?(queue)
      true
  """
  @spec extract(t()) :: {{:ok, Job.t()} | {:error, :empty}, t()}
  def extract(queue) do
    if :gb_trees.is_empty(queue) do
      {{:error, :empty}, queue}
    else
      {_key, job, updated_queue} = :gb_trees.take_smallest(queue)
      {{:ok, job}, updated_queue}
    end
  end

  @doc """
  Peek at the highest priority job without removing it.

  ## Parameters

  - `queue` - Priority queue

  ## Returns

  `{:ok, job}` if queue not empty, `{:error, :empty}` if empty.

  ## Examples

      iex> queue = PriorityQueue.new()
      iex> job = Job.new("sess-123", 1, :ir_analysis, %{}, priority: :high)
      iex> queue = PriorityQueue.insert(queue, job)
      iex> {:ok, peeked_job} = PriorityQueue.peek(queue)
      iex> peeked_job.id == job.id
      true
      iex> PriorityQueue.size(queue)
      1
  """
  @spec peek(t()) :: {:ok, Job.t()} | {:error, :empty}
  def peek(queue) do
    if :gb_trees.is_empty(queue) do
      {:error, :empty}
    else
      {_key, job} = :gb_trees.smallest(queue)
      {:ok, job}
    end
  end

  @doc """
  Check if a job exists in the queue.

  ## Parameters

  - `queue` - Priority queue
  - `job_id` - Job ID to search for

  ## Returns

  `true` if job exists, `false` otherwise.

  ## Examples

      iex> queue = PriorityQueue.new()
      iex> job = Job.new("sess-123", 1, :ir_analysis, %{})
      iex> queue = PriorityQueue.insert(queue, job)
      iex> PriorityQueue.contains?(queue, job.id)
      true
      iex> PriorityQueue.contains?(queue, "nonexistent")
      false
  """
  @spec contains?(t(), String.t()) :: boolean()
  def contains?(queue, job_id) do
    queue
    |> to_list()
    |> Enum.any?(fn job -> job.id == job_id end)
  end

  @doc """
  Get the size of the priority queue.

  ## Parameters

  - `queue` - Priority queue

  ## Returns

  Number of jobs in queue.

  ## Examples

      iex> queue = PriorityQueue.new()
      iex> PriorityQueue.size(queue)
      0
      iex> job = Job.new("sess-123", 1, :ir_analysis, %{})
      iex> queue = PriorityQueue.insert(queue, job)
      iex> PriorityQueue.size(queue)
      1
  """
  @spec size(t()) :: non_neg_integer()
  def size(queue) do
    :gb_trees.size(queue)
  end

  @doc """
  Check if the priority queue is empty.

  ## Parameters

  - `queue` - Priority queue

  ## Returns

  `true` if empty, `false` otherwise.

  ## Examples

      iex> queue = PriorityQueue.new()
      iex> PriorityQueue.empty?(queue)
      true
  """
  @spec empty?(t()) :: boolean()
  def empty?(queue) do
    :gb_trees.is_empty(queue)
  end

  @doc """
  Convert priority queue to list (ordered by priority).

  ## Parameters

  - `queue` - Priority queue

  ## Returns

  List of jobs ordered by priority (highest first).

  ## Examples

      iex> queue = PriorityQueue.new()
      iex> job1 = Job.new("sess-123", 1, :ir_analysis, %{}, priority: :low)
      iex> job2 = Job.new("sess-123", 2, :pvm_workflow, %{}, priority: :urgent)
      iex> queue = queue |> PriorityQueue.insert(job1) |> PriorityQueue.insert(job2)
      iex> [first | _] = PriorityQueue.to_list(queue)
      iex> first.priority
      :urgent
  """
  @spec to_list(t()) :: [Job.t()]
  def to_list(queue) do
    queue
    |> :gb_trees.to_list()
    |> Enum.map(fn {_key, job} -> job end)
  end

  @doc """
  Filter jobs in the queue by predicate function.

  ## Parameters

  - `queue` - Priority queue
  - `predicate` - Function to filter jobs (job -> boolean)

  ## Returns

  New priority queue with only matching jobs.

  ## Examples

      iex> queue = PriorityQueue.new()
      iex> job1 = Job.new("sess-123", 1, :ir_analysis, %{}, priority: :high)
      iex> job2 = Job.new("sess-123", 2, :pvm_workflow, %{}, priority: :low)
      iex> queue = queue |> PriorityQueue.insert(job1) |> PriorityQueue.insert(job2)
      iex> filtered = PriorityQueue.filter(queue, fn job -> job.priority == :high end)
      iex> PriorityQueue.size(filtered)
      1
  """
  @spec filter(t(), (Job.t() -> boolean())) :: t()
  def filter(queue, predicate) when is_function(predicate, 1) do
    queue
    |> to_list()
    |> Enum.filter(predicate)
    |> Enum.reduce(new(), &insert(&2, &1))
  end

  @doc """
  Remove a specific job from the queue by job ID.

  ## Parameters

  - `queue` - Priority queue
  - `job_id` - Job ID to remove

  ## Returns

  `{:ok, updated_queue}` if job found and removed, `{:error, :not_found}` otherwise.

  ## Examples

      iex> queue = PriorityQueue.new()
      iex> job = Job.new("sess-123", 1, :ir_analysis, %{})
      iex> queue = PriorityQueue.insert(queue, job)
      iex> {:ok, updated_queue} = PriorityQueue.remove(queue, job.id)
      iex> PriorityQueue.empty?(updated_queue)
      true
  """
  @spec remove(t(), String.t()) :: {:ok, t()} | {:error, :not_found}
  def remove(queue, job_id) do
    if contains?(queue, job_id) do
      filtered_queue = filter(queue, fn job -> job.id != job_id end)
      {:ok, filtered_queue}
    else
      {:error, :not_found}
    end
  end

  @doc """
  Get statistics about the priority queue.

  ## Parameters

  - `queue` - Priority queue

  ## Returns

  Map with queue statistics.

  ## Examples

      iex> queue = PriorityQueue.new()
      iex> job1 = Job.new("sess-123", 1, :ir_analysis, %{}, priority: :urgent)
      iex> job2 = Job.new("sess-123", 2, :pvm_workflow, %{}, priority: :high)
      iex> queue = queue |> PriorityQueue.insert(job1) |> PriorityQueue.insert(job2)
      iex> stats = PriorityQueue.stats(queue)
      iex> stats.total_jobs
      2
      iex> stats.by_priority.urgent
      1
  """
  @spec stats(t()) :: map()
  def stats(queue) do
    jobs = to_list(queue)

    by_priority =
      jobs
      |> Enum.group_by(& &1.priority)
      |> Map.new(fn {priority, jobs} -> {priority, length(jobs)} end)
      |> Map.put_new(:urgent, 0)
      |> Map.put_new(:high, 0)
      |> Map.put_new(:normal, 0)
      |> Map.put_new(:low, 0)

    by_type =
      jobs
      |> Enum.group_by(& &1.type)
      |> Map.new(fn {type, jobs} -> {type, length(jobs)} end)

    %{
      total_jobs: length(jobs),
      by_priority: by_priority,
      by_type: by_type
    }
  end

  # Private Helpers

  @spec get_priority_value(priority_level()) :: non_neg_integer()
  defp get_priority_value(priority) do
    Map.get(@priority_values, priority, 2)
  end
end
