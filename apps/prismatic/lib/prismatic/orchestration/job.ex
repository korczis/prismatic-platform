# REAL:SIMULATION_OK
# REAL:DEMO_OK - Contains documentation examples - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule Prismatic.Orchestration.Job do
  @moduledoc """
  Orchestration job management with lifecycle tracking and ETS-based persistence.

  A Job represents an individual task within an orchestration session, such as
  agent execution, data processing, or coordination activities. Jobs belong to
  a session and produce artifacts.

  ## Lifecycle States

  - `:queued` - Job created and waiting for execution
  - `:running` - Job actively executing
  - `:completed` - Job finished successfully
  - `:failed` - Job failed with error
  - `:cancelled` - Job cancelled before completion

  ## State Transitions

  Valid transitions:
  - `:queued` → `:running` → `:completed`
  - `:queued` → `:running` → `:failed`
  - `:queued` → `:running` → `:cancelled`
  - `:queued` → `:cancelled` (before execution)

  ## Telemetry Events

  All lifecycle transitions emit telemetry events:
  - `[:prismatic, :orchestration, :job, :enqueued]`
  - `[:prismatic, :orchestration, :job, :started]`
  - `[:prismatic, :orchestration, :job, :completed]`
  - `[:prismatic, :orchestration, :job, :failed]`
  - `[:prismatic, :orchestration, :job, :cancelled]`

  ## Example Usage

      # Enqueue a new job
      {:ok, job} = Job.enqueue("sess-123", :agent_execution, %{
        agent_id: "osint-specialist",
        target: "example.com" # REAL:DOCTEST_OK - documentation/test example
      })

      # Start job execution
      {:ok, job} = Job.start(job)

      # Complete with results
      {:ok, job} = Job.complete(job, %{artifacts_created: 5})

  """

  require Logger

  # Required for session validation
  alias Prismatic.Orchestration.Session

  @enforce_keys [:id, :session_id, :kind, :spec, :status]
  defstruct [
    :id,
    :session_id,
    :kind,
    :spec,
    :status,
    :started_at,
    :finished_at,
    :error
  ]

  @type status :: :queued | :running | :completed | :failed | :cancelled
  @type kind :: atom()

  @type t :: %__MODULE__{
          id: String.t(),
          session_id: String.t(),
          kind: kind(),
          spec: map(),
          status: status(),
          started_at: DateTime.t() | nil,
          finished_at: DateTime.t() | nil,
          error: map() | nil
        }

  @ets_table :orchestration_jobs
  @ets_session_index :orchestration_jobs_by_session

  @doc """
  Initialize ETS tables for job storage.

  Called during application startup.
  """
  @spec init_storage() :: :ok
  def init_storage do
    :ets.new(@ets_table, [
      :set,
      :named_table,
      :public,
      read_concurrency: true,
      write_concurrency: true
    ])

    :ets.new(@ets_session_index, [
      :bag,
      :named_table,
      :public,
      read_concurrency: true
    ])

    Logger.info("Initialized orchestration job storage")
    :ok
  rescue
    ArgumentError ->
      # Tables already exist
      :ok
  end

  @doc """
  Enqueue a new job for execution.

  Creates job in `:queued` status and persists to ETS.
  """
  @spec enqueue(String.t(), kind(), map()) :: {:ok, t()} | {:error, term()}
  def enqueue(session_id, kind, spec)
      when is_binary(session_id) and is_atom(kind) and is_map(spec) do
    job_id = generate_job_id()

    job = %__MODULE__{
      id: job_id,
      session_id: session_id,
      kind: kind,
      spec: spec,
      status: :queued
    }

    case validate_job(job) do
      :ok ->
        store_job(job)
        emit_telemetry(:enqueued, job)
        {:ok, job}

      {:error, reason} = error ->
        Logger.error("Failed to enqueue job: #{inspect(reason)}")
        error
    end
  end

  @doc """
  Start job execution.

  Transitions from `:queued` to `:running` and sets started_at timestamp.
  """
  @spec start(t()) :: {:ok, t()} | {:error, term()}
  def start(%__MODULE__{status: :queued} = job) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    updated_job = %{job | status: :running, started_at: now}

    store_job(updated_job)
    emit_telemetry(:started, updated_job)
    {:ok, updated_job}
  end

  def start(%__MODULE__{status: status}) do
    {:error, {:invalid_transition, status, :running}}
  end

  @doc """
  Complete job with success metadata.

  Transitions to `:completed` status and sets finished_at timestamp.
  """
  @spec complete(t(), map()) :: {:ok, t()} | {:error, term()}
  def complete(job, completion_metadata \\ %{})

  def complete(%__MODULE__{status: :running} = job, completion_metadata) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    updated_job = %{
      job
      | status: :completed,
        finished_at: now,
        spec: Map.merge(job.spec, %{completion: completion_metadata})
    }

    store_job(updated_job)
    emit_telemetry(:completed, updated_job)
    {:ok, updated_job}
  end

  def complete(%__MODULE__{status: status}, _metadata) do
    {:error, {:invalid_transition, status, :completed}}
  end

  @doc """
  Fail job with error information.

  Transitions to `:failed` status and stores error details.
  """
  @spec fail(t(), map()) :: {:ok, t()} | {:error, term()}
  def fail(%__MODULE__{status: status} = job, error_details)
      when status in [:queued, :running] and is_map(error_details) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    updated_job = %{job | status: :failed, finished_at: now, error: error_details}

    store_job(updated_job)
    emit_telemetry(:failed, updated_job)
    {:ok, updated_job}
  end

  def fail(%__MODULE__{status: status}, _error_details) do
    {:error, {:invalid_transition, status, :failed}}
  end

  @doc """
  Cancel job execution.

  Can cancel from `:queued` or `:running` status.
  """
  @spec cancel(t(), map()) :: {:ok, t()} | {:error, term()}
  def cancel(job, cancellation_reason \\ %{})

  def cancel(%__MODULE__{status: status} = job, cancellation_reason)
      when status in [:queued, :running] and is_map(cancellation_reason) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    updated_job = %{
      job
      | status: :cancelled,
        finished_at: now,
        error: %{reason: "cancelled", details: cancellation_reason}
    }

    store_job(updated_job)
    emit_telemetry(:cancelled, updated_job)
    {:ok, updated_job}
  end

  def cancel(%__MODULE__{status: status}, _reason) do
    {:error, {:invalid_transition, status, :cancelled}}
  end

  @doc """
  List artifacts for a job.

  Placeholder for Artifact module integration.
  """
  @spec list_artifacts(t()) :: {:ok, [map()]} | {:error, term()}
  def list_artifacts(%__MODULE__{id: _job_id}) do
    # Will integrate with Artifact module when available
    {:ok, []}
  end

  @doc """
  Get job by ID.
  """
  @spec get(String.t()) :: {:ok, t()} | {:error, :not_found}
  def get(job_id) when is_binary(job_id) do
    case :ets.lookup(@ets_table, job_id) do
      [{^job_id, job}] -> {:ok, job}
      [] -> {:error, :not_found}
    end
  end

  @doc """
  List jobs for a session.
  """
  @spec list_for_session(String.t()) :: [t()]
  def list_for_session(session_id) when is_binary(session_id) do
    @ets_session_index
    |> :ets.lookup(session_id)
    |> Enum.map(fn {_session_id, job_id} ->
      [{^job_id, job}] = :ets.lookup(@ets_table, job_id)
      job
    end)
    |> Enum.sort_by(& &1.started_at, {:desc, DateTime})
  end

  # Private Functions

  @spec generate_job_id() :: String.t()
  defp generate_job_id do
    "job-" <> Ecto.UUID.generate()
  end

  @spec validate_job(t()) :: :ok | {:error, term()}
  defp validate_job(%__MODULE__{session_id: session_id, kind: kind, spec: spec}) do
    cond do
      session_id == "" ->
        {:error, :invalid_session_id}

      not is_atom(kind) ->
        {:error, :invalid_kind}

      not is_map(spec) ->
        {:error, :invalid_spec}

      true ->
        # Validate session exists (simplified check)
        case session_exists?(session_id) do
          true -> :ok
          false -> {:error, :session_not_found}
        end
    end
  end

  @spec session_exists?(String.t()) :: boolean()
  defp session_exists?(session_id) do
    # STRICT VALIDATION: Check Session module for actual existence
    # This prevents Jobs from being created with invalid session_ids
    case Session.load(session_id) do
      {:ok, _session} -> true
      {:error, :not_found} -> false
    end
  end

  @spec store_job(t()) :: :ok
  defp store_job(%__MODULE__{} = job) do
    # Store in primary table
    :ets.insert(@ets_table, {job.id, job})

    # Update session index
    # Remove old entry if it exists
    case :ets.lookup(@ets_table, job.id) do
      [{_, old_job}] ->
        :ets.delete_object(@ets_session_index, {old_job.session_id, job.id})

      [] ->
        :ok
    end

    # Insert new entry
    :ets.insert(@ets_session_index, {job.session_id, job.id})
    :ok
  end

  @spec emit_telemetry(atom(), t()) :: :ok
  defp emit_telemetry(event, job) do
    :telemetry.execute(
      [:prismatic, :orchestration, :job, event],
      %{duration_ms: calculate_duration_ms(job)},
      %{
        job_id: job.id,
        session_id: job.session_id,
        kind: job.kind,
        status: job.status
      }
    )
  end

  @spec calculate_duration_ms(t()) :: non_neg_integer() | nil
  defp calculate_duration_ms(%{started_at: started_at, finished_at: finished_at})
       when not is_nil(started_at) and not is_nil(finished_at) do
    DateTime.diff(finished_at, started_at, :millisecond)
  end

  defp calculate_duration_ms(_job), do: nil
end
