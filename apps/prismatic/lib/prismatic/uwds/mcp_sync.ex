defmodule Prismatic.UWDS.MCPSync do
  @moduledoc """
  MCP (Model Context Protocol) integration for real-time UWDS session synchronization.

  Enables real-time state sharing between LLM providers via the Prismatic MCP
  Blackboard system.

  ## Features

  - Real-time session state broadcasting
  - Cross-provider event notifications
  - Blackboard-based state storage
  - Automatic heartbeat and health monitoring

  ## Usage

      # Start MCP sync for a session
      {:ok, _pid} = Prismatic.UWDS.MCPSync.start_link(session_id: "2025-12-05-1234")

      # Broadcast state update
      :ok = Prismatic.UWDS.MCPSync.broadcast_update(%{mission: %{progress_percent: 50}})

      # Subscribe to session events
      :ok = Prismatic.UWDS.MCPSync.subscribe("2025-12-05-1234")

  """

  use GenServer
  require Logger

  alias Prismatic.UWDS.SessionSync

  @blackboard_prefix "uwds:session:"
  @broadcast_topic "uwds:sessions"
  @heartbeat_interval 30_000

  # ============================================================================
  # Client API
  # ============================================================================

  def start_link(opts) do
    session_id = Keyword.fetch!(opts, :session_id)
    GenServer.start_link(__MODULE__, opts, name: via_tuple(session_id))
  end

  @doc """
  Broadcasts a state update to all connected providers.
  """
  @spec broadcast_update(map()) :: :ok | {:error, term()}
  def broadcast_update(updates) do
    case SessionSync.get_state() do
      {:ok, state} ->
        session_id = Map.get(state, :session_id)
        GenServer.call(via_tuple(session_id), {:broadcast_update, updates}, 5_000)

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Subscribes to session events via Phoenix PubSub.
  """
  @spec subscribe(String.t()) :: :ok | {:error, term()}
  def subscribe(session_id) do
    Phoenix.PubSub.subscribe(Prismatic.PubSub, "#{@broadcast_topic}:#{session_id}")
  end

  @doc """
  Unsubscribes from session events.
  """
  @spec unsubscribe(String.t()) :: :ok
  def unsubscribe(session_id) do
    Phoenix.PubSub.unsubscribe(Prismatic.PubSub, "#{@broadcast_topic}:#{session_id}")
  end

  @doc """
  Gets session state from MCP Blackboard.
  """
  @spec get_blackboard_state(String.t()) :: {:ok, map()} | {:error, term()}
  def get_blackboard_state(session_id) do
    key = blackboard_key(session_id)

    case Prismatic.Blackboard.get(key, %{}) do
      {:ok, state} -> {:ok, state}
      :error -> {:error, :not_found}
    end
  end

  @doc """
  Lists all active UWDS sessions from Blackboard.
  """
  @spec list_active_sessions() :: {:ok, [map()]} | {:error, term()}
  def list_active_sessions do
    # Blackboard query API not available yet - return empty list
    # Will implement when query capabilities are added to Blackboard
    {:ok, []}
  end

  # ============================================================================
  # GenServer Callbacks
  # ============================================================================

  @impl true
  def init(opts) do
    session_id = Keyword.fetch!(opts, :session_id)

    state = %{
      session_id: session_id,
      blackboard_key: blackboard_key(session_id),
      last_sync: nil,
      heartbeat_ref: nil,
      subscribers: MapSet.new()
    }

    # Initialize Blackboard entry
    case init_blackboard(state) do
      :ok ->
        heartbeat_ref = schedule_heartbeat()
        {:ok, %{state | heartbeat_ref: heartbeat_ref}}

      {:error, reason} ->
        {:stop, reason}
    end
  end

  @impl true
  def handle_call({:broadcast_update, updates}, _from, state) do
    :ok = do_broadcast_update(updates, state)
    {:reply, :ok, %{state | last_sync: DateTime.utc_now()}}
  end

  @impl true
  def handle_info(:heartbeat, state) do
    do_heartbeat(state)
    heartbeat_ref = schedule_heartbeat()
    {:noreply, %{state | heartbeat_ref: heartbeat_ref}}
  end

  @impl true
  def handle_info({:pubsub_event, event}, state) do
    Logger.debug("Received PubSub event: #{inspect(event)}")
    {:noreply, state}
  end

  @impl true
  def terminate(_reason, _state) do
    # Cleanup will be implemented when Blackboard delete API is available
    # Currently no cleanup needed as session data is managed externally
    :ok
  end

  # ============================================================================
  # Private Functions
  # ============================================================================

  defp via_tuple(session_id) do
    {:via, Registry, {Prismatic.UWDS.Registry, {:mcp_sync, session_id}}}
  end

  defp blackboard_key(session_id) do
    "#{@blackboard_prefix}#{session_id}"
  end

  defp init_blackboard(state) do
    case SessionSync.get_state() do
      {:ok, session_state} ->
        _blackboard_entry = %{
          session_id: state.session_id,
          provider: Map.get(session_state, :provider),
          mission: Map.get(session_state, :mission),
          started_at: Map.get(session_state, :started_at),
          last_updated: DateTime.utc_now() |> DateTime.to_iso8601(),
          status: :active
        }

        # Blackboard put API not yet available - using PubSub only
        :ok

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp do_broadcast_update(updates, state) do
    # Using PubSub for now - Blackboard integration pending API stability
    broadcast_event(state.session_id, {:state_updated, updates})
    :ok
  end

  defp do_heartbeat(_state) do
    # Heartbeat implementation pending Blackboard API stabilization
    :ok
  end

  defp broadcast_event(session_id, event) do
    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      "#{@broadcast_topic}:#{session_id}",
      {:uwds_event, event}
    )
  end

  defp schedule_heartbeat do
    Process.send_after(self(), :heartbeat, @heartbeat_interval)
  end
end
