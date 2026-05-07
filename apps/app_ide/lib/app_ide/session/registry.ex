defmodule AppIde.Session.Registry do
  @moduledoc """
  Manages active IDE sessions.

  Each session represents a user's active IDE workspace connection.
  Sessions have configurable timeouts and are cleaned up automatically
  when they expire or when the user disconnects.

  ## Session Lifecycle

  1. Created when a user connects to the IDE LiveView
  2. Associated with a specific workspace directory
  3. Periodically checked for activity timeout
  4. Destroyed on explicit disconnect or timeout

  ## Storage

  Uses ETS for fast lookups with periodic cleanup sweeps.
  """

  use GenServer

  require Logger

  @type session_id :: String.t()
  @type session_entry :: %{
          id: session_id(),
          workspace: String.t(),
          created_at: DateTime.t(),
          last_activity_at: DateTime.t(),
          metadata: map()
        }

  @table_name :app_ide_sessions
  @cleanup_interval_ms 60_000

  # Client API

  @spec start_link(term()) :: GenServer.on_start()
  def start_link(opts) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Creates a new session for the given workspace.

  Returns `{:ok, session_id}` if the session was created,
  or `{:error, reason}` if the workspace is not allowed or
  the maximum session count has been reached.
  """
  @spec create_session(String.t(), map()) :: {:ok, session_id()} | {:error, term()}
  def create_session(workspace, metadata \\ %{}) do
    GenServer.call(__MODULE__, {:create, workspace, metadata}, 15_000)
  end

  @doc """
  Records activity for a session, updating its last_activity_at timestamp.
  """
  @spec touch(session_id()) :: :ok | {:error, :not_found}
  def touch(session_id) do
    GenServer.call(__MODULE__, {:touch, session_id}, 15_000)
  end

  @doc """
  Destroys a session and cleans up resources.
  """
  @spec destroy_session(session_id()) :: :ok
  def destroy_session(session_id) do
    GenServer.call(__MODULE__, {:destroy, session_id}, 15_000)
  end

  @doc """
  Gets a session by its ID.
  """
  @spec get_session(session_id()) :: {:ok, session_entry()} | {:error, :not_found}
  def get_session(session_id) do
    case :ets.lookup(@table_name, session_id) do
      [{^session_id, entry}] -> {:ok, entry}
      [] -> {:error, :not_found}
    end
  end

  @doc """
  Lists all active sessions.

  Defensive: the ETS table only exists once `init/1` has run. Telemetry pollers
  scheduled by sibling supervisors may invoke this before the registry boots,
  in which case the table lookup is a `:badarg`. Treat that as "no sessions".
  """
  @spec list_sessions() :: [session_entry()]
  def list_sessions do
    case :ets.whereis(@table_name) do
      :undefined ->
        []

      _ref ->
        @table_name
        |> :ets.tab2list()
        |> Enum.map(fn {_id, entry} -> entry end)
        |> Enum.sort_by(& &1.last_activity_at, {:desc, DateTime})
    end
  end

  @doc """
  Returns the count of active sessions.

  Returns 0 when the ETS table has not yet been created (see `list_sessions/0`).
  """
  @spec active_count() :: non_neg_integer()
  def active_count do
    case :ets.whereis(@table_name) do
      :undefined -> 0
      _ref -> :ets.info(@table_name, :size)
    end
  end

  # Server callbacks

  @impl true
  @spec init(term()) :: {:ok, %{}}
  def init(_opts) do
    table =
      case :ets.whereis(@table_name) do
        :undefined ->
          :ets.new(@table_name, [
            :public,
            :named_table,
            :set,
            {:read_concurrency, true}
          ])

        ref ->
          ref
      end

    schedule_cleanup()

    Logger.info("[AppIde.Session.Registry] Initialized with ETS table #{inspect(table)}")
    {:ok, %{}}
  end

  @impl true
  def handle_call({:create, workspace, metadata}, _from, state) do
    max_sessions = Application.get_env(:app_ide, :max_sessions, 10)
    current = active_count()

    cond do
      current >= max_sessions ->
        {:reply, {:error, :max_sessions_reached}, state}

      not AppIde.workspace_allowed?(workspace) ->
        {:reply, {:error, :workspace_not_allowed}, state}

      true ->
        session_id = generate_session_id()
        now = DateTime.utc_now()

        entry = %{
          id: session_id,
          workspace: workspace,
          created_at: now,
          last_activity_at: now,
          metadata: metadata
        }

        :ets.insert(@table_name, {session_id, entry})

        :telemetry.execute(
          [:app_ide, :session, :created],
          %{count: 1},
          %{session_id: session_id, workspace: workspace}
        )

        Logger.info(
          "[AppIde.Session.Registry] Session #{session_id} created for workspace: #{workspace}"
        )

        {:reply, {:ok, session_id}, state}
    end
  end

  @impl true
  def handle_call({:touch, session_id}, _from, state) do
    case :ets.lookup(@table_name, session_id) do
      [{^session_id, entry}] ->
        updated = %{entry | last_activity_at: DateTime.utc_now()}
        :ets.insert(@table_name, {session_id, updated})
        {:reply, :ok, state}

      [] ->
        {:reply, {:error, :not_found}, state}
    end
  end

  @impl true
  def handle_call({:destroy, session_id}, _from, state) do
    :ets.delete(@table_name, session_id)

    :telemetry.execute(
      [:app_ide, :session, :destroyed],
      %{count: 1},
      %{session_id: session_id}
    )

    Logger.info("[AppIde.Session.Registry] Session #{session_id} destroyed")
    {:reply, :ok, state}
  end

  @impl true
  def handle_info(:cleanup_expired, state) do
    cleanup_expired_sessions()
    schedule_cleanup()
    {:noreply, state}
  end

  # Private helpers

  defp generate_session_id do
    "ses_" <> Base.encode16(:crypto.strong_rand_bytes(12), case: :lower)
  end

  defp schedule_cleanup do
    Process.send_after(self(), :cleanup_expired, @cleanup_interval_ms)
  end

  defp cleanup_expired_sessions do
    timeout_ms = Application.get_env(:app_ide, :session_timeout_ms, 3_600_000)
    now = DateTime.utc_now()

    :ets.tab2list(@table_name)
    |> Enum.each(fn {session_id, entry} ->
      diff_ms = DateTime.diff(now, entry.last_activity_at, :millisecond)

      if diff_ms > timeout_ms do
        :ets.delete(@table_name, session_id)

        :telemetry.execute(
          [:app_ide, :session, :expired],
          %{count: 1},
          %{session_id: session_id, idle_ms: diff_ms}
        )

        Logger.info(
          "[AppIde.Session.Registry] Session #{session_id} expired after #{diff_ms}ms idle"
        )
      end
    end)
  end
end
