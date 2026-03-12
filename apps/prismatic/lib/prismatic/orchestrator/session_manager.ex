defmodule Prismatic.Orchestrator.SessionManager do
  @moduledoc """
  Session lifecycle management for orchestrator with ETS storage.

  Manages session state using ETS for fast access while maintaining event log
  for persistence and audit trails. Integrates with RuntimeAdapter for ETS access.

  ## Features

  - Session creation with deterministic IDs
  - Session state tracking in ETS
  - Session cleanup and lifecycle management
  - Integration with event logging
  - Session context management

  ## Usage

      # Create new session
      {:ok, session} = SessionManager.create_session(request_data)

      # Update session status
      :ok = SessionManager.update_session_status(session_id, :running)

      # Get session with full state
      {:ok, session} = SessionManager.get_session(session_id)

  """

  use GenServer
  require Logger

  alias Prismatic.Orchestrator.{EventLogger, DeterministicUUID, RuntimeAdapter}

  @ets_table :orchestrator_sessions

  defstruct [
    :id,
    :created_at,
    :metadata,
    :context,
    :status,
    :completed_at,
    :error,
    :jobs,
    :artifacts
  ]

  @type t :: %__MODULE__{
          id: String.t(),
          created_at: DateTime.t(),
          metadata: map(),
          context: map(),
          status: :pending | :running | :completed | :failed,
          completed_at: DateTime.t() | nil,
          error: term() | nil,
          jobs: [String.t()],
          artifacts: [String.t()]
        }

  # Client API

  @doc """
  Start the session manager GenServer.
  """
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Create new session with deterministic ID.

  ## Parameters

    * `request_data` - Original request data for deterministic ID generation

  ## Returns

  `{:ok, session}` or `{:error, reason}`

  ## Examples

      iex> request = %{type: "ir_analysis", payload: %{}, context: %{}}
      iex> {:ok, session} = SessionManager.create_session(request)
      iex> session.status
      :pending

  """
  @spec create_session(map()) :: {:ok, t()} | {:error, term()}
  def create_session(request_data) do
    GenServer.call(__MODULE__, {:create_session, request_data}, 10_000)
  end

  @doc """
  Get session by ID.

  ## Examples

      iex> {:ok, session} = SessionManager.get_session("session-123")
      iex> session.id
      "session-123"

  """
  @spec get_session(String.t()) :: {:ok, t()} | {:error, :not_found}
  def get_session(session_id) do
    GenServer.call(__MODULE__, {:get_session, session_id}, 1_000)
  end

  @doc """
  Update session status.

  ## Examples

      iex> :ok = SessionManager.update_session_status("session-123", :running)

  """
  @spec update_session_status(String.t(), atom()) :: :ok | {:error, term()}
  def update_session_status(session_id, status) do
    GenServer.call(__MODULE__, {:update_session_status, session_id, status}, 5_000)
  end

  @doc """
  Add job to session.

  ## Examples

      iex> :ok = SessionManager.add_job("session-123", "job-456")

  """
  @spec add_job(String.t(), String.t()) :: :ok | {:error, term()}
  def add_job(session_id, job_id) do
    GenServer.call(__MODULE__, {:add_job, session_id, job_id}, 5_000)
  end

  @doc """
  Add artifact to session.

  ## Examples

      iex> :ok = SessionManager.add_artifact("session-123", "artifact-789")

  """
  @spec add_artifact(String.t(), String.t()) :: :ok | {:error, term()}
  def add_artifact(session_id, artifact_id) do
    GenServer.call(__MODULE__, {:add_artifact, session_id, artifact_id}, 5_000)
  end

  @doc """
  Complete session with optional result.

  ## Examples

      iex> :ok = SessionManager.complete_session("session-123", %{success: true})

  """
  @spec complete_session(String.t(), map() | nil) :: :ok | {:error, term()}
  def complete_session(session_id, result \\ nil) do
    GenServer.call(__MODULE__, {:complete_session, session_id, result}, 10_000)
  end

  @doc """
  Fail session with error.

  ## Examples

      iex> :ok = SessionManager.fail_session("session-123", "IR execution failed")

  """
  @spec fail_session(String.t(), term()) :: :ok | {:error, term()}
  def fail_session(session_id, error) do
    GenServer.call(__MODULE__, {:fail_session, session_id, error}, 5_000)
  end

  @doc """
  List all active sessions.

  ## Examples

      iex> sessions = SessionManager.list_active_sessions()
      iex> Enum.all?(sessions, & &1.status in [:pending, :running])
      true

  """
  @spec list_active_sessions() :: [t()]
  def list_active_sessions do
    GenServer.call(__MODULE__, :list_active_sessions, 1_000)
  end

  @doc """
  Clean up completed/failed sessions older than specified time.

  ## Examples

      iex> # Clean up sessions older than 1 hour
      iex> cleaned_count = SessionManager.cleanup_old_sessions(:timer.hours(1))
      iex> cleaned_count >= 0
      true

  """
  @spec cleanup_old_sessions(non_neg_integer()) :: non_neg_integer()
  def cleanup_old_sessions(max_age_ms) do
    GenServer.call(__MODULE__, {:cleanup_old_sessions, max_age_ms}, 10_000)
  end

  # GenServer callbacks

  @impl true
  def init(_opts) do
    # Initialize ETS table via RuntimeAdapter
    case RuntimeAdapter.create_ets_table(@ets_table, [:set, :protected, :named_table]) do
      table when table == @ets_table ->
        Logger.info("SessionManager: ETS table #{@ets_table} created")
        {:ok, %{}}

      {:error, reason} ->
        Logger.error(
          "SessionManager: Failed to create ETS table: #{classify_session_error(reason)}"
        )

        {:stop, reason}
    end
  end

  @impl true
  def handle_call({:create_session, request_data}, _from, state) do
    try do
      timestamp = DateTime.utc_now() |> DateTime.truncate(:second)
      session_id = DeterministicUUID.session_uuid(request_data, timestamp)

      session = %__MODULE__{
        id: session_id,
        created_at: timestamp,
        metadata: %{
          type: request_data.type,
          created_at: DateTime.to_iso8601(timestamp)
        },
        context: request_data.context || %{},
        status: :pending,
        jobs: [],
        artifacts: []
      }

      # Store in ETS
      RuntimeAdapter.ets_insert(@ets_table, {session_id, session})

      # Log session creation
      EventLogger.log_event(
        session_id,
        :session_started,
        "session",
        session_id,
        %{
          metadata: session.metadata,
          context: session.context
        }
      )

      {:reply, {:ok, session}, state}
    rescue
      error ->
        Logger.error("Failed to create session: #{classify_session_error(error)}")
        {:reply, {:error, error}, state}
    end
  end

  @impl true
  def handle_call({:get_session, session_id}, _from, state) do
    case RuntimeAdapter.ets_lookup(@ets_table, session_id) do
      [{^session_id, session}] ->
        {:reply, {:ok, session}, state}

      [] ->
        {:reply, {:error, :not_found}, state}
    end
  end

  @impl true
  def handle_call({:update_session_status, session_id, status}, _from, state) do
    case RuntimeAdapter.ets_lookup(@ets_table, session_id) do
      [{^session_id, session}] ->
        updated_session = %{session | status: status}

        # Update completion time if status is final
        updated_session =
          if status in [:completed, :failed] and session.completed_at == nil do
            %{updated_session | completed_at: DateTime.utc_now() |> DateTime.truncate(:second)}
          else
            updated_session
          end

        RuntimeAdapter.ets_insert(@ets_table, {session_id, updated_session})

        # Log status change
        EventLogger.log_event(
          session_id,
          :session_status_changed,
          "session",
          session_id,
          %{old_status: session.status, new_status: status}
        )

        {:reply, :ok, state}

      [] ->
        {:reply, {:error, :not_found}, state}
    end
  end

  @impl true
  def handle_call({:add_job, session_id, job_id}, _from, state) do
    case RuntimeAdapter.ets_lookup(@ets_table, session_id) do
      [{^session_id, session}] ->
        updated_jobs = session.jobs ++ [job_id]
        updated_session = %{session | jobs: updated_jobs}

        RuntimeAdapter.ets_insert(@ets_table, {session_id, updated_session})

        {:reply, :ok, state}

      [] ->
        {:reply, {:error, :not_found}, state}
    end
  end

  @impl true
  def handle_call({:add_artifact, session_id, artifact_id}, _from, state) do
    case RuntimeAdapter.ets_lookup(@ets_table, session_id) do
      [{^session_id, session}] ->
        updated_artifacts = session.artifacts ++ [artifact_id]
        updated_session = %{session | artifacts: updated_artifacts}

        RuntimeAdapter.ets_insert(@ets_table, {session_id, updated_session})

        {:reply, :ok, state}

      [] ->
        {:reply, {:error, :not_found}, state}
    end
  end

  @impl true
  def handle_call({:complete_session, session_id, result}, _from, state) do
    case RuntimeAdapter.ets_lookup(@ets_table, session_id) do
      [{^session_id, session}] ->
        updated_session = %{
          session
          | status: :completed,
            completed_at: DateTime.utc_now() |> DateTime.truncate(:second)
        }

        RuntimeAdapter.ets_insert(@ets_table, {session_id, updated_session})

        # Log completion
        EventLogger.log_event(
          session_id,
          :session_completed,
          "session",
          session_id,
          %{
            result: result,
            jobs_count: length(session.jobs),
            artifacts_count: length(session.artifacts)
          }
        )

        {:reply, :ok, state}

      [] ->
        {:reply, {:error, :not_found}, state}
    end
  end

  @impl true
  def handle_call({:fail_session, session_id, error}, _from, state) do
    case RuntimeAdapter.ets_lookup(@ets_table, session_id) do
      [{^session_id, session}] ->
        updated_session = %{
          session
          | status: :failed,
            completed_at: DateTime.utc_now() |> DateTime.truncate(:second),
            error: error
        }

        RuntimeAdapter.ets_insert(@ets_table, {session_id, updated_session})

        # Log failure
        EventLogger.log_event(
          session_id,
          :session_failed,
          "session",
          session_id,
          %{error: classify_session_error(error)}
        )

        {:reply, :ok, state}

      [] ->
        {:reply, {:error, :not_found}, state}
    end
  end

  @impl true
  def handle_call(:list_active_sessions, _from, state) do
    active_sessions =
      @ets_table
      |> RuntimeAdapter.ets_tab2list()
      |> Enum.map(fn {_id, session} -> session end)
      |> Enum.filter(fn session -> session.status in [:pending, :running] end)

    {:reply, active_sessions, state}
  end

  @impl true
  def handle_call({:cleanup_old_sessions, max_age_ms}, _from, state) do
    cutoff_time =
      DateTime.add(DateTime.utc_now() |> DateTime.truncate(:second), -max_age_ms, :millisecond)

    old_sessions =
      @ets_table
      |> RuntimeAdapter.ets_tab2list()
      |> Enum.filter(fn {_id, session} ->
        session.status in [:completed, :failed] and
          session.completed_at != nil and
          DateTime.compare(session.completed_at, cutoff_time) == :lt
      end)

    # Delete old sessions
    Enum.each(old_sessions, fn {session_id, _session} ->
      RuntimeAdapter.ets_delete(@ets_table, session_id)
    end)

    cleaned_count = length(old_sessions)
    Logger.info("SessionManager: Cleaned up #{cleaned_count} old sessions")

    {:reply, cleaned_count, state}
  end

  @impl true
  def terminate(_reason, _state) do
    # ETS table will be cleaned up automatically
    :ok
  end

  defp classify_session_error(%{__exception__: true} = e),
    do: e.__struct__ |> Module.split() |> List.last()

  defp classify_session_error(reason) when is_atom(reason), do: Atom.to_string(reason)
  defp classify_session_error(_), do: "session_error"
end
