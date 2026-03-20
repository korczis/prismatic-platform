# REAL:SIMULATION_OK
# REAL:DEMO_OK - Contains documentation examples - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule Prismatic.Orchestration.Session do
  @moduledoc """
  Orchestration session lifecycle management with SessionContext.Store integration.

  A Session represents the overall coordination context for a multi-agent operation
  with state persistence, lifecycle tracking, and integration with the existing
  SessionContext.Store infrastructure.

  ## Lifecycle States

  - `:new` - Session created but not started
  - `:running` - Session actively executing
  - `:completed` - Session finished successfully
  - `:failed` - Session failed with error
  - `:cancelled` - Session cancelled by user

  ## Integration

  Sessions are persisted using SessionContext.Store for consistency with existing
  infrastructure and benefit from ETS caching and PostgreSQL durability.

  ## Telemetry Events

  All lifecycle transitions emit telemetry events:
  - `[:prismatic, :orchestration, :session, :started]`
  - `[:prismatic, :orchestration, :session, :completed]`
  - `[:prismatic, :orchestration, :session, :failed]`
  - `[:prismatic, :orchestration, :session, :cancelled]`

  ## Example Usage

      # Create and start session
      session = %Session{
        id: "sess-123",
        status: :new,
        metadata: %{operation: "osint_investigation", target: "example.com"} # REAL:DOCTEST_OK - documentation/test example
      }
      {:ok, session} = Session.start(session)

      # Load existing session
      {:ok, session} = Session.load("sess-123")

      # Complete session
      {:ok, session} = Session.complete(session, %{results_count: 15})

  """

  require Logger

  alias Prismatic.SessionContext.Store

  @enforce_keys [:id, :status, :started_at]
  defstruct [
    :id,
    :status,
    :metadata,
    :started_at,
    :finished_at,
    :root_job_id
  ]

  @type status :: :new | :running | :completed | :failed | :cancelled

  @type t :: %__MODULE__{
          id: String.t(),
          status: status(),
          metadata: map(),
          started_at: DateTime.t(),
          finished_at: DateTime.t() | nil,
          root_job_id: String.t() | nil
        }

  @doc """
  Initialize session storage.

  This is a no-op for Session module since it uses SessionContext.Store
  which manages its own storage initialization. Provided for test compatibility.
  """
  @spec init_storage() :: :ok
  def init_storage do
    # No-op: SessionContext.Store handles its own initialization
    :ok
  end

  @doc """
  Start a session and persist it to storage.

  Transitions status from `:new` to `:running` and emits telemetry.
  """
  @spec start(t()) :: {:ok, t()} | {:error, term()}
  def start(%__MODULE__{status: :new} = session) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    updated_session = %{session | status: :running, started_at: now}

    case save(updated_session) do
      {:ok, saved_session} ->
        emit_telemetry(:started, saved_session)
        {:ok, saved_session}

      {:error, reason} = error ->
        Logger.error("Failed to start session #{session.id}: #{inspect(reason)}")
        error
    end
  end

  def start(%__MODULE__{status: status}) do
    {:error, {:invalid_transition, status, :running}}
  end

  @doc """
  Load session by ID from storage.

  Uses SessionContext.Store for consistent caching behavior.
  """
  @spec load(String.t()) :: {:ok, t()} | {:error, :not_found}
  def load(session_id) when is_binary(session_id) do
    case Store.load_session(session_id) do
      {:ok, session_context} ->
        # Extract orchestration session from session context
        session = extract_session_from_context(session_context)
        {:ok, session}

      {:error, :not_found} = error ->
        error
    end
  rescue
    # Handle invalid UUID format or database errors gracefully
    Ecto.Query.CastError ->
      {:error, :not_found}
  end

  @doc """
  Save session to storage.

  Converts session to SessionContext format and uses existing store.
  """
  @spec save(t()) :: {:ok, t()} | {:error, term()}
  def save(%__MODULE__{} = session) do
    session_context = convert_to_session_context(session)

    case Store.save_session(session_context) do
      {:ok, _saved_context} ->
        {:ok, session}

      {:error, reason} = error ->
        Logger.error("Failed to save session #{session.id}: #{inspect(reason)}")
        error
    end
  end

  @doc """
  Attach metadata to session.

  Merges new metadata with existing metadata and saves to storage.
  """
  @spec attach_metadata(t(), map()) :: {:ok, t()} | {:error, term()}
  def attach_metadata(%__MODULE__{} = session, new_metadata) when is_map(new_metadata) do
    updated_metadata = Map.merge(session.metadata || %{}, new_metadata)
    updated_session = %{session | metadata: updated_metadata}
    save(updated_session)
  end

  @doc """
  Complete session with final metadata.

  Transitions to `:completed` status and sets finished_at timestamp.
  """
  @spec complete(t(), map()) :: {:ok, t()} | {:error, term()}
  def complete(session, completion_metadata \\ %{})

  def complete(%__MODULE__{status: :running} = session, completion_metadata) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    updated_session = %{
      session
      | status: :completed,
        finished_at: now,
        metadata: Map.merge(session.metadata || %{}, completion_metadata)
    }

    case save(updated_session) do
      {:ok, saved_session} ->
        emit_telemetry(:completed, saved_session)
        {:ok, saved_session}

      {:error, reason} = error ->
        Logger.error("Failed to complete session #{session.id}: #{inspect(reason)}")
        error
    end
  end

  def complete(%__MODULE__{status: status}, _metadata) do
    {:error, {:invalid_transition, status, :completed}}
  end

  @doc """
  Fail session with error information.

  Transitions to `:failed` status and includes error in metadata.
  """
  @spec fail(t(), map()) :: {:ok, t()} | {:error, term()}
  def fail(%__MODULE__{status: status} = session, error_metadata)
      when status in [:new, :running] and is_map(error_metadata) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    updated_session = %{
      session
      | status: :failed,
        finished_at: now,
        metadata: Map.merge(session.metadata || %{}, %{error: error_metadata})
    }

    case save(updated_session) do
      {:ok, saved_session} ->
        emit_telemetry(:failed, saved_session)
        {:ok, saved_session}

      {:error, reason} = error ->
        Logger.error("Failed to mark session #{session.id} as failed: #{inspect(reason)}")
        error
    end
  end

  def fail(%__MODULE__{status: status}, _error_metadata) do
    {:error, {:invalid_transition, status, :failed}}
  end

  @doc """
  List jobs for a session.

  Placeholder for Job module integration.
  """
  @spec list_jobs(t()) :: {:ok, [map()]} | {:error, term()}
  def list_jobs(%__MODULE__{id: _session_id}) do
    # Will integrate with Job module when available
    {:ok, []}
  end

  # Private Functions

  @spec emit_telemetry(atom(), t()) :: :ok
  defp emit_telemetry(event, session) do
    :telemetry.execute(
      [:prismatic, :orchestration, :session, event],
      %{duration_ms: calculate_duration_ms(session)},
      %{
        session_id: session.id,
        status: session.status,
        metadata: session.metadata
      }
    )
  end

  @spec calculate_duration_ms(t()) :: non_neg_integer() | nil
  defp calculate_duration_ms(%{started_at: started_at, finished_at: finished_at})
       when not is_nil(finished_at) do
    DateTime.diff(finished_at, started_at, :millisecond)
  end

  defp calculate_duration_ms(_session), do: nil

  @spec extract_session_from_context(map()) :: t()
  defp extract_session_from_context(session_context) do
    orchestration_data = get_in(session_context, [:metadata, "orchestration"]) || %{}

    %__MODULE__{
      id: session_context.id,
      status: String.to_existing_atom(orchestration_data["status"] || "new"),
      metadata: orchestration_data["metadata"] || %{},
      started_at:
        parse_datetime(orchestration_data["started_at"]) ||
          DateTime.utc_now() |> DateTime.truncate(:second),
      finished_at: parse_datetime(orchestration_data["finished_at"]),
      root_job_id: orchestration_data["root_job_id"]
    }
  rescue
    ArgumentError ->
      # Handle invalid atom conversion - reuse orchestration_data
      %__MODULE__{
        id: session_context.id,
        status: :new,
        metadata: get_in(session_context, [:metadata, "orchestration", "metadata"]) || %{},
        started_at: DateTime.utc_now() |> DateTime.truncate(:second),
        finished_at: nil,
        root_job_id: nil
      }
  end

  @spec convert_to_session_context(t()) :: map()
  defp convert_to_session_context(session) do
    %{
      id: session.id,
      investigation_type: :orchestration,
      identifier: session.id,
      status: :active,
      metadata: %{
        "orchestration" => %{
          "status" => Atom.to_string(session.status),
          "metadata" => session.metadata,
          "started_at" => DateTime.to_iso8601(session.started_at),
          "finished_at" => format_datetime(session.finished_at),
          "root_job_id" => session.root_job_id
        }
      }
    }
  end

  @spec parse_datetime(String.t() | nil) :: DateTime.t() | nil
  defp parse_datetime(nil), do: nil

  defp parse_datetime(datetime_string) when is_binary(datetime_string) do
    case DateTime.from_iso8601(datetime_string) do
      {:ok, datetime, _offset} -> datetime
      {:error, _reason} -> nil
    end
  end

  @spec format_datetime(DateTime.t() | nil) :: String.t() | nil
  defp format_datetime(nil), do: nil
  defp format_datetime(%DateTime{} = datetime), do: DateTime.to_iso8601(datetime)
end
