defmodule Prismatic.MCP.Session do
  @moduledoc """
  MCP Session Management - Per-client context and state management.

  Manages individual MCP client sessions with:
  - Unique session identifiers
  - Client context persistence
  - Execution history tracking
  - Session timeout handling
  - Connection state management

  ## Session Lifecycle

  1. **Creation**: Session created on first client connection
  2. **Active**: Client sending requests, session updated
  3. **Idle**: No activity, but within timeout window
  4. **Expired**: Timeout reached, session marked for cleanup
  5. **Terminated**: Session explicitly closed or garbage collected

  ## Usage

      # Create new session
      {:ok, session_id} = Session.create("claude-code-1", %{
        host: "localhost:4000",
        capabilities: ["code_generation"]
      })

      # Get session
      {:ok, session} = Session.get(session_id)

      # Update session context
      :ok = Session.update_context(session_id, %{last_tool: "system.health"})

      # Add execution to history
      :ok = Session.add_execution(session_id, exec_id, tool_name, result)

      # Terminate session
      :ok = Session.terminate(session_id)
  """

  use GenServer
  require Logger

  # 30 minutes
  @session_timeout_ms :timer.minutes(30)
  # Cleanup every 5 minutes
  @cleanup_interval_ms :timer.minutes(5)
  # Keep last 100 executions per session
  @max_execution_history 100

  ## Client API

  @doc """
  Child specification for supervision tree.
  """
  @spec child_spec(term()) :: term()
  def child_spec(opts) do
    %{
      id: __MODULE__,
      start: {__MODULE__, :start_link, [opts]},
      type: :worker,
      restart: :permanent,
      shutdown: 500
    }
  end

  @doc "Start the session manager GenServer"
  @spec start_link(term()) :: {:ok, pid()} | {:error, term()}
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Create a new MCP session.

  ## Parameters
  - `client_name` - Unique client identifier
  - `metadata` - Client metadata (host, capabilities, etc.)

  ## Returns
  - `{:ok, session_id}` - Session created successfully
  - `{:error, reason}` - Creation failed

  ## Examples

      {:ok, session_id} = Session.create("claude-code-1", %{
        host: "localhost:4000",
        capabilities: ["code_generation", "testing"],
        version: "1.0.0"
      })
  """
  @spec create(String.t(), map()) :: {:ok, String.t()} | {:error, term()}
  def create(client_name, metadata \\ %{}) do
    GenServer.call(__MODULE__, {:create_session, client_name, metadata}, 30_000)
  end

  @doc """
  Get session by ID.

  ## Examples

      {:ok, session} = Session.get("session_abc123")
      # => %{
      #      id: "session_abc123",
      #      client_name: "claude-code-1",
      #      created_at: ~U[...],
      #      last_activity: ~U[...],
      #      state: :active,
      #      context: %{...},
      #      executions: [...]
      #    }
  """
  @spec get(String.t()) :: {:ok, map()} | {:error, :not_found}
  def get(session_id) do
    GenServer.call(__MODULE__, {:get_session, session_id}, 30_000)
  end

  @doc """
  List all active sessions.

  ## Examples

      sessions = Session.list_active()
      # => [%{id: "session_1", ...}, %{id: "session_2", ...}]
  """
  @spec list_active() :: [map()]
  def list_active do
    GenServer.call(__MODULE__, :list_active_sessions, 30_000)
  end

  @doc """
  Update session context (merge with existing).

  ## Examples

      Session.update_context("session_123", %{
        last_tool: "blackboard.get",
        frame: "agents"
      })
  """
  @spec update_context(String.t(), map()) :: :ok | {:error, :not_found}
  def update_context(session_id, context_updates) do
    GenServer.call(__MODULE__, {:update_context, session_id, context_updates}, 30_000)
  end

  @doc """
  Add execution to session history.

  ## Examples

      Session.add_execution(
        "session_123",
        "exec_abc",
        "system.health",
        {:ok, %{status: "healthy"}}
      )
  """
  @spec add_execution(String.t(), String.t(), String.t(), term()) :: :ok | {:error, :not_found}
  def add_execution(session_id, execution_id, tool_name, result) do
    GenServer.cast(__MODULE__, {:add_execution, session_id, execution_id, tool_name, result})
  end

  @doc """
  Update session activity (touch last_activity timestamp).

  Called automatically on any session interaction.

  ## Examples

      Session.touch("session_123")
  """
  @spec touch(String.t()) :: :ok
  def touch(session_id) do
    GenServer.cast(__MODULE__, {:touch, session_id})
  end

  @doc """
  Terminate session explicitly.

  ## Examples

      Session.terminate("session_123")
  """
  @spec terminate(String.t()) :: :ok
  @impl true
  def terminate(session_id) do
    GenServer.call(__MODULE__, {:terminate_session, session_id}, 30_000)
  end

  @doc """
  Get session statistics.

  ## Examples

      stats = Session.get_stats()
      # => %{
      #      total_sessions: 5,
      #      active_sessions: 3,
      #      idle_sessions: 2,
      #      expired_sessions: 0
      #    }
  """
  @spec get_stats() :: map()
  def get_stats do
    GenServer.call(__MODULE__, :get_stats, 30_000)
  end

  ## Server Callbacks

  @impl true
  def init(_opts) do
    Logger.info("[MCP.Session] Starting session manager...")

    # Schedule periodic cleanup
    schedule_cleanup()

    state = %{
      # session_id => session_data
      sessions: %{},
      # client_name => session_id (for lookup)
      client_sessions: %{}
    }

    {:ok, state}
  end

  @impl true
  def handle_call({:create_session, client_name, metadata}, _from, state) do
    session_id = generate_session_id()

    session = %{
      id: session_id,
      client_name: client_name,
      metadata: metadata,
      created_at: DateTime.utc_now() |> DateTime.truncate(:second),
      last_activity: DateTime.utc_now() |> DateTime.truncate(:second),
      state: :active,
      context: %{},
      executions: [],
      execution_count: 0
    }

    new_sessions = Map.put(state.sessions, session_id, session)
    new_client_sessions = Map.put(state.client_sessions, client_name, session_id)

    emit_telemetry(:session_created, %{session_id: session_id, client_name: client_name})

    Logger.info("[MCP.Session] Created session #{session_id} for client '#{client_name}'")

    {:reply, {:ok, session_id},
     %{state | sessions: new_sessions, client_sessions: new_client_sessions}}
  end

  @impl true
  def handle_call({:get_session, session_id}, _from, state) do
    case Map.get(state.sessions, session_id) do
      nil -> {:reply, {:error, :not_found}, state}
      session -> {:reply, {:ok, session}, state}
    end
  end

  @impl true
  def handle_call(:list_active_sessions, _from, state) do
    active_sessions =
      state.sessions
      |> Map.values()
      |> Enum.filter(&(&1.state == :active))

    {:reply, active_sessions, state}
  end

  @impl true
  def handle_call({:update_context, session_id, context_updates}, _from, state) do
    case Map.get(state.sessions, session_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      session ->
        updated_context = Map.merge(session.context, context_updates)

        updated_session = %{
          session
          | context: updated_context,
            last_activity: DateTime.utc_now() |> DateTime.truncate(:second)
        }

        new_sessions = Map.put(state.sessions, session_id, updated_session)

        {:reply, :ok, %{state | sessions: new_sessions}}
    end
  end

  @impl true
  def handle_call({:terminate_session, session_id}, _from, state) do
    case Map.get(state.sessions, session_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      session ->
        # Mark as terminated
        terminated_session =
          session
          |> Map.put(:state, :terminated)
          |> Map.put(:terminated_at, DateTime.utc_now() |> DateTime.truncate(:second))

        new_sessions = Map.put(state.sessions, session_id, terminated_session)

        # Remove from client lookup
        new_client_sessions = Map.delete(state.client_sessions, session.client_name)

        emit_telemetry(:session_terminated, %{session_id: session_id})

        Logger.info("[MCP.Session] Terminated session #{session_id}")

        {:reply, :ok, %{state | sessions: new_sessions, client_sessions: new_client_sessions}}
    end
  end

  @impl true
  def handle_call(:get_stats, _from, state) do
    sessions = Map.values(state.sessions)

    stats = %{
      total_sessions: length(sessions),
      active_sessions: Enum.count(sessions, &(&1.state == :active)),
      idle_sessions: Enum.count(sessions, &(&1.state == :idle)),
      expired_sessions: Enum.count(sessions, &(&1.state == :expired)),
      terminated_sessions: Enum.count(sessions, &(&1.state == :terminated))
    }

    {:reply, stats, state}
  end

  @impl true
  def handle_cast({:add_execution, session_id, execution_id, tool_name, result}, state) do
    case Map.get(state.sessions, session_id) do
      nil ->
        Logger.warning(
          "[MCP.Session] Attempted to add execution to non-existent session: #{session_id}"
        )

        {:noreply, state}

      session ->
        execution_entry = %{
          id: execution_id,
          tool: tool_name,
          result: result,
          timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
        }

        # Add to execution history (keep last N)
        updated_executions =
          [execution_entry | session.executions]
          |> Enum.take(@max_execution_history)

        updated_session = %{
          session
          | executions: updated_executions,
            execution_count: session.execution_count + 1,
            last_activity: DateTime.utc_now() |> DateTime.truncate(:second)
        }

        new_sessions = Map.put(state.sessions, session_id, updated_session)

        {:noreply, %{state | sessions: new_sessions}}
    end
  end

  @impl true
  def handle_cast({:touch, session_id}, state) do
    case Map.get(state.sessions, session_id) do
      nil ->
        {:noreply, state}

      session ->
        updated_session = %{
          session
          | last_activity: DateTime.utc_now() |> DateTime.truncate(:second)
        }

        new_sessions = Map.put(state.sessions, session_id, updated_session)

        {:noreply, %{state | sessions: new_sessions}}
    end
  end

  @impl true
  def handle_info(:cleanup_expired_sessions, state) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)
    timeout_threshold = DateTime.add(now, -@session_timeout_ms, :millisecond)

    {expired_sessions, active_sessions} =
      state.sessions
      |> Enum.split_with(fn {_id, session} ->
        session.state == :active and
          DateTime.compare(session.last_activity, timeout_threshold) == :lt
      end)

    # Mark expired sessions
    updated_expired =
      Enum.into(expired_sessions, %{}, fn {id, session} ->
        {id, %{session | state: :expired, expired_at: now}}
      end)

    # Merge back
    new_sessions = Map.merge(Map.new(active_sessions), updated_expired)

    # Log expired sessions
    if length(expired_sessions) > 0 do
      Logger.info("[MCP.Session] Marked #{length(expired_sessions)} sessions as expired")

      Enum.each(expired_sessions, fn {id, _session} ->
        emit_telemetry(:session_expired, %{session_id: id})
      end)
    end

    # Schedule next cleanup
    schedule_cleanup()

    {:noreply, %{state | sessions: new_sessions}}
  end

  ## Private Functions

  defp generate_session_id do
    "session_" <> (16 |> :crypto.strong_rand_bytes() |> Base.encode16(case: :lower))
  end

  defp schedule_cleanup do
    Process.send_after(self(), :cleanup_expired_sessions, @cleanup_interval_ms)
  end

  defp emit_telemetry(event, metadata) do
    :telemetry.execute(
      [:prismatic, :mcp, :session, event],
      %{count: 1, timestamp: System.system_time(:millisecond)},
      metadata
    )
  end
end
