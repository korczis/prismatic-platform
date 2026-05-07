defmodule PrismaticMycelialNx.Sync.Coordinator do
  @moduledoc """
  Central coordinator for mycelial network synchronization.

  Orchestrates knowledge propagation, conflict resolution, and distributed
  consensus across the mycelial network.

  ## Features

  - **Pipeline Management**: GenStage/Flow/Broadway integration
  - **Node Discovery**: Automatic cluster membership
  - **Partition Handling**: Network split tolerance
  - **Health Monitoring**: Node liveness tracking
  - **Sync Orchestration**: Coordinated state synchronization

  ## Architecture

  ```
  +================================================================================+
  |                      SYNC COORDINATOR                                          |
  |================================================================================|
  |                                                                                |
  |  +-------------------+    +---------------------+    +----------------------+  |
  |  |  PIPELINE MANAGER |    |   NODE REGISTRY     |    |  SYNC ORCHESTRATOR   |  |
  |  |  - Producer Pool  |    |   - Membership      |    |  - Full Sync         |  |
  |  |  - Consumer Pool  |    |   - Health Checks   |    |  - Delta Sync        |  |
  |  |  - Flow Router    |    |   - Partition Detect|    |  - Anti-Entropy      |  |
  |  +-------------------+    +---------------------+    +----------------------+  |
  |                                                                                |
  |  +-------------------+    +---------------------+    +----------------------+  |
  |  |  MESSAGE ROUTER   |    |  CONFLICT HANDLER   |    |  METRICS COLLECTOR   |  |
  |  |  - Domain Routing |    |  - Auto Resolution  |    |  - Latency           |  |
  |  |  - Priority Queue |    |  - Manual Queue     |    |  - Throughput        |  |
  |  |  - Load Balance   |    |  - Escalation       |    |  - Consistency       |  |
  |  +-------------------+    +---------------------+    +----------------------+  |
  |                                                                                |
  +================================================================================+
  ```

  ## Usage

      # Start coordinator
      {:ok, coordinator} = Coordinator.start_link(
        name: :mycelial_sync,
        node_id: "node-1",
        domains: [:osint, :nabla, :agent],
        storage: MyApp.KnowledgeStore
      )

      # Propagate knowledge
      :ok = Coordinator.propagate(coordinator, knowledge_state)

      # Request sync from peers
      :ok = Coordinator.request_sync(coordinator, ["state-1", "state-2"])

      # Get sync status
      status = Coordinator.status(coordinator)

  ## Integration with Flow

      # Create sync flow
      flow = Coordinator.create_sync_flow(coordinator, :osint)
      |> Flow.map(&process_knowledge/1)
      |> Flow.run()

  ## Integration with Broadway

      # Start Broadway pipeline
      {:ok, _} = Coordinator.start_broadway_pipeline(coordinator, :nabla,
        processors: [default: [concurrency: 8]]
      )
  """

  use GenServer

  require Logger

  alias PrismaticMycelialNx.Sync.{
    StreamProducer,
    StreamConsumer,
    KnowledgeState,
    VectorClock,
    Consensus
  }

  # Pipeline integrations (used in start_broadway_for_domain)
  # alias PrismaticMycelialNx.Pipeline.Event
  # alias PrismaticMycelialNx.Broadway.Pipeline, as: BroadwayPipeline

  @type node_id :: String.t()
  @type domain :: atom()
  @type sync_mode :: :full | :delta | :anti_entropy

  @type node_info :: %{
          node_id: node_id(),
          status: :online | :offline | :suspect,
          last_seen: DateTime.t(),
          domains: [domain()],
          vector_clock: VectorClock.t()
        }

  @type state :: %{
          node_id: node_id(),
          domains: [domain()],
          storage: module() | nil,
          producers: %{domain() => pid()},
          consumers: %{domain() => pid()},
          nodes: %{node_id() => node_info()},
          consensus: pid() | nil,
          sync_in_progress: MapSet.t(),
          stats: map(),
          config: map()
        }

  # ============================================================================
  # Constants
  # ============================================================================

  @default_health_check_interval 5_000
  @default_sync_interval 30_000
  @default_anti_entropy_interval 300_000

  # ============================================================================
  # Client API
  # ============================================================================

  @doc """
  Starts the synchronization coordinator.

  ## Options

  - `:name` - Process name (optional)
  - `:node_id` - This node's identifier (required)
  - `:domains` - List of knowledge domains to manage
  - `:storage` - Storage backend module
  - `:cluster` - Initial cluster nodes for consensus
  - `:auto_start_pipelines` - Start Flow pipelines automatically (default: true)

  ## Examples

      {:ok, pid} = Coordinator.start_link(
        name: :mycelial_sync,
        node_id: "node-1",
        domains: [:osint, :nabla]
      )
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts) do
    name = Keyword.get(opts, :name)
    gen_opts = if name, do: [name: name], else: []
    GenServer.start_link(__MODULE__, opts, gen_opts)
  end

  @doc """
  Propagates a knowledge state to peers.

  ## Parameters

  - `coordinator` - Coordinator process
  - `state` - Knowledge state to propagate
  - `opts` - Options:
    - `:priority` - Priority level (1-10)
    - `:targets` - Specific target nodes (default: all)

  ## Examples

      :ok = Coordinator.propagate(coordinator, knowledge_state)
  """
  @spec propagate(GenServer.server(), KnowledgeState.t(), keyword()) :: :ok | {:error, term()}
  def propagate(coordinator, %KnowledgeState{} = state, opts \\ []) do
    GenServer.call(coordinator, {:propagate, state, opts}, 5_000)
  end

  @doc """
  Requests synchronization of specific states.

  ## Examples

      :ok = Coordinator.request_sync(coordinator, ["state-1", "state-2"])
  """
  @spec request_sync(GenServer.server(), [String.t()]) :: :ok
  def request_sync(coordinator, state_ids) when is_list(state_ids) do
    GenServer.cast(coordinator, {:request_sync, state_ids})
  end

  @doc """
  Triggers a full synchronization with peers.

  ## Options

  - `:domain` - Specific domain to sync (default: all)
  - `:target_nodes` - Specific nodes to sync with

  ## Examples

      :ok = Coordinator.full_sync(coordinator, domain: :osint)
  """
  @spec full_sync(GenServer.server(), keyword()) :: :ok
  def full_sync(coordinator, opts \\ []) do
    GenServer.cast(coordinator, {:full_sync, opts})
  end

  @doc """
  Registers a new node in the cluster.

  ## Examples

      :ok = Coordinator.register_node(coordinator, "node-2", [:osint, :nabla])
  """
  @spec register_node(GenServer.server(), node_id(), [domain()]) :: :ok
  def register_node(coordinator, node_id, domains \\ []) do
    GenServer.call(coordinator, {:register_node, node_id, domains}, 5_000)
  end

  @doc """
  Removes a node from the cluster.

  ## Examples

      :ok = Coordinator.unregister_node(coordinator, "node-2")
  """
  @spec unregister_node(GenServer.server(), node_id()) :: :ok
  def unregister_node(coordinator, node_id) do
    GenServer.call(coordinator, {:unregister_node, node_id}, 5_000)
  end

  @doc """
  Returns the current synchronization status.

  ## Examples

      status = Coordinator.status(coordinator)
  """
  @spec status(GenServer.server()) :: map()
  def status(coordinator) do
    GenServer.call(coordinator, :status, 5_000)
  end

  @doc """
  Returns coordinator statistics.

  ## Examples

      stats = Coordinator.stats(coordinator)
  """
  @spec stats(GenServer.server()) :: map()
  def stats(coordinator) do
    GenServer.call(coordinator, :stats, 5_000)
  end

  @doc """
  Creates a Flow for synchronization processing.

  ## Parameters

  - `coordinator` - Coordinator process
  - `domain` - Domain to create flow for
  - `opts` - Flow options

  ## Returns

  Flow.t() connected to the domain's producer.

  ## Examples

      flow = Coordinator.create_sync_flow(coordinator, :osint)
      |> Flow.map(&process/1)
      |> Enum.to_list()
  """
  @spec create_sync_flow(GenServer.server(), domain(), keyword()) :: Flow.t()
  def create_sync_flow(coordinator, domain, opts \\ []) do
    {:ok, producer} = GenServer.call(coordinator, {:get_producer, domain}, 5_000)

    stages = Keyword.get(opts, :stages, System.schedulers_online())
    max_demand = Keyword.get(opts, :max_demand, 100)

    [{producer, max_demand: max_demand}]
    |> Flow.from_stages(stages: stages)
  end

  @doc """
  Starts a Broadway pipeline for a domain.

  ## Parameters

  - `coordinator` - Coordinator process
  - `domain` - Domain for the pipeline
  - `opts` - Broadway configuration options

  ## Examples

      {:ok, _} = Coordinator.start_broadway_pipeline(coordinator, :nabla,
        processors: [default: [concurrency: 8]]
      )
  """
  @spec start_broadway_pipeline(GenServer.server(), domain(), keyword()) ::
          {:ok, pid()} | {:error, term()}
  def start_broadway_pipeline(coordinator, domain, opts \\ []) do
    GenServer.call(coordinator, {:start_broadway, domain, opts}, 5_000)
  end

  @doc """
  Stops the coordinator.
  """
  @spec stop(GenServer.server()) :: :ok
  def stop(coordinator) do
    GenServer.stop(coordinator, :normal)
  end

  # ============================================================================
  # GenServer Callbacks
  # ============================================================================

  @impl true
  def init(opts) do
    node_id = Keyword.fetch!(opts, :node_id)
    domains = Keyword.get(opts, :domains, [:default])
    storage = Keyword.get(opts, :storage)
    cluster = Keyword.get(opts, :cluster, [node_id])
    auto_start = Keyword.get(opts, :auto_start_pipelines, true)

    state = %{
      node_id: to_string(node_id),
      domains: domains,
      storage: storage,
      producers: %{},
      consumers: %{},
      nodes: %{},
      consensus: nil,
      sync_in_progress: MapSet.new(),
      stats: init_stats(),
      config: %{
        health_check_interval: Keyword.get(opts, :health_check_interval, @default_health_check_interval),
        sync_interval: Keyword.get(opts, :sync_interval, @default_sync_interval),
        anti_entropy_interval: Keyword.get(opts, :anti_entropy_interval, @default_anti_entropy_interval)
      }
    }

    # Start consensus if cluster has multiple nodes
    state =
      if length(cluster) > 1 do
        {:ok, consensus} = Consensus.start_link(
          node_id: node_id,
          cluster: cluster
        )
        %{state | consensus: consensus}
      else
        state
      end

    # Auto-start pipelines if configured
    state =
      if auto_start do
        start_domain_pipelines(state)
      else
        state
      end

    # Schedule periodic tasks
    schedule_health_check(state)
    schedule_anti_entropy(state)

    Logger.info("[Coordinator] Started for node #{node_id} with domains #{inspect(domains)}")

    {:ok, state}
  end

  @impl true
  def handle_call({:propagate, knowledge_state, opts}, _from, state) do
    domain = knowledge_state.domain
    priority = Keyword.get(opts, :priority, 2)

    case Map.get(state.producers, domain) do
      nil ->
        {:reply, {:error, :domain_not_found}, state}

      producer ->
        result = StreamProducer.emit(producer, :local_change, knowledge_state, priority: priority)
        state = update_stats(state, :propagated)
        {:reply, result, state}
    end
  end

  @impl true
  def handle_call({:register_node, node_id, domains}, _from, state) do
    node_info = %{
      node_id: to_string(node_id),
      status: :online,
      last_seen: DateTime.utc_now() |> DateTime.truncate(:second),
      domains: domains,
      vector_clock: VectorClock.new(node_id)
    }

    nodes = Map.put(state.nodes, to_string(node_id), node_info)
    {:reply, :ok, %{state | nodes: nodes}}
  end

  @impl true
  def handle_call({:unregister_node, node_id}, _from, state) do
    nodes = Map.delete(state.nodes, to_string(node_id))
    {:reply, :ok, %{state | nodes: nodes}}
  end

  @impl true
  def handle_call(:status, _from, state) do
    status = %{
      node_id: state.node_id,
      domains: state.domains,
      cluster_size: map_size(state.nodes) + 1,
      online_nodes: count_online_nodes(state),
      sync_in_progress: MapSet.size(state.sync_in_progress),
      producers: map_size(state.producers),
      consumers: map_size(state.consumers),
      consensus_leader: get_consensus_leader(state)
    }

    {:reply, status, state}
  end

  @impl true
  def handle_call(:stats, _from, state) do
    {:reply, state.stats, state}
  end

  @impl true
  def handle_call({:get_producer, domain}, _from, state) do
    case Map.get(state.producers, domain) do
      nil ->
        # Create producer on demand
        {:ok, producer} = start_producer(state.node_id, domain)
        producers = Map.put(state.producers, domain, producer)
        {:reply, {:ok, producer}, %{state | producers: producers}}

      producer ->
        {:reply, {:ok, producer}, state}
    end
  end

  @impl true
  def handle_call({:start_broadway, domain, opts}, _from, state) do
    case start_broadway_for_domain(state, domain, opts) do
      {:ok, pid} ->
        {:reply, {:ok, pid}, state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_cast({:request_sync, state_ids}, state) do
    # Request sync from all known nodes
    Enum.each(state.nodes, fn {_node_id, node_info} ->
      if node_info.status == :online do
        send_sync_request(node_info, state_ids)
      end
    end)

    sync_in_progress = Enum.reduce(state_ids, state.sync_in_progress, &MapSet.put(&2, &1))
    {:noreply, %{state | sync_in_progress: sync_in_progress}}
  end

  @impl true
  def handle_cast({:full_sync, opts}, state) do
    domain = Keyword.get(opts, :domain)
    target_nodes = Keyword.get(opts, :target_nodes, Map.keys(state.nodes))

    # Initiate full sync with specified nodes
    Enum.each(target_nodes, fn node_id ->
      case Map.get(state.nodes, node_id) do
        %{status: :online} = node_info ->
          send_full_sync_request(node_info, domain)

        _ ->
          :ok
      end
    end)

    state = update_stats(state, :full_sync_initiated)
    {:noreply, state}
  end

  @impl true
  def handle_info(:health_check, state) do
    # Check health of all known nodes
    now = DateTime.utc_now()

    nodes =
      Enum.reduce(state.nodes, state.nodes, fn {node_id, info}, acc ->
        # Mark as suspect if not seen for 3 intervals
        time_since_seen = DateTime.diff(now, info.last_seen, :millisecond)
        threshold = state.config.health_check_interval * 3

        new_status =
          cond do
            time_since_seen < state.config.health_check_interval -> :online
            time_since_seen < threshold -> :suspect
            true -> :offline
          end

        if new_status != info.status do
          Logger.info("[Coordinator] Node #{node_id} status: #{info.status} -> #{new_status}")
        end

        Map.put(acc, node_id, %{info | status: new_status})
      end)

    schedule_health_check(state)
    {:noreply, %{state | nodes: nodes}}
  end

  @impl true
  def handle_info(:anti_entropy, state) do
    # Periodic anti-entropy synchronization
    Logger.debug("[Coordinator] Running anti-entropy sync")

    online_nodes =
      state.nodes
      |> Enum.filter(fn {_id, info} -> info.status == :online end)
      |> Enum.map(fn {id, _} -> id end)

    # Pick random peer for each domain
    Enum.each(state.domains, fn domain ->
      case Enum.take_random(online_nodes, 1) do
        [peer_id] ->
          node_info = Map.get(state.nodes, peer_id)
          send_anti_entropy_request(node_info, domain)

        [] ->
          :ok
      end
    end)

    schedule_anti_entropy(state)
    state = update_stats(state, :anti_entropy_run)
    {:noreply, state}
  end

  @impl true
  def handle_info({:sync_response, _from_node, states}, state) do
    # Process incoming sync response
    Enum.each(states, fn knowledge_state ->
      case Map.get(state.producers, knowledge_state.domain) do
        nil -> :ok
        producer -> StreamProducer.emit(producer, :remote_change, knowledge_state)
      end
    end)

    # Remove from in-progress
    completed_ids = Enum.map(states, & &1.id)
    sync_in_progress = Enum.reduce(completed_ids, state.sync_in_progress, &MapSet.delete(&2, &1))

    state = update_stats(state, {:sync_received, length(states)})
    {:noreply, %{state | sync_in_progress: sync_in_progress}}
  end

  @impl true
  def handle_info({:node_heartbeat, node_id}, state) do
    # Update node last_seen
    nodes =
      case Map.get(state.nodes, node_id) do
        nil -> state.nodes
        info ->
          Map.put(state.nodes, node_id, %{info |
            last_seen: DateTime.utc_now() |> DateTime.truncate(:second),
            status: :online
          })
      end

    {:noreply, %{state | nodes: nodes}}
  end

  @impl true
  def handle_info(_msg, state) do
    {:noreply, state}
  end

  # ============================================================================
  # Pipeline Management
  # ============================================================================

  defp start_domain_pipelines(state) do
    Enum.reduce(state.domains, state, fn domain, acc ->
      # Start producer
      {:ok, producer} = start_producer(acc.node_id, domain)

      # Start consumer
      {:ok, consumer} = start_consumer(acc.node_id, domain, producer, acc.storage)

      acc
      |> put_in([:producers, domain], producer)
      |> put_in([:consumers, domain], consumer)
    end)
  end

  defp start_producer(node_id, domain) do
    StreamProducer.start_link(
      node_id: node_id,
      domains: [domain],
      name: :"#{node_id}_#{domain}_producer"
    )
  end

  defp start_consumer(node_id, domain, producer, storage) do
    StreamConsumer.start_link(
      node_id: node_id,
      subscribe_to: [producer],
      storage: storage,
      name: :"#{node_id}_#{domain}_consumer"
    )
  end

  defp start_broadway_for_domain(state, domain, opts) do
    producer = Map.get(state.producers, domain)

    if producer do
      pipeline_name = :"#{state.node_id}_#{domain}_broadway"

      broadway_opts = Keyword.merge(
        [
          name: pipeline_name,
          producers: [manual: []],
          processors: Keyword.get(opts, :processors, [default: [concurrency: 4]]),
          batchers: Keyword.get(opts, :batchers, [default: [batch_size: 50]])
        ],
        opts
      )

      # Create a simple Broadway module dynamically
      module = Module.concat([PrismaticMycelialNx.Sync.Broadway, Macro.camelize(to_string(domain))])

      unless Code.ensure_loaded?(module) do
        defmodule module do
          use Broadway

          @impl true
          def handle_message(_processor, message, _context) do
            message
          end

          @impl true
          def handle_batch(_batcher, messages, _batch_info, _context) do
            messages
          end
        end
      end

      Broadway.start_link(module, broadway_opts)
    else
      {:error, :producer_not_found}
    end
  end

  # ============================================================================
  # Sync Communication (Placeholders)
  # ============================================================================

  defp send_sync_request(_node_info, _state_ids) do
    # Would send over network
    :ok
  end

  defp send_full_sync_request(_node_info, _domain) do
    # Would send over network
    :ok
  end

  defp send_anti_entropy_request(_node_info, _domain) do
    # Would send over network
    :ok
  end

  # ============================================================================
  # Helpers
  # ============================================================================

  defp schedule_health_check(state) do
    Process.send_after(self(), :health_check, state.config.health_check_interval)
  end

  defp schedule_anti_entropy(state) do
    Process.send_after(self(), :anti_entropy, state.config.anti_entropy_interval)
  end

  defp count_online_nodes(state) do
    state.nodes
    |> Enum.count(fn {_id, info} -> info.status == :online end)
  end

  defp get_consensus_leader(%{consensus: nil}), do: nil

  defp get_consensus_leader(%{consensus: consensus}) do
    Consensus.leader(consensus)
  end

  defp init_stats do
    %{
      propagated: 0,
      sync_received: 0,
      full_syncs_initiated: 0,
      anti_entropy_runs: 0,
      started_at: System.monotonic_time(:millisecond)
    }
  end

  defp update_stats(state, :propagated) do
    put_in(state, [:stats, :propagated], state.stats.propagated + 1)
  end

  defp update_stats(state, {:sync_received, count}) do
    put_in(state, [:stats, :sync_received], state.stats.sync_received + count)
  end

  defp update_stats(state, :full_sync_initiated) do
    put_in(state, [:stats, :full_syncs_initiated], state.stats.full_syncs_initiated + 1)
  end

  defp update_stats(state, :anti_entropy_run) do
    put_in(state, [:stats, :anti_entropy_runs], state.stats.anti_entropy_runs + 1)
  end
end
