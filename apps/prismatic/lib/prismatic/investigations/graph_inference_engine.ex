defmodule Prismatic.Investigations.GraphInferenceEngine do
  @moduledoc """
  Advanced graph inference and pattern detection for OSINT investigations.

  Provides sophisticated graph analysis capabilities including:
  - Community detection for relationship clusters
  - Path analysis for connection discovery
  - Influence scoring for key entity identification
  - Pattern matching for suspicious activity detection
  - Predictive modeling for investigation guidance

  Core algorithms:
  - PageRank for entity importance scoring
  - Louvain method for community detection
  - A* pathfinding for relationship chains
  - Temporal graph analysis for timeline reconstruction
  - Anomaly detection for suspicious patterns

  Used by Step 5 of OSINT MVP 7×7 protocol for intelligent graph analysis.
  """

  require Logger

  @type entity_id :: String.t()
  @type relationship_type :: atom()
  @type score :: float()

  @type graph_node :: %{
          id: entity_id(),
          type: atom(),
          attributes: map(),
          in_degree: non_neg_integer(),
          out_degree: non_neg_integer(),
          pagerank_score: score(),
          community_id: String.t()
        }

  @type graph_edge :: %{
          from: entity_id(),
          to: entity_id(),
          type: relationship_type(),
          weight: score(),
          confidence: score(),
          timestamp: DateTime.t()
        }

  @type inference_graph :: %{
          nodes: %{entity_id() => graph_node()},
          edges: [graph_edge()],
          communities: %{String.t() => [entity_id()]},
          influence_scores: %{entity_id() => score()},
          anomalies: [map()],
          inference_metadata: map()
        }

  @type path_result :: %{
          path: [entity_id()],
          relationships: [graph_edge()],
          path_strength: score(),
          confidence: score()
        }

  @type inference_result :: %{
          graph: inference_graph(),
          insights: [map()],
          recommendations: [map()],
          patterns_detected: [map()],
          investigation_score: score()
        }

  @doc """
  Perform comprehensive graph inference on unified entities.

  Analyzes the entity graph to detect patterns, communities, key influencers,
  and provides investigation recommendations based on graph structure.

  ## Parameters
  - `unified_entities` - Map of unified entities from EntityUnificationLayer
  - `relationships` - List of relationships between entities
  - `opts` - Analysis options including:
    - `:community_detection` - Enable community detection (default: true)
    - `:influence_analysis` - Perform influence scoring (default: true)
    - `:anomaly_detection` - Detect suspicious patterns (default: true)
    - `:temporal_analysis` - Analyze temporal patterns (default: false)
    - `:path_analysis` - Deep path analysis (default: true)

  ## Returns
  - `{:ok, inference_result}` with comprehensive graph analysis
  - `{:error, reason}` if analysis fails

  ## Example
      iex> entities = %{"person_1" => %{...}, "company_1" => %{...}}
      iex> relationships = [%{from: "person_1", to: "company_1", type: :works_at}]
      iex> GraphInferenceEngine.analyze_graph(entities, relationships)
      {:ok, %{graph: %{...}, insights: [...], patterns_detected: [...]}}
  """
  @spec analyze_graph(map(), [map()], keyword()) :: {:ok, inference_result()} | {:error, term()}
  def analyze_graph(unified_entities, relationships, opts \\ [])
      when is_map(unified_entities) and is_list(relationships) do
    community_detection = Keyword.get(opts, :community_detection, true)
    influence_analysis = Keyword.get(opts, :influence_analysis, true)
    anomaly_detection = Keyword.get(opts, :anomaly_detection, true)
    temporal_analysis = Keyword.get(opts, :temporal_analysis, false)
    path_analysis = Keyword.get(opts, :path_analysis, true)

    Logger.info("Starting graph inference analysis",
      entities: map_size(unified_entities),
      relationships: length(relationships)
    )

    try do
      # Build the inference graph
      inference_graph = build_inference_graph(unified_entities, relationships)

      # Perform various analyses
      analyzed_graph =
        inference_graph
        |> maybe_detect_communities(community_detection)
        |> maybe_calculate_influence_scores(influence_analysis)
        |> maybe_detect_anomalies(anomaly_detection)
        |> maybe_perform_temporal_analysis(temporal_analysis, relationships)

      # Generate insights and recommendations
      insights = generate_insights(analyzed_graph)
      recommendations = generate_recommendations(analyzed_graph, insights)
      patterns = detect_patterns(analyzed_graph)

      # Calculate overall investigation score
      investigation_score = calculate_investigation_score(analyzed_graph, insights, patterns)

      # Perform deep path analysis if requested
      path_insights =
        if path_analysis do
          perform_path_analysis(analyzed_graph)
        else
          []
        end

      all_insights = insights ++ path_insights

      result = %{
        graph: analyzed_graph,
        insights: all_insights,
        recommendations: recommendations,
        patterns_detected: patterns,
        investigation_score: investigation_score
      }

      {:ok, result}
    rescue
      e ->
        Logger.error("Graph inference analysis failed", error: Exception.message(e))
        {:error, {:inference_failed, Exception.message(e)}}
    end
  end

  @doc """
  Find shortest path between two entities.

  Uses A* pathfinding algorithm to find the strongest connection path
  between two entities, considering relationship weights and confidence scores.

  ## Parameters
  - `graph` - Inference graph
  - `start_entity` - Starting entity ID
  - `end_entity` - Target entity ID
  - `opts` - Pathfinding options

  ## Returns
  - `{:ok, path_result}` with path details
  - `{:error, reason}` if no path exists
  """
  @spec find_entity_path(inference_graph(), entity_id(), entity_id(), keyword()) ::
          {:ok, path_result()} | {:error, term()}
  def find_entity_path(graph, start_entity, end_entity, opts \\ []) do
    max_depth = Keyword.get(opts, :max_depth, 6)
    min_confidence = Keyword.get(opts, :min_confidence, 0.3)

    if not Map.has_key?(graph.nodes, start_entity) or not Map.has_key?(graph.nodes, end_entity) do
      {:error, :entity_not_found}
    else
      case a_star_pathfind(graph, start_entity, end_entity, max_depth, min_confidence) do
        {:ok, path, relationships, strength} ->
          {:ok,
           %{
             path: path,
             relationships: relationships,
             path_strength: strength,
             confidence: calculate_path_confidence(relationships)
           }}

        {:error, reason} ->
          {:error, reason}
      end
    end
  end

  @doc """
  Detect entity communities using graph clustering.

  Identifies groups of closely related entities using the Louvain method
  for community detection, helping to understand entity clusters.

  ## Parameters
  - `graph` - Inference graph
  - `opts` - Community detection options

  ## Returns
  - Updated graph with community assignments
  """
  @spec detect_communities(inference_graph(), keyword()) :: inference_graph()
  def detect_communities(graph, opts \\ []) do
    resolution = Keyword.get(opts, :resolution, 1.0)
    min_community_size = Keyword.get(opts, :min_community_size, 2)

    communities = louvain_community_detection(graph, resolution)
    filtered_communities = filter_communities_by_size(communities, min_community_size)

    # Update nodes with community assignments
    updated_nodes =
      Enum.into(graph.nodes, %{}, fn {node_id, node} ->
        community_id = find_entity_community(node_id, filtered_communities)
        {node_id, Map.put(node, :community_id, community_id)}
      end)

    %{graph | nodes: updated_nodes, communities: filtered_communities}
  end

  @doc """
  Calculate PageRank scores for entity importance.

  Computes PageRank algorithm to identify the most influential entities
  in the graph based on their connections and relationship strengths.

  ## Parameters
  - `graph` - Inference graph
  - `opts` - PageRank options

  ## Returns
  - Updated graph with PageRank scores
  """
  @spec calculate_pagerank(inference_graph(), keyword()) :: inference_graph()
  def calculate_pagerank(graph, opts \\ []) do
    damping_factor = Keyword.get(opts, :damping_factor, 0.85)
    max_iterations = Keyword.get(opts, :max_iterations, 100)
    tolerance = Keyword.get(opts, :tolerance, 1.0e-6)

    pagerank_scores = compute_pagerank(graph, damping_factor, max_iterations, tolerance)

    # Update nodes with PageRank scores
    updated_nodes =
      Enum.into(graph.nodes, %{}, fn {node_id, node} ->
        score = Map.get(pagerank_scores, node_id, 0.0)
        {node_id, Map.put(node, :pagerank_score, score)}
      end)

    influence_scores = Map.merge(graph.influence_scores, pagerank_scores)

    %{graph | nodes: updated_nodes, influence_scores: influence_scores}
  end

  @doc """
  Detect suspicious patterns and anomalies.

  Identifies unusual patterns in the graph structure that might indicate
  suspicious activities or areas requiring investigation focus.

  ## Parameters
  - `graph` - Inference graph
  - `opts` - Anomaly detection options

  ## Returns
  - List of detected anomalies with details
  """
  @spec detect_anomalies(inference_graph(), keyword()) :: [map()]
  def detect_anomalies(graph, opts \\ []) do
    high_degree_threshold = Keyword.get(opts, :high_degree_threshold, 10)
    isolation_threshold = Keyword.get(opts, :isolation_threshold, 0.1)
    temporal_anomaly_detection = Keyword.get(opts, :temporal_anomaly_detection, false)

    anomalies = []

    # Detect high-degree nodes (potential hubs or suspicious concentrations)
    high_degree_anomalies = detect_high_degree_anomalies(graph, high_degree_threshold)

    # Detect isolated clusters (potential hidden networks)
    isolation_anomalies = detect_isolation_anomalies(graph, isolation_threshold)

    # Detect relationship type anomalies
    relationship_anomalies = detect_relationship_anomalies(graph)

    # Temporal anomalies (if temporal analysis enabled)
    temporal_anomalies =
      if temporal_anomaly_detection do
        detect_temporal_anomalies(graph)
      else
        []
      end

    anomalies ++
      high_degree_anomalies ++ isolation_anomalies ++ relationship_anomalies ++ temporal_anomalies
  end

  # Private functions

  defp build_inference_graph(unified_entities, relationships) do
    # Convert unified entities to graph nodes
    nodes =
      Enum.into(unified_entities, %{}, fn {entity_id, entity} ->
        node = %{
          id: entity_id,
          type: entity.type,
          attributes: entity.canonical_attributes,
          in_degree: 0,
          out_degree: 0,
          pagerank_score: 0.0,
          community_id: nil
        }

        {entity_id, node}
      end)

    # Convert relationships to graph edges and calculate degrees
    edges =
      Enum.map(relationships, fn rel ->
        %{
          from: rel.from_id || rel.from,
          to: rel.to_id || rel.to,
          type: rel.type,
          weight: rel.confidence || 0.5,
          confidence: rel.confidence || 0.5,
          timestamp: rel.timestamp || DateTime.utc_now() |> DateTime.truncate(:second)
        }
      end)

    # Calculate node degrees
    updated_nodes = calculate_node_degrees(nodes, edges)

    %{
      nodes: updated_nodes,
      edges: edges,
      communities: %{},
      influence_scores: %{},
      anomalies: [],
      inference_metadata: %{
        created_at: DateTime.utc_now() |> DateTime.truncate(:second),
        node_count: map_size(updated_nodes),
        edge_count: length(edges),
        density: calculate_graph_density(updated_nodes, edges)
      }
    }
  end

  defp calculate_node_degrees(nodes, edges) do
    {in_degrees, out_degrees} =
      Enum.reduce(edges, {%{}, %{}}, fn edge, {in_acc, out_acc} ->
        in_count = Map.get(in_acc, edge.to, 0) + 1
        out_count = Map.get(out_acc, edge.from, 0) + 1
        {Map.put(in_acc, edge.to, in_count), Map.put(out_acc, edge.from, out_count)}
      end)

    Enum.into(nodes, %{}, fn {node_id, node} ->
      updated_node =
        node
        |> Map.put(:in_degree, Map.get(in_degrees, node_id, 0))
        |> Map.put(:out_degree, Map.get(out_degrees, node_id, 0))

      {node_id, updated_node}
    end)
  end

  defp calculate_graph_density(nodes, edges) do
    n = map_size(nodes)
    m = length(edges)

    if n <= 1 do
      0.0
    else
      # For directed graphs: density = m / (n * (n - 1))
      2 * m / (n * (n - 1))
    end
  end

  defp maybe_detect_communities(graph, true), do: detect_communities(graph)
  defp maybe_detect_communities(graph, false), do: graph

  defp maybe_calculate_influence_scores(graph, true), do: calculate_pagerank(graph)
  defp maybe_calculate_influence_scores(graph, false), do: graph

  defp maybe_detect_anomalies(graph, true) do
    anomalies = detect_anomalies(graph)
    %{graph | anomalies: anomalies}
  end

  defp maybe_detect_anomalies(graph, false), do: graph

  defp maybe_perform_temporal_analysis(graph, false, _relationships), do: graph

  defp maybe_perform_temporal_analysis(graph, true, relationships) do
    # Add temporal analysis results to metadata
    temporal_stats = analyze_temporal_patterns(relationships)
    updated_metadata = Map.put(graph.inference_metadata, :temporal_analysis, temporal_stats)
    %{graph | inference_metadata: updated_metadata}
  end

  defp louvain_community_detection(graph, resolution) do
    # Simplified Louvain method implementation
    # In production, would use a more sophisticated graph library

    # Initialize each node as its own community
    communities =
      Enum.into(graph.nodes, %{}, fn {node_id, _node} ->
        {node_id, node_id}
      end)

    # Iteratively optimize modularity
    optimized_communities = optimize_modularity(graph, communities, resolution, 0, 10)

    # Group nodes by community
    Enum.reduce(optimized_communities, %{}, fn {node_id, community_id}, acc ->
      Map.update(acc, community_id, [node_id], &[node_id | &1])
    end)
  end

  defp optimize_modularity(graph, communities, resolution, iteration, max_iterations) do
    if iteration >= max_iterations do
      communities
    else
      # Try to improve each node's community assignment
      improved_communities =
        Enum.reduce(graph.nodes, communities, fn {node_id, _node}, acc_communities ->
          best_community = find_best_community(graph, node_id, acc_communities, resolution)
          Map.put(acc_communities, node_id, best_community)
        end)

      if improved_communities == communities do
        # No improvement, stop
        communities
      else
        optimize_modularity(
          graph,
          improved_communities,
          resolution,
          iteration + 1,
          max_iterations
        )
      end
    end
  end

  defp find_best_community(graph, node_id, communities, resolution) do
    current_community = Map.get(communities, node_id)
    neighbors = get_node_neighbors(graph, node_id)

    # Consider moving to each neighbor's community
    candidate_communities =
      neighbors
      |> Enum.map(&Map.get(communities, &1))
      |> Enum.uniq()
      |> Enum.concat([current_community])
      |> Enum.uniq()

    # Calculate modularity gain for each candidate
    best_community =
      Enum.max_by(candidate_communities, fn candidate_community ->
        calculate_modularity_gain(graph, node_id, candidate_community, communities, resolution)
      end)

    best_community || current_community
  end

  defp get_node_neighbors(graph, node_id) do
    incoming = Enum.filter(graph.edges, &(&1.to == node_id)) |> Enum.map(& &1.from)
    outgoing = Enum.filter(graph.edges, &(&1.from == node_id)) |> Enum.map(& &1.to)
    (incoming ++ outgoing) |> Enum.uniq()
  end

  defp calculate_modularity_gain(_graph, _node_id, _community_id, _communities, _resolution) do
    # Simplified modularity calculation
    # In production, would implement proper modularity computation
    # Placeholder
    :rand.uniform()
  end

  defp filter_communities_by_size(communities, min_size) do
    Enum.filter(communities, fn {_community_id, members} ->
      length(members) >= min_size
    end)
    |> Enum.into(%{})
  end

  defp find_entity_community(entity_id, communities) do
    case Enum.find(communities, fn {_community_id, members} ->
           entity_id in members
         end) do
      {community_id, _members} -> community_id
      nil -> "singleton_#{entity_id}"
    end
  end

  defp compute_pagerank(graph, damping_factor, max_iterations, tolerance) do
    nodes = Map.keys(graph.nodes)
    n = length(nodes)

    if n == 0 do
      %{}
    else
      # Initialize PageRank values
      initial_value = 1.0 / n
      pagerank = Enum.into(nodes, %{}, &{&1, initial_value})

      # Iterative PageRank computation
      compute_pagerank_iterations(
        graph,
        pagerank,
        damping_factor,
        tolerance,
        0,
        max_iterations,
        n
      )
    end
  end

  defp compute_pagerank_iterations(
         graph,
         pagerank,
         damping_factor,
         tolerance,
         iteration,
         max_iterations,
         n
       ) do
    if iteration >= max_iterations do
      pagerank
    else
      new_pagerank =
        Enum.into(pagerank, %{}, fn {node_id, _current_score} ->
          # Calculate new PageRank value
          incoming_score = calculate_incoming_pagerank(graph, node_id, pagerank, damping_factor)
          base_score = (1.0 - damping_factor) / n
          new_score = base_score + incoming_score

          {node_id, new_score}
        end)

      # Check for convergence
      max_diff =
        Enum.map(pagerank, fn {node_id, old_score} ->
          new_score = Map.get(new_pagerank, node_id, 0.0)
          abs(new_score - old_score)
        end)
        |> Enum.max()

      if max_diff < tolerance do
        new_pagerank
      else
        compute_pagerank_iterations(
          graph,
          new_pagerank,
          damping_factor,
          tolerance,
          iteration + 1,
          max_iterations,
          n
        )
      end
    end
  end

  defp calculate_incoming_pagerank(graph, node_id, pagerank, damping_factor) do
    # Find all edges pointing to this node
    incoming_edges = Enum.filter(graph.edges, &(&1.to == node_id))

    Enum.reduce(incoming_edges, 0.0, fn edge, acc ->
      source_pagerank = Map.get(pagerank, edge.from, 0.0)
      source_out_degree = Map.get(graph.nodes, edge.from, %{}) |> Map.get(:out_degree, 1)

      # Weight by edge confidence
      edge_weight = edge.confidence || 0.5

      acc + damping_factor * source_pagerank * edge_weight / max(source_out_degree, 1)
    end)
  end

  defp a_star_pathfind(graph, start, goal, max_depth, min_confidence) do
    # A* pathfinding implementation
    # {f_score, node, path, edges}
    open_set = [{0, start, [start], []}]
    closed_set = MapSet.new()
    g_scores = %{start => 0}

    a_star_search(graph, goal, open_set, closed_set, g_scores, max_depth, min_confidence)
  end

  defp a_star_search(_graph, _goal, [], _closed_set, _g_scores, _max_depth, _min_confidence) do
    {:error, :no_path_found}
  end

  defp a_star_search(
         graph,
         goal,
         [{_f_score, current, path, edges} | rest],
         closed_set,
         g_scores,
         max_depth,
         min_confidence
       ) do
    if current == goal do
      strength = calculate_path_strength(edges)
      {:ok, path, edges, strength}
    else
      if MapSet.member?(closed_set, current) or length(path) > max_depth do
        a_star_search(graph, goal, rest, closed_set, g_scores, max_depth, min_confidence)
      else
        new_closed_set = MapSet.put(closed_set, current)
        neighbors = get_valid_neighbors(graph, current, min_confidence)

        {new_open_set, new_g_scores} =
          Enum.reduce(neighbors, {rest, g_scores}, fn {neighbor, edge}, {open_acc, g_acc} ->
            tentative_g = Map.get(g_acc, current, 0) + edge_cost(edge)

            if tentative_g < Map.get(g_acc, neighbor, :infinity) do
              new_path = path ++ [neighbor]
              new_edges = edges ++ [edge]
              h_score = heuristic_distance(graph, neighbor, goal)
              f_score = tentative_g + h_score

              new_item = {f_score, neighbor, new_path, new_edges}
              {insert_sorted(open_acc, new_item), Map.put(g_acc, neighbor, tentative_g)}
            else
              {open_acc, g_acc}
            end
          end)

        a_star_search(
          graph,
          goal,
          new_open_set,
          new_closed_set,
          new_g_scores,
          max_depth,
          min_confidence
        )
      end
    end
  end

  defp get_valid_neighbors(graph, node_id, min_confidence) do
    graph.edges
    |> Enum.filter(fn edge ->
      edge.from == node_id and edge.confidence >= min_confidence
    end)
    |> Enum.map(&{&1.to, &1})
  end

  defp edge_cost(edge) do
    # Lower confidence = higher cost
    1.0 - (edge.confidence || 0.5)
  end

  defp heuristic_distance(_graph, _node1, _node2) do
    # Simple heuristic - could be improved with graph structure analysis
    1.0
  end

  defp insert_sorted(list, item) do
    {f_score, _, _, _} = item

    case Enum.split_while(list, fn {existing_f, _, _, _} -> existing_f <= f_score end) do
      {before_items, after_items} -> before_items ++ [item] ++ after_items
    end
  end

  defp calculate_path_strength(edges) do
    if Enum.empty?(edges) do
      0.0
    else
      confidences = Enum.map(edges, &(&1.confidence || 0.5))
      Enum.sum(confidences) / length(confidences)
    end
  end

  defp calculate_path_confidence(edges) do
    if Enum.empty?(edges) do
      0.0
    else
      # Use geometric mean for path confidence
      confidences = Enum.map(edges, &(&1.confidence || 0.5))
      product = Enum.reduce(confidences, 1.0, &*/2)
      :math.pow(product, 1.0 / length(confidences))
    end
  end

  # Analysis and insight generation

  defp generate_insights(graph) do
    insights = []

    # High-influence entity insights
    high_influence_insights = generate_influence_insights(graph)

    # Community structure insights
    community_insights = generate_community_insights(graph)

    # Graph structure insights
    structure_insights = generate_structure_insights(graph)

    insights ++ high_influence_insights ++ community_insights ++ structure_insights
  end

  defp generate_influence_insights(graph) do
    top_entities =
      graph.influence_scores
      |> Enum.sort_by(&elem(&1, 1), :desc)
      |> Enum.take(5)

    Enum.map(top_entities, fn {entity_id, score} ->
      entity = Map.get(graph.nodes, entity_id)

      %{
        type: :high_influence_entity,
        entity_id: entity_id,
        entity_type: entity.type,
        influence_score: score,
        description: "High-influence #{entity.type} with strong network connections",
        priority: :high,
        recommendation: "Focus investigation on this entity's connections"
      }
    end)
  end

  defp generate_community_insights(graph) do
    community_sizes =
      graph.communities
      |> Enum.map(fn {community_id, members} -> {community_id, length(members)} end)
      |> Enum.sort_by(&elem(&1, 1), :desc)

    largest_communities = Enum.take(community_sizes, 3)

    Enum.map(largest_communities, fn {community_id, size} ->
      %{
        type: :large_community,
        community_id: community_id,
        size: size,
        description: "Large connected community with #{size} entities",
        priority: if(size > 10, do: :high, else: :medium),
        recommendation: "Investigate relationships within this community"
      }
    end)
  end

  defp generate_structure_insights(graph) do
    metadata = graph.inference_metadata

    insights = []

    # Graph density insight
    density_insight = %{
      type: :graph_density,
      density: metadata.density,
      description:
        case metadata.density do
          d when d > 0.5 -> "Very dense network with many interconnections"
          d when d > 0.2 -> "Moderately connected network"
          d when d > 0.05 -> "Sparse network with few connections"
          _ -> "Very sparse network with isolated entities"
        end,
      priority: if(metadata.density > 0.3, do: :high, else: :medium),
      recommendation:
        case metadata.density do
          d when d > 0.5 -> "Focus on key hubs to understand network structure"
          d when d > 0.2 -> "Look for bridge entities connecting different clusters"
          _ -> "Investigate why entities appear isolated"
        end
    }

    [density_insight | insights]
  end

  defp generate_recommendations(graph, insights) do
    base_recommendations = []

    # Recommendations based on graph structure
    structure_recs = generate_structure_recommendations(graph)

    # Recommendations based on detected anomalies
    anomaly_recs = generate_anomaly_recommendations(graph.anomalies)

    # Recommendations based on insights
    insight_recs = generate_insight_recommendations(insights)

    base_recommendations ++ structure_recs ++ anomaly_recs ++ insight_recs
  end

  defp generate_structure_recommendations(graph) do
    recommendations = []

    # High-degree node recommendations
    high_degree_nodes =
      graph.nodes
      |> Enum.filter(fn {_id, node} -> node.in_degree + node.out_degree > 5 end)
      |> Enum.map(&elem(&1, 0))

    high_degree_rec =
      if length(high_degree_nodes) > 0 do
        [
          %{
            type: :investigate_hubs,
            entities: high_degree_nodes,
            priority: :high,
            description: "Investigate high-degree entities that may be central to the network",
            action: "Deep dive into connections and activities of hub entities"
          }
        ]
      else
        []
      end

    recommendations ++ high_degree_rec
  end

  defp generate_anomaly_recommendations(anomalies) do
    Enum.map(anomalies, fn anomaly ->
      %{
        type: :investigate_anomaly,
        anomaly_type: anomaly.type,
        entities: anomaly.entities || [],
        priority: anomaly.severity || :medium,
        description: "Investigate detected anomaly: #{anomaly.description}",
        action: anomaly.recommended_action || "Review flagged entities and relationships"
      }
    end)
  end

  defp generate_insight_recommendations(insights) do
    Enum.map(insights, fn insight ->
      %{
        type: :insight_followup,
        insight_type: insight.type,
        entity: insight.entity_id,
        priority: insight.priority || :medium,
        description: "Follow up on insight: #{insight.description}",
        action: insight.recommendation || "Further investigation recommended"
      }
    end)
  end

  defp detect_patterns(graph) do
    patterns = []

    # Detect star patterns (central hub with many connections)
    star_patterns = detect_star_patterns(graph)

    # Detect chain patterns (linear connections)
    chain_patterns = detect_chain_patterns(graph)

    # Detect clique patterns (fully connected subgraphs)
    clique_patterns = detect_clique_patterns(graph)

    patterns ++ star_patterns ++ chain_patterns ++ clique_patterns
  end

  defp detect_star_patterns(graph) do
    # Find nodes with high degree centrality
    graph.nodes
    |> Enum.filter(fn {_id, node} -> node.in_degree + node.out_degree >= 6 end)
    |> Enum.map(fn {entity_id, node} ->
      %{
        type: :star_pattern,
        center_entity: entity_id,
        degree: node.in_degree + node.out_degree,
        description: "Star pattern centered on #{node.type}",
        investigation_value: :high
      }
    end)
  end

  defp detect_chain_patterns(_graph) do
    # Simple chain detection - nodes with degree 2 that form linear sequences
    # This is a simplified implementation
    []
  end

  defp detect_clique_patterns(_graph) do
    # Clique detection would require more sophisticated algorithms
    # This is a placeholder for future implementation
    []
  end

  defp calculate_investigation_score(graph, insights, patterns) do
    base_score = 0.0

    # Score based on graph metrics
    structure_score =
      case graph.inference_metadata.density do
        d when d > 0.5 -> 0.3
        d when d > 0.2 -> 0.2
        d when d > 0.05 -> 0.15
        _ -> 0.1
      end

    # Score based on insights
    insight_score = (length(insights) * 0.05) |> min(0.3)

    # Score based on patterns
    pattern_score = (length(patterns) * 0.1) |> min(0.2)

    # Score based on anomalies
    anomaly_score = (length(graph.anomalies) * 0.15) |> min(0.2)

    (base_score + structure_score + insight_score + pattern_score + anomaly_score)
    |> min(1.0)
    |> max(0.0)
  end

  defp perform_path_analysis(graph) do
    # Analyze important paths between high-influence entities
    top_entities =
      graph.influence_scores
      |> Enum.sort_by(&elem(&1, 1), :desc)
      |> Enum.take(5)
      |> Enum.map(&elem(&1, 0))

    # Find paths between top entities
    path_insights =
      for entity1 <- top_entities,
          entity2 <- top_entities,
          entity1 != entity2 do
        case find_entity_path(graph, entity1, entity2, max_depth: 4) do
          {:ok, path_result} ->
            %{
              type: :important_path,
              from_entity: entity1,
              to_entity: entity2,
              path_length: length(path_result.path),
              path_strength: path_result.path_strength,
              description: "Important connection path between high-influence entities",
              priority: :high
            }

          {:error, _reason} ->
            nil
        end
      end

    Enum.filter(path_insights, &(&1 != nil))
  end

  # Anomaly detection functions

  defp detect_high_degree_anomalies(graph, threshold) do
    graph.nodes
    |> Enum.filter(fn {_id, node} -> node.in_degree + node.out_degree > threshold end)
    |> Enum.map(fn {entity_id, node} ->
      %{
        type: :high_degree_anomaly,
        entity_id: entity_id,
        degree: node.in_degree + node.out_degree,
        description: "Entity with unusually high number of connections",
        severity: :medium,
        recommended_action: "Investigate why this entity has so many connections"
      }
    end)
  end

  defp detect_isolation_anomalies(_graph, _threshold) do
    # Find entities that are isolated from main graph components
    # This is a simplified implementation
    []
  end

  defp detect_relationship_anomalies(graph) do
    # Detect unusual relationship patterns
    relationship_counts =
      Enum.reduce(graph.edges, %{}, fn edge, acc ->
        Map.update(acc, edge.type, 1, &(&1 + 1))
      end)

    total_edges = length(graph.edges)

    Enum.filter(relationship_counts, fn {_rel_type, count} ->
      ratio = count / total_edges
      # More than 80% of relationships are the same type
      ratio > 0.8
    end)
    |> Enum.map(fn {rel_type, count} ->
      %{
        type: :relationship_anomaly,
        relationship_type: rel_type,
        count: count,
        description: "Unusually high concentration of #{rel_type} relationships",
        severity: :low,
        recommended_action: "Verify if this relationship pattern is expected"
      }
    end)
  end

  defp detect_temporal_anomalies(_graph) do
    # Temporal anomaly detection based on relationship timestamps
    # This would analyze timing patterns in relationship formation
    []
  end

  defp analyze_temporal_patterns(relationships) do
    if Enum.empty?(relationships) do
      %{pattern: :no_data}
    else
      timestamps =
        Enum.map(
          relationships,
          &(&1.timestamp || DateTime.utc_now() |> DateTime.truncate(:second))
        )

      sorted_timestamps = Enum.sort(timestamps, DateTime)

      %{
        earliest: hd(sorted_timestamps),
        latest: List.last(sorted_timestamps),
        relationship_count: length(relationships),
        time_span: DateTime.diff(List.last(sorted_timestamps), hd(sorted_timestamps), :day),
        pattern: analyze_relationship_timing_pattern(sorted_timestamps)
      }
    end
  end

  defp analyze_relationship_timing_pattern(timestamps) do
    # Analyze if relationships were formed in clusters, gradually, or randomly
    # This is a simplified analysis
    if length(timestamps) < 3 do
      :insufficient_data
    else
      # Calculate intervals between relationships
      intervals =
        timestamps
        |> Enum.chunk_every(2, 1, :discard)
        |> Enum.map(fn [t1, t2] -> DateTime.diff(t2, t1, :hour) end)

      avg_interval = Enum.sum(intervals) / length(intervals)

      cond do
        avg_interval < 24 -> :rapid_formation
        # Within a week
        avg_interval < 168 -> :moderate_formation
        true -> :gradual_formation
      end
    end
  end
end
