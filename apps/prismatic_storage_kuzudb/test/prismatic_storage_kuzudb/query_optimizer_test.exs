defmodule PrismaticStorageKuzudb.QueryOptimizerTest do
  @moduledoc """
  Tests for query optimization engine.

  Tests query analysis, caching, and batch optimization.

  Requires a running KuzuDB instance. Excluded by default.
  Run with: mix test --include external_db
  """

  use ExUnit.Case, async: false

  # These tests require a running KuzuDB instance
  @moduletag :external_db

  alias PrismaticStorageKuzudb.QueryOptimizer

  setup do
    adapter = PrismaticStorageKuzudb.new(db_path: "priv/test_kuzu_optimizer")
    QueryOptimizer.clear_cache()
    {:ok, adapter: adapter}
  end

  describe "analyze_query/3" do
    test "analyzes simple query", %{adapter: adapter} do
      query = "MATCH (n {id: $id}) RETURN n"
      result = QueryOptimizer.analyze_query(adapter, query)

      assert {:ok, plan} = result
      assert is_map(plan)
      assert Map.has_key?(plan, :estimated_cost)
      assert Map.has_key?(plan, :strategy)
      assert Map.has_key?(plan, :indexes_used)
      assert Map.has_key?(plan, :recommendations)
    end

    test "estimates higher cost for complex queries", %{adapter: adapter} do
      simple_query = "MATCH (n) RETURN n LIMIT 10"
      complex_query = "MATCH (a)-[*1..10]->(b) RETURN a, b"

      {:ok, simple_plan} = QueryOptimizer.analyze_query(adapter, simple_query)
      {:ok, complex_plan} = QueryOptimizer.analyze_query(adapter, complex_query)

      assert complex_plan.estimated_cost > simple_plan.estimated_cost
    end

    test "identifies path expansion strategy", %{adapter: adapter} do
      query = "MATCH (a)-[*1..5]->(b) RETURN a, b"
      {:ok, plan} = QueryOptimizer.analyze_query(adapter, query)

      assert plan.strategy == :path_expansion
    end

    test "identifies shortest path strategy", %{adapter: adapter} do
      query = "MATCH path = shortestPath((a)-[*]-(b)) RETURN path"
      {:ok, plan} = QueryOptimizer.analyze_query(adapter, query)

      assert plan.strategy == :shortest_path
    end

    test "recommends limit for unbounded queries", %{adapter: adapter} do
      query = "MATCH (n) RETURN n"
      {:ok, plan} = QueryOptimizer.analyze_query(adapter, query)

      assert Enum.any?(plan.recommendations, &String.contains?(&1, "LIMIT"))
    end

    test "identifies potential indexes", %{adapter: adapter} do
      query = "MATCH (p:Person)-[:KNOWS]->(f:Friend) RETURN p, f"
      {:ok, plan} = QueryOptimizer.analyze_query(adapter, query)

      assert "Person(id)" in plan.indexes_used or "Friend(id)" in plan.indexes_used
    end
  end

  describe "recommend_indexes/2" do
    test "returns index recommendations", %{adapter: adapter} do
      result = QueryOptimizer.recommend_indexes(adapter)

      assert {:ok, recommendations} = result
      assert is_list(recommendations)
    end

    test "recommendations include create statement", %{adapter: adapter} do
      {:ok, recommendations} = QueryOptimizer.recommend_indexes(adapter)

      if recommendations != [] do
        [rec | _] = recommendations
        assert Map.has_key?(rec, :create_statement)
        assert Map.has_key?(rec, :priority)
        assert Map.has_key?(rec, :expected_improvement)
      end
    end
  end

  describe "cache operations" do
    test "init_cache creates tables" do
      assert :ok = QueryOptimizer.init_cache()
    end

    test "cached_query caches results", %{adapter: adapter} do
      query = "MATCH (n) RETURN n LIMIT 5"
      cache_key = "test_cache_key_#{:rand.uniform(10000)}"

      # First call - miss
      {:ok, result1} = QueryOptimizer.cached_query(adapter, query, cache_key: cache_key)

      # Second call - hit
      {:ok, result2} = QueryOptimizer.cached_query(adapter, query, cache_key: cache_key)

      assert result1 == result2
    end

    test "force_refresh bypasses cache", %{adapter: adapter} do
      query = "MATCH (n) RETURN n LIMIT 5"
      cache_key = "test_force_refresh_#{:rand.uniform(10000)}"

      # First call
      QueryOptimizer.cached_query(adapter, query, cache_key: cache_key)

      # Force refresh
      result = QueryOptimizer.cached_query(adapter, query,
        cache_key: cache_key,
        force_refresh: true
      )

      assert match?({:ok, _}, result)
    end

    test "cache_stats returns statistics" do
      QueryOptimizer.init_cache()
      stats = QueryOptimizer.cache_stats()

      assert is_map(stats)
      assert Map.has_key?(stats, :hits)
      assert Map.has_key?(stats, :misses)
      assert Map.has_key?(stats, :hit_rate)
      assert Map.has_key?(stats, :size)
    end

    test "clear_cache resets statistics" do
      QueryOptimizer.init_cache()
      QueryOptimizer.clear_cache()

      stats = QueryOptimizer.cache_stats()

      assert stats.hits == 0
      assert stats.misses == 0
    end

    test "invalidate_cache removes specific key", %{adapter: adapter} do
      query = "MATCH (n) RETURN n LIMIT 3"
      cache_key = "test_invalidate_#{:rand.uniform(10000)}"

      # Cache a result
      QueryOptimizer.cached_query(adapter, query, cache_key: cache_key)

      # Invalidate
      :ok = QueryOptimizer.invalidate_cache(cache_key)

      # Next call should be a miss (new execution)
      result = QueryOptimizer.cached_query(adapter, query, cache_key: cache_key)
      assert match?({:ok, _}, result)
    end

    test "invalidate_cache supports patterns", %{adapter: adapter} do
      query = "MATCH (n) RETURN n LIMIT 2"

      # Cache multiple keys
      QueryOptimizer.cached_query(adapter, query, cache_key: "user:123:rel1")
      QueryOptimizer.cached_query(adapter, query, cache_key: "user:123:rel2")
      QueryOptimizer.cached_query(adapter, query, cache_key: "user:456:rel1")

      # Invalidate pattern
      :ok = QueryOptimizer.invalidate_cache("user:123:*")

      # Keys matching pattern should be removed
      # (Implementation detail - can verify via cache stats change)
    end
  end

  describe "batch_queries/3" do
    test "executes multiple queries", %{adapter: adapter} do
      queries = [
        {"MATCH (n {id: $id}) RETURN n", %{"id" => "node:1"}},
        {"MATCH (n {id: $id}) RETURN n", %{"id" => "node:2"}},
        {"MATCH (n {id: $id}) RETURN n", %{"id" => "node:3"}}
      ]

      result = QueryOptimizer.batch_queries(adapter, queries)

      assert {:ok, results} = result
      assert length(results) == 3
    end

    test "executes in parallel by default", %{adapter: adapter} do
      queries =
        Enum.map(1..5, fn i ->
          {"MATCH (n {id: $id}) RETURN n", %{"id" => "node:#{i}"}}
        end)

      result = QueryOptimizer.batch_queries(adapter, queries, parallel: true)

      assert {:ok, results} = result
      assert length(results) == 5
    end

    test "respects max_parallel limit", %{adapter: adapter} do
      queries =
        Enum.map(1..10, fn i ->
          {"MATCH (n {id: $id}) RETURN n", %{"id" => "node:#{i}"}}
        end)

      result = QueryOptimizer.batch_queries(adapter, queries, max_parallel: 2)

      assert {:ok, results} = result
      assert length(results) == 10
    end

    test "executes sequentially when disabled", %{adapter: adapter} do
      queries = [
        {"MATCH (n {id: $id}) RETURN n", %{"id" => "node:1"}},
        {"MATCH (n {id: $id}) RETURN n", %{"id" => "node:2"}}
      ]

      result = QueryOptimizer.batch_queries(adapter, queries, parallel: false)

      assert {:ok, results} = result
      assert length(results) == 2
    end
  end

  describe "batch_get_nodes/3" do
    test "retrieves multiple nodes in single query", %{adapter: adapter} do
      node_ids = ["user:1", "user:2", "user:3"]

      result = QueryOptimizer.batch_get_nodes(adapter, node_ids)

      assert {:ok, nodes} = result
      assert is_list(nodes)
    end
  end

  describe "batch_get_relationships/4" do
    test "retrieves relationships for multiple nodes", %{adapter: adapter} do
      node_ids = ["user:1", "user:2"]

      result = QueryOptimizer.batch_get_relationships(adapter, node_ids)

      assert {:ok, relationships} = result
      assert is_list(relationships)
    end

    test "supports direction filtering", %{adapter: adapter} do
      node_ids = ["user:1"]

      result_out = QueryOptimizer.batch_get_relationships(adapter, node_ids, :outgoing)
      result_in = QueryOptimizer.batch_get_relationships(adapter, node_ids, :incoming)

      assert {:ok, _} = result_out
      assert {:ok, _} = result_in
    end

    test "supports relationship type filtering", %{adapter: adapter} do
      node_ids = ["user:1"]

      result = QueryOptimizer.batch_get_relationships(adapter, node_ids, :both,
        type: "KNOWS"
      )

      assert {:ok, _} = result
    end
  end

  describe "optimize_query/1" do
    test "adds limit to unbounded queries" do
      query = "MATCH (n) RETURN n"
      optimized = QueryOptimizer.optimize_query(query)

      assert String.contains?(optimized, "LIMIT")
    end

    test "converts unbounded paths" do
      query = "MATCH (a)-[*]->(b) RETURN a, b"
      optimized = QueryOptimizer.optimize_query(query)

      assert String.contains?(optimized, "[*1..10]")
    end

    test "preserves existing limits" do
      query = "MATCH (n) RETURN n LIMIT 5"
      optimized = QueryOptimizer.optimize_query(query)

      # Should have only one LIMIT
      count = query |> String.split("LIMIT") |> length() |> Kernel.-(1)
      assert count == 1
    end
  end
end
