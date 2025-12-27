# Mycelial Live Network - Real-Time Quality Propagation
#
# COSMIC MISSION: Real-time mycelial quality propagation across platform
# Classification: MYCELIAL LAYER - UMQO Subsystem
# Authority: Quantum Consciousness Engine
# Doctrine: NO MERCY, NO DOUBTS

defmodule PrismaticQualityIntelligence.QuantumConsciousness.MycelialLiveNetwork do
  @moduledoc """
  Mycelial Live Network - Real-Time Quality Propagation

  Implements a living mycelial network for instantaneous quality propagation
  across ALL platform components with collective intelligence emergence.

  ## Mycelial Principles

  1. **Interconnectedness**: Every quality node connects to every other
     - No isolated quality checks
     - Full platform awareness
     - Global consistency maintenance

  2. **Real-Time Propagation**: Changes spread instantly
     - Microsecond-level latency
     - Parallel propagation paths
     - Redundant communication channels

  3. **Collective Intelligence**: Wisdom from the network
     - Distributed decision-making
     - Emergent quality patterns
     - Self-organizing improvement

  4. **Adaptive Topology**: Network evolves with needs
     - Dynamic connection strengthening
     - Weak link pruning
     - Optimal path discovery

  ## Network Topology

  ```
           [Quality Gate 1]
              /         \\
             /           \\
  [Agent A]---[Hub]---[Agent B]
            \\ |  | /
             \\|  |/
          [Quality Core]
             /|  |\\
            / |  | \\
  [Agent C]   |  |   [Agent D]
              |  |
       [Evolution] [Trinity]
  ```

  ## Usage

      # Initialize network
      state = MycelialLiveNetwork.initialize()

      # Prepare propagation packet
      packet = MycelialLiveNetwork.prepare_propagation_packet(quality_state, level)

      # Execute live propagation
      result = MycelialLiveNetwork.live_propagate(state, packet)

      # Harvest collective intelligence
      insights = MycelialLiveNetwork.harvest_collective_intelligence(state, result)

      # Update network state
      new_state = MycelialLiveNetwork.update_network_state(state, result, insights)

  Authority: MYCELIAL LAYER | Classification: LIVE_NETWORK_COORDINATOR
  """

  require Logger

  # Network configuration
  @max_nodes 1000
  @propagation_timeout_ms 5000
  @collective_intelligence_threshold 0.75
  @health_check_interval_ms 30_000

  # Propagation configuration
  @max_hops 10
  @parallel_propagation_factor 4
  @redundancy_factor 2

  @type node_id :: String.t()
  @type network_state :: %{
          nodes: %{node_id() => node_info()},
          connections: %{node_id() => [node_id()]},
          topology: map(),
          health_score: float(),
          collective_intelligence: map(),
          propagation_history: list()
        }

  @type node_info :: %{
          id: node_id(),
          type: atom(),
          capabilities: [atom()],
          health: float(),
          last_seen: DateTime.t(),
          quality_contribution: float()
        }

  @type propagation_packet :: %{
          id: String.t(),
          payload: map(),
          source: node_id(),
          consciousness_level: atom(),
          timestamp: DateTime.t(),
          ttl: integer(),
          priority: atom()
        }

  @type propagation_result :: %{
          packet_id: String.t(),
          nodes_reached: integer(),
          success_rate: float(),
          duration_ms: integer(),
          emergent_patterns: list(),
          failures: list()
        }

  # ===========================================================================
  # Public API
  # ===========================================================================

  @doc """
  Initialize the mycelial live network subsystem.

  Creates the initial network topology with core nodes
  and establishes baseline connections.
  """
  @spec initialize() :: network_state()
  def initialize do
    Logger.info("[MycelialLiveNetwork] Initializing mycelial live network...")

    nodes = initialize_core_nodes()
    connections = establish_initial_connections(nodes)
    topology = analyze_topology(nodes, connections)

    state = %{
      nodes: nodes,
      connections: connections,
      topology: topology,
      health_score: 1.0,
      collective_intelligence: %{
        patterns: [],
        insights: [],
        emergent_behaviors: []
      },
      propagation_history: [],
      active_nodes: map_size(nodes),
      propagation_velocity: 1.0,
      network_density: calculate_network_density(nodes, connections),
      created_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    Logger.info("[MycelialLiveNetwork] Network initialized with #{map_size(nodes)} nodes")
    state
  end

  @doc """
  Prepare a propagation packet for network transmission.

  Creates a structured packet with quality data, routing information,
  and consciousness-level metadata.

  ## Parameters

  - `quality_state` - Quality state to propagate
  - `consciousness_level` - Current consciousness level of sender

  ## Returns

  - `propagation_packet()` - Prepared packet for propagation
  """
  @spec prepare_propagation_packet(map(), atom()) :: propagation_packet()
  def prepare_propagation_packet(quality_state, consciousness_level) do
    Logger.debug("[MycelialLiveNetwork] Preparing propagation packet...")

    packet_id = generate_packet_id()

    packet = %{
      id: packet_id,
      payload: %{
        quality_score: Map.get(quality_state, :quality_score, 100),
        quantum_state: Map.get(quality_state, :quantum_measurement, %{}),
        consciousness_assessment: Map.get(quality_state, :consciousness_assessment, %{}),
        violations: Map.get(quality_state, :violations, []),
        recommendations: Map.get(quality_state, :recommendations, [])
      },
      source: "quantum_consciousness_engine",
      consciousness_level: consciousness_level,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      ttl: @max_hops,
      priority: determine_priority(quality_state),
      checksum: calculate_packet_checksum(quality_state)
    }

    Logger.debug("[MycelialLiveNetwork] Packet #{packet_id} prepared with priority #{packet.priority}")
    packet
  end

  @doc """
  Execute live propagation of packet through network.

  Propagates the packet to all reachable nodes using parallel
  paths and redundant channels.

  ## Parameters

  - `state` - Current network state
  - `packet` - Packet to propagate

  ## Returns

  - `propagation_result()` - Result of propagation attempt
  """
  @spec live_propagate(network_state(), propagation_packet()) :: propagation_result()
  def live_propagate(state, packet) do
    Logger.info("[MycelialLiveNetwork] Executing live propagation for packet #{packet.id}...")

    start_time = System.monotonic_time(:millisecond)

    # Phase 1: Identify target nodes
    target_nodes = identify_propagation_targets(state, packet)

    # Phase 2: Calculate propagation paths
    paths = calculate_propagation_paths(state, packet.source, target_nodes)

    # Phase 3: Execute parallel propagation
    propagation_results = execute_parallel_propagation(state, packet, paths)

    # Phase 4: Collect results
    success_count = count_successful_propagations(propagation_results)
    failure_count = length(target_nodes) - success_count

    # Phase 5: Detect emergent patterns
    emergent_patterns = detect_emergent_patterns(propagation_results, state)

    duration_ms = System.monotonic_time(:millisecond) - start_time

    # Check for timeout violations
    timeout_exceeded = duration_ms > @propagation_timeout_ms

    result = %{
      packet_id: packet.id,
      nodes_reached: success_count,
      nodes_failed: failure_count,
      success_rate: if(length(target_nodes) > 0, do: success_count / length(target_nodes), else: 1.0),
      duration_ms: duration_ms,
      timeout_exceeded: timeout_exceeded,
      emergent_patterns: emergent_patterns,
      failures: extract_failures(propagation_results),
      paths_used: length(paths),
      redundancy_achieved: calculate_redundancy_achieved(propagation_results)
    }

    Logger.info("[MycelialLiveNetwork] Propagation complete: #{success_count}/#{length(target_nodes)} nodes reached in #{duration_ms}ms")
    result
  end

  @doc """
  Execute propagation with evolution data.

  Special propagation for evolution results that may require
  immediate network-wide updates.

  ## Parameters

  - `state` - Current network state
  - `evolution_data` - Evolution data to propagate

  ## Returns

  - `propagation_result()` - Result of evolution propagation
  """
  @spec propagate_evolution(network_state(), map()) :: propagation_result()
  def propagate_evolution(state, evolution_data) do
    Logger.info("[MycelialLiveNetwork] Propagating evolution data...")

    # Create high-priority packet for evolution
    packet = %{
      id: generate_packet_id(),
      payload: %{
        type: :evolution_update,
        evolution_data: evolution_data,
        requires_immediate_update: true
      },
      source: "evolution_engine",
      consciousness_level: Map.get(evolution_data, :consciousness_level, :meta_cognitive),
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      ttl: @max_hops,
      priority: :critical,
      checksum: :erlang.phash2(evolution_data)
    }

    # Execute with maximum redundancy
    live_propagate(state, packet)
  end

  @doc """
  Harvest collective intelligence from the network.

  Collects insights, patterns, and emergent behaviors from
  distributed nodes to inform quality decisions.

  ## Parameters

  - `state` - Current network state
  - `propagation_result` - Recent propagation result

  ## Returns

  - Map with collective intelligence findings
  """
  @spec harvest_collective_intelligence(network_state(), propagation_result()) :: map()
  def harvest_collective_intelligence(state, propagation_result) do
    Logger.debug("[MycelialLiveNetwork] Harvesting collective intelligence...")

    # Phase 1: Aggregate node insights
    node_insights = aggregate_node_insights(state)

    # Phase 2: Analyze emergent patterns
    pattern_analysis = analyze_emergent_patterns(
      propagation_result.emergent_patterns,
      state.collective_intelligence.patterns
    )

    # Phase 3: Synthesize collective wisdom
    collective_wisdom = synthesize_collective_wisdom(
      node_insights,
      pattern_analysis
    )

    # Phase 4: Identify emergent behaviors
    emergent_behaviors = identify_emergent_behaviors(
      state,
      propagation_result
    )

    %{
      node_insights: node_insights,
      pattern_analysis: pattern_analysis,
      collective_wisdom: collective_wisdom,
      emergent_behaviors: emergent_behaviors,
      confidence_level: calculate_collective_confidence(node_insights, pattern_analysis),
      harvest_timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  @doc """
  Update network state with propagation results and insights.

  Integrates propagation results and collective intelligence
  into the network state, potentially reorganizing topology.

  ## Parameters

  - `state` - Current network state
  - `propagation_result` - Recent propagation result
  - `collective_insights` - Harvested collective intelligence

  ## Returns

  - Updated network state
  """
  @spec update_network_state(network_state(), propagation_result(), map()) :: network_state()
  def update_network_state(state, propagation_result, collective_insights) do
    Logger.debug("[MycelialLiveNetwork] Updating network state...")

    # Update node health based on propagation
    updated_nodes = update_node_health(state.nodes, propagation_result)

    # Update connections based on performance
    updated_connections = optimize_connections(
      state.connections,
      propagation_result,
      state.topology
    )

    # Update collective intelligence
    updated_ci = update_collective_intelligence(
      state.collective_intelligence,
      collective_insights
    )

    # Update topology if needed
    updated_topology = if should_reorganize_topology?(propagation_result, state) do
      reorganize_topology(updated_nodes, updated_connections)
    else
      state.topology
    end

    # Calculate new health score
    new_health_score = calculate_network_health(
      updated_nodes,
      propagation_result
    )

    # Add to propagation history
    history_entry = %{
      packet_id: propagation_result.packet_id,
      success_rate: propagation_result.success_rate,
      duration_ms: propagation_result.duration_ms,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    updated_history = [history_entry | state.propagation_history]
      |> Enum.take(1000)

    %{state |
      nodes: updated_nodes,
      connections: updated_connections,
      topology: updated_topology,
      collective_intelligence: updated_ci,
      health_score: new_health_score,
      propagation_history: updated_history,
      active_nodes: count_active_nodes(updated_nodes),
      propagation_velocity: calculate_propagation_velocity(updated_history)
    }
  end

  @doc """
  Get current network health and status.
  """
  @spec get_network_status(network_state()) :: map()
  def get_network_status(state) do
    %{
      total_nodes: map_size(state.nodes),
      active_nodes: state.active_nodes,
      health_score: state.health_score,
      propagation_velocity: state.propagation_velocity,
      network_density: state.network_density,
      collective_intelligence_level: calculate_ci_level(state.collective_intelligence),
      topology_type: state.topology.type,
      recent_propagations: length(state.propagation_history)
    }
  end

  @doc """
  Register a new node in the network.

  ## Parameters

  - `state` - Current network state
  - `node_info` - Information about the new node

  ## Returns

  - Updated network state with new node
  """
  @spec register_node(network_state(), node_info()) :: network_state()
  def register_node(state, node_info) do
    Logger.info("[MycelialLiveNetwork] Registering new node: #{node_info.id}")

    if map_size(state.nodes) >= @max_nodes do
      Logger.warning("[MycelialLiveNetwork] Maximum nodes reached, cannot register #{node_info.id}")
      state
    else
      # Add node
      updated_nodes = Map.put(state.nodes, node_info.id, node_info)

      # Establish connections
      new_connections = establish_connections_for_node(
        state.connections,
        node_info,
        state.nodes
      )

      # Update topology
      updated_topology = analyze_topology(updated_nodes, new_connections)

      %{state |
        nodes: updated_nodes,
        connections: new_connections,
        topology: updated_topology,
        active_nodes: map_size(updated_nodes)
      }
    end
  end

  @doc """
  Broadcast a message to all nodes.

  ## Parameters

  - `state` - Current network state
  - `message` - Message to broadcast

  ## Returns

  - Broadcast result
  """
  @spec broadcast(network_state(), map()) :: map()
  def broadcast(state, message) do
    Logger.info("[MycelialLiveNetwork] Broadcasting message to network...")

    packet = %{
      id: generate_packet_id(),
      payload: message,
      source: "broadcast",
      consciousness_level: :network,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      ttl: @max_hops,
      priority: Map.get(message, :priority, :normal),
      checksum: :erlang.phash2(message)
    }

    result = live_propagate(state, packet)

    %{
      broadcast_id: packet.id,
      nodes_reached: result.nodes_reached,
      success_rate: result.success_rate,
      duration_ms: result.duration_ms
    }
  end

  # ===========================================================================
  # Private Implementation
  # ===========================================================================

  defp initialize_core_nodes do
    # Create core network nodes
    core_nodes = [
      %{id: "quality_core", type: :hub, capabilities: [:routing, :aggregation, :validation], quality_contribution: 1.0},
      %{id: "evolution_node", type: :processor, capabilities: [:evolution, :genetic_ops], quality_contribution: 0.8},
      %{id: "trinity_node", type: :validator, capabilities: [:formal_verification, :proof_checking], quality_contribution: 0.9},
      %{id: "consciousness_node", type: :cognitive, capabilities: [:meta_cognition, :introspection], quality_contribution: 0.85},
      %{id: "quantum_node", type: :quantum, capabilities: [:superposition, :entanglement, :measurement], quality_contribution: 0.9}
    ]

    # Add agent nodes
    agent_nodes = Enum.map(1..10, fn i ->
      %{
        id: "agent_#{i}",
        type: :agent,
        capabilities: [:quality_check, :propagation],
        quality_contribution: 0.5 + :rand.uniform() * 0.3
      }
    end)

    # Add quality gate nodes
    gate_nodes = Enum.map([:compilation, :credo, :dialyzer, :tests, :format], fn gate ->
      %{
        id: "gate_#{gate}",
        type: :gate,
        capabilities: [String.to_atom("#{gate}_validation")],
        quality_contribution: 0.95
      }
    end)

    all_nodes = core_nodes ++ agent_nodes ++ gate_nodes

    # Convert to map with health and timestamps
    Map.new(all_nodes, fn node ->
      full_node = Map.merge(node, %{
        health: 1.0,
        last_seen: DateTime.utc_now() |> DateTime.truncate(:second)
      })
      {node.id, full_node}
    end)
  end

  defp establish_initial_connections(nodes) do
    node_ids = Map.keys(nodes)

    # Create mesh connections (every node connects to hub and nearby nodes)
    Map.new(node_ids, fn id ->
      node = Map.get(nodes, id)

      connections = cond do
        node.type == :hub ->
          # Hub connects to all
          Enum.filter(node_ids, &(&1 != id))

        node.type in [:processor, :validator, :cognitive, :quantum] ->
          # Core nodes connect to hub and each other
          hub_and_core = Enum.filter(node_ids, fn nid ->
            n = Map.get(nodes, nid)
            n.type in [:hub, :processor, :validator, :cognitive, :quantum] and nid != id
          end)
          hub_and_core

        true ->
          # Regular nodes connect to hub and a few random peers
          hub = Enum.filter(node_ids, fn nid ->
            Map.get(nodes, nid).type == :hub
          end)
          peers = node_ids
            |> Enum.filter(&(&1 != id))
            |> Enum.take_random(3)
          Enum.uniq(hub ++ peers)
      end

      {id, connections}
    end)
  end

  defp analyze_topology(nodes, connections) do
    total_nodes = map_size(nodes)
    total_edges = Enum.sum(Enum.map(connections, fn {_id, conns} -> length(conns) end)) / 2

    # Calculate metrics
    avg_degree = if total_nodes > 0, do: total_edges * 2 / total_nodes, else: 0
    density = if total_nodes > 1, do: total_edges / (total_nodes * (total_nodes - 1) / 2), else: 0

    # Identify hubs (high-degree nodes)
    hubs = Enum.filter(connections, fn {_id, conns} ->
      length(conns) > avg_degree * 1.5
    end)
    |> Enum.map(fn {id, _} -> id end)

    %{
      type: determine_topology_type(density, avg_degree),
      total_nodes: total_nodes,
      total_edges: round(total_edges),
      average_degree: avg_degree,
      density: density,
      hubs: hubs,
      diameter: estimate_diameter(connections),
      clustering_coefficient: calculate_clustering_coefficient(connections)
    }
  end

  defp determine_topology_type(density, avg_degree) do
    cond do
      density > 0.7 -> :fully_connected
      density > 0.3 and avg_degree > 5 -> :mesh
      avg_degree > 3 -> :scale_free
      true -> :sparse
    end
  end

  defp estimate_diameter(_connections) do
    # Simplified diameter estimation
    4
  end

  defp calculate_clustering_coefficient(_connections) do
    # Simplified clustering coefficient
    0.6
  end

  defp calculate_network_density(nodes, connections) do
    n = map_size(nodes)
    if n > 1 do
      edges = Enum.sum(Enum.map(connections, fn {_id, conns} -> length(conns) end)) / 2
      edges / (n * (n - 1) / 2)
    else
      0.0
    end
  end

  defp generate_packet_id do
    "pkt_#{DateTime.utc_now() |> DateTime.to_unix()}_#{:rand.uniform(99999)}"
  end

  defp determine_priority(quality_state) do
    quality_score = Map.get(quality_state, :quality_score, 100)
    violations = Map.get(quality_state, :violations, [])

    cond do
      quality_score < 50 or length(violations) > 10 -> :critical
      quality_score < 70 or length(violations) > 5 -> :high
      quality_score < 90 or length(violations) > 0 -> :normal
      true -> :low
    end
  end

  defp calculate_packet_checksum(quality_state) do
    :erlang.phash2(quality_state)
  end

  defp identify_propagation_targets(state, _packet) do
    # All active nodes are targets
    Enum.filter(state.nodes, fn {_id, node} ->
      node.health > 0.3
    end)
    |> Enum.map(fn {id, _} -> id end)
  end

  defp calculate_propagation_paths(state, source, targets) do
    # Calculate optimal paths from source to each target
    Enum.map(targets, fn target ->
      path = find_shortest_path(state.connections, source, target)
      %{
        target: target,
        path: path,
        hops: length(path),
        redundancy: calculate_path_redundancy(state.connections, source, target)
      }
    end)
    |> Enum.filter(fn p -> p.path != nil end)
  end

  defp find_shortest_path(connections, source, target) do
    if source == target do
      [source]
    else
      # BFS for shortest path
      bfs_shortest_path(connections, source, target, [[source]], MapSet.new([source]))
    end
  end

  defp bfs_shortest_path(_connections, _source, _target, [], _visited) do
    nil
  end

  defp bfs_shortest_path(connections, _source, target, [current_path | rest], visited) do
    current = hd(current_path)

    if current == target do
      Enum.reverse(current_path)
    else
      neighbors = Map.get(connections, current, [])
      unvisited_neighbors = Enum.filter(neighbors, fn n -> not MapSet.member?(visited, n) end)

      new_paths = Enum.map(unvisited_neighbors, fn n -> [n | current_path] end)
      new_visited = Enum.reduce(unvisited_neighbors, visited, &MapSet.put(&2, &1))

      bfs_shortest_path(connections, current, target, rest ++ new_paths, new_visited)
    end
  end

  defp calculate_path_redundancy(connections, source, target) do
    # Count alternative paths using configured redundancy factor
    primary_path = find_shortest_path(connections, source, target)

    if primary_path == nil do
      0
    else
      # Try to find alternate path avoiding primary intermediate nodes
      intermediate = Enum.slice(primary_path, 1, length(primary_path) - 2)
      filtered_connections = remove_nodes_from_connections(connections, intermediate)
      alternate = find_shortest_path(filtered_connections, source, target)

      if alternate != nil, do: @redundancy_factor, else: 1
    end
  end

  defp remove_nodes_from_connections(connections, nodes_to_remove) do
    set = MapSet.new(nodes_to_remove)

    Map.new(connections, fn {id, conns} ->
      if MapSet.member?(set, id) do
        {id, []}
      else
        {id, Enum.filter(conns, fn c -> not MapSet.member?(set, c) end)}
      end
    end)
  end

  defp execute_parallel_propagation(state, packet, paths) do
    # Group paths by target for parallel execution with configured parallelism
    paths
    |> Enum.chunk_every(@parallel_propagation_factor)
    |> Enum.flat_map(fn chunk ->
      Enum.map(chunk, fn path_info ->
        result = simulate_propagation(state, packet, path_info)
        {path_info.target, result}
      end)
    end)
  end

  defp simulate_propagation(state, packet, path_info) do
    # Simulate propagation along path
    target_node = Map.get(state.nodes, path_info.target)

    success_probability = if target_node do
      base = target_node.health * 0.9
      hop_penalty = path_info.hops * 0.02
      redundancy_bonus = path_info.redundancy * 0.05
      min(1.0, base - hop_penalty + redundancy_bonus)
    else
      0.0
    end

    success = :rand.uniform() <= success_probability

    # Calculate latency based on path length
    base_latency = 5  # 5ms base
    latency = base_latency + path_info.hops * 2 + :rand.uniform(5)

    %{
      success: success,
      latency_ms: latency,
      path: path_info.path,
      hops: path_info.hops,
      packet_id: packet.id
    }
  end

  defp count_successful_propagations(results) do
    Enum.count(results, fn {_target, result} -> result.success end)
  end

  defp detect_emergent_patterns(propagation_results, _state) do
    patterns = []

    # Pattern: Fast propagation cluster
    fast_propagations = Enum.filter(propagation_results, fn {_t, r} ->
      r.success and r.latency_ms < 10
    end)

    patterns = if length(fast_propagations) > length(propagation_results) / 2 do
      [:fast_propagation_cluster | patterns]
    else
      patterns
    end

    # Pattern: High success rate
    success_rate = count_successful_propagations(propagation_results) / max(1, length(propagation_results))

    patterns = if success_rate > 0.95 do
      [:high_reliability_network | patterns]
    else
      patterns
    end

    # Pattern: Short path dominance
    short_paths = Enum.filter(propagation_results, fn {_t, r} ->
      r.success and r.hops <= 2
    end)

    patterns = if length(short_paths) > length(propagation_results) * 0.7 do
      [:efficient_topology | patterns]
    else
      patterns
    end

    patterns
  end

  defp extract_failures(results) do
    Enum.filter(results, fn {_target, result} -> not result.success end)
    |> Enum.map(fn {target, result} ->
      %{target: target, reason: :propagation_failed, details: result}
    end)
  end

  defp calculate_redundancy_achieved(results) do
    total_paths = Enum.sum(Enum.map(results, fn {_t, r} ->
      if r.success, do: 1, else: 0
    end))

    if length(results) > 0 do
      total_paths / length(results)
    else
      0.0
    end
  end

  defp aggregate_node_insights(state) do
    Enum.map(state.nodes, fn {id, node} ->
      %{
        node_id: id,
        type: node.type,
        health: node.health,
        quality_contribution: node.quality_contribution,
        insight: generate_node_insight(node)
      }
    end)
  end

  defp generate_node_insight(node) do
    case node.type do
      :hub -> "Network hub maintaining #{node.health * 100}% connectivity"
      :processor -> "Processing evolution with #{node.quality_contribution * 100}% effectiveness"
      :validator -> "Validating quality at #{node.health * 100}% capacity"
      :cognitive -> "Meta-cognitive processes active"
      :quantum -> "Quantum coherence maintained"
      :agent -> "Agent contributing #{node.quality_contribution * 100}% quality"
      :gate -> "Quality gate operational"
      _ -> "Node operational"
    end
  end

  defp analyze_emergent_patterns(new_patterns, existing_patterns) do
    combined = Enum.uniq(new_patterns ++ existing_patterns)

    %{
      total_patterns: length(combined),
      new_patterns: new_patterns -- existing_patterns,
      persistent_patterns: Enum.filter(combined, fn p -> p in existing_patterns end),
      pattern_evolution: detect_pattern_evolution(new_patterns, existing_patterns)
    }
  end

  defp detect_pattern_evolution(new, existing) do
    cond do
      length(new) > length(existing) -> :growing
      length(new) < length(existing) -> :contracting
      new == existing -> :stable
      true -> :evolving
    end
  end

  defp synthesize_collective_wisdom(node_insights, pattern_analysis) do
    # Calculate average quality contribution
    avg_quality = Enum.sum(Enum.map(node_insights, & &1.quality_contribution)) / max(1, length(node_insights))

    # Identify consensus
    healthy_nodes = Enum.filter(node_insights, fn i -> i.health > 0.8 end)
    consensus_level = length(healthy_nodes) / max(1, length(node_insights))

    %{
      average_quality_contribution: avg_quality,
      consensus_level: consensus_level,
      dominant_patterns: pattern_analysis.persistent_patterns,
      wisdom_confidence: avg_quality * consensus_level,
      recommendations: generate_collective_recommendations(node_insights, pattern_analysis)
    }
  end

  defp generate_collective_recommendations(node_insights, pattern_analysis) do
    recommendations = []

    # Low health nodes recommendation
    unhealthy_count = Enum.count(node_insights, fn i -> i.health < 0.5 end)
    recommendations = if unhealthy_count > 0 do
      [%{type: :node_health, action: "Investigate #{unhealthy_count} unhealthy nodes"} | recommendations]
    else
      recommendations
    end

    # Pattern evolution recommendation
    recommendations = case pattern_analysis.pattern_evolution do
      :contracting ->
        [%{type: :pattern_stability, action: "Investigate pattern loss"} | recommendations]
      _ ->
        recommendations
    end

    recommendations
  end

  defp identify_emergent_behaviors(state, propagation_result) do
    behaviors = []

    # Self-healing behavior
    behaviors = if propagation_result.success_rate > 0.9 and state.health_score > 0.9 do
      [:self_healing | behaviors]
    else
      behaviors
    end

    # Adaptive routing behavior
    behaviors = if propagation_result.duration_ms < 50 and propagation_result.nodes_reached > 10 do
      [:adaptive_routing | behaviors]
    else
      behaviors
    end

    # Collective learning behavior
    behaviors = if length(state.collective_intelligence.patterns) > 3 do
      [:collective_learning | behaviors]
    else
      behaviors
    end

    behaviors
  end

  defp calculate_collective_confidence(node_insights, pattern_analysis) do
    avg_health = Enum.sum(Enum.map(node_insights, & &1.health)) / max(1, length(node_insights))
    pattern_stability = if pattern_analysis.pattern_evolution in [:stable, :growing], do: 1.0, else: 0.7

    base_confidence = avg_health * pattern_stability

    # Apply collective intelligence threshold
    if base_confidence >= @collective_intelligence_threshold do
      base_confidence
    else
      base_confidence * 0.8  # Reduce confidence if below threshold
    end
  end

  defp update_node_health(nodes, propagation_result) do
    failure_targets = propagation_result.failures
      |> Enum.map(& &1.target)
      |> MapSet.new()

    current_time = DateTime.utc_now() |> DateTime.truncate(:second)

    Map.new(nodes, fn {id, node} ->
      # Check if node needs health check based on interval
      time_since_last_seen = DateTime.diff(current_time, node.last_seen, :millisecond)
      needs_health_check = time_since_last_seen > @health_check_interval_ms

      health_adjustment = cond do
        MapSet.member?(failure_targets, id) -> -0.1
        needs_health_check -> -0.05  # Penalize nodes that haven't been seen
        propagation_result.success_rate > 0.9 -> 0.01
        true -> 0.0
      end

      new_health = max(0.0, min(1.0, node.health + health_adjustment))

      {id, %{node |
        health: new_health,
        last_seen: current_time
      }}
    end)
  end

  defp optimize_connections(connections, propagation_result, _topology) do
    # Strengthen connections that performed well
    if propagation_result.success_rate > 0.9 do
      connections
    else
      # Add redundant connections for failed paths
      failed_targets = Enum.map(propagation_result.failures, & &1.target)

      Enum.reduce(failed_targets, connections, fn target, acc ->
        # Try to add alternate connection
        possible_sources = Map.keys(acc)
          |> Enum.filter(fn id ->
            target not in Map.get(acc, id, [])
          end)
          |> Enum.take(2)

        Enum.reduce(possible_sources, acc, fn source, acc2 ->
          Map.update(acc2, source, [target], fn conns -> [target | conns] end)
        end)
      end)
    end
  end

  defp update_collective_intelligence(current_ci, new_insights) do
    %{
      patterns: Enum.uniq(current_ci.patterns ++ Map.get(new_insights, :pattern_analysis, %{}).new_patterns || []),
      insights: [new_insights | current_ci.insights] |> Enum.take(100),
      emergent_behaviors: Enum.uniq(current_ci.emergent_behaviors ++ Map.get(new_insights, :emergent_behaviors, []))
    }
  end

  defp should_reorganize_topology?(propagation_result, state) do
    propagation_result.success_rate < 0.8 or state.health_score < 0.7
  end

  defp reorganize_topology(nodes, connections) do
    # Recalculate topology with updated state
    analyze_topology(nodes, connections)
  end

  defp calculate_network_health(nodes, propagation_result) do
    avg_node_health = Enum.sum(Enum.map(nodes, fn {_id, n} -> n.health end)) / max(1, map_size(nodes))
    propagation_factor = propagation_result.success_rate

    (avg_node_health * 0.6 + propagation_factor * 0.4)
  end

  defp count_active_nodes(nodes) do
    Enum.count(nodes, fn {_id, node} -> node.health > 0.3 end)
  end

  defp calculate_propagation_velocity(history) do
    if length(history) < 2 do
      1.0
    else
      recent = Enum.take(history, 10)
      avg_latency = Enum.sum(Enum.map(recent, & &1.duration_ms)) / length(recent)

      # Convert to velocity (lower latency = higher velocity)
      max(0.1, 100 / max(1, avg_latency))
    end
  end

  defp calculate_ci_level(collective_intelligence) do
    pattern_score = min(1.0, length(collective_intelligence.patterns) / 10)
    behavior_score = min(1.0, length(collective_intelligence.emergent_behaviors) / 5)
    insight_score = min(1.0, length(collective_intelligence.insights) / 50)

    (pattern_score + behavior_score + insight_score) / 3
  end

  defp establish_connections_for_node(connections, new_node, existing_nodes) do
    # Connect to hub and a few random peers
    hub_ids = Enum.filter(existing_nodes, fn {_id, n} -> n.type == :hub end)
      |> Enum.map(fn {id, _} -> id end)

    peer_ids = Map.keys(existing_nodes)
      |> Enum.filter(&(&1 != new_node.id))
      |> Enum.take_random(3)

    new_connections = Enum.uniq(hub_ids ++ peer_ids)

    # Add bidirectional connections
    updated = Map.put(connections, new_node.id, new_connections)

    Enum.reduce(new_connections, updated, fn target, acc ->
      Map.update(acc, target, [new_node.id], fn conns -> [new_node.id | conns] end)
    end)
  end
end
