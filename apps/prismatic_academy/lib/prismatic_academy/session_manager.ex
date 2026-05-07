defmodule PrismaticAcademy.SessionManager do
  @moduledoc """
  GenServer for managing Academy case sessions.

  Tracks active sessions, handles Labs integration lifecycle,
  and manages session cleanup.
  """

  use GenServer

  @name __MODULE__

  # Client API

  def start_link(_opts) do
    GenServer.start_link(__MODULE__, %{}, name: @name)
  end

  def register_session(session_id, session_info) do
    GenServer.cast(@name, {:register_session, session_id, session_info})
  end

  def get_session(session_id) do
    GenServer.call(@name, {:get_session, session_id}, 5_000)
  end

  def list_active_sessions do
    GenServer.call(@name, :list_active_sessions, 5_000)
  end

  def update_session_status(session_id, status) do
    GenServer.cast(@name, {:update_status, session_id, status})
  end

  # Server Callbacks

  @impl true
  def init(_opts) do
    # Schedule periodic cleanup
    Process.send_after(self(), :cleanup_expired_sessions, 60_000)

    {:ok, %{sessions: %{}}}
  end

  @impl true
  def handle_call({:get_session, session_id}, _from, state) do
    session = Map.get(state.sessions, session_id)
    reply = if session, do: {:ok, session}, else: {:error, :not_found}
    {:reply, reply, state}
  end

  @impl true
  def handle_call(:list_active_sessions, _from, state) do
    active_sessions =
      state.sessions
      |> Enum.filter(fn {_id, session} -> session.status == :active end)
      |> Enum.map(fn {_id, session} -> session end)

    {:reply, {:ok, active_sessions}, state}
  end

  @impl true
  def handle_cast({:register_session, session_id, session_info}, state) do
    updated_sessions = Map.put(state.sessions, session_id, session_info)

    # Emit telemetry event
    :telemetry.execute(
      [:prismatic_academy, :session, :created],
      %{session_count: 1},
      %{session_id: session_id, case_slug: session_info.case_slug}
    )

    {:noreply, %{state | sessions: updated_sessions}}
  end

  @impl true
  def handle_cast({:update_status, session_id, status}, state) do
    updated_sessions =
      Map.update(state.sessions, session_id, %{}, fn session ->
        %{session | status: status, last_activity_at: DateTime.utc_now()}
      end)

    {:noreply, %{state | sessions: updated_sessions}}
  end

  @impl true
  def handle_info(:cleanup_expired_sessions, state) do
    # Clean up sessions older than 24 hours
    cutoff_time = DateTime.utc_now() |> DateTime.add(-86_400, :second)

    active_sessions =
      state.sessions
      |> Enum.filter(fn {_id, session} ->
        DateTime.compare(session.last_activity_at, cutoff_time) == :gt
      end)
      |> Map.new()

    # Schedule next cleanup
    Process.send_after(self(), :cleanup_expired_sessions, 60_000)

    {:noreply, %{state | sessions: active_sessions}}
  end
end
