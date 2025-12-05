defmodule PrismaticMcpCluster.SessionManager do
  @moduledoc """
  Distributed session management for MCP clients.

  Manages MCP client sessions across the cluster, providing:
  - Session routing and load balancing
  - Session persistence and failover
  - Cross-cluster session synchronization
  - Session cleanup and garbage collection
  """

  use GenServer
  require Logger

  alias PrismaticMcpCluster.{Cluster, LoadBalancer}

  @type session_id :: String.t()
  @type client_id :: String.t()
  @type session_info :: %{
          id: session_id(),
          client_id: client_id(),
          node: node(),
          created_at: DateTime.t(),
          last_activity: DateTime.t(),
          capabilities: [String.t()],
          metadata: map()
        }

  ## Client API

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Create a new MCP session.
  """
  @spec create_session(client_id(), [String.t()], map()) :: {:ok, session_id(), node()} | {:error, term()}
  def create_session(client_id, capabilities, metadata \\ %{}) do
    session_id = generate_session_id()

    # Use load balancer to select optimal node
    case LoadBalancer.select_node(:mcp_server) do
      {:ok, node} ->
        GenServer.call(__MODULE__, {:create_session, session_id, client_id, node, capabilities, metadata})

      error ->
        error
    end
  end

  @doc """
  Get session information.
  """
  @spec get_session(session_id()) :: {:ok, session_info()} | {:error, :not_found}
  def get_session(session_id) do
    GenServer.call(__MODULE__, {:get_session, session_id})
  end

  @doc """
  Update session activity timestamp.
  """
  @spec update_activity(session_id()) :: :ok | {:error, :not_found}
  def update_activity(session_id) do
    GenServer.call(__MODULE__, {:update_activity, session_id})
  end

  @doc """
  Close a session.
  """
  @spec close_session(session_id()) :: :ok | {:error, :not_found}
  def close_session(session_id) do
    GenServer.call(__MODULE__, {:close_session, session_id})
  end

  @doc """
  List all active sessions.
  """
  @spec list_sessions() :: [session_info()]
  def list_sessions do
    GenServer.call(__MODULE__, :list_sessions)
  end

  @doc """
  List sessions for a specific client.
  """
  @spec client_sessions(client_id()) :: [session_info()]
  def client_sessions(client_id) do
    GenServer.call(__MODULE__, {:client_sessions, client_id})
  end

  @doc """
  Find sessions on a specific node.
  """
  @spec node_sessions(node()) :: [session_info()]
  def node_sessions(node) do
    GenServer.call(__MODULE__, {:node_sessions, node})
  end

  @doc """
  Route a message to the session's node.
  """
  @spec route_to_session(session_id(), term()) :: :ok | {:error, :not_found | :node_unavailable}
  def route_to_session(session_id, message) do
    GenServer.call(__MODULE__, {:route_to_session, session_id, message})
  end

  ## GenServer Callbacks

  @impl true
  def init(_opts) do
    # Join cluster coordination
    Cluster.join_group(:session_managers)

    # Register in distributed registry
    {:ok, _} = Cluster.register({__MODULE__, Node.self()}, self(), %{
      role: :session_manager,
      started_at: DateTime.utc_now()
    })

    # Schedule periodic cleanup
    schedule_cleanup()

    state = %{
      sessions: %{},
      client_sessions: %{},
      node_sessions: %{},
      cleanup_interval: 300_000,  # 5 minutes
      session_timeout: 3_600_000  # 1 hour
    }

    {:ok, state}
  end

  @impl true
  def handle_call({:create_session, session_id, client_id, node, capabilities, metadata}, _from, state) do
    session_info = %{
      id: session_id,
      client_id: client_id,
      node: node,
      created_at: DateTime.utc_now(),
      last_activity: DateTime.utc_now(),
      capabilities: capabilities,
      metadata: metadata
    }

    # Update state
    new_state = state
                |> put_in([:sessions, session_id], session_info)
                |> update_in([:client_sessions, client_id], &MapSet.put(&1 || MapSet.new(), session_id))
                |> update_in([:node_sessions, node], &MapSet.put(&1 || MapSet.new(), session_id))

    Logger.info("Created MCP session #{session_id} for client #{client_id} on node #{node}")

    # Register session in distributed registry
    {:ok, _} = Cluster.register({:session, session_id}, self(), session_info)

    # Start distributed session process on target node
    case start_session_process(session_id, session_info) do
      {:ok, _pid} ->
        # Broadcast session creation
        Cluster.broadcast(:session_managers, {:session_created, session_info})

        # Emit telemetry
        :telemetry.execute(
          [:prismatic_mcp_cluster, :session_manager, :session_created],
          %{session_count: map_size(new_state.sessions)},
          %{session_id: session_id, client_id: client_id, node: node}
        )

        {:reply, {:ok, session_id, node}, new_state}

      error ->
        Logger.error("Failed to start session process for #{session_id}: #{inspect(error)}")
        {:reply, error, state}
    end
  end

  @impl true
  def handle_call({:get_session, session_id}, _from, state) do
    case Map.get(state.sessions, session_id) do
      nil -> {:reply, {:error, :not_found}, state}
      session -> {:reply, {:ok, session}, state}
    end
  end

  @impl true
  def handle_call({:update_activity, session_id}, _from, state) do
    case Map.get(state.sessions, session_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      session ->
        updated_session = %{session | last_activity: DateTime.utc_now()}
        new_state = put_in(state.sessions[session_id], updated_session)

        # Broadcast activity update
        Cluster.broadcast(:session_managers, {:session_activity_updated, session_id, updated_session.last_activity})

        {:reply, :ok, new_state}
    end
  end

  @impl true
  def handle_call({:close_session, session_id}, _from, state) do
    case Map.get(state.sessions, session_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      session ->
        # Remove from state
        new_state = remove_session_from_state(state, session_id, session)

        Logger.info("Closed MCP session #{session_id}")

        # Stop session process
        stop_session_process(session_id)

        # Unregister from distributed registry
        case Cluster.lookup({:session, session_id}) do
          [{pid, _}] when pid == self() ->
            Horde.Registry.unregister(PrismaticMcpCluster.Registry, {:session, session_id})
          _ ->
            :ok
        end

        # Broadcast session closure
        Cluster.broadcast(:session_managers, {:session_closed, session_id})

        # Emit telemetry
        :telemetry.execute(
          [:prismatic_mcp_cluster, :session_manager, :session_closed],
          %{session_count: map_size(new_state.sessions)},
          %{session_id: session_id, client_id: session.client_id}
        )

        {:reply, :ok, new_state}
    end
  end

  @impl true
  def handle_call(:list_sessions, _from, state) do
    sessions = Map.values(state.sessions)
    {:reply, sessions, state}
  end

  @impl true
  def handle_call({:client_sessions, client_id}, _from, state) do
    session_ids = Map.get(state.client_sessions, client_id, MapSet.new()) |> MapSet.to_list()
    sessions = Enum.map(session_ids, &Map.get(state.sessions, &1)) |> Enum.reject(&is_nil/1)
    {:reply, sessions, state}
  end

  @impl true
  def handle_call({:node_sessions, node}, _from, state) do
    session_ids = Map.get(state.node_sessions, node, MapSet.new()) |> MapSet.to_list()
    sessions = Enum.map(session_ids, &Map.get(state.sessions, &1)) |> Enum.reject(&is_nil/1)
    {:reply, sessions, state}
  end

  @impl true
  def handle_call({:route_to_session, session_id, message}, _from, state) do
    case Map.get(state.sessions, session_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      session ->
        # Find session process on target node
        case Cluster.lookup({:session_process, session_id}) do
          [{pid, _}] ->
            send(pid, message)
            {:reply, :ok, state}

          [] ->
            {:reply, {:error, :session_process_not_found}, state}
        end
    end
  end

  @impl true
  def handle_info({:session_created, session_info}, state) do
    # Received session creation broadcast from another node
    session_id = session_info.id

    new_state = state
                |> put_in([:sessions, session_id], session_info)
                |> update_in([:client_sessions, session_info.client_id], &MapSet.put(&1 || MapSet.new(), session_id))
                |> update_in([:node_sessions, session_info.node], &MapSet.put(&1 || MapSet.new(), session_id))

    Logger.debug("Received session creation broadcast for #{session_id}")
    {:noreply, new_state}
  end

  @impl true
  def handle_info({:session_activity_updated, session_id, last_activity}, state) do
    case Map.get(state.sessions, session_id) do
      nil ->
        {:noreply, state}

      session ->
        updated_session = %{session | last_activity: last_activity}
        new_state = put_in(state.sessions[session_id], updated_session)
        {:noreply, new_state}
    end
  end

  @impl true
  def handle_info({:session_closed, session_id}, state) do
    case Map.get(state.sessions, session_id) do
      nil ->
        {:noreply, state}

      session ->
        new_state = remove_session_from_state(state, session_id, session)
        Logger.debug("Received session closure broadcast for #{session_id}")
        {:noreply, new_state}
    end
  end

  @impl true
  def handle_info(:cleanup, state) do
    # Clean up expired sessions
    now = DateTime.utc_now()
    cutoff = DateTime.add(now, -state.session_timeout, :millisecond)

    {expired, active} = Enum.split_with(state.sessions, fn {_id, session} ->
      DateTime.compare(session.last_activity, cutoff) == :lt
    end)

    # Close expired sessions
    Enum.each(expired, fn {session_id, _session} ->
      Logger.info("Auto-closing expired session #{session_id}")
      GenServer.call(self(), {:close_session, session_id})
    end)

    if length(expired) > 0 do
      Logger.info("Cleaned up #{length(expired)} expired sessions")
    end

    schedule_cleanup()
    {:noreply, state}
  end

  ## Private Functions

  defp generate_session_id do
    :crypto.strong_rand_bytes(16) |> Base.url_encode64(padding: false)
  end

  defp start_session_process(session_id, session_info) do
    child_spec = %{
      id: {:session_process, session_id},
      start: {PrismaticMcpCluster.SessionProcess, :start_link, [session_id, session_info]},
      restart: :transient,
      type: :worker
    }

    Cluster.start_distributed_process(PrismaticMcpCluster.SessionProcess, [session_id, session_info],
      id: {:session_process, session_id}
    )
  end

  defp stop_session_process(session_id) do
    case Cluster.lookup({:session_process, session_id}) do
      [{pid, _}] ->
        Horde.DynamicSupervisor.terminate_child(PrismaticMcpCluster.DynamicSupervisor, pid)

      [] ->
        :ok
    end
  end

  defp remove_session_from_state(state, session_id, session) do
    state
    |> update_in([:sessions], &Map.delete(&1, session_id))
    |> update_in([:client_sessions, session.client_id], fn set ->
      case set do
        nil -> nil
        set ->
          new_set = MapSet.delete(set, session_id)
          if MapSet.size(new_set) == 0, do: nil, else: new_set
      end
    end)
    |> update_in([:node_sessions, session.node], fn set ->
      case set do
        nil -> nil
        set ->
          new_set = MapSet.delete(set, session_id)
          if MapSet.size(new_set) == 0, do: nil, else: new_set
      end
    end)
    |> then(&Map.update!(&1, :client_sessions, fn map -> Map.reject(map, fn {_k, v} -> is_nil(v) end) end))
    |> then(&Map.update!(&1, :node_sessions, fn map -> Map.reject(map, fn {_k, v} -> is_nil(v) end) end))
  end

  defp schedule_cleanup do
    Process.send_after(self(), :cleanup, 300_000)  # 5 minutes
  end
end