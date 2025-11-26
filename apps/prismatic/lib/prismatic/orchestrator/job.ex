defmodule Prismatic.Orchestrator.Job do
  @moduledoc """
  Job structure for orchestrator execution pipeline.

  Represents individual units of work within a Session that produce Artifacts.
  Jobs are scheduled based on dependencies and executed by appropriate executors.

  ## Job Types

  - `:ir_analysis` - IR Engine analysis job
  - `:pvm_workflow` - PVM workflow execution job
  - `:hybrid_execution` - Combined IR + PVM execution
  - `:blackboard_operation` - Blackboard coordination job
  - `:knowledge_saver` - Knowledge persistence job

  ## Job States

  - `:pending` - Created but not yet started
  - `:running` - Currently executing
  - `:completed` - Successfully finished
  - `:failed` - Execution failed
  - `:cancelled` - Cancelled before completion

  ## Structure

      %Job{
        id: "job-abc123",
        session_id: "sess-xyz789",
        seq: 1,                   # Job sequence number for ordering
        type: :ir_analysis,
        status: :pending,
        payload: %{...},          # Job-specific execution data
        dependencies: [],         # List of job IDs this job depends on
        priority: :normal,        # :low | :normal | :high | :urgent
        metadata: %{...},         # Additional context
        created_at: ~U[...],
        started_at: nil,
        completed_at: nil,
        duration_ms: nil,
        result: nil,              # Execution result (set when completed)
        error: nil                # Error details (set when failed)
      }

  ## Usage

      # Create new job
      job = Job.new(session_id, :ir_analysis, payload, opts)

      # Update job status
      {:ok, updated_job} = Job.update_status(job, :running)

      # Complete job with result
      {:ok, completed_job} = Job.complete(job, result)

      # Fail job with error
      {:ok, failed_job} = Job.fail(job, error)
  """

  @enforce_keys [:id, :session_id, :seq, :type, :status, :payload, :created_at]
  defstruct [
    # Core identification
    :id,
    :session_id,
    :seq,
    :type,
    :status,

    # Execution data
    :payload,
    :dependencies,
    :priority,
    :metadata,

    # Lifecycle timestamps
    :created_at,
    :started_at,
    :completed_at,
    :duration_ms,

    # Results
    :result,
    :error
  ]

  @type job_type ::
          :ir_analysis
          | :pvm_workflow
          | :hybrid_execution
          | :blackboard_operation
          | :knowledge_saver
  @type job_status :: :pending | :running | :completed | :failed | :cancelled
  @type priority :: :low | :normal | :high | :urgent

  @type t :: %__MODULE__{
          id: String.t(),
          session_id: String.t(),
          seq: non_neg_integer(),
          type: job_type(),
          status: job_status(),
          payload: map(),
          dependencies: [String.t()],
          priority: priority(),
          metadata: map(),
          created_at: DateTime.t(),
          started_at: DateTime.t() | nil,
          completed_at: DateTime.t() | nil,
          duration_ms: non_neg_integer() | nil,
          result: term() | nil,
          error: term() | nil
        }

  alias Prismatic.Orchestrator.DeterministicUUID

  @doc """
  Create a new job with deterministic ID generation.

  ## Parameters

  - `session_id` - Parent session ID
  - `sequence` - Job sequence number for deterministic ordering
  - `type` - Job type (see job_type())
  - `payload` - Job execution data
  - `opts` - Optional parameters

  ## Options

  - `:dependencies` - List of job IDs this job depends on (default: [])
  - `:priority` - Job priority (default: :normal)
  - `:metadata` - Additional context (default: %{})

  ## Examples

      iex> job = Job.new("sess-123", 1, :ir_analysis, %{target: "example.com"})
      iex> job.status
      :pending
      iex> job.session_id
      "sess-123"
      iex> job.seq
      1
      iex> job.type
      :ir_analysis
      iex> job.priority
      :normal
      iex> job.dependencies
      []
      iex> is_binary(job.id)
      true

      iex> job = Job.new("sess-123", 2, :pvm_workflow, %{workflow: "test"}, dependencies: ["job-456"])
      iex> job.dependencies
      ["job-456"]
      iex> job.seq
      2

      iex> job = Job.new("sess-123", 3, :hybrid_execution, %{}, priority: :high)
      iex> job.priority
      :high
      iex> job.type
      :hybrid_execution
  """
  @spec new(String.t(), non_neg_integer(), job_type(), map(), keyword()) :: t()
  def new(session_id, sequence, type, payload, opts \\ [])
      when is_binary(session_id) and is_integer(sequence) and is_atom(type) and is_map(payload) do
    dependencies = Keyword.get(opts, :dependencies, [])
    priority = Keyword.get(opts, :priority, :normal)
    metadata = Keyword.get(opts, :metadata, %{})

    timestamp = DateTime.utc_now() |> DateTime.truncate(:second)

    # Generate deterministic job ID with sequence for ordering
    job_id = DeterministicUUID.job_uuid(session_id, sequence, %{type: type}, timestamp)

    %__MODULE__{
      id: job_id,
      session_id: session_id,
      seq: sequence,
      type: type,
      status: :pending,
      payload: payload,
      dependencies: dependencies,
      priority: priority,
      metadata: metadata,
      created_at: timestamp
    }
  end

  @doc """
  Update job status with automatic timestamp tracking.

  ## Parameters

  - `job` - Job struct to update
  - `new_status` - New status value

  ## Returns

  `{:ok, updated_job}` with appropriate timestamps set based on status.

  ## Examples

      iex> job = Job.new("sess-123", 1, :ir_analysis, %{})
      iex> {:ok, running} = Job.update_status(job, :running)
      iex> running.status
      :running
      iex> is_struct(running.started_at, DateTime)
      true
      iex> running.completed_at
      nil

      iex> job = Job.new("sess-123", 1, :ir_analysis, %{})
      iex> {:ok, started} = Job.update_status(job, :running)
      iex> :timer.sleep(10)
      iex> {:ok, completed} = Job.update_status(started, :completed)
      iex> completed.status
      :completed
      iex> is_struct(completed.completed_at, DateTime)
      true
      iex> is_integer(completed.duration_ms) and completed.duration_ms >= 0
      true
  """
  @spec update_status(t(), job_status()) :: {:ok, t()}
  def update_status(%__MODULE__{} = job, new_status) when is_atom(new_status) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    updated_job =
      case new_status do
        :running ->
          %{job | status: new_status, started_at: now}

        :completed ->
          duration_ms = calculate_duration_ms(job.started_at, now)
          %{job | status: new_status, completed_at: now, duration_ms: duration_ms}

        :failed ->
          duration_ms = calculate_duration_ms(job.started_at, now)
          %{job | status: new_status, completed_at: now, duration_ms: duration_ms}

        :cancelled ->
          duration_ms = calculate_duration_ms(job.started_at, now)
          %{job | status: new_status, completed_at: now, duration_ms: duration_ms}

        _other ->
          %{job | status: new_status}
      end

    {:ok, updated_job}
  end

  @doc """
  Complete job with execution result.

  Sets status to `:completed`, captures result, and updates timestamps.

  ## Parameters

  - `job` - Job struct to complete
  - `result` - Execution result data

  ## Examples

      iex> job = Job.new("sess-123", 1, :ir_analysis, %{})
      iex> {:ok, running} = Job.update_status(job, :running)
      iex> result = %{analysis: "threat detected", confidence: 0.87}
      iex> {:ok, completed} = Job.complete(running, result)
      iex> completed.status
      :completed
      iex> completed.result
      %{analysis: "threat detected", confidence: 0.87}
      iex> is_struct(completed.completed_at, DateTime)
      true
      iex> completed.error
      nil
  """
  @spec complete(t(), term()) :: {:ok, t()}
  def complete(%__MODULE__{} = job, result) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)
    duration_ms = calculate_duration_ms(job.started_at, now)

    completed_job = %{
      job
      | status: :completed,
        result: result,
        completed_at: now,
        duration_ms: duration_ms,
        # Clear any previous error
        error: nil
    }

    {:ok, completed_job}
  end

  @doc """
  Fail job with error information.

  Sets status to `:failed`, captures error, and updates timestamps.

  ## Parameters

  - `job` - Job struct to fail
  - `error` - Error information

  ## Examples

      iex> job = Job.new("sess-123", 1, :ir_analysis, %{})
      iex> {:ok, running} = Job.update_status(job, :running)
      iex> error = %{reason: :timeout, details: "IR Engine timeout after 30s"}
      iex> {:ok, failed} = Job.fail(running, error)
      iex> failed.status
      :failed
      iex> failed.error
      %{reason: :timeout, details: "IR Engine timeout after 30s"}
      iex> is_struct(failed.completed_at, DateTime)
      true
      iex> failed.result
      nil
  """
  @spec fail(t(), term()) :: {:ok, t()}
  def fail(%__MODULE__{} = job, error) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)
    duration_ms = calculate_duration_ms(job.started_at, now)

    failed_job = %{
      job
      | status: :failed,
        error: error,
        completed_at: now,
        duration_ms: duration_ms,
        # Clear any previous result
        result: nil
    }

    {:ok, failed_job}
  end

  @doc """
  Cancel job before or during execution.

  ## Parameters

  - `job` - Job struct to cancel

  ## Examples

      iex> job = Job.new("sess-123", 1, :ir_analysis, %{})
      iex> {:ok, cancelled} = Job.cancel(job)
      iex> cancelled.status
      :cancelled
      iex> is_struct(cancelled.completed_at, DateTime)
      true
  """
  @spec cancel(t()) :: {:ok, t()}
  def cancel(%__MODULE__{} = job) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)
    duration_ms = calculate_duration_ms(job.started_at, now)

    cancelled_job = %{job | status: :cancelled, completed_at: now, duration_ms: duration_ms}

    {:ok, cancelled_job}
  end

  @doc """
  Check if job is ready to execute (all dependencies completed).

  ## Parameters

  - `job` - Job to check
  - `completed_job_ids` - List of completed job IDs

  ## Returns

  `true` if job can execute, `false` if dependencies pending.

  ## Examples

      iex> job_no_deps = Job.new("sess-123", 1, :ir_analysis, %{})
      iex> Job.ready_to_execute?(job_no_deps, [])
      true

      iex> job_with_deps = Job.new("sess-123", 2, :pvm_workflow, %{}, dependencies: ["job-1"])
      iex> Job.ready_to_execute?(job_with_deps, ["job-1"])
      true

      iex> job_with_deps = Job.new("sess-123", 2, :pvm_workflow, %{}, dependencies: ["job-1"])
      iex> Job.ready_to_execute?(job_with_deps, [])
      false

      iex> job_multiple_deps = Job.new("sess-123", 3, :hybrid_execution, %{}, dependencies: ["job-1", "job-2"])
      iex> Job.ready_to_execute?(job_multiple_deps, ["job-1"])
      false
      iex> Job.ready_to_execute?(job_multiple_deps, ["job-1", "job-2"])
      true
  """
  @spec ready_to_execute?(t(), [String.t()]) :: boolean()
  def ready_to_execute?(%__MODULE__{dependencies: []}, _completed_job_ids), do: true

  def ready_to_execute?(%__MODULE__{dependencies: deps}, completed_job_ids) when is_list(deps) do
    Enum.all?(deps, fn dep_id -> dep_id in completed_job_ids end)
  end

  @doc """
  Get job execution summary for reporting.

  ## Examples

      iex> job = Job.new("sess-123", 1, :ir_analysis, %{target: "example.com"})
      iex> summary = Job.summary(job)
      iex> is_binary(summary.id)
      true
      iex> summary.session_id
      "sess-123"
      iex> summary.type
      :ir_analysis
      iex> summary.status
      :pending
      iex> summary.priority
      :normal
      iex> summary.dependencies_count
      0
      iex> summary.has_result
      false
      iex> summary.has_error
      false
  """
  @spec summary(t()) :: map()
  def summary(%__MODULE__{} = job) do
    %{
      id: job.id,
      session_id: job.session_id,
      type: job.type,
      status: job.status,
      priority: job.priority,
      dependencies_count: length(job.dependencies || []),
      created_at: job.created_at,
      started_at: job.started_at,
      completed_at: job.completed_at,
      duration_ms: job.duration_ms,
      has_result: !is_nil(job.result),
      has_error: !is_nil(job.error)
    }
  end

  @doc """
  Validate job struct integrity.

  Checks required fields, status consistency, and timestamp ordering.

  ## Returns

  `:ok` if valid, `{:error, reason}` if invalid.
  """
  @spec validate(t()) :: :ok | {:error, term()}
  def validate(%__MODULE__{} = job) do
    with :ok <- validate_required_fields(job),
         :ok <- validate_status_consistency(job),
         :ok <- validate_timestamps(job) do
      :ok
    end
  end

  # === Private Helpers ===

  @spec calculate_duration_ms(DateTime.t() | nil, DateTime.t()) :: non_neg_integer() | nil
  defp calculate_duration_ms(nil, _end_time), do: nil

  defp calculate_duration_ms(start_time, end_time)
       when is_struct(start_time, DateTime) and is_struct(end_time, DateTime) do
    DateTime.diff(end_time, start_time, :millisecond)
  end

  @spec validate_required_fields(t()) :: :ok | {:error, :missing_required_fields}
  defp validate_required_fields(%__MODULE__{
         id: id,
         session_id: session_id,
         type: type,
         status: status
       })
       when is_binary(id) and is_binary(session_id) and is_atom(type) and is_atom(status) do
    :ok
  end

  defp validate_required_fields(_job), do: {:error, :missing_required_fields}

  @spec validate_status_consistency(t()) ::
          :ok | {:error, :completed_job_missing_result | :failed_job_missing_error}
  defp validate_status_consistency(%__MODULE__{status: :completed, result: nil}),
    do: {:error, :completed_job_missing_result}

  defp validate_status_consistency(%__MODULE__{status: :failed, error: nil}),
    do: {:error, :failed_job_missing_error}

  defp validate_status_consistency(_job), do: :ok

  @spec validate_timestamps(t()) ::
          :ok | {:error, :completed_without_started | :invalid_timestamp_order}
  defp validate_timestamps(%__MODULE__{started_at: nil, completed_at: %DateTime{}}),
    do: {:error, :completed_without_started}

  defp validate_timestamps(%__MODULE__{started_at: started, completed_at: completed})
       when not is_nil(started) and not is_nil(completed) do
    if DateTime.compare(started, completed) == :lt do
      :ok
    else
      {:error, :invalid_timestamp_order}
    end
  end

  defp validate_timestamps(_job), do: :ok
end
