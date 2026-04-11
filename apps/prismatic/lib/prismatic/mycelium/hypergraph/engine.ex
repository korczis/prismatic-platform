defmodule Prismatic.Mycelium.Hypergraph.Engine do
  @moduledoc """
  Mycelial Hypergraph Intelligence Engine - Generation 2.0

  This module implements hypergraph-based pattern representation and intelligence
  for the mycelial network, enabling multi-node relationship mapping and
  higher-order pattern detection.

  ## Architecture

  ```
  +------------------------------------------------------------------+
  |                   HYPERGRAPH INTELLIGENCE ENGINE                  |
  +------------------------------------------------------------------+
  |                                                                   |
  |  +-------------------+    +-------------------+                   |
  |  | Hyperedge Store   |    | Node Registry     |                   |
  |  | (Multi-Node Rel)  |    | (Entity Tracking) |                   |
  |  +--------+----------+    +--------+----------+                   |
  |           |                        |                              |
  |           v                        v                              |
  |  +-------------------------------------------+                    |
  |  |          Hypergraph Core                  |                    |
  |  |   (Incidence Matrix, Adjacency Tensor)    |                    |
  |  +---------------------+---------------------+                    |
  |                        |                                          |
  |            +-----------+-----------+                              |
  |            v                       v                              |
  |  +-------------------+    +-------------------+                   |
  |  | Pattern Detector  |    | Temporal Memory   |                   |
  |  | (Higher-Order)    |    | (Event Sequences) |                   |
  |  +-------------------+    +-------------------+                   |
  |            |                       |                              |
  |            v                       v                              |
  |  +-------------------------------------------+                    |
  |  |        Intelligence Substrate             |                    |
  |  |   (Cross-Domain, Emergent Patterns)       |                    |
  |  +-------------------------------------------+                    |
  +------------------------------------------------------------------+
  ```

  ## Hypergraph Concepts

  - **Hyperedge**: Connects 2 or more nodes (vs. regular edges connecting exactly 2)
  - **Incidence**: A node is incident to a hyperedge if it's part of the connection
  - **Higher-Order Patterns**: Patterns involving groups of related entities

  ## Capabilities

  1. **Multi-Node Relationships** - Model N-ary relationships naturally
  2. **Higher-Order Patterns** - Detect complex group behaviors
  3. **Temporal Memory** - Track event sequences over time
  4. **Cross-Domain Linking** - Connect patterns across domains
  5. **Emergent Intelligence** - Identify collective behaviors

  ## Usage

  ```elixir
  # Start the hypergraph engine
  {:ok, _pid} = Prismatic.Mycelium.Hypergraph.Engine.start_link()

  # Add a hyperedge connecting multiple nodes
  {:ok, edge_id} = Engine.add_hyperedge([
    {:agent, "osint-commander"},
    {:agent, "email-specialist"},
    {:domain, "investigations"},
    {:pattern, "email_investigation"}
  ], %{type: :collaboration, strength: 0.9})

  # Find patterns involving a node
  {:ok, patterns} = Engine.find_patterns({:agent, "osint-commander"})

  # Detect higher-order patterns
  {:ok, higher_order} = Engine.detect_higher_order_patterns()
  ```
  """

  use GenServer
  require Logger

  # alias Prismatic.Mycelium.Hypergraph.TemporalMemory # Unused alias - commented out

  # ETS tables
  @nodes_table :hypergraph_nodes
  @edges_table :hypergraph_edges
  @incidence_table :hypergraph_incidence

  # Configuration
  @max_edge_size 10
  @temporal_window_hours 24
  @pattern_threshold 0.5

  defstruct [
    :engine_id,
    :started_at,
    :config,
    :node_index,
    :edge_index,
    :domain_partitions,
    :temporal_memory,
    :metrics
  ]

  @type node_ref :: {atom(), String.t()}
  @type hyperedge_id :: String.t()
  @type edge_weight :: float()

  @type hyperedge :: %{
          id: hyperedge_id(),
          nodes: [node_ref()],
          weight: edge_weight(),
          metadata: map(),
          created_at: DateTime.t(),
          last_activated: DateTime.t(),
          activation_count: non_neg_integer()
        }

  @type pattern :: %{
          type: atom(),
          nodes: [node_ref()],
          edges: [hyperedge_id()],
          confidence: float(),
          detected_at: DateTime.t(),
          metadata: map()
        }

  # ============================================================================
  # Client API
  # ============================================================================

  @doc """
  Start the Hypergraph Engine.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Add a node to the hypergraph.

  ## Parameters

  - `node_ref` - Tuple of {type, id}
  - `metadata` - Optional node metadata

  ## Returns

  - `{:ok, node_ref}` - Node added
  """
  @spec add_node(node_ref(), map()) :: {:ok, node_ref()} | {:error, term()}
  def add_node(node_ref, metadata \\ %{}) do
    GenServer.call(__MODULE__, {:add_node, node_ref, metadata}, 15_000)
  end

  @doc """
  Add a hyperedge connecting multiple nodes.

  ## Parameters

  - `nodes` - List of node references
  - `metadata` - Edge metadata including :type, :weight

  ## Returns

  - `{:ok, hyperedge_id}` - Hyperedge created
  """
  @spec add_hyperedge([node_ref()], map()) :: {:ok, hyperedge_id()} | {:error, term()}
  def add_hyperedge(nodes, metadata \\ %{}) do
    if Enum.count(nodes) >= 2 do
      GenServer.call(__MODULE__, {:add_hyperedge, nodes, metadata}, 15_000)
    else
      {:error, :insufficient_nodes}
    end
  end

  @doc """
  Remove a hyperedge.
  """
  @spec remove_hyperedge(hyperedge_id()) :: :ok | {:error, term()}
  def remove_hyperedge(edge_id) do
    GenServer.call(__MODULE__, {:remove_hyperedge, edge_id}, 15_000)
  end

  @doc """
  Get all hyperedges incident to a node.

  ## Parameters

  - `node_ref` - Node reference

  ## Returns

  - `{:ok, [hyperedge]}` - List of incident hyperedges
  """
  @spec get_incident_edges(node_ref()) :: {:ok, [hyperedge()]} | {:error, term()}
  def get_incident_edges(node_ref) do
    GenServer.call(__MODULE__, {:get_incident_edges, node_ref}, 15_000)
  end

  @doc """
  Get all neighbors of a node (nodes sharing at least one hyperedge).

  ## Parameters

  - `node_ref` - Node reference
  - `opts` - Options including :min_weight, :edge_type

  ## Returns

  - `{:ok, [node_ref]}` - List of neighbor nodes
  """
  @spec get_neighbors(node_ref(), keyword()) :: {:ok, [node_ref()]} | {:error, term()}
  def get_neighbors(node_ref, opts \\ []) do
    GenServer.call(__MODULE__, {:get_neighbors, node_ref, opts}, 15_000)
  end

  @doc """
  Find patterns involving a node.

  ## Parameters

  - `node_ref` - Node reference
  - `opts` - Options including :pattern_types, :min_confidence

  ## Returns

  - `{:ok, [pattern]}` - Detected patterns
  """
  @spec find_patterns(node_ref(), keyword()) :: {:ok, [pattern()]} | {:error, term()}
  def find_patterns(node_ref, opts \\ []) do
    GenServer.call(__MODULE__, {:find_patterns, node_ref, opts}, 30_000)
  end

  @doc """
  Detect higher-order patterns across the hypergraph.

  ## Parameters

  - `opts` - Detection options

  ## Returns

  - `{:ok, [pattern]}` - Higher-order patterns
  """
  @spec detect_higher_order_patterns(keyword()) :: {:ok, [pattern()]} | {:error, term()}
  def detect_higher_order_patterns(opts \\ []) do
    GenServer.call(__MODULE__, {:detect_higher_order_patterns, opts}, 60_000)
  end

  @doc """
  Activate a hyperedge (record usage).
  """
  @spec activate_edge(hyperedge_id()) :: :ok
  def activate_edge(edge_id) do
    GenServer.cast(__MODULE__, {:activate_edge, edge_id})
  end

  @doc """
  Record a temporal event for pattern tracking.
  """
  @spec record_event(atom(), map()) :: :ok
  def record_event(event_type, event_data) do
    GenServer.cast(__MODULE__, {:record_event, event_type, event_data})
  end

  @doc """
  Get temporal patterns from event sequences.
  """
  @spec get_temporal_patterns(keyword()) :: {:ok, list()} | {:error, term()}
  def get_temporal_patterns(opts \\ []) do
    GenServer.call(__MODULE__, {:get_temporal_patterns, opts}, 30_000)
  end

  @doc """
  Query the hypergraph with a pattern specification.

  ## Parameters

  - `pattern_spec` - Pattern to match

  ## Returns

  - `{:ok, [match]}` - Matching subgraphs
  """
  @spec query(map()) :: {:ok, list()} | {:error, term()}
  def query(pattern_spec) do
    GenServer.call(__MODULE__, {:query, pattern_spec}, 30_000)
  end

  @doc """
  Get hypergraph statistics.
  """
  @spec get_stats() :: {:ok, map()}
  def get_stats do
    GenServer.call(__MODULE__, :get_stats, 5_000)
  end

  @doc """
  Compute centrality measure for a node.
  """
  @spec compute_centrality(node_ref()) :: {:ok, float()} | {:error, term()}
  def compute_centrality(node_ref) do
    GenServer.call(__MODULE__, {:compute_centrality, node_ref}, 15_000)
  end

  # ============================================================================
  # GenServer Implementation
  # ============================================================================

  @impl true
  def init(opts) do
    engine_id = "hypergraph-#{:rand.uniform(100_000)}"

    # Initialize ETS tables
    :ets.new(@nodes_table, [:set, :named_table, :public, read_concurrency: true])
    :ets.new(@edges_table, [:set, :named_table, :public, read_concurrency: true])
    :ets.new(@incidence_table, [:bag, :named_table, :public, read_concurrency: true])

    state = %__MODULE__{
      engine_id: engine_id,
      started_at: DateTime.utc_now() |> DateTime.truncate(:second),
      config: %{
        max_edge_size: Keyword.get(opts, :max_edge_size, @max_edge_size),
        temporal_window_hours: Keyword.get(opts, :temporal_window_hours, @temporal_window_hours),
        pattern_threshold: Keyword.get(opts, :pattern_threshold, @pattern_threshold)
      },
      node_index: %{},
      edge_index: %{},
      domain_partitions: %{},
      temporal_memory: [],
      metrics: %{
        nodes_added: 0,
        edges_added: 0,
        edges_activated: 0,
        patterns_detected: 0,
        queries_executed: 0,
        events_recorded: 0
      }
    }

    Logger.info("[HypergraphEngine] Initialized: #{engine_id}")

    # Schedule maintenance
    schedule_maintenance()

    {:ok, state}
  end

  @impl true
  def handle_call({:add_node, node_ref, metadata}, _from, state) do
    {type, id} = node_ref

    node_data = %{
      ref: node_ref,
      type: type,
      id: id,
      metadata: metadata,
      created_at: DateTime.utc_now() |> DateTime.truncate(:second),
      incident_edges: []
    }

    :ets.insert(@nodes_table, {node_ref, node_data})

    # Update domain partition
    new_partitions = Map.update(state.domain_partitions, type, [node_ref], &[node_ref | &1])

    new_metrics = %{state.metrics | nodes_added: state.metrics.nodes_added + 1}
    new_state = %{state | domain_partitions: new_partitions, metrics: new_metrics}

    {:reply, {:ok, node_ref}, new_state}
  end

  @impl true
  def handle_call({:add_hyperedge, nodes, metadata}, _from, state) do
    if Enum.count(nodes) > state.config.max_edge_size do
      {:reply, {:error, :edge_too_large}, state}
    else
      edge_id = generate_edge_id()

      edge = %{
        id: edge_id,
        nodes: nodes,
        weight: Map.get(metadata, :weight, 1.0),
        metadata: metadata,
        created_at: DateTime.utc_now() |> DateTime.truncate(:second),
        last_activated: DateTime.utc_now() |> DateTime.truncate(:second),
        activation_count: 0
      }

      # Store edge
      :ets.insert(@edges_table, {edge_id, edge})

      # Create incidence entries
      Enum.each(nodes, fn node_ref ->
        :ets.insert(@incidence_table, {node_ref, edge_id})

        # Ensure node exists
        case :ets.lookup(@nodes_table, node_ref) do
          [] ->
            # Auto-create node
            {type, id} = node_ref

            node_data = %{
              ref: node_ref,
              type: type,
              id: id,
              metadata: %{},
              created_at: DateTime.utc_now() |> DateTime.truncate(:second),
              incident_edges: [edge_id]
            }

            :ets.insert(@nodes_table, {node_ref, node_data})

          [{^node_ref, existing_node}] ->
            updated_node = %{
              existing_node
              | incident_edges: [edge_id | existing_node.incident_edges]
            }

            :ets.insert(@nodes_table, {node_ref, updated_node})
        end
      end)

      new_metrics = %{state.metrics | edges_added: state.metrics.edges_added + 1}

      Logger.debug(
        "[HypergraphEngine] Added hyperedge #{edge_id} connecting #{Enum.count(nodes)} nodes"
      )

      {:reply, {:ok, edge_id}, %{state | metrics: new_metrics}}
    end
  end

  @impl true
  def handle_call({:remove_hyperedge, edge_id}, _from, state) do
    case :ets.lookup(@edges_table, edge_id) do
      [] ->
        {:reply, {:error, :edge_not_found}, state}

      [{^edge_id, edge}] ->
        # Remove incidence entries
        Enum.each(edge.nodes, fn node_ref ->
          :ets.delete_object(@incidence_table, {node_ref, edge_id})
        end)

        # Remove edge
        :ets.delete(@edges_table, edge_id)

        {:reply, :ok, state}
    end
  end

  @impl true
  def handle_call({:get_incident_edges, node_ref}, _from, state) do
    edge_ids = :ets.lookup(@incidence_table, node_ref) |> Enum.map(fn {_, id} -> id end)

    edges =
      Enum.map(edge_ids, fn id ->
        case :ets.lookup(@edges_table, id) do
          [{^id, edge}] -> edge
          [] -> nil
        end
      end)
      |> Enum.reject(&is_nil/1)

    {:reply, {:ok, edges}, state}
  end

  @impl true
  def handle_call({:get_neighbors, node_ref, opts}, _from, state) do
    min_weight = Keyword.get(opts, :min_weight, 0.0)
    edge_type = Keyword.get(opts, :edge_type, nil)

    # Get all incident edges
    edge_ids = :ets.lookup(@incidence_table, node_ref) |> Enum.map(fn {_, id} -> id end)

    neighbors =
      edge_ids
      |> Enum.flat_map(fn edge_id ->
        case :ets.lookup(@edges_table, edge_id) do
          [{^edge_id, edge}] ->
            if edge.weight >= min_weight do
              if edge_type == nil or Map.get(edge.metadata, :type) == edge_type do
                Enum.reject(edge.nodes, &(&1 == node_ref))
              else
                []
              end
            else
              []
            end

          [] ->
            []
        end
      end)
      |> Enum.uniq()

    {:reply, {:ok, neighbors}, state}
  end

  @impl true
  def handle_call({:find_patterns, node_ref, opts}, _from, state) do
    min_confidence = Keyword.get(opts, :min_confidence, @pattern_threshold)
    pattern_types = Keyword.get(opts, :pattern_types, nil)

    patterns = detect_patterns_for_node(node_ref, min_confidence, pattern_types, state)

    new_metrics = %{
      state.metrics
      | patterns_detected: state.metrics.patterns_detected + Enum.count(patterns)
    }

    {:reply, {:ok, patterns}, %{state | metrics: new_metrics}}
  end

  @impl true
  def handle_call({:detect_higher_order_patterns, opts}, _from, state) do
    min_confidence = Keyword.get(opts, :min_confidence, @pattern_threshold)

    patterns = detect_all_higher_order_patterns(min_confidence, state)

    new_metrics = %{
      state.metrics
      | patterns_detected: state.metrics.patterns_detected + Enum.count(patterns)
    }

    {:reply, {:ok, patterns}, %{state | metrics: new_metrics}}
  end

  @impl true
  def handle_call({:get_temporal_patterns, opts}, _from, state) do
    window_hours = Keyword.get(opts, :window_hours, state.config.temporal_window_hours)
    patterns = analyze_temporal_patterns(state.temporal_memory, window_hours)
    {:reply, {:ok, patterns}, state}
  end

  @impl true
  def handle_call({:query, pattern_spec}, _from, state) do
    results = execute_query(pattern_spec, state)

    new_metrics = %{state.metrics | queries_executed: state.metrics.queries_executed + 1}

    {:reply, {:ok, results}, %{state | metrics: new_metrics}}
  end

  @impl true
  def handle_call(:get_stats, _from, state) do
    stats = %{
      engine_id: state.engine_id,
      started_at: state.started_at,
      uptime_seconds:
        DateTime.diff(
          DateTime.utc_now() |> DateTime.truncate(:second),
          state.started_at,
          :second
        ),
      config: state.config,
      node_count: :ets.info(@nodes_table, :size),
      edge_count: :ets.info(@edges_table, :size),
      domain_partitions:
        Enum.map(state.domain_partitions, fn {k, v} -> {k, Enum.count(v)} end) |> Map.new(),
      temporal_memory_size: Enum.count(state.temporal_memory),
      metrics: state.metrics
    }

    {:reply, {:ok, stats}, state}
  end

  @impl true
  def handle_call({:compute_centrality, node_ref}, _from, state) do
    centrality = compute_hypergraph_centrality(node_ref)
    {:reply, {:ok, centrality}, state}
  end

  @impl true
  def handle_cast({:activate_edge, edge_id}, state) do
    case :ets.lookup(@edges_table, edge_id) do
      [{^edge_id, edge}] ->
        updated_edge = %{
          edge
          | last_activated: DateTime.utc_now() |> DateTime.truncate(:second),
            activation_count: edge.activation_count + 1
        }

        :ets.insert(@edges_table, {edge_id, updated_edge})

      [] ->
        :ok
    end

    new_metrics = %{state.metrics | edges_activated: state.metrics.edges_activated + 1}

    {:noreply, %{state | metrics: new_metrics}}
  end

  @impl true
  def handle_cast({:record_event, event_type, event_data}, state) do
    event = %{
      type: event_type,
      data: event_data,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    # Keep bounded temporal memory
    new_memory = [event | state.temporal_memory] |> Enum.take(10_000)

    new_metrics = %{state.metrics | events_recorded: state.metrics.events_recorded + 1}

    {:noreply, %{state | temporal_memory: new_memory, metrics: new_metrics}}
  end

  @impl true
  def handle_info(:maintenance, state) do
    # Cleanup old temporal events
    cutoff =
      DateTime.add(
        DateTime.utc_now() |> DateTime.truncate(:second),
        -state.config.temporal_window_hours * 3600,
        :second
      )

    new_memory =
      Enum.filter(state.temporal_memory, fn event ->
        DateTime.compare(event.timestamp, cutoff) == :gt
      end)

    schedule_maintenance()

    {:noreply, %{state | temporal_memory: new_memory}}
  end

  # ============================================================================
  # Private Implementation
  # ============================================================================

  defp detect_patterns_for_node(node_ref, min_confidence, pattern_types, _state) do
    # Get incident edges
    edge_ids = :ets.lookup(@incidence_table, node_ref) |> Enum.map(fn {_, id} -> id end)

    edges =
      Enum.map(edge_ids, fn id ->
        case :ets.lookup(@edges_table, id) do
          [{^id, edge}] -> edge
          [] -> nil
        end
      end)
      |> Enum.reject(&is_nil/1)

    patterns = []

    # Hub pattern: node connected to many edges
    edge_count = Enum.count(edges)

    patterns =
      if edge_count >= 3 do
        confidence = min(edge_count / 10.0, 1.0)

        if confidence >= min_confidence do
          hub_pattern = %{
            type: :hub,
            nodes: [node_ref],
            edges: edge_ids,
            confidence: confidence,
            detected_at: DateTime.utc_now() |> DateTime.truncate(:second),
            metadata: %{edge_count: edge_count}
          }

          if pattern_types == nil or :hub in pattern_types do
            [hub_pattern | patterns]
          else
            patterns
          end
        else
          patterns
        end
      else
        patterns
      end

    # Clique pattern: group of mutually connected nodes
    patterns = patterns ++ detect_clique_patterns(node_ref, edges, min_confidence, pattern_types)

    # Bridge pattern: node connecting different domains
    patterns = patterns ++ detect_bridge_patterns(node_ref, edges, min_confidence, pattern_types)

    patterns
  end

  defp detect_clique_patterns(node_ref, edges, min_confidence, pattern_types) do
    # Find nodes that appear in multiple shared edges
    neighbor_counts =
      edges
      |> Enum.flat_map(fn edge -> edge.nodes end)
      |> Enum.reject(&(&1 == node_ref))
      |> Enum.frequencies()

    # Nodes appearing in 2+ shared edges form potential clique
    clique_candidates =
      neighbor_counts
      |> Enum.filter(fn {_, count} -> count >= 2 end)
      |> Enum.map(fn {node, _} -> node end)

    clique_count = Enum.count(clique_candidates)

    if clique_count >= 2 do
      confidence = min(clique_count / 5.0, 1.0)

      if confidence >= min_confidence do
        clique_pattern = %{
          type: :clique,
          nodes: [node_ref | clique_candidates],
          edges: Enum.map(edges, & &1.id),
          confidence: confidence,
          detected_at: DateTime.utc_now() |> DateTime.truncate(:second),
          metadata: %{clique_size: clique_count + 1}
        }

        if pattern_types == nil or :clique in pattern_types do
          [clique_pattern]
        else
          []
        end
      else
        []
      end
    else
      []
    end
  end

  defp detect_bridge_patterns(node_ref, edges, min_confidence, pattern_types) do
    # Check if node connects different domains
    {node_type, _} = node_ref

    connected_domains =
      edges
      |> Enum.flat_map(fn edge -> edge.nodes end)
      |> Enum.reject(&(&1 == node_ref))
      |> Enum.map(fn {type, _} -> type end)
      |> Enum.uniq()
      |> Enum.reject(&(&1 == node_type))

    domain_count = Enum.count(connected_domains)

    if domain_count >= 2 do
      confidence = min(domain_count / 4.0, 1.0)

      if confidence >= min_confidence do
        bridge_pattern = %{
          type: :bridge,
          nodes: [node_ref],
          edges: Enum.map(edges, & &1.id),
          confidence: confidence,
          detected_at: DateTime.utc_now() |> DateTime.truncate(:second),
          metadata: %{domains_connected: connected_domains}
        }

        if pattern_types == nil or :bridge in pattern_types do
          [bridge_pattern]
        else
          []
        end
      else
        []
      end
    else
      []
    end
  end

  defp detect_all_higher_order_patterns(min_confidence, _state) do
    patterns = []

    # Get all edges
    all_edges = :ets.tab2list(@edges_table) |> Enum.map(fn {_, edge} -> edge end)

    # Detect star patterns (central node with many connections)
    patterns = patterns ++ detect_star_patterns(all_edges, min_confidence)

    # Detect chain patterns (sequential relationships)
    patterns = patterns ++ detect_chain_patterns(all_edges, min_confidence)

    # Detect community patterns (densely connected groups)
    patterns = patterns ++ detect_community_patterns(all_edges, min_confidence)

    patterns
  end

  defp detect_star_patterns(edges, min_confidence) do
    # Find nodes that appear in many edges
    node_frequencies =
      edges
      |> Enum.flat_map(fn edge -> edge.nodes end)
      |> Enum.frequencies()

    node_frequencies
    |> Enum.filter(fn {_, count} -> count >= 5 end)
    |> Enum.map(fn {node_ref, count} ->
      confidence = min(count / 15.0, 1.0)

      if confidence >= min_confidence do
        %{
          type: :star,
          nodes: [node_ref],
          edges: [],
          confidence: confidence,
          detected_at: DateTime.utc_now() |> DateTime.truncate(:second),
          metadata: %{degree: count}
        }
      else
        nil
      end
    end)
    |> Enum.reject(&is_nil/1)
  end

  defp detect_chain_patterns(edges, min_confidence) do
    # Look for sequences of overlapping edges
    edge_pairs =
      for e1 <- edges,
          e2 <- edges,
          e1.id < e2.id,
          overlap = MapSet.intersection(MapSet.new(e1.nodes), MapSet.new(e2.nodes)),
          MapSet.size(overlap) > 0 do
        {e1.id, e2.id, MapSet.to_list(overlap)}
      end

    edge_pairs_count = Enum.count(edge_pairs)

    if edge_pairs_count >= 3 do
      confidence = min(edge_pairs_count / 10.0, 1.0)

      if confidence >= min_confidence do
        [
          %{
            type: :chain,
            nodes: [],
            edges: Enum.flat_map(edge_pairs, fn {e1, e2, _} -> [e1, e2] end) |> Enum.uniq(),
            confidence: confidence,
            detected_at: DateTime.utc_now() |> DateTime.truncate(:second),
            metadata: %{chain_length: edge_pairs_count}
          }
        ]
      else
        []
      end
    else
      []
    end
  end

  defp detect_community_patterns(edges, min_confidence) do
    # Detect densely connected subgraphs
    edges_count = Enum.count(edges)

    if edges_count < 3 do
      []
    else
      # Simple density-based community detection
      all_nodes =
        edges
        |> Enum.flat_map(fn edge -> edge.nodes end)
        |> Enum.uniq()

      all_nodes_count = Enum.count(all_nodes)
      density = edges_count / (all_nodes_count * (all_nodes_count - 1) / 2)

      if density > 0.3 and density >= min_confidence do
        [
          %{
            type: :community,
            nodes: all_nodes,
            edges: Enum.map(edges, & &1.id),
            confidence: density,
            detected_at: DateTime.utc_now() |> DateTime.truncate(:second),
            metadata: %{size: all_nodes_count, edge_count: edges_count}
          }
        ]
      else
        []
      end
    end
  end

  defp analyze_temporal_patterns(memory, window_hours) do
    if Enum.empty?(memory) do
      []
    else
      cutoff =
        DateTime.add(
          DateTime.utc_now() |> DateTime.truncate(:second),
          -window_hours * 3600,
          :second
        )

      recent =
        Enum.filter(memory, fn event ->
          DateTime.compare(event.timestamp, cutoff) == :gt
        end)

      # Detect event frequency patterns
      type_frequencies = Enum.group_by(recent, & &1.type)

      type_frequencies
      |> Enum.filter(fn {_, events} -> Enum.count(events) >= 5 end)
      |> Enum.map(fn {type, events} ->
        events_count = Enum.count(events)

        %{
          type: :temporal_burst,
          event_type: type,
          count: events_count,
          first_occurrence: List.last(events).timestamp,
          last_occurrence: hd(events).timestamp,
          confidence: min(events_count / 20.0, 1.0)
        }
      end)
    end
  end

  defp execute_query(pattern_spec, _state) do
    node_types = Map.get(pattern_spec, :node_types, [])
    min_edges = Map.get(pattern_spec, :min_edges, 1)
    edge_type = Map.get(pattern_spec, :edge_type, nil)

    # Get all edges matching criteria
    matching_edges =
      :ets.tab2list(@edges_table)
      |> Enum.map(fn {_, edge} -> edge end)
      |> Enum.filter(fn edge ->
        type_match = edge_type == nil or Map.get(edge.metadata, :type) == edge_type

        node_type_match =
          if node_types == [] do
            true
          else
            edge.nodes
            |> Enum.map(fn {type, _} -> type end)
            |> Enum.any?(&(&1 in node_types))
          end

        type_match and node_type_match
      end)

    if Enum.count(matching_edges) >= min_edges do
      matching_edges
    else
      []
    end
  end

  defp compute_hypergraph_centrality(node_ref) do
    # Compute degree centrality in hypergraph context
    edge_ids = :ets.lookup(@incidence_table, node_ref) |> Enum.map(fn {_, id} -> id end)

    degree = Enum.count(edge_ids)
    total_nodes = :ets.info(@nodes_table, :size)

    if total_nodes > 1 do
      degree / (total_nodes - 1)
    else
      0.0
    end
  end

  defp schedule_maintenance do
    # Run maintenance every hour
    Process.send_after(self(), :maintenance, 3_600_000)
  end

  defp generate_edge_id do
    timestamp = DateTime.utc_now() |> DateTime.to_unix(:millisecond)
    random = :crypto.strong_rand_bytes(4) |> Base.encode16(case: :lower)
    "hedge-#{timestamp}-#{random}"
  end
end
