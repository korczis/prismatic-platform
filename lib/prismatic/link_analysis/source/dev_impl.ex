defmodule Prismatic.LinkAnalysis.Source.DevImpl do
  @moduledoc """
  Development implementation of LinkAnalysis.Source for testing and demos.

  Provides realistic sample data and simulated behaviors without requiring
  external dependencies. Perfect for development and testing.
  """

  @behaviour Prismatic.LinkAnalysis.Source

  alias Prismatic.LinkAnalysis.Types

  @sample_entities [
    %{id: "user@example.com", label: "John Doe", type: :email, attrs: %{verified: true}},
    %{id: "acme-corp.com", label: "ACME Corporation", type: :domain, attrs: %{official_source: true}},
    %{id: "+1-555-0123", label: "+1 (555) 012-3456", type: :phone, attrs: %{country: "US"}},
    %{id: "192.168.1.100", label: "192.168.1.100", type: :ip, attrs: %{location: "San Francisco"}},
    %{id: "jane-smith", label: "Jane Smith", type: :person, attrs: %{title: "CEO", verified: true}},
    %{id: "alice-johnson", label: "Alice Johnson", type: :person, attrs: %{title: "CTO"}},
    %{id: "bank-account-123", label: "Account #123", type: :account, attrs: %{bank: "First National"}},
    %{id: "server-01.acme.com", label: "Server 01", type: :asset, attrs: %{os: "Linux"}},
    %{id: "invoice-2024-001", label: "Invoice INV-001", type: :doc, attrs: %{amount: "$15,000"}},
    %{id: "github.com/acme", label: "ACME GitHub", type: :domain, attrs: %{platform: "GitHub"}}
  ]

  @sample_relationships [
    {"user@example.com", "jane-smith", :communicates_with},
    {"jane-smith", "acme-corp.com", :works_for},
    {"alice-johnson", "acme-corp.com", :works_for},
    {"acme-corp.com", "192.168.1.100", :owns},
    {"acme-corp.com", "server-01.acme.com", :owns},
    {"jane-smith", "bank-account-123", :owns},
    {"jane-smith", "+1-555-0123", :owns},
    {"alice-johnson", "github.com/acme", :controls},
    {"user@example.com", "invoice-2024-001", :references},
    {"invoice-2024-001", "bank-account-123", :transacts}
  ]

  @impl true
  def search(query, _opts) do
    query_lower = String.downcase(query)

    hits = @sample_entities
    |> Enum.filter(fn entity ->
      String.contains?(String.downcase(entity.label), query_lower) or
      String.contains?(String.downcase(entity.id), query_lower)
    end)
    |> Enum.map(fn entity ->
      confidence = if String.starts_with?(String.downcase(entity.label), query_lower), do: 0.9, else: 0.6

      %{
        id: entity.id,
        label: entity.label,
        type: entity.type,
        confidence: confidence,
        snippet: "Sample entity: #{entity.label} (#{entity.type})"
      }
    end)
    |> Enum.sort_by(& &1.confidence, :desc)

    {:ok, %{hits: hits, total: length(hits)}}
  end

  @impl true
  def neighbors(id, opts \\ %{}) do
    degree_limit = Map.get(opts, :degree_limit, 50)

    # Find direct connections
    connected_edges = @sample_relationships
    |> Enum.filter(fn {from, to, _kind} -> from == id or to == id end)
    |> Enum.take(degree_limit)

    # Get connected entities
    connected_ids = connected_edges
    |> Enum.flat_map(fn {from, to, _kind} ->
      cond do
        from == id -> [to]
        to == id -> [from]
        true -> []
      end
    end)
    |> Enum.uniq()

    nodes = @sample_entities
    |> Enum.filter(fn entity -> entity.id in connected_ids end)
    |> Enum.map(&entity_to_node/1)

    edges = connected_edges
    |> Enum.map(fn {from, to, kind} ->
      Types.new_edge(from, to, kind)
      |> Map.put(:observed_at, random_recent_datetime())
    end)

    diff = %{
      nodes: nodes,
      edges: edges,
      remove: %{nodes: [], edges: []},
      metadata: %{source: "dev_impl", operation: "neighbors"}
    }

    {:ok, diff}
  end

  @impl true
  def neighbors_by_type(id, type, opts \\ %{}) do
    {:ok, %{nodes: all_nodes, edges: all_edges}} = neighbors(id, opts)

    filtered_nodes = Enum.filter(all_nodes, fn node -> node.type == type end)
    filtered_node_ids = Enum.map(filtered_nodes, & &1.id)

    filtered_edges = Enum.filter(all_edges, fn edge ->
      edge.source in filtered_node_ids or edge.target in filtered_node_ids
    end)

    diff = %{
      nodes: filtered_nodes,
      edges: filtered_edges,
      remove: %{nodes: [], edges: []},
      metadata: %{source: "dev_impl", operation: "neighbors_by_type", type: type}
    }

    {:ok, diff}
  end

  @impl true
  def find_paths(from_id, to_id, opts \\ %{}) do
    max_length = Map.get(opts, :max_length, 5)
    max_paths = Map.get(opts, :max_paths, 10)

    # Simple BFS pathfinding through sample data
    paths = find_simple_paths(from_id, to_id, max_length, max_paths)

    {:ok, paths}
  end

  @impl true
  def enrich(id, kind, _opts \\ %{}) do
    # Simulate different enrichment types
    {metrics, attrs} = case kind do
      "osint" ->
        {
          %{confidence: 0.8, sources: 5, recency: 0.9},
          %{osint_verified: true, last_seen: DateTime.utc_now()}
        }
      "financial" ->
        {
          %{confidence: 0.7, sources: 3, recency: 0.6},
          %{risk_score: "medium", credit_rating: "BBB"}
        }
      "social" ->
        {
          %{confidence: 0.6, sources: 8, recency: 0.8},
          %{social_presence: true, followers: 1250}
        }
      _ ->
        {
          %{confidence: 0.5, sources: 1, recency: 0.3},
          %{enriched_at: DateTime.utc_now()}
        }
    end

    # Simulate processing delay
    :timer.sleep(Enum.random(100..500))

    {:ok, %{metrics: metrics, attrs: attrs}}
  end

  @impl true
  def get_entity(id) do
    case Enum.find(@sample_entities, &(&1.id == id)) do
      nil -> {:error, :not_found}
      entity -> {:ok, entity_to_node(entity)}
    end
  end

  @impl true
  def get_entities(ids) do
    nodes = @sample_entities
    |> Enum.filter(fn entity -> entity.id in ids end)
    |> Enum.map(&entity_to_node/1)

    {:ok, nodes}
  end

  @impl true
  def apply_filter(graph, filter) do
    filtered_nodes = graph.nodes
    |> filter_by_types(Map.get(filter, :entity_types))
    |> filter_by_confidence(Map.get(filter, :confidence_min))
    |> filter_by_time_window(Map.get(filter, :time_window))

    filtered_node_ids = Enum.map(filtered_nodes, & &1.id)

    filtered_edges = graph.edges
    |> Enum.filter(fn edge ->
      edge.source in filtered_node_ids and edge.target in filtered_node_ids
    end)
    |> filter_by_edge_kinds(Map.get(filter, :edge_kinds))

    # Calculate what to remove
    removed_node_ids = graph.nodes
    |> Enum.map(& &1.id)
    |> Enum.reject(&(&1 in filtered_node_ids))

    removed_edge_ids = graph.edges
    |> Enum.map(& &1.id)
    |> Enum.reject(&(&1 in Enum.map(filtered_edges, fn e -> e.id end)))

    diff = %{
      nodes: [],
      edges: [],
      remove: %{
        nodes: removed_node_ids,
        edges: removed_edge_ids
      },
      metadata: %{source: "dev_impl", operation: "apply_filter"}
    }

    {:ok, diff}
  end

  @impl true
  def timeline_data(entity_ids, time_window) do
    # Generate sample timeline events
    events = entity_ids
    |> Enum.flat_map(fn id ->
      # 1-5 events per entity
      1..Enum.random(1..5)
      |> Enum.map(fn i ->
        timestamp = random_datetime_in_window(time_window)
        %{
          timestamp: timestamp,
          entity_id: id,
          event_type: Enum.random(["created", "updated", "accessed", "connected", "enriched"]),
          description: "Sample event #{i} for #{id}"
        }
      end)
    end)
    |> Enum.sort_by(& &1.timestamp, DateTime)

    # Generate histogram buckets (24 buckets for hourly)
    buckets = 1..24 |> Enum.map(fn _ -> Enum.random(0..10) end)

    histogram = %{
      buckets: buckets,
      range: time_window
    }

    {:ok, %{events: events, histogram: histogram}}
  end

  @impl true
  def get_stats do
    entity_counts = @sample_entities
    |> Enum.group_by(& &1.type)
    |> Enum.map(fn {type, entities} -> {type, length(entities)} end)
    |> Enum.into(%{})

    edge_counts = @sample_relationships
    |> Enum.group_by(fn {_, _, kind} -> kind end)
    |> Enum.map(fn {kind, edges} -> {kind, length(edges)} end)
    |> Enum.into(%{})

    {:ok, %{
      entity_count: length(@sample_entities),
      edge_count: length(@sample_relationships),
      entity_types: entity_counts,
      edge_kinds: edge_counts,
      last_updated: DateTime.utc_now()
    }}
  end

  # Private helper functions

  defp entity_to_node(entity) do
    confidence = Types.calculate_confidence(entity.attrs)

    Types.new_node(entity.id, entity.label, entity.type)
    |> Map.merge(%{
      metrics: %{
        confidence: confidence,
        sources: Enum.random(1..10),
        recency: :rand.uniform()
      },
      attrs: entity.attrs
    })
  end

  defp find_simple_paths(from_id, to_id, max_length, max_paths) do
    # Build adjacency map
    adj_map = @sample_relationships
    |> Enum.reduce(%{}, fn {from, to, kind}, acc ->
      acc
      |> Map.update(from, [{to, kind}], &[{to, kind} | &1])
      |> Map.update(to, [{from, kind}], &[{from, kind} | &1])
    end)

    # BFS to find paths
    queue = [{from_id, [from_id], []}]
    find_paths_bfs(queue, to_id, adj_map, max_length, max_paths, [])
  end

  defp find_paths_bfs([], _target, _adj_map, _max_length, _max_paths, paths), do: paths
  defp find_paths_bfs(_queue, _target, _adj_map, _max_length, max_paths, paths) when length(paths) >= max_paths, do: paths

  defp find_paths_bfs([{current, path, edge_path} | rest], target, adj_map, max_length, max_paths, paths) do
    cond do
      current == target ->
        new_path = %{
          nodes: path,
          edges: edge_path,
          length: length(path) - 1,
          total_weight: length(edge_path) * 1.0,
          types: get_path_types(path)
        }
        find_paths_bfs(rest, target, adj_map, max_length, max_paths, [new_path | paths])

      length(path) >= max_length ->
        find_paths_bfs(rest, target, adj_map, max_length, max_paths, paths)

      true ->
        neighbors = Map.get(adj_map, current, [])
        new_queue = neighbors
        |> Enum.reject(fn {neighbor, _} -> neighbor in path end)
        |> Enum.map(fn {neighbor, kind} ->
          edge_id = "#{current}--#{kind}--#{neighbor}"
          {neighbor, path ++ [neighbor], edge_path ++ [edge_id]}
        end)

        find_paths_bfs(rest ++ new_queue, target, adj_map, max_length, max_paths, paths)
    end
  end

  defp get_path_types(path) do
    path
    |> Enum.map(fn id ->
      entity = Enum.find(@sample_entities, &(&1.id == id))
      entity && entity.type || :unknown
    end)
  end

  defp filter_by_types(nodes, nil), do: nodes
  defp filter_by_types(nodes, types), do: Enum.filter(nodes, &(&1.type in types))

  defp filter_by_confidence(nodes, nil), do: nodes
  defp filter_by_confidence(nodes, min_confidence) do
    Enum.filter(nodes, &(&1.metrics.confidence >= min_confidence))
  end

  defp filter_by_time_window(nodes, nil), do: nodes
  defp filter_by_time_window(nodes, %{start: start_time, end: end_time}) do
    Enum.filter(nodes, fn node ->
      DateTime.compare(node.created_at, start_time) != :lt and
      DateTime.compare(node.created_at, end_time) != :gt
    end)
  end

  defp filter_by_edge_kinds(edges, nil), do: edges
  defp filter_by_edge_kinds(edges, kinds), do: Enum.filter(edges, &(&1.kind in kinds))

  defp random_recent_datetime do
    days_ago = Enum.random(1..30)
    DateTime.utc_now()
    |> DateTime.add(-days_ago * 24 * 60 * 60, :second)
  end

  defp random_datetime_in_window(%{start: start_time, end: end_time}) do
    start_unix = DateTime.to_unix(start_time)
    end_unix = DateTime.to_unix(end_time)
    random_unix = Enum.random(start_unix..end_unix)
    DateTime.from_unix!(random_unix)
  end
end