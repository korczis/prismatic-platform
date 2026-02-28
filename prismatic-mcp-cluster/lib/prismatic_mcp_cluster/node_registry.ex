defmodule PrismaticMcpCluster.NodeRegistry do
  @moduledoc """
  Node Registry manages cluster membership and node health monitoring.

  Tracks all nodes in the cluster, their capabilities, and health status.
  Automatically handles node joins, leaves, and failures.
  """

  use GenServer
  require Logger

  alias PrismaticMcpCluster.Cluster

  @type node_info :: %{
          node: node(),
          joined_at: DateTime.t(),
          last_seen: DateTime.t(),
          capabilities: [atom()],
          health: :healthy | :degraded | :unhealthy,
          metadata: map()
        }

  ## Client API

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Register the current node with its capabilities.
  """
  @spec register_node([atom()], map()) :: :ok
  def register_node(capabilities \\ [], metadata \\ %{}) do
    GenServer.call(__MODULE__, {:register_node, Node.self(), capabilities, metadata})
  end

  @doc """
  Get information about a specific node.
  """
  @spec node_info(node()) :: {:ok, node_info()} | {:error, :not_found}
  def node_info(node) do
    GenServer.call(__MODULE__, {:node_info, node})
  end

  @doc """
  List all registered nodes.
  """
  @spec list_nodes() :: [node_info()]
  def list_nodes do
    GenServer.call(__MODULE__, :list_nodes)
  end

  @doc """
  List healthy nodes only.
  """
  @spec healthy_nodes() :: [node()]
  def healthy_nodes do
    GenServer.call(__MODULE__, :healthy_nodes)
  end

  @doc """
  Find nodes with specific capability.
  """
  @spec nodes_with_capability(atom()) :: [node()]
  def nodes_with_capability(capability) do
    GenServer.call(__MODULE__, {:nodes_with_capability, capability})
  end

  @doc """
  Update node health status.
  """
  @spec update_health(node(), :healthy | :degraded | :unhealthy) :: :ok
  def update_health(node, health) do
    GenServer.call(__MODULE__, {:update_health, node, health})
  end

  ## GenServer Callbacks

  @impl true
  def init(_opts) do
    # Monitor node events
    :net_kernel.monitor_nodes(true, [nodedown_reason: true])

    # Join cluster coordination process group
    Cluster.join_group(:node_registry)

    # Schedule periodic health checks
    schedule_health_check()

    # Schedule periodic cleanup
    schedule_cleanup()

    # Initial state
    state = %{
      nodes: %{},
      health_check_interval: 30_000,  # 30 seconds
      cleanup_interval: 300_000       # 5 minutes
    }

    # Register self immediately
    send(self(), {:register_self})

    {:ok, state}
  end

  @impl true
  def handle_call({:register_node, node, capabilities, metadata}, _from, state) do
    now = DateTime.utc_now()

    node_info = %{
      node: node,
      joined_at: now,
      last_seen: now,
      capabilities: capabilities,
      health: :healthy,
      metadata: metadata
    }

    new_state = put_in(state.nodes[node], node_info)

    Logger.info("Registered node #{node} with capabilities #{inspect(capabilities)}")

    # Broadcast node registration to cluster
    Cluster.broadcast(:node_registry, {:node_registered, node_info})

    # Emit telemetry
    :telemetry.execute(
      [:prismatic_mcp_cluster, :node_registry, :node_registered],
      %{node_count: map_size(new_state.nodes)},
      %{node: node, capabilities: capabilities}
    )

    {:reply, :ok, new_state}
  end

  @impl true
  def handle_call({:node_info, node}, _from, state) do
    case Map.get(state.nodes, node) do
      nil -> {:reply, {:error, :not_found}, state}
      info -> {:reply, {:ok, info}, state}
    end
  end

  @impl true
  def handle_call(:list_nodes, _from, state) do
    nodes = Map.values(state.nodes)
    {:reply, nodes, state}
  end

  @impl true
  def handle_call(:healthy_nodes, _from, state) do
    healthy =
      state.nodes
      |> Map.values()
      |> Enum.filter(&(&1.health == :healthy))
      |> Enum.map(& &1.node)

    {:reply, healthy, state}
  end

  @impl true
  def handle_call({:nodes_with_capability, capability}, _from, state) do
    nodes =
      state.nodes
      |> Map.values()
      |> Enum.filter(&(capability in &1.capabilities))
      |> Enum.map(& &1.node)

    {:reply, nodes, state}
  end

  @impl true
  def handle_call({:update_health, node, health}, _from, state) do
    case Map.get(state.nodes, node) do
      nil ->
        {:reply, {:error, :not_found}, state}

      node_info ->
        updated_info = %{node_info | health: health, last_seen: DateTime.utc_now()}
        new_state = put_in(state.nodes[node], updated_info)

        Logger.debug("Updated health for node #{node}: #{health}")

        # Broadcast health update
        Cluster.broadcast(:node_registry, {:node_health_updated, node, health})

        # Emit telemetry
        :telemetry.execute(
          [:prismatic_mcp_cluster, :node_registry, :health_updated],
          %{},
          %{node: node, health: health}
        )

        {:reply, :ok, new_state}
    end
  end

  @impl true
  def handle_info({:register_self}, state) do
    # Register current node with default capabilities
    capabilities = [
      :mcp_server,
      :tool_execution,
      :session_management,
      :cluster_coordination
    ]

    metadata = %{
      version: Application.spec(:prismatic_mcp_cluster, :vsn) |> to_string(),
      started_at: DateTime.utc_now(),
      erlang_version: :erlang.system_info(:version) |> to_string(),
      elixir_version: System.version()
    }

    # Call ourselves to register
    GenServer.call(self(), {:register_node, Node.self(), capabilities, metadata})

    {:noreply, state}
  end

  @impl true
  def handle_info({:nodeup, node, _info}, state) do
    Logger.info("Node #{node} joined the cluster")

    # Emit telemetry
    :telemetry.execute(
      [:prismatic_mcp_cluster, :node_registry, :node_up],
      %{},
      %{node: node}
    )

    # Node will register itself when it starts
    {:noreply, state}
  end

  @impl true
  def handle_info({:nodedown, node, reason}, state) do
    Logger.warning("Node #{node} left the cluster, reason: #{inspect(reason)}")

    # Remove node from registry
    new_state = %{state | nodes: Map.delete(state.nodes, node)}

    # Broadcast node removal
    Cluster.broadcast(:node_registry, {:node_removed, node, reason})

    # Emit telemetry
    :telemetry.execute(
      [:prismatic_mcp_cluster, :node_registry, :node_down],
      %{node_count: map_size(new_state.nodes)},
      %{node: node, reason: reason}
    )

    {:noreply, new_state}
  end

  @impl true
  def handle_info({:node_registered, node_info}, state) do
    # Received registration broadcast from another node
    new_state = put_in(state.nodes[node_info.node], node_info)
    Logger.debug("Received node registration for #{node_info.node}")
    {:noreply, new_state}
  end

  @impl true
  def handle_info({:node_health_updated, node, health}, state) do
    # Received health update broadcast
    case Map.get(state.nodes, node) do
      nil ->
        {:noreply, state}

      node_info ->
        updated_info = %{node_info | health: health, last_seen: DateTime.utc_now()}
        new_state = put_in(state.nodes[node], updated_info)
        {:noreply, new_state}
    end
  end

  @impl true
  def handle_info({:node_removed, node, _reason}, state) do
    # Received node removal broadcast
    new_state = %{state | nodes: Map.delete(state.nodes, node)}
    Logger.debug("Received node removal for #{node}")
    {:noreply, new_state}
  end

  @impl true
  def handle_info(:health_check, state) do
    # Perform health checks on all registered nodes
    perform_health_checks(state.nodes)
    schedule_health_check()
    {:noreply, state}
  end

  @impl true
  def handle_info(:cleanup, state) do
    # Clean up stale node entries
    cutoff = DateTime.add(DateTime.utc_now(), -600, :second)  # 10 minutes

    cleaned_nodes =
      state.nodes
      |> Enum.filter(fn {_node, info} ->
        DateTime.compare(info.last_seen, cutoff) == :gt
      end)
      |> Map.new()

    removed_count = map_size(state.nodes) - map_size(cleaned_nodes)

    if removed_count > 0 do
      Logger.info("Cleaned up #{removed_count} stale node entries")
    end

    schedule_cleanup()
    {:noreply, %{state | nodes: cleaned_nodes}}
  end

  @impl true
  def handle_info(msg, state) do
    Logger.debug("Unhandled message in NodeRegistry: #{inspect(msg)}")
    {:noreply, state}
  end

  ## Private Functions

  defp schedule_health_check do
    Process.send_after(self(), :health_check, 30_000)  # 30 seconds
  end

  defp schedule_cleanup do
    Process.send_after(self(), :cleanup, 300_000)  # 5 minutes
  end

  defp perform_health_checks(nodes) do
    # Simple ping-based health check
    Enum.each(nodes, fn {node, _info} ->
      if node != Node.self() do
        case :net_adm.ping(node) do
          :pong ->
            # Node is reachable - update last seen
            update_health(node, :healthy)

          :pang ->
            # Node is unreachable - mark as unhealthy
            update_health(node, :unhealthy)
        end
      end
    end)
  end
end