defmodule Prismatic.Orchestrator.Session do
  @moduledoc """
  Canonical Session structure for deterministic orchestration.

  The Session is the root entity for all orchestration operations, providing
  deterministic execution context with complete audit trail.

  ## Required Fields (Canonical)

  - `id` - Deterministic UUID based on request content
  - `created_at` - Truncated DateTime for determinism
  - `metadata` - Request metadata and configuration
  - `context` - Execution context and parameters

  ## Deterministic Properties

  - All timestamps truncated to seconds for replay consistency
  - UUID generation is content-based for identical inputs
  - Status transitions are strictly monotonic
  - All fields are immutable after creation except status/completion

  ## Usage

      # Create new session
      session = Session.new(request, metadata, context)

      # Update status
      session = Session.update_status(session, :running)

      # Complete session
      session = Session.complete(session)

  """

  @enforce_keys [:id, :created_at, :metadata, :context]
  defstruct [
    # Required canonical fields
    # Deterministic UUID based on request content
    :id,
    # Truncated DateTime for determinism
    :created_at,
    # Request metadata (type, priority, etc.)
    :metadata,
    # Execution context (user, session params, etc.)
    :context,

    # Investigation context (optional)
    # Investigation case ID if present
    :case_id,
    # Investigation-specific context
    :investigation_context,

    # Status and lifecycle
    # :pending | :running | :completed | :failed | :cancelled
    status: :pending,
    # DateTime when session completed
    completed_at: nil,
    # Error details if failed
    error: nil,

    # Execution tracking
    # Total jobs created
    job_count: 0,
    # Total artifacts created
    artifact_count: 0,
    # Monotonic sequence counter
    sequence: 0
  ]

  @type session_status :: :pending | :running | :completed | :failed | :cancelled

  @type investigation_context :: %{
          required(:run_id) => binary() | nil,
          optional(:run_type) => atom(),
          optional(:depth) => atom()
        }

  @type t :: %__MODULE__{
          id: String.t(),
          created_at: DateTime.t(),
          metadata: map(),
          context: map(),
          case_id: binary() | nil,
          investigation_context: investigation_context() | nil,
          status: session_status(),
          completed_at: DateTime.t() | nil,
          error: term() | nil,
          job_count: non_neg_integer(),
          artifact_count: non_neg_integer(),
          sequence: non_neg_integer()
        }

  alias Prismatic.Orchestrator.DeterministicUUID

  @doc """
  Create new session with deterministic properties.

  ## Parameters

  - `request` - Original orchestration request
  - `metadata` - Request metadata
  - `context` - Execution context

  ## Returns

  New session struct with deterministic ID and truncated timestamp.

  ## Examples

      request = %{type: "ir_analysis", payload: %{...}}
      metadata = %{priority: :high, user: "analyst"}
      context = %{session_params: %{...}}

      session = Session.new(request, metadata, context)
      # => %Session{id: "session-550e8400...", status: :pending, ...}

  """
  @spec new(map(), map(), map()) :: t()
  def new(request, metadata, context)
      when is_map(request) and is_map(metadata) and is_map(context) do
    # Truncate timestamp to seconds for determinism
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    # Generate deterministic session ID based on request content and timestamp
    session_id = DeterministicUUID.session_uuid(request, now)

    %__MODULE__{
      id: session_id,
      created_at: now,
      metadata: metadata,
      context: context,
      status: :pending,
      sequence: 0
    }
  end

  @doc """
  Update session status with automatic timestamp tracking.

  ## Parameters

  - `session` - Session to update
  - `new_status` - New status value

  ## Returns

  Updated session with new status and completion timestamp if applicable.

  """
  @spec update_status(t(), session_status()) :: t()
  def update_status(%__MODULE__{} = session, new_status) when is_atom(new_status) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    case new_status do
      status when status in [:completed, :failed, :cancelled] ->
        %{session | status: new_status, completed_at: now}

      _ ->
        %{session | status: new_status}
    end
  end

  @doc """
  Complete session successfully.

  Sets status to :completed and completion timestamp.
  """
  @spec complete(t()) :: t()
  def complete(%__MODULE__{} = session) do
    update_status(session, :completed)
  end

  @doc """
  Fail session with error information.

  Sets status to :failed, completion timestamp, and error details.
  """
  @spec fail(t(), term()) :: t()
  def fail(%__MODULE__{} = session, error) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    %{session | status: :failed, completed_at: now, error: error}
  end

  @doc """
  Cancel session execution.

  Sets status to :cancelled and completion timestamp.
  """
  @spec cancel(t()) :: t()
  def cancel(%__MODULE__{} = session) do
    update_status(session, :cancelled)
  end

  @doc """
  Increment job counter and sequence number.

  Used when creating new jobs to maintain accurate counts.
  """
  @spec increment_job_count(t()) :: t()
  def increment_job_count(%__MODULE__{} = session) do
    %{session | job_count: session.job_count + 1, sequence: session.sequence + 1}
  end

  @doc """
  Increment artifact counter and sequence number.

  Used when creating new artifacts to maintain accurate counts.
  """
  @spec increment_artifact_count(t()) :: t()
  def increment_artifact_count(%__MODULE__{} = session) do
    %{session | artifact_count: session.artifact_count + 1, sequence: session.sequence + 1}
  end

  @doc """
  Get session summary for logging and debugging.
  """
  @spec summary(t()) :: map()
  def summary(%__MODULE__{} = session) do
    %{
      id: session.id,
      status: session.status,
      job_count: session.job_count,
      artifact_count: session.artifact_count,
      sequence: session.sequence,
      created_at: session.created_at,
      completed_at: session.completed_at,
      duration_ms: calculate_duration_ms(session)
    }
  end

  @doc """
  Validate session structure and state consistency.
  """
  @spec validate(t()) :: :ok | {:error, term()}
  def validate(%__MODULE__{} = session) do
    with :ok <- validate_required_fields(session),
         :ok <- validate_status_consistency(session),
         :ok <- validate_timestamps(session) do
      :ok
    end
  end

  # === Private Functions ===

  defp calculate_duration_ms(%{completed_at: nil}), do: nil

  defp calculate_duration_ms(%{created_at: created, completed_at: completed}) do
    DateTime.diff(completed, created, :millisecond)
  end

  defp validate_required_fields(%{id: id, created_at: created, metadata: meta, context: ctx})
       when is_binary(id) and is_struct(created, DateTime) and is_map(meta) and is_map(ctx) do
    :ok
  end

  defp validate_required_fields(_), do: {:error, :missing_required_fields}

  defp validate_status_consistency(%{status: :completed, completed_at: nil}),
    do: {:error, :completed_without_timestamp}

  defp validate_status_consistency(%{status: :failed, error: nil}),
    do: {:error, :failed_without_error}

  defp validate_status_consistency(_), do: :ok

  defp validate_timestamps(%{created_at: _created, completed_at: nil}), do: :ok

  defp validate_timestamps(%{created_at: created, completed_at: completed}) do
    if DateTime.compare(created, completed) == :lt do
      :ok
    else
      {:error, :invalid_timestamp_order}
    end
  end
end
