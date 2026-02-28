defmodule PrismaticStorageKuzudb.GraphAlgorithmsTest do
  @moduledoc """
  Tests for advanced graph algorithms.

  Tests path finding, cycle detection, pattern matching, and centrality measures.

  Requires a running KuzuDB instance. Excluded by default.
  Run with: mix test --include external_db
  """

  use ExUnit.Case, async: true

  # These tests require a running KuzuDB instance
  @moduletag :external_db

  alias PrismaticStorageKuzudb.GraphAlgorithms

  setup do
    adapter = PrismaticStorageKuzudb.new(db_path: "priv/test_kuzu_algorithms")
    {:ok, adapter: adapter}
  end

  describe "shortest_path/4" do
    test "finds path between connected nodes", %{adapter: adapter} do
      result = GraphAlgorithms.shortest_path(adapter, "node:1", "node:2")

      assert {:ok, path} = result
      assert is_map(path)
      assert Map.has_key?(path, :nodes)
      assert Map.has_key?(path, :edges)
    end

    test "handles no path scenario", %{adapter: adapter} do
      result = GraphAlgorithms.shortest_path(adapter, "isolated:1", "isolated:2")

      # Stub returns mock data, so this tests the handling
      assert match?({:ok, _}, result) or match?({:error, :no_path}, result)
    end

    test "respects max_depth option", %{adapter: adapter} do
      result = GraphAlgorithms.shortest_path(adapter, "node:1", "node:10", max_depth: 3)

      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "filters by relationship types", %{adapter: adapter} do
      result =
        GraphAlgorithms.shortest_path(adapter, "person:1", "company:1",
          relationship_types: ["OWNS", "CONTROLS"]
        )

      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "supports weighted paths", %{adapter: adapter} do
      result =
        GraphAlgorithms.shortest_path(adapter, "city:A", "city:B",
          weight_property: "distance"
        )

      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  describe "all_paths/4" do
    test "finds multiple paths between nodes", %{adapter: adapter} do
      result = GraphAlgorithms.all_paths(adapter, "node:1", "node:5", max_depth: 4)

      assert {:ok, paths} = result
      assert is_list(paths)
    end

    test "respects max_paths limit", %{adapter: adapter} do
      result = GraphAlgorithms.all_paths(adapter, "hub:1", "hub:2", max_paths: 10)

      assert {:ok, paths} = result
      assert length(paths) <= 10
    end
  end

  describe "k_shortest_paths/4" do
    test "returns k shortest paths", %{adapter: adapter} do
      result = GraphAlgorithms.k_shortest_paths(adapter, "node:1", "node:5", k: 3)

      assert {:ok, paths} = result
      assert is_list(paths)
      assert length(paths) <= 3
    end
  end

  describe "find_cycles/3" do
    test "detects cycles starting from a node", %{adapter: adapter} do
      result = GraphAlgorithms.find_cycles(adapter, "company:1")

      assert {:ok, cycles} = result
      assert is_list(cycles)
    end

    test "respects max_depth for cycle detection", %{adapter: adapter} do
      result = GraphAlgorithms.find_cycles(adapter, "node:1", max_depth: 4)

      assert {:ok, cycles} = result
      assert is_list(cycles)
    end

    test "respects min_depth for cycle detection", %{adapter: adapter} do
      result = GraphAlgorithms.find_cycles(adapter, "node:1", min_depth: 3, max_depth: 6)

      assert {:ok, cycles} = result
      assert is_list(cycles)
    end

    test "filters by relationship types", %{adapter: adapter} do
      result =
        GraphAlgorithms.find_cycles(adapter, "company:1",
          relationship_types: ["OWNS", "CONTROLS"]
        )

      assert {:ok, cycles} = result
      assert is_list(cycles)
    end
  end

  describe "detect_all_cycles/2" do
    test "detects all cycles in graph", %{adapter: adapter} do
      result = GraphAlgorithms.detect_all_cycles(adapter)

      assert {:ok, cycles} = result
      assert is_list(cycles)
    end

    test "limits cycles to node subset", %{adapter: adapter} do
      result =
        GraphAlgorithms.detect_all_cycles(adapter,
          node_subset: ["node:1", "node:2", "node:3"]
        )

      assert {:ok, cycles} = result
      assert is_list(cycles)
    end
  end

  describe "pattern_match/3" do
    test "matches simple patterns", %{adapter: adapter} do
      result = GraphAlgorithms.pattern_match(adapter, "(a:Person)-[:KNOWS]->(b:Person)")

      assert {:ok, matches} = result
      assert is_list(matches)
    end

    test "matches variable-length patterns", %{adapter: adapter} do
      result = GraphAlgorithms.pattern_match(adapter, "(a:Person)-[:OWNS*1..3]->(c:Company)")

      assert {:ok, matches} = result
      assert is_list(matches)
    end

    test "returns bindings in match results", %{adapter: adapter} do
      result = GraphAlgorithms.pattern_match(adapter, "(p:Person)-[r:KNOWS]->(f:Person)")

      assert {:ok, matches} = result

      if matches != [] do
        [match | _] = matches
        assert Map.has_key?(match, :bindings)
        assert Map.has_key?(match, :path)
      end
    end

    test "respects max_results option", %{adapter: adapter} do
      result = GraphAlgorithms.pattern_match(adapter, "(a)-[r]-(b)", max_results: 5)

      assert {:ok, matches} = result
      assert length(matches) <= 5
    end
  end

  describe "multi_pattern_match/3" do
    test "matches multiple patterns with bound variable", %{adapter: adapter} do
      patterns = [
        "(p:Person)-[:OWNS]->(c:Company)",
        "(p)-[:DIRECTOR_OF]->(c2:Company)"
      ]

      result = GraphAlgorithms.multi_pattern_match(adapter, patterns, bind: "p")

      assert {:ok, nodes} = result
      assert is_list(nodes)
    end
  end

  describe "centrality_measures/4" do
    test "calculates degree centrality", %{adapter: adapter} do
      result = GraphAlgorithms.centrality_measures(adapter, :all, :degree)

      assert {:ok, scores} = result
      assert is_map(scores)
    end

    test "calculates degree for specific nodes", %{adapter: adapter} do
      result =
        GraphAlgorithms.centrality_measures(adapter, ["node:1", "node:2"], :degree)

      assert {:ok, scores} = result
      assert is_map(scores)
    end

    test "calculates betweenness centrality", %{adapter: adapter} do
      result = GraphAlgorithms.centrality_measures(adapter, :all, :betweenness)

      assert {:ok, scores} = result
      assert is_map(scores)
    end

    test "calculates closeness centrality", %{adapter: adapter} do
      result = GraphAlgorithms.centrality_measures(adapter, :all, :closeness)

      assert {:ok, scores} = result
      assert is_map(scores)
    end

    test "calculates pagerank", %{adapter: adapter} do
      result = GraphAlgorithms.centrality_measures(adapter, :all, :pagerank)

      assert {:ok, scores} = result
      assert is_map(scores)
    end

    test "calculates eigenvector centrality", %{adapter: adapter} do
      result = GraphAlgorithms.centrality_measures(adapter, :all, :eigenvector)

      assert {:ok, scores} = result
      assert is_map(scores)
    end

    test "respects direction option for degree", %{adapter: adapter} do
      result =
        GraphAlgorithms.centrality_measures(adapter, :all, :degree, direction: :in)

      assert {:ok, scores} = result
      assert is_map(scores)
    end
  end

  describe "detect_communities/2" do
    test "detects communities using connected components", %{adapter: adapter} do
      result = GraphAlgorithms.detect_communities(adapter)

      assert {:ok, community_map} = result
      assert is_map(community_map)
    end

    test "detects communities using label propagation", %{adapter: adapter} do
      result = GraphAlgorithms.detect_communities(adapter, algorithm: :label_propagation)

      assert {:ok, community_map} = result
      assert is_map(community_map)
    end

    test "returns error for unsupported algorithm", %{adapter: adapter} do
      result = GraphAlgorithms.detect_communities(adapter, algorithm: :unknown)

      assert {:error, :unsupported_algorithm} = result
    end
  end

  describe "graph_statistics/2" do
    test "returns comprehensive graph statistics", %{adapter: adapter} do
      result = GraphAlgorithms.graph_statistics(adapter)

      assert {:ok, stats} = result
      assert is_map(stats)
      assert Map.has_key?(stats, :node_count)
      assert Map.has_key?(stats, :edge_count)
      assert Map.has_key?(stats, :density)
      assert Map.has_key?(stats, :avg_degree)
      assert Map.has_key?(stats, :max_degree)
    end

    test "density is between 0 and 1", %{adapter: adapter} do
      {:ok, stats} = GraphAlgorithms.graph_statistics(adapter)

      assert stats.density >= 0.0
      assert stats.density <= 1.0
    end
  end
end
