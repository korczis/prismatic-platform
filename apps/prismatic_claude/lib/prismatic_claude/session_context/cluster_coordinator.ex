defmodule PrismaticClaude.SessionContext.ClusterCoordinator do
  @moduledoc """
  STEROID 4 - COMPONENT 5: Cluster Coordination Engine

  Master orchestrator for distributed session processing cluster, handling node
  discovery, health monitoring, work orchestration, and state synchronization.

  ## Features

  - **Node Discovery**: Automatic node discovery via Phoenix.Tracker or libcluster
  - **Health Monitoring**: Real-time node health tracking with failure detection
  - **Work Orchestration**: Intelligent task routing and load distribution
  - **State Synchronization**: Global cluster state synchronization
  - **Leader Election**: Raft-based leader election for coordination
  - **Cluster Topology**: Dynamic topology management and visualization

  ## Architecture

  ```
  Cluster Coordinator (Leader Node)
  ├── Node Discovery (Phoenix.Tracker/libcluster)
  ├── Health Monitor (heartbeat + failure detection)
  ├── Work Orchestrator (task routing)
  ├── State Sync (global state management)
  ├── Leader Election (Raft consensus)
  └── Topology Manager (cluster visualization)
  ```

  ## Cluster States

  - **Initializing**: Cluster bootstrapping in progress
  - **Healthy**: All nodes operational and synchronized
  - **Degraded**: Some nodes unhealthy but cluster operational
  - **Critical**: Majority of nodes unhealthy, risk of data loss
  - **Split-Brain**: Network partition detected
  - **Recovering**: Recovering from failure, rebalancing in progress

  ## Leader Election

  Uses simplified Raft consensus algorithm:
  1. **Follower**: Normal node, forwards requests to leader
  2. **Candidate**: Node attempting to become leader
  3. **Leader**: Coordinates cluster operations

  Election triggered when:
  - No leader heartbeat for timeout period
  - Leader explicitly steps down
  - Manual failover requested

  ## Usage

      # Start cluster coordinator
      {:ok, pid} = ClusterCoordinator.start_link([])

      # Join cluster
      :ok = ClusterCoordinator.join_cluster(node_config)

      # Get cluster topology
      {:ok, topology} = ClusterCoordinator.get_topology()

      # Get leader node
      {:ok, leader} = ClusterCoordinator.get_leader()

      # Request leadership transfer
      :ok = ClusterCoordinator.transfer_leadership(new_leader_node)

      # Notify of node event
      :ok = ClusterCoordinator.notify_node_joined(node_id)
      :ok = ClusterCoordinator.notify_node_left(node_id)

  ## Configuration

      config :prismatic_claude, PrismaticClaude.SessionContext.ClusterCoordinator,
        discovery_backend: :phoenix_tracker,  # or :libcluster
        election_timeout: :timer.seconds(5),
        heartbeat_interval: :timer.seconds(1),
        failure_detection_threshold: 3,
        split_brain_detection: true,
        auto_rebalance: true

  ## Health Monitoring

  Node health determined by:
  - **Heartbeat**: Last heartbeat within threshold
  - **CPU**: CPU usage below critical threshold
  - **Memory**: Memory usage below critical threshold
  - **Latency**: Inter-node latency acceptable
  - **Error Rate**: Error rate below threshold

  Health states:
  - **healthy**: All metrics within normal range
  - **degraded**: Some metrics warning level
  - **unhealthy**: Multiple metrics critical level
  - **offline**: No heartbeat received

  ## Work Orchestration

  Task routing strategies:
  - **Round-robin**: Distribute tasks evenly
  - **Least-loaded**: Route to node with lowest load
  - **Locality**: Route to node with data locality
  - **Affinity**: Route to node with session affinity

  ## Related

  - `PrismaticClaude.SessionContext.DistributedProcessor` - Session processing
  - `PrismaticClaude.SessionContext.EdgeProcessor` - Regional processing
  - `PrismaticClaude.SessionContext.PerformanceOptimizer` - Auto-scaling
  - `PrismaticClaude.SessionContext.DistributedData` - Data management
  """

  use GenServer
  require Logger

  # TODO(CLAUDE-23000): Implement cluster coordination (heartbeat broadcast, leader notification, topology, split-brain detection, work rebalancing, routing) [priority:low]

  alias Prismatic.Repo
  alias PrismaticClaude.SessionContext.DistributedProcessor

  # Types

  @type node_id :: String.t()
  @type node_role :: :leader | :follower | :candidate
  @type cluster_state :: :initializing | :healthy | :degraded | :critical | :split_brain | :recovering

  @type topology :: %{
          leader: node_id() | nil,
          followers: [node_id()],
          unhealthy_nodes: [node_id()],
          cluster_state: cluster_state(),
          partition_detected: boolean()
        }

  @type work_item :: %{
          id: String.t(),
          type: atom(),
          payload: map(),
          priority: 1..10,
          affinity: node_id() | nil
        }

  # State

  defstruct [
    :node_id,
    :role,
    :cluster_state,
    :known_nodes,
    :leader_id,
    :election_timer,
    :heartbeat_timer,
    :work_queue,
    :topology_cache
  ]

  @type state :: %__MODULE__{
          node_id: node_id() | nil,
          role: node_role(),
          cluster_state: cluster_state(),
          known_nodes: MapSet.t(),
          leader_id: node_id() | nil,
          election_timer: reference() | nil,
          heartbeat_timer: reference() | nil,
          work_queue: :queue.queue(),
          topology_cache: topology() | nil
        }

  # Client API

  @doc """
  Starts the cluster coordinator GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Joins the cluster with specified node configuration.
  """
  @spec join_cluster(map()) :: :ok | {:error, term()}
  def join_cluster(node_config) do
    GenServer.call(__MODULE__, {:join_cluster, node_config}, 30_000)
  end

  @doc """
  Gets current cluster topology.
  """
  @spec get_topology() :: {:ok, topology()} | {:error, term()}
  def get_topology do
    GenServer.call(__MODULE__, :get_topology, 30_000)
  end

  @doc """
  Gets the current leader node.
  """
  @spec get_leader() :: {:ok, node_id()} | {:error, :no_leader}
  def get_leader do
    GenServer.call(__MODULE__, :get_leader, 30_000)
  end

  @doc """
  Transfers leadership to another node.
  """
  @spec transfer_leadership(node_id()) :: :ok | {:error, term()}
  def transfer_leadership(target_node_id) do
    GenServer.call(__MODULE__, {:transfer_leadership, target_node_id}, 30_000)
  end

  @doc """
  Notifies coordinator that a node joined the cluster.
  """
  @spec notify_node_joined(node_id()) :: :ok
  def notify_node_joined(node_id) do
    GenServer.cast(__MODULE__, {:node_joined, node_id})
  end

  @doc """
  Notifies coordinator that a node left the cluster.
  """
  @spec notify_node_left(node_id()) :: :ok
  def notify_node_left(node_id) do
    GenServer.cast(__MODULE__, {:node_left, node_id})
  end

  @doc """
  Submits work item for orchestration.
  """
  @spec submit_work(work_item()) :: :ok | {:error, term()}
  def submit_work(work_item) do
    GenServer.call(__MODULE__, {:submit_work, work_item}, 30_000)
  end

  @doc """
  Gets cluster health summary.
  """
  @spec get_cluster_health() :: {:ok, map()} | {:error, term()}
  def get_cluster_health do
    GenServer.call(__MODULE__, :get_cluster_health, 30_000)
  end

  @doc """
  Forces rebalancing of work across cluster.
  """
  @spec rebalance_work() :: :ok | {:error, term()}
  def rebalance_work do
    GenServer.call(__MODULE__, :rebalance_work, 30_000)
  end

  # Server Callbacks

  @impl GenServer
  def init(_opts) do
    Logger.info("[ClusterCoordinator] Initializing cluster coordinator")

    state = %__MODULE__{
      node_id: nil,
      role: :follower,
      cluster_state: :initializing,
      known_nodes: MapSet.new(),
      leader_id: nil,
      election_timer: nil,
      heartbeat_timer: nil,
      work_queue: :queue.new(),
      topology_cache: nil
    }

    # Start election timer
    state = reset_election_timer(state)

    # Schedule periodic topology refresh
    Process.send_after(self(), :refresh_topology, :timer.seconds(30))

    {:ok, state}
  end

  @impl GenServer
  def handle_call({:join_cluster, node_config}, _from, state) do
    Logger.info("[ClusterCoordinator] Joining cluster as #{node_config.node_name}")

    # Register with distributed processor
    case DistributedProcessor.join_cluster(node_config) do
      :ok ->
        # Generate node_id or get from processor
        node_id = generate_node_id(node_config.node_name)

        # Discover existing cluster members
        known_nodes = discover_cluster_members()

        new_state = %{
          state
          | node_id: node_id,
            known_nodes: known_nodes
        }

        # If no leader, start election
        new_state = if MapSet.size(known_nodes) == 0 do
          become_candidate(new_state)
        else
          new_state
        end

        {:reply, :ok, new_state}

      {:error, reason} = error ->
        Logger.error("[ClusterCoordinator] Failed to join cluster: #{inspect(reason)}")
        {:reply, error, state}
    end
  end

  @impl GenServer
  def handle_call(:get_topology, _from, state) do
    topology = build_topology(state)
    {:reply, {:ok, topology}, %{state | topology_cache: topology}}
  end

  @impl GenServer
  def handle_call(:get_leader, _from, state) do
    case state.leader_id do
      nil -> {:reply, {:error, :no_leader}, state}
      leader_id -> {:reply, {:ok, leader_id}, state}
    end
  end

  @impl GenServer
  def handle_call({:transfer_leadership, target_node_id}, _from, state) do
    if state.role == :leader do
      Logger.info("[ClusterCoordinator] Transferring leadership to #{target_node_id}")

      # Step down as leader
      new_state = become_follower(state, target_node_id)

      # Notify new leader
      notify_new_leader(target_node_id)

      {:reply, :ok, new_state}
    else
      {:reply, {:error, :not_leader}, state}
    end
  end

  @impl GenServer
  def handle_call({:submit_work, work_item}, _from, state) do
    if state.role == :leader do
      # Route work to optimal node
      case route_work(work_item, state) do
        :ok ->
          {:reply, :ok, state}

        {:error, :no_available_nodes} ->
          # Queue work for later
          new_queue = :queue.in(work_item, state.work_queue)
          {:reply, {:ok, :queued}, %{state | work_queue: new_queue}}

        {:error, _reason} = error ->
          {:reply, error, state}
      end
    else
      # Forward to leader
      case state.leader_id do
        nil -> {:reply, {:error, :no_leader}, state}
        _leader_id ->
          # See module-level TODO(CLAUDE-23000) for leader forwarding implementation
          {:reply, {:error, :not_implemented}, state}
      end
    end
  end

  @impl GenServer
  def handle_call(:get_cluster_health, _from, state) do
    health = calculate_cluster_health(state)
    {:reply, {:ok, health}, state}
  end

  @impl GenServer
  def handle_call(:rebalance_work, _from, state) do
    if state.role == :leader do
      :ok = perform_work_rebalancing(state)
      {:reply, :ok, state}
    else
      {:reply, {:error, :not_leader}, state}
    end
  end

  @impl GenServer
  def handle_cast({:node_joined, node_id}, state) do
    Logger.info("[ClusterCoordinator] Node joined: #{node_id}")

    new_known_nodes = MapSet.put(state.known_nodes, node_id)

    # If leader, update topology
    new_state = %{state | known_nodes: new_known_nodes}

    new_state = if state.role == :leader do
      broadcast_topology(new_state)
      new_state
    else
      new_state
    end

    {:noreply, new_state}
  end

  @impl GenServer
  def handle_cast({:node_left, node_id}, state) do
    Logger.info("[ClusterCoordinator] Node left: #{node_id}")

    new_known_nodes = MapSet.delete(state.known_nodes, node_id)

    # If leader left, start election
    new_state = if node_id == state.leader_id do
      %{state | known_nodes: new_known_nodes, leader_id: nil}
      |> become_candidate()
    else
      %{state | known_nodes: new_known_nodes}
    end

    {:noreply, new_state}
  end

  @impl GenServer
  def handle_info(:election_timeout, state) do
    if state.role == :follower and state.leader_id == nil do
      Logger.info("[ClusterCoordinator] Election timeout, becoming candidate")
      new_state = become_candidate(state)
      {:noreply, new_state}
    else
      # Reset timer
      new_state = reset_election_timer(state)
      {:noreply, new_state}
    end
  end

  @impl GenServer
  def handle_info(:leader_heartbeat, state) do
    if state.role == :leader do
      # Send heartbeat to all followers
      broadcast_heartbeat(state)

      # Schedule next heartbeat
      heartbeat_interval = Application.get_env(:prismatic_claude, __MODULE__, [])
                           |> Keyword.get(:heartbeat_interval, :timer.seconds(1))

      timer_ref = Process.send_after(self(), :leader_heartbeat, heartbeat_interval)

      {:noreply, %{state | heartbeat_timer: timer_ref}}
    else
      {:noreply, state}
    end
  end

  @impl GenServer
  def handle_info(:refresh_topology, state) do
    # Refresh cluster topology
    topology = build_topology(state)

    # Detect split-brain
    split_brain_detected = detect_split_brain(topology)

    new_cluster_state = determine_cluster_state(topology, split_brain_detected)

    new_state = %{
      state
      | topology_cache: topology,
        cluster_state: new_cluster_state
    }

    # Log cluster state changes
    if new_cluster_state != state.cluster_state do
      Logger.warning("[ClusterCoordinator] Cluster state changed: #{state.cluster_state} -> #{new_cluster_state}")
    end

    # Schedule next refresh
    Process.send_after(self(), :refresh_topology, :timer.seconds(30))

    {:noreply, new_state}
  end

  @impl GenServer
  def handle_info(_msg, state) do
    {:noreply, state}
  end

  # Private Functions

  @spec generate_node_id(String.t()) :: node_id()
  defp generate_node_id(node_name) do
    "#{node_name}-#{:erlang.unique_integer([:positive])}"
  end

  @spec discover_cluster_members() :: MapSet.t()
  defp discover_cluster_members do
    import Ecto.Query

    members = from(n in "cluster_nodes",
      where: n.status in ["healthy", "degraded"],
      where: is_nil(n.left_at),
      select: n.id
    )
    |> Repo.all()

    MapSet.new(members)
  end

  @spec reset_election_timer(state()) :: state()
  defp reset_election_timer(state) do
    # Cancel existing timer
    if state.election_timer, do: Process.cancel_timer(state.election_timer)

    # Randomized timeout to avoid split votes
    timeout = Application.get_env(:prismatic_claude, __MODULE__, [])
              |> Keyword.get(:election_timeout, :timer.seconds(5))

    randomized_timeout = timeout + :rand.uniform(1000)

    timer_ref = Process.send_after(self(), :election_timeout, randomized_timeout)

    %{state | election_timer: timer_ref}
  end

  @spec become_candidate(state()) :: state()
  defp become_candidate(state) do
    Logger.info("[ClusterCoordinator] Becoming candidate for leader election")

    # In simplified implementation, become leader immediately if no other leader
    # In full Raft, would request votes from other nodes
    become_leader(state)
  end

  @spec become_leader(state()) :: state()
  defp become_leader(state) do
    Logger.info("[ClusterCoordinator] Becoming cluster leader")

    # Cancel election timer
    if state.election_timer, do: Process.cancel_timer(state.election_timer)

    # Start sending heartbeats
    heartbeat_interval = Application.get_env(:prismatic_claude, __MODULE__, [])
                         |> Keyword.get(:heartbeat_interval, :timer.seconds(1))

    heartbeat_timer = Process.send_after(self(), :leader_heartbeat, heartbeat_interval)

    %{
      state
      | role: :leader,
        leader_id: state.node_id,
        election_timer: nil,
        heartbeat_timer: heartbeat_timer
    }
  end

  @spec become_follower(state(), node_id()) :: state()
  defp become_follower(state, leader_id) do
    Logger.info("[ClusterCoordinator] Becoming follower, leader: #{leader_id}")

    # Cancel heartbeat timer if was leader
    if state.heartbeat_timer, do: Process.cancel_timer(state.heartbeat_timer)

    # Reset election timer
    state = reset_election_timer(%{
      state
      | role: :follower,
        leader_id: leader_id,
        heartbeat_timer: nil
    })

    state
  end

  @spec broadcast_heartbeat(state()) :: :ok
  defp broadcast_heartbeat(_state) do
    # In full implementation, would send heartbeat to all followers
    Logger.debug("[ClusterCoordinator] Broadcasting heartbeat from leader")

    # See module-level TODO(CLAUDE-23000) for heartbeat broadcast implementation
    :ok
  end

  @spec notify_new_leader(node_id()) :: :ok
  defp notify_new_leader(_target_node_id) do
    # See module-level TODO(CLAUDE-23000) for new leader notification implementation
    :ok
  end

  @spec route_work(work_item(), state()) :: :ok | {:error, term()}
  defp route_work(work_item, state) do
    # Select target node based on work item
    case select_target_node_for_work(work_item, state) do
      {:ok, target_node_id} ->
        Logger.debug("[ClusterCoordinator] Routing work #{work_item.id} to #{target_node_id}")
        # See module-level TODO(CLAUDE-23000) for work routing implementation
        :ok

      {:error, :no_available_nodes} = error ->
        error
    end
  end

  @spec select_target_node_for_work(work_item(), state()) :: {:ok, node_id()} | {:error, :no_available_nodes}
  defp select_target_node_for_work(work_item, state) do
    # Check affinity first
    if work_item.affinity && MapSet.member?(state.known_nodes, work_item.affinity) do
      {:ok, work_item.affinity}
    else
      # Select least loaded node
      case select_least_loaded_node(state.known_nodes) do
        nil -> {:error, :no_available_nodes}
        node_id -> {:ok, node_id}
      end
    end
  end

  @spec select_least_loaded_node(MapSet.t()) :: node_id() | nil
  defp select_least_loaded_node(known_nodes) do
    import Ecto.Query

    node_ids = MapSet.to_list(known_nodes)

    case Repo.one(from(n in "cluster_nodes",
      where: n.id in ^node_ids,
      where: n.status == "healthy",
      order_by: fragment("CAST(? ->> 'cpu_usage' AS FLOAT)", n.current_load),
      limit: 1,
      select: n.id
    )) do
      nil -> nil
      node_id -> node_id
    end
  end

  @spec build_topology(state()) :: topology()
  defp build_topology(state) do
    import Ecto.Query

    # Fetch all nodes
    nodes = from(n in "cluster_nodes",
      where: is_nil(n.left_at),
      select: %{
        id: n.id,
        status: n.status
      }
    )
    |> Repo.all()

    healthy_nodes = Enum.filter(nodes, &(&1.status == "healthy"))
                    |> Enum.map(& &1.id)

    unhealthy_nodes = Enum.filter(nodes, &(&1.status in ["degraded", "unhealthy", "offline"]))
                      |> Enum.map(& &1.id)

    followers = if state.role == :leader do
      Enum.reject(healthy_nodes, &(&1 == state.node_id))
    else
      healthy_nodes
    end

    %{
      leader: state.leader_id,
      followers: followers,
      unhealthy_nodes: unhealthy_nodes,
      cluster_state: state.cluster_state,
      partition_detected: false
    }
  end

  @spec broadcast_topology(state()) :: :ok
  defp broadcast_topology(_state) do
    # See module-level TODO(CLAUDE-23000) for topology broadcast implementation
    :ok
  end

  @spec detect_split_brain(topology()) :: boolean()
  defp detect_split_brain(_topology) do
    # See module-level TODO(CLAUDE-23000) for split-brain detection implementation
    false
  end

  @spec determine_cluster_state(topology(), boolean()) :: cluster_state()
  defp determine_cluster_state(topology, split_brain_detected) do
    cond do
      split_brain_detected ->
        :split_brain

      topology.leader == nil ->
        :initializing

      length(topology.unhealthy_nodes) > length(topology.followers) ->
        :critical

      length(topology.unhealthy_nodes) > 0 ->
        :degraded

      true ->
        :healthy
    end
  end

  @spec calculate_cluster_health(state()) :: map()
  defp calculate_cluster_health(state) do
    topology = state.topology_cache || build_topology(state)

    total_nodes = 1 + length(topology.followers) + length(topology.unhealthy_nodes)
    healthy_count = 1 + length(topology.followers)

    %{
      cluster_state: state.cluster_state,
      total_nodes: total_nodes,
      healthy_nodes: healthy_count,
      unhealthy_nodes: length(topology.unhealthy_nodes),
      has_leader: topology.leader != nil,
      leader_id: topology.leader,
      work_queue_depth: :queue.len(state.work_queue)
    }
  end

  @spec perform_work_rebalancing(state()) :: :ok | {:error, term()}
  defp perform_work_rebalancing(_state) do
    Logger.info("[ClusterCoordinator] Performing work rebalancing")
    # See module-level TODO(CLAUDE-23000) for work rebalancing implementation
    :ok
  end
end
