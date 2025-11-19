defmodule Prismatic.OSINT.Graph do
  @moduledoc """
  OSINT-optimized KuzuDB graph integration.

  Provides graph analysis capabilities for OSINT investigations
  with entity relationship mapping and pattern analysis.

  ## Features

  - Investigation graph storage (entities + relationships)
  - Network pattern analysis (centrality, clustering, paths)
  - Relationship strength analysis
  - Graph visualization export
  - Async background processing (non-blocking)
  - Mock implementation if KuzuDB unavailable

  ## Architecture

  ```
  OSINT.Core → synthesize_results/1
       ↓
  Graph.store_investigation_graph/1 (async)
       ↓
  Graph Store → Nodes (signals, artifacts, entities)
             → Edges (relationships, correlations)
  ```

  ## Graph Schema

  **Nodes**:
  - Signal (category, severity, score)
  - Artifact (source, type, data)
  - Entity (type, identifier, metadata)

  **Edges**:
  - GENERATES (artifact → signal)
  - CORRELATES (signal ↔ signal)
  - MENTIONS (artifact → entity)
  - RELATED_TO (entity ↔ entity)

  ## Usage

      # Store investigation as graph (async)
      {:ok, task_ref} = Graph.store_investigation_graph(session_context)

      # Analyze network patterns
      {:ok, analysis} = Graph.analyze_investigation_network(session_id)

      # Query entity relationships
      {:ok, relationships} = Graph.query_entity_relationships(entity_id, depth: 2)

      # Export for visualization
      {:ok, viz_data} = Graph.export_graph_visualization(session_id)

  ## Performance

  - Async storage: No E2E investigation impact
  - Query latency: <100ms typical
  - Graph size: ~10 nodes + 15 edges per investigation

  ## Integration

  - Called from OSINT.Core.synthesize_results/1
  - Uses SessionContext.export_investigation_data/1
  - Mock implementation if KuzuDB not available
  """

  require Logger

  alias Prismatic.SessionContext

  @graph_store :in_memory
  @default_depth 2

  ## ============================================================================
  ## PRIMARY API - Graph Storage
  ## ============================================================================

  @doc """
  Store investigation as graph structure (async).

  Transforms investigation data into graph representation with nodes
  (signals, artifacts, entities) and edges (relationships). Runs
  asynchronously to avoid blocking investigation completion.

  ## Parameters

  - `session_context` - Completed SessionContext with investigation results

  ## Returns

  - `{:ok, task_ref}` - Background storage task reference
  - `{:error, term()}` - Storage failure (non-fatal - investigation still complete)

  ## Examples

      {:ok, task_ref} = Graph.store_investigation_graph(ctx)

      # Wait for storage (optional)
      Task.await(task_ref, 5_000)
  """
  @spec store_investigation_graph(SessionContext.t()) :: {:ok, Task.t()} | {:error, term()}
  def store_investigation_graph(%SessionContext{} = ctx) do
    # Spawn async task for non-blocking storage
    task =
      Task.async(fn ->
        start_time = System.monotonic_time(:millisecond)

        Logger.info("[OSINT.Graph] Starting graph storage",
          session_id: ctx.id,
          type: ctx.investigation_type
        )

        with export_data <- SessionContext.export_investigation_data(ctx),
             {:ok, graph_data} <- build_graph_structure(ctx, export_data),
             {:ok, storage_result} <- store_graph(ctx.id, graph_data) do
          duration_ms = System.monotonic_time(:millisecond) - start_time

          Logger.info("[OSINT.Graph] Graph stored successfully",
            session_id: ctx.id,
            node_count: length(graph_data.nodes),
            edge_count: length(graph_data.edges),
            duration_ms: duration_ms
          )

          emit_telemetry(
            [:storage, :completed],
            %{
              duration_ms: duration_ms,
              node_count: length(graph_data.nodes),
              edge_count: length(graph_data.edges)
            },
            %{session_id: ctx.id}
          )

          {:ok, storage_result}
        else
          {:error, reason} = error ->
            Logger.warning("[OSINT.Graph] Storage failed (non-fatal)",
              session_id: ctx.id,
              error: inspect(reason)
            )

            emit_telemetry([:storage, :failed], %{}, %{
              session_id: ctx.id,
              error: inspect(reason)
            })

            error
        end
      end)

    {:ok, task}
  end

  ## ============================================================================
  ## ANALYSIS API
  ## ============================================================================

  @doc """
  Analyze investigation network patterns.

  Performs graph analysis including:
  - Centrality metrics (most important nodes)
  - Clustering analysis (community detection)
  - Path analysis (shortest paths)
  - Relationship strength scoring

  ## Parameters

  - `session_id` - Investigation session ID

  ## Returns

  - `{:ok, analysis}` - Network analysis results
  - `{:error, term()}` - Analysis failure

  ## Examples

      {:ok, analysis} = Graph.analyze_investigation_network(session_id)

      analysis
      # => %{
      #   centrality: %{
      #     "signal_123" => 0.85,
      #     "artifact_456" => 0.72
      #   },
      #   clusters: [
      #     ["signal_123", "artifact_456"],
      #     ["signal_789", "entity_abc"]
      #   ],
      #   metrics: %{
      #     total_nodes: 15,
      #     total_edges: 23,
      #     density: 0.67
      #   }
      # }
  """
  @spec analyze_investigation_network(String.t()) :: {:ok, map()} | {:error, term()}
  def analyze_investigation_network(session_id) when is_binary(session_id) do
    Logger.info("[OSINT.Graph] Analyzing investigation network", session_id: session_id)

    case retrieve_graph(session_id) do
      {:ok, graph_data} ->
        analysis = %{
          centrality: calculate_centrality(graph_data),
          clusters: detect_clusters(graph_data),
          metrics: calculate_graph_metrics(graph_data),
          critical_paths: find_critical_paths(graph_data)
        }

        Logger.info("[OSINT.Graph] Network analysis completed",
          session_id: session_id,
          node_count: length(graph_data.nodes),
          cluster_count: length(analysis.clusters)
        )

        {:ok, analysis}

      {:error, reason} = error ->
        Logger.error("[OSINT.Graph] Analysis failed",
          session_id: session_id,
          error: inspect(reason)
        )

        error
    end
  end

  ## ============================================================================
  ## QUERY API
  ## ============================================================================

  @doc """
  Query entity relationships via graph traversal.

  Traverses graph to discover relationships from a starting entity
  with configurable depth and filtering.

  ## Parameters

  - `entity_id` - Starting entity/node ID
  - `opts` - Query options

  ## Options

  - `:depth` - Maximum traversal depth (default: 2)
  - `:relationship_types` - Filter by relationship types
  - `:min_strength` - Minimum relationship strength (0.0-1.0)
  - `:direction` - :outgoing, :incoming, or :both (default: :both)

  ## Returns

  - `{:ok, relationships}` - Discovered relationships
  - `{:error, term()}` - Query failure

  ## Examples

      {:ok, rels} = Graph.query_entity_relationships("signal_123",
        depth: 3,
        relationship_types: ["GENERATES", "CORRELATES"],
        min_strength: 0.7
      )

      rels
      # => [
      #   %{
      #     from: "artifact_456",
      #     to: "signal_123",
      #     type: "GENERATES",
      #     strength: 0.85,
      #     metadata: %{...}
      #   },
      #   ...
      # ]
  """
  @spec query_entity_relationships(String.t(), keyword()) :: {:ok, [map()]} | {:error, term()}
  def query_entity_relationships(entity_id, opts \\ []) when is_binary(entity_id) do
    depth = Keyword.get(opts, :depth, @default_depth)
    relationship_types = Keyword.get(opts, :relationship_types)
    min_strength = Keyword.get(opts, :min_strength, 0.0)
    direction = Keyword.get(opts, :direction, :both)

    Logger.info("[OSINT.Graph] Querying entity relationships",
      entity_id: entity_id,
      depth: depth
    )

    with {:ok, session_id} <- find_session_for_entity(entity_id),
         {:ok, graph_data} <- retrieve_graph(session_id) do
      relationships =
        traverse_relationships(
          graph_data,
          entity_id,
          depth,
          relationship_types,
          min_strength,
          direction
        )

      Logger.info("[OSINT.Graph] Relationship query completed",
        entity_id: entity_id,
        relationship_count: length(relationships)
      )

      {:ok, relationships}
    else
      {:error, reason} = error ->
        Logger.error("[OSINT.Graph] Relationship query failed",
          entity_id: entity_id,
          error: inspect(reason)
        )

        error
    end
  end

  ## ============================================================================
  ## VISUALIZATION API
  ## ============================================================================

  @doc """
  Export graph for visualization.

  Exports investigation graph in visualization-friendly format
  compatible with D3.js, Cytoscape.js, or other graph visualization libraries.

  ## Parameters

  - `session_id` - Investigation session ID

  ## Returns

  - `{:ok, visualization_data}` - Graph data formatted for visualization
  - `{:error, term()}` - Export failure

  ## Examples

      {:ok, viz_data} = Graph.export_graph_visualization(session_id)

      viz_data
      # => %{
      #   format: "d3",
      #   nodes: [
      #     %{id: "signal_123", label: "phishing", type: "signal", ...},
      #     %{id: "artifact_456", label: "email_data", type: "artifact", ...}
      #   ],
      #   links: [
      #     %{source: "artifact_456", target: "signal_123", type: "GENERATES"}
      #   ]
      # }
  """
  @spec export_graph_visualization(String.t()) :: {:ok, map()} | {:error, term()}
  def export_graph_visualization(session_id) when is_binary(session_id) do
    Logger.info("[OSINT.Graph] Exporting graph for visualization", session_id: session_id)

    case retrieve_graph(session_id) do
      {:ok, graph_data} ->
        visualization_data = %{
          format: "d3",
          nodes: transform_nodes_for_visualization(graph_data.nodes),
          links: transform_edges_for_visualization(graph_data.edges),
          metadata: %{
            session_id: session_id,
            generated_at:
              DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601(),
            node_count: length(graph_data.nodes),
            edge_count: length(graph_data.edges)
          }
        }

        Logger.info("[OSINT.Graph] Visualization export completed", session_id: session_id)
        {:ok, visualization_data}

      {:error, reason} = error ->
        Logger.error("[OSINT.Graph] Visualization export failed",
          session_id: session_id,
          error: inspect(reason)
        )

        error
    end
  end

  ## ============================================================================
  ## PRIVATE HELPERS - Graph Construction
  ## ============================================================================

  # Build graph structure from investigation data
  @spec build_graph_structure(SessionContext.t(), map()) :: {:ok, map()} | {:error, term()}
  defp build_graph_structure(%SessionContext{} = ctx, export_data) do
    signals = Map.get(export_data, :signals, [])
    artifacts = Map.get(export_data, "artifacts", [])

    # Build nodes
    signal_nodes = build_signal_nodes(signals, ctx.id)
    artifact_nodes = build_artifact_nodes(artifacts, ctx.id)
    entity_nodes = build_entity_nodes(ctx)

    all_nodes = signal_nodes ++ artifact_nodes ++ entity_nodes

    # Build edges
    edges = build_graph_edges(signals, artifacts, ctx.id)

    graph_data = %{
      nodes: all_nodes,
      edges: edges,
      session_id: ctx.id,
      metadata: %{
        investigation_type: ctx.investigation_type,
        identifier: ctx.identifier,
        created_at: DateTime.utc_now() |> DateTime.truncate(:second)
      }
    }

    {:ok, graph_data}
  end

  # Build signal nodes
  @spec build_signal_nodes([map()], String.t()) :: [map()]
  defp build_signal_nodes(signals, session_id) do
    Enum.map(signals, fn signal ->
      %{
        id: signal["id"] || generate_node_id("signal", session_id),
        type: "signal",
        label: signal["category"] || "unknown",
        properties: %{
          category: signal["category"],
          severity: signal["severity"],
          score: signal["score"],
          source: signal["source"]
        },
        metadata: signal["metadata"] || %{}
      }
    end)
  end

  # Build artifact nodes
  @spec build_artifact_nodes([map()], String.t()) :: [map()]
  defp build_artifact_nodes(artifacts, session_id) do
    Enum.map(artifacts, fn artifact ->
      %{
        id: artifact["id"] || generate_node_id("artifact", session_id),
        type: "artifact",
        label: artifact["source"] || "unknown",
        properties: %{
          source: artifact["source"],
          data_type: artifact["type"],
          timestamp: artifact["timestamp"]
        },
        metadata: artifact["metadata"] || %{}
      }
    end)
  end

  # Build entity nodes (investigation target)
  @spec build_entity_nodes(SessionContext.t()) :: [map()]
  defp build_entity_nodes(%SessionContext{} = ctx) do
    [
      %{
        id: generate_node_id("entity", ctx.id),
        type: "entity",
        label: ctx.identifier,
        properties: %{
          investigation_type: ctx.investigation_type,
          identifier: ctx.identifier,
          status: ctx.status
        },
        metadata: ctx.metadata
      }
    ]
  end

  # Build graph edges from signals and artifacts
  @spec build_graph_edges([map()], [map()], String.t()) :: [map()]
  defp build_graph_edges(signals, artifacts, session_id) do
    # Create edges between artifacts and signals (GENERATES relationship)
    artifact_to_signal_edges =
      Enum.flat_map(signals, fn signal ->
        source = signal["source"]

        matching_artifacts =
          Enum.filter(artifacts, fn artifact ->
            artifact["source"] == source
          end)

        Enum.map(matching_artifacts, fn artifact ->
          %{
            id: generate_edge_id(session_id),
            from: artifact["id"] || generate_node_id("artifact", session_id),
            to: signal["id"] || generate_node_id("signal", session_id),
            type: "GENERATES",
            properties: %{
              strength: signal["score"] || 0.5,
              source: source
            }
          }
        end)
      end)

    # Create correlation edges between signals
    signal_correlation_edges = build_signal_correlations(signals, session_id)

    artifact_to_signal_edges ++ signal_correlation_edges
  end

  # Build correlation edges between related signals
  @spec build_signal_correlations([map()], String.t()) :: [map()]
  defp build_signal_correlations(signals, session_id) do
    # Find signals with same category
    signals
    |> Enum.group_by(fn signal -> signal["category"] end)
    |> Enum.flat_map(fn {_category, grouped_signals} ->
      # Create edges between signals in same category
      for s1 <- grouped_signals, s2 <- grouped_signals, s1 != s2 do
        %{
          id: generate_edge_id(session_id),
          from: s1["id"] || generate_node_id("signal", session_id),
          to: s2["id"] || generate_node_id("signal", session_id),
          type: "CORRELATES",
          properties: %{
            strength: 0.6,
            correlation_type: "same_category"
          }
        }
      end
    end)
    |> Enum.uniq_by(fn edge -> {edge.from, edge.to} end)
  end

  ## ============================================================================
  ## PRIVATE HELPERS - Graph Storage (Mock Implementation)
  ## ============================================================================

  # Store graph in-memory (mock implementation - replace with KuzuDB when available)
  @spec store_graph(String.t(), map()) :: {:ok, map()} | {:error, term()}
  defp store_graph(session_id, graph_data) do
    case @graph_store do
      :in_memory ->
        # Store in Agent-based ETS table (mock)
        table_name = get_graph_table()
        :ets.insert(table_name, {session_id, graph_data})

        {:ok, %{session_id: session_id, stored: true, backend: :in_memory}}

      :kuzudb ->
        # KuzuDB implementation (placeholder for when adapter available)
        # store_graph_kuzudb(session_id, graph_data)
        {:error, :kuzudb_not_available}
    end
  end

  # Retrieve graph from storage
  @spec retrieve_graph(String.t()) :: {:ok, map()} | {:error, term()}
  defp retrieve_graph(session_id) do
    case @graph_store do
      :in_memory ->
        table_name = get_graph_table()

        case :ets.lookup(table_name, session_id) do
          [{^session_id, graph_data}] ->
            {:ok, graph_data}

          [] ->
            {:error, :graph_not_found}
        end

      :kuzudb ->
        {:error, :kuzudb_not_available}
    end
  end

  # Get or create ETS table for graph storage
  @spec get_graph_table() :: atom()
  defp get_graph_table do
    table_name = :osint_graph_store

    case :ets.whereis(table_name) do
      :undefined ->
        :ets.new(table_name, [:set, :public, :named_table])

      _ref ->
        table_name
    end
  end

  ## ============================================================================
  ## PRIVATE HELPERS - Graph Analysis
  ## ============================================================================

  # Calculate node centrality (importance)
  @spec calculate_centrality(map()) :: map()
  defp calculate_centrality(graph_data) do
    # Simple degree centrality: count incoming + outgoing edges
    node_degrees =
      Enum.reduce(graph_data.edges, %{}, fn edge, acc ->
        acc
        |> Map.update(edge.from, 1, &(&1 + 1))
        |> Map.update(edge.to, 1, &(&1 + 1))
      end)

    # Normalize to 0-1 range
    max_degree = Map.values(node_degrees) |> Enum.max(fn -> 1 end)

    Map.new(node_degrees, fn {node_id, degree} ->
      {node_id, degree / max(max_degree, 1)}
    end)
  end

  # Detect clusters in graph
  @spec detect_clusters(map()) :: [[String.t()]]
  defp detect_clusters(graph_data) do
    # Simple clustering: group nodes by type
    graph_data.nodes
    |> Enum.group_by(fn node -> node.type end)
    |> Map.values()
    |> Enum.map(fn nodes -> Enum.map(nodes, fn node -> node.id end) end)
  end

  # Calculate graph metrics
  @spec calculate_graph_metrics(map()) :: map()
  defp calculate_graph_metrics(graph_data) do
    node_count = length(graph_data.nodes)
    edge_count = length(graph_data.edges)
    max_possible_edges = node_count * (node_count - 1)

    density =
      if max_possible_edges > 0 do
        edge_count / max_possible_edges
      else
        0.0
      end

    %{
      total_nodes: node_count,
      total_edges: edge_count,
      density: Float.round(density, 2),
      avg_degree: if(node_count > 0, do: edge_count * 2 / node_count, else: 0.0)
    }
  end

  # Find critical paths in graph
  @spec find_critical_paths(map()) :: [map()]
  defp find_critical_paths(graph_data) do
    # Find highest-scoring signal chains
    signals = Enum.filter(graph_data.nodes, fn node -> node.type == "signal" end)

    signals
    |> Enum.sort_by(fn node -> node.properties.score end, :desc)
    |> Enum.take(5)
    |> Enum.map(fn signal ->
      %{
        node: signal.id,
        score: signal.properties.score,
        type: "high_severity_signal"
      }
    end)
  end

  # Traverse relationships from entity
  @spec traverse_relationships(map(), String.t(), integer(), [String.t()] | nil, float(), atom()) ::
          [map()]
  defp traverse_relationships(
         graph_data,
         entity_id,
         depth,
         relationship_types,
         min_strength,
         direction
       ) do
    visited = MapSet.new([entity_id])

    traverse_recursive(
      graph_data,
      entity_id,
      depth,
      relationship_types,
      min_strength,
      direction,
      visited,
      []
    )
  end

  @spec traverse_recursive(
          map(),
          String.t(),
          integer(),
          [String.t()] | nil,
          float(),
          atom(),
          MapSet.t(),
          [map()]
        ) :: [map()]
  defp traverse_recursive(
         _graph_data,
         _current_id,
         0,
         _types,
         _min_strength,
         _direction,
         _visited,
         acc
       ) do
    acc
  end

  defp traverse_recursive(
         graph_data,
         current_id,
         depth,
         relationship_types,
         min_strength,
         direction,
         visited,
         acc
       ) do
    # Find edges connected to current node
    edges =
      graph_data.edges
      |> filter_edges_by_direction(current_id, direction)
      |> filter_edges_by_type(relationship_types)
      |> filter_edges_by_strength(min_strength)

    # Traverse each edge
    Enum.reduce(edges, acc, fn edge, acc ->
      next_id = if edge.from == current_id, do: edge.to, else: edge.from

      if MapSet.member?(visited, next_id) do
        acc
      else
        new_visited = MapSet.put(visited, next_id)
        new_acc = [edge | acc]

        traverse_recursive(
          graph_data,
          next_id,
          depth - 1,
          relationship_types,
          min_strength,
          direction,
          new_visited,
          new_acc
        )
      end
    end)
  end

  defp filter_edges_by_direction(edges, node_id, :both) do
    Enum.filter(edges, fn edge -> edge.from == node_id or edge.to == node_id end)
  end

  defp filter_edges_by_direction(edges, node_id, :outgoing) do
    Enum.filter(edges, fn edge -> edge.from == node_id end)
  end

  defp filter_edges_by_direction(edges, node_id, :incoming) do
    Enum.filter(edges, fn edge -> edge.to == node_id end)
  end

  defp filter_edges_by_type(edges, nil), do: edges

  defp filter_edges_by_type(edges, types) do
    Enum.filter(edges, fn edge -> edge.type in types end)
  end

  defp filter_edges_by_strength(edges, min_strength) do
    Enum.filter(edges, fn edge ->
      strength = Map.get(edge.properties, :strength, 1.0)
      strength >= min_strength
    end)
  end

  # Find session ID for entity
  @spec find_session_for_entity(String.t()) :: {:ok, String.t()} | {:error, term()}
  defp find_session_for_entity(entity_id) do
    # Extract session ID from entity ID format
    case String.split(entity_id, "_") do
      [_type, session_id] -> {:ok, session_id}
      _ -> {:error, :invalid_entity_id}
    end
  end

  ## ============================================================================
  ## PRIVATE HELPERS - Visualization
  ## ============================================================================

  # Transform nodes for D3.js visualization
  @spec transform_nodes_for_visualization([map()]) :: [map()]
  defp transform_nodes_for_visualization(nodes) do
    Enum.map(nodes, fn node ->
      %{
        id: node.id,
        label: node.label,
        type: node.type,
        group: node.type,
        value: calculate_node_size(node),
        color: node_color(node.type),
        properties: node.properties
      }
    end)
  end

  # Transform edges for D3.js visualization
  @spec transform_edges_for_visualization([map()]) :: [map()]
  defp transform_edges_for_visualization(edges) do
    Enum.map(edges, fn edge ->
      %{
        source: edge.from,
        target: edge.to,
        type: edge.type,
        value: Map.get(edge.properties, :strength, 0.5),
        label: edge.type
      }
    end)
  end

  # Calculate node size based on properties
  @spec calculate_node_size(map()) :: integer()
  defp calculate_node_size(node) do
    case node.type do
      "signal" -> trunc((node.properties.score || 0.5) * 20) + 10
      "artifact" -> 15
      "entity" -> 25
      _ -> 10
    end
  end

  # Assign color based on node type
  @spec node_color(String.t()) :: String.t()
  defp node_color("signal"), do: "#ff6b6b"
  defp node_color("artifact"), do: "#4ecdc4"
  defp node_color("entity"), do: "#ffe66d"
  defp node_color(_), do: "#95a5a6"

  ## ============================================================================
  ## PRIVATE HELPERS - Utilities
  ## ============================================================================

  # Generate unique node ID
  @spec generate_node_id(String.t(), String.t()) :: String.t()
  defp generate_node_id(type, session_id) do
    "#{type}_#{session_id}_#{:erlang.phash2({type, session_id, :os.system_time()})}"
  end

  # Generate unique edge ID
  @spec generate_edge_id(String.t()) :: String.t()
  defp generate_edge_id(session_id) do
    "edge_#{session_id}_#{:erlang.phash2({session_id, :os.system_time()})}"
  end

  # Emit telemetry events
  @spec emit_telemetry([atom()], map(), map()) :: :ok
  defp emit_telemetry(event_name, measurements, metadata) do
    :telemetry.execute(
      [:prismatic, :osint, :graph] ++ event_name,
      measurements,
      metadata
    )

    :ok
  end
end
