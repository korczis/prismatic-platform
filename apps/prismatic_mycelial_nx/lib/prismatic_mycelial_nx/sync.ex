defmodule PrismaticMycelialNx.Sync do
  @moduledoc """
  Streaming Data Synchronization System for Mycelial Networks.

  Comprehensive distributed synchronization with GenStage-based event streams,
  CRDT-based conflict resolution, and Raft-inspired consensus for critical decisions.

  ## Features

  - **Real-time Knowledge Propagation**: GenStage event streams for mycelial networks
  - **Conflict Resolution**: Vector clocks and CRDTs for eventual consistency
  - **Distributed Consensus**: Raft-inspired protocol for critical decisions
  - **Flow/Broadway Integration**: Pluggable into existing pipeline infrastructure
  - **Partition Tolerance**: Handles network splits gracefully

  ## Architecture

  ```
  +================================================================================+
  |                    STREAMING SYNC SYSTEM                                       |
  |================================================================================|
  |                                                                                |
  |  +-------------------+    +---------------------+    +----------------------+  |
  |  |  VECTOR CLOCKS    |    |  CRDT TYPES         |    |  KNOWLEDGE STATE     |  |
  |  |  - Causality      |    |  - GCounter         |    |  - Versioned Data    |  |
  |  |  - Ordering       |    |  - PNCounter        |    |  - Conflict Track    |  |
  |  |  - Merge          |    |  - GSet/ORSet       |    |  - Dependencies      |  |
  |  +-------------------+    |  - LWW/MVRegister   |    +----------------------+  |
  |                           +---------------------+                              |
  |                                                                                |
  |  +-------------------+    +---------------------+    +----------------------+  |
  |  |  STREAM PRODUCER  |    |  STREAM CONSUMER    |    |  COORDINATOR         |  |
  |  |  - Priority Queue |    |  - Batch Process    |    |  - Pipeline Mgmt     |  |
  |  |  - Backpressure   |    |  - Conflict Resolve |    |  - Node Registry     |  |
  |  |  - Deduplication  |    |  - Storage          |    |  - Sync Orchestrate  |  |
  |  +-------------------+    +---------------------+    +----------------------+  |
  |                                                                                |
  |  +-------------------+    +---------------------+                              |
  |  |  CONSENSUS        |    |  FLOW/BROADWAY      |                              |
  |  |  - Leader Elect   |    |  - Sync Flow        |                              |
  |  |  - Log Replicate  |    |  - Domain Pipeline  |                              |
  |  |  - Quorum Vote    |    |  - Batch Processing |                              |
  |  +-------------------+    +---------------------+                              |
  |                                                                                |
  +================================================================================+
  ```

  ## Quick Start

  ### Basic Synchronization

      # Start coordinator for a node
      {:ok, coordinator} = Sync.start_coordinator(
        node_id: "node-1",
        domains: [:osint, :nabla, :agent]
      )

      # Create and propagate knowledge
      state = Sync.create_knowledge(:osint, %{
        entity: "target.com",
        intel: %{source: "sig", confidence: 0.95}
      })

      :ok = Sync.propagate(coordinator, state)

  ### Using CRDTs

      # Counters
      counter = Sync.CRDT.GCounter.new("node-1")
      counter = Sync.CRDT.GCounter.increment(counter, 5)
      merged = Sync.CRDT.GCounter.merge(local_counter, remote_counter)

      # Sets with add/remove
      set = Sync.CRDT.ORSet.new("node-1")
      set = Sync.CRDT.ORSet.add(set, "item-1")
      set = Sync.CRDT.ORSet.remove(set, "item-1")

  ### Flow Integration

      # Create sync flow for a domain
      coordinator
      |> Sync.create_flow(:osint)
      |> Flow.map(&process_knowledge/1)
      |> Flow.partition(key: & &1.domain)
      |> Enum.to_list()

  ### Consensus for Critical Decisions

      # Start consensus group
      {:ok, consensus} = Sync.start_consensus(
        node_id: "node-1",
        cluster: ["node-1", "node-2", "node-3"]
      )

      # Propose configuration change
      {:ok, result} = Sync.propose(consensus, {:update_config, new_config})

  ## Performance

  | Component | Operation | Typical Latency |
  |-----------|-----------|-----------------|
  | VectorClock | increment | ~100ns |
  | VectorClock | merge | ~1us |
  | CRDT | merge | ~1-10us |
  | KnowledgeState | encode | ~5-50us |
  | StreamProducer | emit | ~10us |
  | Consensus | propose | ~5-20ms |

  ## Configuration

      config :prismatic_mycelial_nx, :sync,
        default_domains: [:osint, :nabla, :agent],
        max_buffer_size: 10_000,
        dedup_window_ms: 60_000,
        health_check_interval_ms: 5_000,
        anti_entropy_interval_ms: 300_000,
        consensus_election_timeout_ms: 150..300
  """

  alias PrismaticMycelialNx.Sync.{
    CRDT,
    Consensus,
    Coordinator,
    KnowledgeState,
    VectorClock
  }

  # Re-export submodules
  defdelegate new_vector_clock(node_id), to: VectorClock, as: :new

  # ============================================================================
  # Coordinator API
  # ============================================================================

  @doc """
  Starts a synchronization coordinator for a node.

  ## Options

  - `:node_id` - Unique identifier for this node (required)
  - `:domains` - List of knowledge domains to manage
  - `:storage` - Storage backend module
  - `:cluster` - List of cluster node IDs for consensus
  - `:auto_start_pipelines` - Start Flow pipelines automatically (default: true)

  ## Examples

      {:ok, coordinator} = Sync.start_coordinator(
        node_id: "node-1",
        domains: [:osint, :nabla]
      )
  """
  @spec start_coordinator(keyword()) :: {:ok, pid()} | {:error, term()}
  def start_coordinator(opts) do
    Coordinator.start_link(opts)
  end

  @doc """
  Propagates a knowledge state through the network.

  ## Examples

      :ok = Sync.propagate(coordinator, knowledge_state)
  """
  @spec propagate(pid() | atom(), KnowledgeState.t(), keyword()) :: :ok | {:error, term()}
  def propagate(coordinator, state, opts \\ []) do
    Coordinator.propagate(coordinator, state, opts)
  end

  @doc """
  Returns the synchronization status of a coordinator.

  ## Examples

      status = Sync.status(coordinator)
      status.online_nodes
      # => 3
  """
  @spec status(pid() | atom()) :: map()
  def status(coordinator) do
    Coordinator.status(coordinator)
  end

  # ============================================================================
  # Knowledge State API
  # ============================================================================

  @doc """
  Creates a new knowledge state.

  ## Parameters

  - `node_id` - Node identifier
  - `domain` - Knowledge domain (e.g., :osint, :nabla)
  - `data` - Knowledge data

  ## Options

  - `:id` - Custom state ID
  - `:dependencies` - List of dependency state IDs
  - `:metadata` - Additional metadata

  ## Examples

      state = Sync.create_knowledge("node-1", :osint, %{
        entity: "target.com",
        intel: %{source: "sig"}
      })
  """
  @spec create_knowledge(String.t(), atom(), term(), keyword()) :: KnowledgeState.t()
  def create_knowledge(node_id, domain, data, opts \\ []) do
    KnowledgeState.new(node_id, domain, Keyword.put(opts, :data, data))
  end

  @doc """
  Updates a knowledge state with new data.

  ## Examples

      updated = Sync.update_knowledge(state, %{new_field: "value"})
  """
  @spec update_knowledge(KnowledgeState.t(), term(), keyword()) :: KnowledgeState.t()
  def update_knowledge(state, new_data, opts \\ []) do
    KnowledgeState.update(state, new_data, opts)
  end

  @doc """
  Merges two knowledge states.

  ## Options

  - `:resolution` - Conflict resolution strategy (:lww, :merge, :manual, or function)

  ## Examples

      merged = Sync.merge_knowledge(local, remote)
      merged = Sync.merge_knowledge(local, remote, resolution: :lww)
  """
  @spec merge_knowledge(KnowledgeState.t(), KnowledgeState.t(), keyword()) :: KnowledgeState.t()
  def merge_knowledge(local, remote, opts \\ []) do
    KnowledgeState.merge(local, remote, opts)
  end

  @doc """
  Checks if a knowledge state has conflicts.

  ## Examples

      Sync.knowledge_conflicted?(state)
      # => true
  """
  @spec knowledge_conflicted?(KnowledgeState.t()) :: boolean()
  def knowledge_conflicted?(state) do
    KnowledgeState.conflicted?(state)
  end

  @doc """
  Resolves conflicts in a knowledge state.

  ## Examples

      resolved = Sync.resolve_knowledge(state, fn values ->
        Enum.max_by(values, & &1[:priority])
      end)
  """
  @spec resolve_knowledge(KnowledgeState.t(), (list() -> term())) :: KnowledgeState.t()
  def resolve_knowledge(state, resolver) do
    KnowledgeState.resolve(state, resolver)
  end

  # ============================================================================
  # Flow Integration API
  # ============================================================================

  @doc """
  Creates a Flow for processing synchronization events.

  ## Parameters

  - `coordinator` - Coordinator process
  - `domain` - Knowledge domain

  ## Options

  - `:stages` - Number of parallel stages
  - `:max_demand` - Maximum demand per stage

  ## Examples

      flow = Sync.create_flow(coordinator, :osint)
      |> Flow.map(&process/1)
      |> Enum.to_list()
  """
  @spec create_flow(pid() | atom(), atom(), keyword()) :: Flow.t()
  def create_flow(coordinator, domain, opts \\ []) do
    Coordinator.create_sync_flow(coordinator, domain, opts)
  end

  @doc """
  Starts a Broadway pipeline for a domain.

  ## Examples

      {:ok, pipeline} = Sync.start_broadway(coordinator, :nabla,
        processors: [default: [concurrency: 8]]
      )
  """
  @spec start_broadway(pid() | atom(), atom(), keyword()) :: {:ok, pid()} | {:error, term()}
  def start_broadway(coordinator, domain, opts \\ []) do
    Coordinator.start_broadway_pipeline(coordinator, domain, opts)
  end

  # ============================================================================
  # Consensus API
  # ============================================================================

  @doc """
  Starts a consensus group for critical decisions.

  ## Options

  - `:node_id` - This node's identifier (required)
  - `:cluster` - List of all node IDs in the cluster (required)
  - `:quorum` - Quorum type (:majority, :supermajority, :unanimous)

  ## Examples

      {:ok, consensus} = Sync.start_consensus(
        node_id: "node-1",
        cluster: ["node-1", "node-2", "node-3"]
      )
  """
  @spec start_consensus(keyword()) :: {:ok, pid()} | {:error, term()}
  def start_consensus(opts) do
    Consensus.start_link(opts)
  end

  @doc """
  Proposes a command for consensus.

  ## Examples

      {:ok, result} = Sync.propose(consensus, {:set, :key, "value"})
  """
  @spec propose(pid() | atom(), term(), pos_integer()) :: {:ok, term()} | {:error, term()}
  def propose(consensus, command, timeout \\ 5000) do
    Consensus.propose(consensus, command, timeout)
  end

  @doc """
  Reads the current consensus state.

  ## Examples

      {:ok, state} = Sync.read_consensus(consensus)
  """
  @spec read_consensus(pid() | atom(), keyword()) :: {:ok, term()}
  def read_consensus(consensus, opts \\ []) do
    Consensus.read(consensus, opts)
  end

  @doc """
  Checks if this node is the consensus leader.

  ## Examples

      Sync.is_leader?(consensus)
      # => true
  """
  @spec is_leader?(pid() | atom()) :: boolean()
  def is_leader?(consensus) do
    Consensus.is_leader?(consensus)
  end

  # ============================================================================
  # Utility Functions
  # ============================================================================

  @doc """
  Compares two vector clocks for ordering.

  ## Returns

  - `:before` - First clock happened before second
  - `:after` - First clock happened after second
  - `:concurrent` - Events are concurrent (conflict)
  - `:equal` - Clocks are identical

  ## Examples

      Sync.compare_clocks(clock_a, clock_b)
      # => :concurrent
  """
  @spec compare_clocks(VectorClock.t(), VectorClock.t()) :: :before | :after | :concurrent | :equal
  def compare_clocks(clock_a, clock_b) do
    VectorClock.compare(clock_a, clock_b)
  end

  @doc """
  Merges two vector clocks.

  ## Examples

      merged = Sync.merge_clocks(local_clock, remote_clock)
  """
  @spec merge_clocks(VectorClock.t(), VectorClock.t()) :: VectorClock.t()
  def merge_clocks(local, remote) do
    VectorClock.merge(local, remote)
  end

  @doc """
  Returns module references for CRDT types.

  ## Examples

      counter = Sync.crdt(:gcounter).new("node-1")
  """
  @spec crdt(atom()) :: module()
  def crdt(:gcounter), do: CRDT.GCounter
  def crdt(:pncounter), do: CRDT.PNCounter
  def crdt(:gset), do: CRDT.GSet
  def crdt(:orset), do: CRDT.ORSet
  def crdt(:lwwregister), do: CRDT.LWWRegister
  def crdt(:mvregister), do: CRDT.MVRegister
end
