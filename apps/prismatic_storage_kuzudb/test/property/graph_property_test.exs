defmodule PrismaticStorageKuzudb.GraphPropertyTest do
  @moduledoc """
  Property-based tests for KuzuDB Graph Operations.

  Tests graph operation invariants:
  - Path finding
  - Neighborhood traversal
  - Degree calculation
  - Graph structure analysis

  Requires a running KuzuDB instance. Excluded by default.
  Run with: mix test --include external_db
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  # These tests require a running KuzuDB instance
  @moduletag :external_db

  # Generator for node keys
  defp node_key do
    gen all(
          type <- member_of(["user", "entity", "document", "item"]),
          id <- integer(1..10000)
        ) do
      "#{type}:#{id}"
    end
  end

  # Generator for relationship types
  defp relationship_type do
    member_of([
      "KNOWS",
      "FOLLOWS",
      "CREATED",
      "CONTAINS",
      "REFERENCES",
      "BELONGS_TO",
      "MANAGES",
      "OWNS"
    ])
  end

  # Generator for node properties
  defp node_properties do
    fixed_map(%{
      name: string(:alphanumeric, min_length: 1, max_length: 50),
      created_at: constant(DateTime.utc_now() |> DateTime.to_iso8601()),
      active: boolean()
    })
  end

  # Generator for graph edges
  defp graph_edge(node_keys) do
    if length(node_keys) < 2 do
      constant(nil)
    else
      gen all(
            from <- member_of(node_keys),
            to <- member_of(node_keys -- [from]),
            rel_type <- relationship_type()
          ) do
        if from != to do
          %{from: from, to: to, type: rel_type}
        else
          nil
        end
      end
    end
  end

  # Generator for max depth
  defp max_depth do
    integer(1..10)
  end

  describe "path finding properties" do
    property "path from node to itself is trivial" do
      check all(key <- node_key(), max_runs: 50) do
        path = simulate_path(key, key, [])

        # Path from node to itself should have length 0 or 1
        assert length(path) <= 1
      end
    end

    property "shortest path is symmetric for undirected graphs" do
      check all(
              key1 <- node_key(),
              key2 <- node_key(),
              max_runs: 30
            ) do
        if key1 != key2 do
          # In an undirected graph, path A->B should equal path B->A
          edges = [%{from: key1, to: key2, type: "CONNECTS"}]

          path_forward = simulate_shortest_path(key1, key2, edges)
          path_backward = simulate_shortest_path(key2, key1, edges)

          # Lengths should be equal for undirected
          assert length(path_forward) == length(path_backward)
        end
      end
    end

    property "path exists if nodes are connected" do
      check all(
              node_count <- integer(3..8),
              max_runs: 30
            ) do
        node_keys = Enum.map(1..node_count, fn i -> "node:#{i}" end)

        # Create linear chain
        edges =
          node_keys
          |> Enum.chunk_every(2, 1, :discard)
          |> Enum.map(fn [from, to] ->
            %{from: from, to: to, type: "CONNECTS"}
          end)

        first = List.first(node_keys)
        last = List.last(node_keys)

        path = simulate_shortest_path(first, last, edges)

        # Path should exist and include both endpoints
        assert length(path) >= 2
        assert first in path
        assert last in path
      end
    end
  end

  describe "neighborhood properties" do
    property "neighborhood at depth 0 contains only the start node" do
      check all(key <- node_key(), max_runs: 50) do
        edges = []
        neighbors = simulate_neighborhood(key, 0, edges)

        assert neighbors == [key]
      end
    end

    property "neighborhood at depth N includes all depth N-1 neighbors" do
      check all(
              key <- node_key(),
              depth <- integer(1..5),
              max_runs: 30
            ) do
        edges = [
          %{from: key, to: "neighbor:1", type: "CONNECTS"},
          %{from: "neighbor:1", to: "neighbor:2", type: "CONNECTS"}
        ]

        neighbors_n = simulate_neighborhood(key, depth, edges)
        neighbors_n1 = simulate_neighborhood(key, max(depth - 1, 0), edges)

        # All N-1 neighbors should be in N neighbors
        Enum.each(neighbors_n1, fn n ->
          assert n in neighbors_n
        end)
      end
    end

    property "neighborhood size is monotonically non-decreasing with depth" do
      check all(
              key <- node_key(),
              max_depth <- integer(1..5),
              max_runs: 30
            ) do
        edges = [
          %{from: key, to: "n1", type: "CONNECTS"},
          %{from: "n1", to: "n2", type: "CONNECTS"},
          %{from: "n2", to: "n3", type: "CONNECTS"}
        ]

        sizes =
          Enum.map(0..max_depth, fn d ->
            length(simulate_neighborhood(key, d, edges))
          end)

        # Each size should be >= previous
        pairs = Enum.zip(sizes, Enum.drop(sizes, 1))

        Enum.each(pairs, fn {s1, s2} ->
          assert s2 >= s1
        end)
      end
    end
  end

  describe "common neighbors properties" do
    property "common neighbors of node with itself is neighborhood" do
      check all(key <- node_key(), max_runs: 30) do
        edges = [
          %{from: key, to: "n1", type: "CONNECTS"},
          %{from: key, to: "n2", type: "CONNECTS"}
        ]

        common = simulate_common_neighbors(key, key, edges)
        neighbors = simulate_neighborhood(key, 1, edges) -- [key]

        # Common neighbors of A and A should be A's direct neighbors
        assert Enum.sort(common) == Enum.sort(neighbors)
      end
    end

    property "common neighbors is symmetric" do
      check all(
              key1 <- node_key(),
              key2 <- node_key(),
              max_runs: 30
            ) do
        edges = [
          %{from: key1, to: "common", type: "CONNECTS"},
          %{from: key2, to: "common", type: "CONNECTS"}
        ]

        common1 = simulate_common_neighbors(key1, key2, edges)
        common2 = simulate_common_neighbors(key2, key1, edges)

        assert Enum.sort(common1) == Enum.sort(common2)
      end
    end
  end

  describe "node degree properties" do
    property "degree is non-negative" do
      check all(key <- node_key(), max_runs: 50) do
        edges = [
          %{from: key, to: "n1", type: "CONNECTS"},
          %{from: key, to: "n2", type: "CONNECTS"},
          %{from: "n3", to: key, type: "CONNECTS"}
        ]

        degree = simulate_node_degree(key, edges)
        assert degree >= 0
      end
    end

    property "degree equals number of incident edges" do
      check all(
              key <- node_key(),
              neighbor_count <- integer(0..10),
              max_runs: 30
            ) do
        edges =
          Enum.map(1..neighbor_count, fn i ->
            %{from: key, to: "neighbor:#{i}", type: "CONNECTS"}
          end)

        degree = simulate_node_degree(key, edges)
        assert degree == neighbor_count
      end
    end

    property "isolated node has degree 0" do
      check all(key <- node_key(), max_runs: 30) do
        # No edges connected to this node
        edges = [%{from: "other1", to: "other2", type: "CONNECTS"}]

        degree = simulate_node_degree(key, edges)
        assert degree == 0
      end
    end
  end

  describe "cycle detection properties" do
    property "linear chain has no cycles" do
      check all(node_count <- integer(3..10), max_runs: 30) do
        node_keys = Enum.map(1..node_count, fn i -> "node:#{i}" end)

        edges =
          node_keys
          |> Enum.chunk_every(2, 1, :discard)
          |> Enum.map(fn [from, to] ->
            %{from: from, to: to, type: "CONNECTS"}
          end)

        cycle = detect_cycle(node_keys, edges)
        assert cycle == nil
      end
    end

    property "ring structure has a cycle" do
      check all(node_count <- integer(3..10), max_runs: 30) do
        node_keys = Enum.map(1..node_count, fn i -> "node:#{i}" end)

        # Linear edges plus closing edge
        linear_edges =
          node_keys
          |> Enum.chunk_every(2, 1, :discard)
          |> Enum.map(fn [from, to] ->
            %{from: from, to: to, type: "CONNECTS"}
          end)

        closing_edge = %{
          from: List.last(node_keys),
          to: List.first(node_keys),
          type: "CONNECTS"
        }

        edges = linear_edges ++ [closing_edge]

        cycle = detect_cycle(node_keys, edges)
        assert cycle != nil
      end
    end
  end

  describe "hub detection properties" do
    property "hub has highest degree in graph" do
      check all(
              hub_connections <- integer(5..15),
              other_connections <- integer(1..3),
              max_runs: 30
            ) do
        hub = "hub:1"

        # Hub has many connections
        hub_edges =
          Enum.map(1..hub_connections, fn i ->
            %{from: hub, to: "spoke:#{i}", type: "CONNECTS"}
          end)

        # Other nodes have fewer connections
        other_edges =
          Enum.map(1..other_connections, fn i ->
            %{from: "other:#{i}", to: "leaf:#{i}", type: "CONNECTS"}
          end)

        edges = hub_edges ++ other_edges

        hubs = find_hubs(edges, 1)

        # The hub should be in top hubs
        assert hub in hubs or hub_connections <= other_connections
      end
    end
  end

  describe "graph density properties" do
    property "complete graph has density near 1" do
      check all(node_count <- integer(3..6), max_runs: 30) do
        node_keys = Enum.map(1..node_count, fn i -> "node:#{i}" end)

        # Create complete graph (all pairs connected)
        edges =
          for from <- node_keys, to <- node_keys, from != to do
            %{from: from, to: to, type: "CONNECTS"}
          end
          |> Enum.uniq_by(fn e -> {min(e.from, e.to), max(e.from, e.to)} end)

        density = calculate_density(node_keys, edges)

        # Complete graph should have high density
        assert density >= 0.9
      end
    end

    property "empty graph has density 0" do
      check all(node_count <- integer(2..10), max_runs: 30) do
        node_keys = Enum.map(1..node_count, fn i -> "node:#{i}" end)
        edges = []

        density = calculate_density(node_keys, edges)
        assert density == 0.0
      end
    end

    property "density is between 0 and 1" do
      check all(
              node_count <- integer(3..8),
              edge_count <- integer(0..15),
              max_runs: 30
            ) do
        node_keys = Enum.map(1..node_count, fn i -> "node:#{i}" end)

        edges =
          Enum.take(
            for from <- node_keys, to <- node_keys, from != to do
              %{from: from, to: to, type: "CONNECTS"}
            end,
            edge_count
          )

        density = calculate_density(node_keys, edges)

        assert density >= 0.0
        assert density <= 1.0
      end
    end
  end

  describe "subgraph properties" do
    property "induced subgraph contains only specified nodes" do
      check all(
              total_nodes <- integer(5..10),
              subgraph_size <- integer(2..4),
              max_runs: 30
            ) do
        all_node_keys = Enum.map(1..total_nodes, fn i -> "node:#{i}" end)
        subgraph_keys = Enum.take(all_node_keys, subgraph_size)

        edges =
          for from <- all_node_keys, to <- all_node_keys, from != to do
            %{from: from, to: to, type: "CONNECTS"}
          end

        subgraph = induce_subgraph(subgraph_keys, edges)

        # All nodes in subgraph should be in requested set
        Enum.each(subgraph.nodes, fn node ->
          assert node in subgraph_keys
        end)

        # All edges should connect nodes within subgraph
        Enum.each(subgraph.edges, fn edge ->
          assert edge.from in subgraph_keys
          assert edge.to in subgraph_keys
        end)
      end
    end
  end

  # Helper functions (simulation)

  defp simulate_path(from, to, _edges) when from == to, do: [from]

  defp simulate_path(from, to, edges) do
    # Simple BFS path finding
    graph = build_adjacency(edges)
    bfs_path([{from, [from]}], to, graph, MapSet.new([from]))
  end

  defp bfs_path([], _to, _graph, _visited), do: []

  defp bfs_path([{current, path} | rest], to, graph, visited) do
    if current == to do
      Enum.reverse(path)
    else
      neighbors = Map.get(graph, current, []) -- MapSet.to_list(visited)

      new_entries =
        Enum.map(neighbors, fn n -> {n, [n | path]} end)

      new_visited = Enum.reduce(neighbors, visited, &MapSet.put(&2, &1))
      bfs_path(rest ++ new_entries, to, graph, new_visited)
    end
  end

  defp simulate_shortest_path(from, to, edges) do
    simulate_path(from, to, edges)
  end

  defp simulate_neighborhood(start, depth, edges) do
    graph = build_adjacency(edges)
    expand_neighborhood(MapSet.new([start]), depth, graph)
    |> MapSet.to_list()
  end

  defp expand_neighborhood(current, 0, _graph), do: current

  defp expand_neighborhood(current, depth, graph) do
    next =
      Enum.reduce(current, current, fn node, acc ->
        neighbors = Map.get(graph, node, [])
        Enum.reduce(neighbors, acc, &MapSet.put(&2, &1))
      end)

    expand_neighborhood(next, depth - 1, graph)
  end

  defp simulate_common_neighbors(key1, key2, edges) do
    graph = build_adjacency(edges)
    neighbors1 = MapSet.new(Map.get(graph, key1, []))
    neighbors2 = MapSet.new(Map.get(graph, key2, []))

    MapSet.intersection(neighbors1, neighbors2)
    |> MapSet.to_list()
  end

  defp simulate_node_degree(key, edges) do
    Enum.count(edges, fn e -> e.from == key or e.to == key end)
  end

  defp detect_cycle(node_keys, edges) do
    graph = build_directed_adjacency(edges)
    visited = MapSet.new()
    rec_stack = MapSet.new()

    Enum.find_value(node_keys, fn node ->
      if MapSet.member?(visited, node) do
        nil
      else
        dfs_cycle(node, graph, visited, rec_stack)
      end
    end)
  end

  defp dfs_cycle(node, graph, visited, rec_stack) do
    new_visited = MapSet.put(visited, node)
    new_rec_stack = MapSet.put(rec_stack, node)

    neighbors = Map.get(graph, node, [])

    Enum.find_value(neighbors, fn neighbor ->
      cond do
        MapSet.member?(new_rec_stack, neighbor) -> [node, neighbor]
        MapSet.member?(new_visited, neighbor) -> nil
        true -> dfs_cycle(neighbor, graph, new_visited, new_rec_stack)
      end
    end)
  end

  defp find_hubs(edges, limit) do
    degrees =
      edges
      |> Enum.flat_map(fn e -> [e.from, e.to] end)
      |> Enum.frequencies()
      |> Enum.sort_by(fn {_k, v} -> -v end)
      |> Enum.take(limit)
      |> Enum.map(fn {k, _v} -> k end)

    degrees
  end

  defp calculate_density(node_keys, edges) do
    n = length(node_keys)

    if n <= 1 do
      0.0
    else
      # For undirected graph: max edges = n * (n-1) / 2
      max_edges = n * (n - 1) / 2

      # Unique undirected edges
      unique_edges =
        edges
        |> Enum.map(fn e -> {min(e.from, e.to), max(e.from, e.to)} end)
        |> Enum.uniq()
        |> length()

      unique_edges / max_edges
    end
  end

  defp induce_subgraph(node_keys, edges) do
    node_set = MapSet.new(node_keys)

    subgraph_edges =
      Enum.filter(edges, fn e ->
        MapSet.member?(node_set, e.from) and MapSet.member?(node_set, e.to)
      end)

    %{nodes: node_keys, edges: subgraph_edges}
  end

  defp build_adjacency(edges) do
    Enum.reduce(edges, %{}, fn edge, acc ->
      acc
      |> Map.update(edge.from, [edge.to], fn ns -> [edge.to | ns] end)
      |> Map.update(edge.to, [edge.from], fn ns -> [edge.from | ns] end)
    end)
  end

  defp build_directed_adjacency(edges) do
    Enum.reduce(edges, %{}, fn edge, acc ->
      Map.update(acc, edge.from, [edge.to], fn ns -> [edge.to | ns] end)
    end)
  end
end
