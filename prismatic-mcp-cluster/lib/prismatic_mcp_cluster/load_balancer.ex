defmodule PrismaticMcpCluster.LoadBalancer do
  @moduledoc """
  Intelligent load balancer for distributing MCP operations across cluster nodes.

  Provides multiple load balancing strategies:
  - Round-robin: Simple rotation through available nodes
  - Least connections: Route to node with fewest active sessions
  - Resource-based: Route based on CPU/memory usage
  - Capability-based: Route to nodes with required capabilities
  """

  use GenServer
  require Logger

  alias PrismaticMcpCluster.{Cluster, NodeRegistry}

  @type strategy :: :round_robin | :least_connections | :resource_based | :capability_based
  @type node_metrics :: %{
          node: node(),
          active_sessions: non_neg_integer(),
          cpu_usage: float(),
          memory_usage: float(),
          capabilities: [atom()],
          last_updated: DateTime.t()
        }

  ## Client API

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Select the best node for a new operation.
  """
  @spec select_node(atom() | nil, strategy()) :: {:ok, node()} | {:error, :no_nodes_available}
  def select_node(required_capability \\ nil, strategy \\ :round_robin) do
    GenServer.call(__MODULE__, {:select_node, required_capability, strategy})
  end

  @doc """
  Report session count update for a node.
  """
  @spec report_session_count(node(), non_neg_integer()) :: :ok
  def report_session_count(node, count) do
    GenServer.cast(__MODULE__, {:update_session_count, node, count})
  end

  @doc """
  Report resource usage for a node.
  """
  @spec report_resource_usage(node(), float(), float()) :: :ok
  def report_resource_usage(node, cpu_usage, memory_usage) do
    GenServer.cast(__MODULE__, {:update_resource_usage, node, cpu_usage, memory_usage})
  end

  @doc """
  Get current load balancer statistics.
  """
  @spec get_stats() :: %{
          total_nodes: non_neg_integer(),
          healthy_nodes: non_neg_integer(),
          node_metrics: [node_metrics()],
          current_strategy: strategy()
        }
  def get_stats do
    GenServer.call(__MODULE__, :get_stats)
  end

  ## GenServer Callbacks

  @impl true
  def init(opts) do
    # Join cluster coordination
    Cluster.join_group(:load_balancers)

    # Schedule periodic metrics collection
    schedule_metrics_collection()

    state = %{
      node_metrics: %{},
      round_robin_index: 0,
      default_strategy: Keyword.get(opts, :strategy, :round_robin),
      metrics_interval: Keyword.get(opts, :metrics_interval, 10_000)  # 10 seconds
    }

    {:ok, state}
  end

  @impl true
  def handle_call({:select_node, required_capability, strategy}, _from, state) do
    # Get healthy nodes
    healthy_nodes = NodeRegistry.healthy_nodes()

    # Filter by capability if required
    candidate_nodes =
      if required_capability do
        NodeRegistry.nodes_with_capability(required_capability)
        |> Enum.filter(&(&1 in healthy_nodes))
      else
        healthy_nodes
      end

    case candidate_nodes do
      [] ->
        Logger.warning("No nodes available for capability: #{inspect(required_capability)}")
        {:reply, {:error, :no_nodes_available}, state}

      nodes ->
        {selected_node, new_state} = select_node_by_strategy(nodes, strategy, state)

        Logger.debug("Selected node #{selected_node} using strategy #{strategy}")

        # Emit telemetry
        :telemetry.execute(
          [:prismatic_mcp_cluster, :load_balancer, :node_selected],
          %{candidate_count: length(nodes)},
          %{selected_node: selected_node, strategy: strategy, capability: required_capability}
        )

        {:reply, {:ok, selected_node}, new_state}
    end
  end

  @impl true
  def handle_call(:get_stats, _from, state) do
    healthy_nodes = NodeRegistry.healthy_nodes()

    stats = %{
      total_nodes: length(Node.list()) + 1,
      healthy_nodes: length(healthy_nodes),
      node_metrics: Map.values(state.node_metrics),
      current_strategy: state.default_strategy
    }

    {:reply, stats, state}
  end

  @impl true
  def handle_cast({:update_session_count, node, count}, state) do
    new_metrics = update_node_metric(state.node_metrics, node, :active_sessions, count)
    {:noreply, %{state | node_metrics: new_metrics}}
  end

  @impl true
  def handle_cast({:update_resource_usage, node, cpu_usage, memory_usage}, state) do
    new_metrics = state.node_metrics
                  |> update_node_metric(node, :cpu_usage, cpu_usage)
                  |> update_node_metric(node, :memory_usage, memory_usage)

    {:noreply, %{state | node_metrics: new_metrics}}
  end

  @impl true
  def handle_info(:collect_metrics, state) do
    # Collect metrics from all healthy nodes
    collect_cluster_metrics()
    schedule_metrics_collection()
    {:noreply, state}
  end

  ## Private Functions

  defp select_node_by_strategy(nodes, strategy, state) do
    case strategy do
      :round_robin ->
        select_round_robin(nodes, state)

      :least_connections ->
        select_least_connections(nodes, state)

      :resource_based ->
        select_resource_based(nodes, state)

      :capability_based ->
        # For capability-based, nodes are already filtered by capability
        # Use least connections as secondary strategy
        select_least_connections(nodes, state)
    end
  end

  defp select_round_robin(nodes, state) do
    node_count = length(nodes)
    index = rem(state.round_robin_index, node_count)
    selected_node = Enum.at(nodes, index)

    new_state = %{state | round_robin_index: state.round_robin_index + 1}
    {selected_node, new_state}
  end

  defp select_least_connections(nodes, state) do
    # Select node with minimum active sessions
    selected_node =
      nodes
      |> Enum.map(fn node ->
        sessions = get_node_metric(state.node_metrics, node, :active_sessions, 0)
        {node, sessions}
      end)
      |> Enum.min_by(fn {_node, sessions} -> sessions end)
      |> elem(0)

    {selected_node, state}
  end

  defp select_resource_based(nodes, state) do
    # Select node with lowest combined CPU and memory usage
    selected_node =
      nodes
      |> Enum.map(fn node ->
        cpu = get_node_metric(state.node_metrics, node, :cpu_usage, 0.0)
        memory = get_node_metric(state.node_metrics, node, :memory_usage, 0.0)
        # Simple combined score: average of CPU and memory
        score = (cpu + memory) / 2
        {node, score}
      end)
      |> Enum.min_by(fn {_node, score} -> score end)
      |> elem(0)

    {selected_node, state}
  end

  defp get_node_metric(metrics, node, metric, default) do
    case Map.get(metrics, node) do
      nil -> default
      node_metrics -> Map.get(node_metrics, metric, default)
    end
  end

  defp update_node_metric(metrics, node, metric, value) do
    now = DateTime.utc_now()

    node_metrics =
      Map.get(metrics, node, %{
        node: node,
        active_sessions: 0,
        cpu_usage: 0.0,
        memory_usage: 0.0,
        capabilities: [],
        last_updated: now
      })

    updated_metrics = %{node_metrics | metric => value, last_updated: now}
    Map.put(metrics, node, updated_metrics)
  end

  defp collect_cluster_metrics do
    # Get metrics from local node
    local_metrics = get_local_metrics()
    report_resource_usage(Node.self(), local_metrics.cpu_usage, local_metrics.memory_usage)

    # Broadcast request for metrics from other nodes
    Cluster.broadcast(:load_balancers, {:metrics_request, Node.self()})
  end

  defp get_local_metrics do
    # Get local resource usage
    memory_total = :erlang.memory(:total)
    memory_processes = :erlang.memory(:processes)
    memory_usage = memory_processes / memory_total * 100.0

    # CPU usage (simplified - would need more sophisticated measurement in production)
    cpu_usage = :cpu_sup.avg1() / 256 * 100.0

    %{
      cpu_usage: cpu_usage,
      memory_usage: memory_usage
    }
  end

  defp schedule_metrics_collection do
    Process.send_after(self(), :collect_metrics, 10_000)  # 10 seconds
  end
end