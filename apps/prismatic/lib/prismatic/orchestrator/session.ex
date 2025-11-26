defmodule Prismatic.Orchestrator.Session do
  @moduledoc """
  Session struct for Orchestrator execution tracking.

  A Session represents the top-level container for a complete orchestration request.
  Each session contains multiple Jobs (IR execution, PVM execution, custom tasks)
  and tracks the overall lifecycle from initialization to completion.

  ## State Machine

  ```
  :initializing → :active → :completed
                        ↓
                   :failed / :cancelled
  ```

  ## Fields

  - `id` - UUID v7 for time-ordered session identification
  - `created_at` - Session creation timestamp
  - `metadata` - Arbitrary session metadata (user_id, request_source, etc.)
  - `context` - Execution context (input data, configuration)
  - `status` - Current session state
  - `seq` - Monotonic sequence number within orchestrator instance
  - `completed_at` - Session completion timestamp (if completed/failed/cancelled)
  - `error` - Error information (if failed)

  ## Examples

      # Create new session
      session = %Session{
        id: UUID.uuid7(),
        created_at: DateTime.utc_now(),
        metadata: %{user_id: "user-123", source: "api"},
        context: %{input: "data"},
        status: :initializing,
        seq: 1
      }

      # Transition to active
      session = Session.transition(session, :active)

      # Complete successfully
      session = Session.complete(session)

      # Mark as failed
      session = Session.fail(session, "execution error")
  """

  @vsn "1.0.0"

  @enforce_keys [:id, :created_at, :metadata, :context, :status, :seq]
  defstruct [
    :id,
    :created_at,
    :metadata,
    :context,
    :status,
    :seq,
    :completed_at,
    :error
  ]

  @type status :: :initializing | :active | :completed | :failed | :cancelled

  @type t :: %__MODULE__{
          id: String.t(),
          created_at: DateTime.t(),
          metadata: map(),
          context: map(),
          status: status(),
          seq: pos_integer(),
          completed_at: DateTime.t() | nil,
          error: String.t() | nil
        }

  @doc """
  Create a new session with the given context and metadata.

  ## Parameters

    * `context` - Execution context map (required)
    * `metadata` - Session metadata map (optional, defaults to %{})

  ## Returns

    New Session struct in :initializing state

  ## Examples

      iex> Session.new(%{input: "data"}, %{user_id: "user-123"})
      %Session{status: :initializing, ...}
  """
  @spec new(map(), map(), pos_integer()) :: t()
  def new(context, metadata \\ %{}, seq) when is_map(context) and is_map(metadata) do
    %__MODULE__{
      id: UUID.uuid7(),
      created_at: DateTime.utc_now(),
      metadata: metadata,
      context: context,
      status: :initializing,
      seq: seq
    }
  end

  @doc """
  Transition session to a new status.

  Validates state machine transitions:
  - :initializing → :active
  - :active → :completed | :failed | :cancelled

  ## Parameters

    * `session` - Current session
    * `new_status` - Target status

  ## Returns

    * `{:ok, session}` - Valid transition
    * `{:error, reason}` - Invalid transition

  ## Examples

      iex> Session.transition(session, :active)
      {:ok, %Session{status: :active}}

      iex> Session.transition(session, :completed)
      {:error, :invalid_transition}
  """
  @spec transition(t(), status()) :: {:ok, t()} | {:error, atom()}
  def transition(%__MODULE__{} = session, new_status) do
    if valid_transition?(session.status, new_status) do
      updated_session = %{session | status: new_status}

      # Set completed_at for terminal states
      updated_session =
        if new_status in [:completed, :failed, :cancelled] do
          %{updated_session | completed_at: DateTime.utc_now()}
        else
          updated_session
        end

      {:ok, updated_session}
    else
      {:error, :invalid_transition}
    end
  end

  @doc """
  Complete the session successfully.

  Transitions session to :completed and sets completed_at timestamp.

  ## Parameters

    * `session` - Current session

  ## Returns

    Updated session in :completed state

  ## Examples

      iex> Session.complete(session)
      %Session{status: :completed, completed_at: ~U[...]}
  """
  @spec complete(t()) :: t()
  def complete(%__MODULE__{} = session) do
    {:ok, completed_session} = transition(session, :completed)
    completed_session
  end

  @doc """
  Mark session as failed with error message.

  Transitions session to :failed, sets completed_at and error fields.

  ## Parameters

    * `session` - Current session
    * `error` - Error message or description

  ## Returns

    Updated session in :failed state

  ## Examples

      iex> Session.fail(session, "execution error")
      %Session{status: :failed, error: "execution error"}
  """
  @spec fail(t(), String.t()) :: t()
  def fail(%__MODULE__{} = session, error) when is_binary(error) do
    {:ok, failed_session} = transition(session, :failed)
    %{failed_session | error: error}
  end

  @doc """
  Cancel the session.

  Transitions session to :cancelled and sets completed_at timestamp.

  ## Parameters

    * `session` - Current session

  ## Returns

    Updated session in :cancelled state

  ## Examples

      iex> Session.cancel(session)
      %Session{status: :cancelled, completed_at: ~U[...]}
  """
  @spec cancel(t()) :: t()
  def cancel(%__MODULE__{} = session) do
    {:ok, cancelled_session} = transition(session, :cancelled)
    cancelled_session
  end

  # Private Functions

  @spec valid_transition?(status(), status()) :: boolean()
  defp valid_transition?(:initializing, :active), do: true
  defp valid_transition?(:active, :completed), do: true
  defp valid_transition?(:active, :failed), do: true
  defp valid_transition?(:active, :cancelled), do: true
  defp valid_transition?(_, _), do: false
end
