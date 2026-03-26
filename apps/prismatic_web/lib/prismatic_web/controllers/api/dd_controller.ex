defmodule PrismaticWeb.API.DdController do
  @moduledoc """
  Due Diligence Entity Graph API Controller

  Provides real-time entity graph data from KuzuDB for glossary visualizations:
  - Live entity relationship networks from Czech registries
  - KuzuDB graph traversal and analytics
  - Beneficial ownership chain analysis
  - Real-time entity discovery and linking

  Authority: SUPREME | Classification: ENTITY GRAPH API
  Doctrine: NO MERCY, NO DOUBTS - Real KuzuDB data only
  """

  use PrismaticWeb, :controller

  alias Prismatic.DD.EntityGraph
  alias Prismatic.DD.SourceRegistry
  alias PrismaticWeb.ErrorView

  require Logger

  action_fallback PrismaticWeb.FallbackController

  @doc """
  Get live entity graph data from KuzuDB

  GET /api/v1/dd/entities/graph/live

  Returns current entity relationships with nodes and edges for
  interactive graph visualization in glossary.
  """
  def entities_graph_live(conn, params) do
    limit = min(1000, safe_to_integer(params["limit"], 100))
    center_entity = params["center_entity"]
    depth = min(5, safe_to_integer(params["depth"], 2))

    case get_real_entity_graph(center_entity, limit, depth) do
      {:ok, graph_data} ->
        conn
        |> put_status(:ok)
        |> render("entity_graph.json", data: graph_data)

      {:error, reason} ->
        conn
        |> put_status(:internal_server_error)
        |> put_view(ErrorView)
        |> render("error.json", error: reason)
    end
  end

  @doc """
  Get beneficial ownership chains

  GET /api/v1/dd/ownership/chains

  Returns ownership chain analysis for complex corporate structures
  with percentage calculations and control analysis.
  """
  def ownership_chains(conn, params) do
    target_entity = params["target_entity"]
    max_depth = min(10, safe_to_integer(params["max_depth"], 5))

    case get_ownership_chains(target_entity, max_depth) do
      {:ok, chains} ->
        conn
        |> put_status(:ok)
        |> render("ownership_chains.json", data: chains)

      {:error, reason} ->
        conn
        |> put_status(:internal_server_error)
        |> put_view(ErrorView)
        |> render("error.json", error: reason)
    end
  end

  @doc """
  Get entity statistics and metrics

  GET /api/v1/dd/entities/stats

  Returns comprehensive statistics about the entity graph including
  node counts by type, relationship distributions, and data quality metrics.
  """
  def entity_stats(conn, _params) do
    case get_entity_statistics() do
      {:ok, stats} ->
        conn
        |> put_status(:ok)
        |> render("entity_stats.json", data: stats)

      {:error, reason} ->
        conn
        |> put_status(:internal_server_error)
        |> put_view(ErrorView)
        |> render("error.json", error: reason)
    end
  end

  @doc """
  Get real-time entity discovery feed

  GET /api/v1/dd/entities/stream

  Returns Server-Sent Events stream of new entity discoveries and
  relationship updates from DD pipeline sources.
  """
  def entity_stream(conn, _params) do
    conn
    |> put_resp_content_type("text/event-stream")
    |> put_resp_header("cache-control", "no-cache")
    |> put_resp_header("connection", "keep-alive")
    |> send_chunked(:ok)
    |> start_entity_stream()
  end

  @doc """
  Search entities by criteria

  POST /api/v1/dd/entities/search

  Searches entities using various criteria with graph-based relevance scoring.
  """
  def search_entities(conn, params) do
    query = params["query"]
    entity_types = params["entity_types"] || []
    limit = min(100, safe_to_integer(params["limit"], 20))

    case search_entities_in_graph(query, entity_types, limit) do
      {:ok, results} ->
        conn
        |> put_status(:ok)
        |> render("search_results.json", data: results)

      {:error, reason} ->
        conn
        |> put_status(:bad_request)
        |> put_view(ErrorView)
        |> render("error.json", error: reason)
    end
  end

  ## Private Implementation

  defp get_real_entity_graph(center_entity, limit, depth) do
    case center_entity do
      nil ->
        # Get a representative sample of the entity graph
        get_graph_sample(limit)

      entity ->
        # Get graph centered on specific entity
        get_centered_graph(entity, depth, limit)
    end
  rescue
    e in [ArgumentError, RuntimeError, FunctionClauseError, ErlangError] ->
      Logger.error("[DdController] Entity graph query failed: #{Exception.message(e)}")
      {:error, "Failed to query entity graph: #{Exception.message(e)}"}
  end

  defp get_graph_sample(limit) do
    # Query KuzuDB for a representative sample
    cypher_query = """
    MATCH (n)-[r]->(m)
    WHERE n.source = 'ares' OR n.source = 'justice'
    RETURN n, r, m
    LIMIT #{limit}
    """

    case EntityGraph.execute_cypher(cypher_query) do
      {:ok, results} ->
        {:ok, transform_graph_results(results)}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp get_centered_graph(entity_id, depth, limit) do
    cypher_query = """
    MATCH path = (center)-[*1..#{depth}]-(connected)
    WHERE center.id = '#{entity_id}'
    WITH nodes(path) as path_nodes, relationships(path) as path_rels
    UNWIND path_nodes + path_rels as elements
    RETURN DISTINCT elements
    LIMIT #{limit}
    """

    case EntityGraph.execute_cypher(cypher_query) do
      {:ok, results} ->
        {:ok, transform_centered_graph(results, entity_id)}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp transform_graph_results(results) do
    nodes = extract_nodes(results)
    edges = extract_edges(results)

    %{
      nodes: nodes,
      edges: edges,
      statistics: %{
        total_nodes: length(nodes),
        total_edges: length(edges),
        node_types: get_node_type_counts(nodes),
        edge_types: get_edge_type_counts(edges)
      },
      timestamp: DateTime.utc_now(),
      source: "kuzu_db_live"
    }
  end

  defp transform_centered_graph(results, center_id) do
    graph_data = transform_graph_results(results)

    # Add center node highlighting
    highlighted_nodes =
      Enum.map(graph_data.nodes, fn node ->
        if Map.get(node, :id) == center_id do
          Map.put(node, :center, true)
        else
          node
        end
      end)

    Map.put(graph_data, :nodes, highlighted_nodes)
  end

  defp extract_nodes(results) do
    results
    |> Enum.flat_map(&extract_node_from_result/1)
    |> Enum.uniq_by(&Map.get(&1, :id))
    |> Enum.map(&enrich_node/1)
  end

  defp extract_edges(results) do
    results
    |> Enum.flat_map(&extract_edge_from_result/1)
    |> Enum.uniq_by(fn edge -> {Map.get(edge, :source), Map.get(edge, :target), Map.get(edge, :type)} end)
    |> Enum.map(&enrich_edge/1)
  end

  defp extract_node_from_result(result) do
    # Extract nodes from KuzuDB result structure
    case result do
      %{"n" => node_data} -> [transform_node(node_data)]
      %{"m" => node_data} -> [transform_node(node_data)]
      _ -> []
    end
  end

  defp extract_edge_from_result(result) do
    # Extract relationships from KuzuDB result structure
    case result do
      %{"r" => edge_data} -> [transform_edge(edge_data)]
      _ -> []
    end
  end

  defp transform_node(node_data) do
    %{
      id: Map.get(node_data, "id"),
      type: Map.get(node_data, "type", "Entity"),
      name: Map.get(node_data, "name", "Unknown"),
      properties: extract_node_properties(node_data),
      source: Map.get(node_data, "source", "unknown"),
      confidence: Map.get(node_data, "confidence", 1.0),
      last_updated: Map.get(node_data, "last_updated", DateTime.utc_now())
    }
  end

  defp transform_edge(edge_data) do
    %{
      source: Map.get(edge_data, "from"),
      target: Map.get(edge_data, "to"),
      type: Map.get(edge_data, "type", "RELATED_TO"),
      properties: extract_edge_properties(edge_data),
      weight: Map.get(edge_data, "weight", 1.0),
      confidence: Map.get(edge_data, "confidence", 1.0),
      created_at: Map.get(edge_data, "created_at", DateTime.utc_now())
    }
  end

  defp extract_node_properties(node_data) do
    node_data
    |> Map.drop(["id", "type", "name", "source", "confidence", "last_updated"])
    |> Map.take(["registration_number", "jurisdiction", "status", "date_of_birth", "nationality"])
  end

  defp extract_edge_properties(edge_data) do
    edge_data
    |> Map.drop(["from", "to", "type", "weight", "confidence", "created_at"])
    |> Map.take(["ownership_percentage", "role", "start_date", "end_date", "source_document"])
  end

  defp enrich_node(node) do
    node
    |> Map.put(:size, calculate_node_size(node))
    |> Map.put(:color, get_node_color(Map.get(node, :type)))
    |> Map.put(:importance, calculate_node_importance(node))
  end

  defp enrich_edge(edge) do
    edge
    |> Map.put(:thickness, calculate_edge_thickness(edge))
    |> Map.put(:color, get_edge_color(Map.get(edge, :type)))
  end

  defp calculate_node_size(node) do
    # Size based on node importance and connections
    base_size = 10
    confidence_multiplier = Map.get(node, :confidence, 1.0)
    base_size * confidence_multiplier
  end

  defp calculate_node_importance(node) do
    # Calculate importance based on node properties and connections
    type_importance = get_type_importance(Map.get(node, :type))
    source_reliability = get_source_reliability(Map.get(node, :source))
    confidence = Map.get(node, :confidence, 1.0)

    (type_importance + source_reliability + confidence) / 3
  end

  defp get_type_importance(type) do
    case type do
      "Person" -> 0.9
      "Organization" -> 1.0
      "Asset" -> 0.7
      "Address" -> 0.5
      "Domain" -> 0.6
      "IPAddress" -> 0.4
      "Certificate" -> 0.3
      "Document" -> 0.8
      _ -> 0.5
    end
  end

  defp get_source_reliability(source) do
    case source do
      "ares" -> 1.0
      "justice" -> 0.95
      "commercial_register" -> 0.9
      "isir" -> 0.85
      "linkedin" -> 0.7
      "social_media" -> 0.5
      _ -> 0.6
    end
  end

  defp get_node_color(type) do
    case type do
      # Blue
      "Person" -> "#3B82F6"
      # Green
      "Organization" -> "#10B981"
      # Yellow
      "Asset" -> "#F59E0B"
      # Red
      "Address" -> "#EF4444"
      # Purple
      "Domain" -> "#8B5CF6"
      # Cyan
      "IPAddress" -> "#06B6D4"
      # Lime
      "Certificate" -> "#84CC16"
      # Orange
      "Document" -> "#F97316"
      # Gray
      _ -> "#6B7280"
    end
  end

  defp calculate_edge_thickness(edge) do
    confidence = Map.get(edge, :confidence, 1.0)
    weight = Map.get(edge, :weight, 1.0)
    1 + confidence * weight * 4
  end

  defp get_edge_color(type) do
    case type do
      # Green
      "OWNS" -> "#10B981"
      # Blue
      "DIRECTS" -> "#3B82F6"
      # Yellow
      "EMPLOYS" -> "#F59E0B"
      # Red
      "LOCATED_AT" -> "#EF4444"
      # Purple
      "HOSTS" -> "#8B5CF6"
      # Cyan
      "ISSUED_TO" -> "#06B6D4"
      # Dark Red
      "SANCTIONED_BY" -> "#DC2626"
      # Gray
      "RELATED_TO" -> "#6B7280"
      # Light Gray
      _ -> "#9CA3AF"
    end
  end

  defp get_node_type_counts(nodes) do
    nodes
    |> Enum.group_by(&Map.get(&1, :type))
    |> Map.new(fn {type, type_nodes} -> {type, length(type_nodes)} end)
  end

  defp get_edge_type_counts(edges) do
    edges
    |> Enum.group_by(&Map.get(&1, :type))
    |> Map.new(fn {type, type_edges} -> {type, length(type_edges)} end)
  end

  defp get_ownership_chains(target_entity, max_depth) do
    cypher_query = """
    MATCH path = (owner)-[:OWNS*1..#{max_depth}]->(target)
    WHERE target.id = '#{target_entity}'
    RETURN path, [r in relationships(path) | r.ownership_percentage] as percentages
    ORDER BY length(path) ASC
    """

    case EntityGraph.execute_cypher(cypher_query) do
      {:ok, results} ->
        {:ok, transform_ownership_chains(results)}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp transform_ownership_chains(results) do
    chains =
      Enum.map(results, fn result ->
        path = Map.get(result, "path", [])
        percentages = Map.get(result, "percentages", [])

        %{
          chain_length: length(path) - 1,
          entities: extract_chain_entities(path),
          ownership_percentages: percentages,
          effective_control: calculate_effective_control(percentages),
          chain_id: generate_chain_id(path)
        }
      end)

    %{
      chains: chains,
      summary: %{
        total_chains: length(chains),
        max_chain_length: get_max_chain_length(chains),
        ultimate_controllers: get_ultimate_controllers(chains)
      }
    }
  end

  defp extract_chain_entities(path) do
    Enum.map(path, &transform_node/1)
  end

  defp calculate_effective_control(percentages) do
    # Calculate effective control through ownership chain
    Enum.reduce(percentages, 100.0, fn percentage, acc ->
      if is_number(percentage), do: acc * (percentage / 100), else: acc * 0.5
    end)
  end

  defp generate_chain_id(path) do
    path
    |> Enum.map_join("->", &Map.get(&1, "id"))
    |> :crypto.hash(:sha256)
    |> Base.encode16(case: :lower)
    |> String.slice(0, 16)
  end

  defp get_max_chain_length(chains) do
    case chains do
      [] -> 0
      _ -> Enum.max(Enum.map(chains, &Map.get(&1, :chain_length)))
    end
  end

  defp get_ultimate_controllers(chains) do
    chains
    |> Enum.map(&List.first(Map.get(&1, :entities, [])))
    |> Enum.filter(& &1)
    |> Enum.uniq_by(&Map.get(&1, :id))
  end

  defp get_entity_statistics do
    # Get comprehensive statistics from KuzuDB
    stats_queries = [
      {"total_entities", "MATCH (n) RETURN count(n) as count"},
      {"total_relationships", "MATCH ()-[r]->() RETURN count(r) as count"},
      {"entity_types", "MATCH (n) RETURN n.type as type, count(n) as count"},
      {"relationship_types", "MATCH ()-[r]->() RETURN type(r) as type, count(r) as count"},
      {"source_distribution", "MATCH (n) RETURN n.source as source, count(n) as count"}
    ]

    stats =
      Enum.reduce(stats_queries, %{}, fn {key, query}, acc ->
        case EntityGraph.execute_cypher(query) do
          {:ok, results} ->
            Map.put(acc, key, results)

          {:error, _} ->
            Map.put(acc, key, [])
        end
      end)

    {:ok,
     %{
       entity_counts: transform_stats_results(stats["entity_types"]),
       relationship_counts: transform_stats_results(stats["relationship_types"]),
       source_distribution: transform_stats_results(stats["source_distribution"]),
       totals: %{
         entities: get_total_from_results(stats["total_entities"]),
         relationships: get_total_from_results(stats["total_relationships"])
       },
       last_updated: get_last_update_time(),
       data_quality: calculate_data_quality_metrics()
     }}
  rescue
    e in [ArgumentError, RuntimeError, FunctionClauseError, ErlangError] ->
      Logger.error("[DdController] Entity statistics failed: #{Exception.message(e)}")
      {:error, "Failed to get entity statistics: #{Exception.message(e)}"}
  end

  defp transform_stats_results(results) when is_list(results) do
    Enum.map(results, fn result ->
      %{
        category: Map.get(result, "type") || Map.get(result, "source"),
        count: Map.get(result, "count", 0)
      }
    end)
  end

  defp get_total_from_results(results) when is_list(results) do
    case results do
      [%{"count" => count}] -> count
      _ -> 0
    end
  end

  defp get_last_update_time do
    case SourceRegistry.get_last_run_time() do
      {:ok, timestamp} -> timestamp
      _ -> DateTime.utc_now()
    end
  end

  defp calculate_data_quality_metrics do
    # Dynamic quality assessment based on available data
    entities = safe_entity_count()
    relationships = safe_relationship_count()

    completeness =
      if entities > 0 and relationships > 0, do: min(100.0, entities / 10.0), else: 0.0

    %{
      completeness: Float.round(completeness, 1),
      entities_loaded: entities,
      relationships_loaded: relationships,
      source: "live_ets_data"
    }
  end

  @spec safe_entity_count() :: non_neg_integer()
  defp safe_entity_count do
    length(PrismaticDd.list_entities())
  rescue
    e in [ArgumentError, RuntimeError, ErlangError, UndefinedFunctionError] ->
      Logger.debug("[DdController] Entity count unavailable: #{Exception.message(e)}")
      0
  end

  @spec safe_relationship_count() :: non_neg_integer()
  defp safe_relationship_count do
    length(PrismaticDd.list_relationships())
  rescue
    e in [ArgumentError, RuntimeError, ErlangError, UndefinedFunctionError] ->
      Logger.debug("[DdController] Relationship count unavailable: #{Exception.message(e)}")
      0
  end

  @spec safe_to_integer(String.t() | nil, integer()) :: integer()
  defp safe_to_integer(nil, default), do: default

  defp safe_to_integer(str, default) when is_binary(str) do
    case Integer.parse(str) do
      {val, _rest} -> val
      :error -> default
    end
  end

  defp safe_to_integer(val, _default) when is_integer(val), do: val
  defp safe_to_integer(_, default), do: default

  defp search_entities_in_graph(query, entity_types, limit) when is_binary(query) do
    type_filter = if entity_types == [], do: "", else: build_type_filter(entity_types)

    cypher_query = """
    MATCH (n)
    WHERE n.name CONTAINS '#{String.replace(query, "'", "\\'")}' #{type_filter}
    RETURN n, size((n)--()) as connections
    ORDER BY connections DESC, n.confidence DESC
    LIMIT #{limit}
    """

    case EntityGraph.execute_cypher(cypher_query) do
      {:ok, results} ->
        entities =
          Enum.map(results, fn result ->
            node = transform_node(Map.get(result, "n"))
            connections = Map.get(result, "connections", 0)
            Map.put(node, :connection_count, connections)
          end)

        {:ok,
         %{
           query: query,
           results: entities,
           total_results: length(entities),
           timestamp: DateTime.utc_now()
         }}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp build_type_filter(types) do
    type_conditions = Enum.map(types, fn type -> "n.type = '#{type}'" end)
    "AND (" <> Enum.join(type_conditions, " OR ") <> ")"
  end

  defp start_entity_stream(conn) do
    # Subscribe to DD pipeline events for real-time updates
    Phoenix.PubSub.subscribe(PrismaticWeb.PubSub, "dd:pipeline")

    Task.Supervisor.start_child(PrismaticWeb.LLM.TaskSupervisor, fn ->
      0
      |> Stream.iterate(&(&1 + 1))
      |> Enum.each(fn _count ->
        receive do
          {:entity_discovered, entity_data} ->
            event_data =
              Jason.encode!(%{
                type: "entity_discovered",
                data: entity_data,
                timestamp: DateTime.utc_now()
              })

            chunk(conn, "data: #{event_data}\n\n")

          {:relationship_created, relationship_data} ->
            event_data =
              Jason.encode!(%{
                type: "relationship_created",
                data: relationship_data,
                timestamp: DateTime.utc_now()
              })

            chunk(conn, "data: #{event_data}\n\n")
        after
          5000 ->
            # Send heartbeat
            chunk(conn, "data: #{Jason.encode!(%{type: "heartbeat", timestamp: DateTime.utc_now()})}\n\n")
        end
      end)
    end)

    conn
  end
end
