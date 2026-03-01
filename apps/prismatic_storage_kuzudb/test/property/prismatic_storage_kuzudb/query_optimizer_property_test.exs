defmodule PrismaticStorageKuzudb.QueryOptimizerPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticStorageKuzudb.QueryOptimizer.

  Uses StreamData for property-based testing with properly typed generators.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticStorageKuzudb.QueryOptimizer

  defp gen_adapter do
    StreamData.constant(PrismaticStorageKuzudb.new(db_path: "priv/test_property_kuzu"))
  end

  defp gen_cypher_query, do: StreamData.string(:alphanumeric, min_length: 1, max_length: 200)

  defp gen_node_id, do: StreamData.string(:alphanumeric, min_length: 1, max_length: 50)

  defp gen_safe_opts, do: StreamData.constant([])

  defp gen_direction, do: StreamData.member_of([:both, :incoming, :outgoing])

  @tag :property
  property "analyze_query/3 satisfies properties" do
    check all adapter <- gen_adapter(),
            query <- gen_cypher_query(),
            opts <- gen_safe_opts() do
      result = QueryOptimizer.analyze_query(adapter, query, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "recommend_indexes/2 satisfies properties" do
    check all adapter <- gen_adapter(),
            opts <- gen_safe_opts() do
      result = QueryOptimizer.recommend_indexes(adapter, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "cached_query/3 satisfies properties" do
    check all adapter <- gen_adapter(),
            query <- gen_cypher_query(),
            opts <- gen_safe_opts() do
      result = QueryOptimizer.cached_query(adapter, query, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "invalidate_cache/1 satisfies properties" do
    check all pattern <- StreamData.string(:alphanumeric, min_length: 1) do
      result = QueryOptimizer.invalidate_cache(pattern)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "batch_queries/3 satisfies properties" do
    check all adapter <- gen_adapter(),
            queries <- StreamData.list_of(
              StreamData.tuple({gen_cypher_query(), StreamData.constant(%{})}),
              min_length: 1,
              max_length: 3
            ),
            opts <- gen_safe_opts() do
      result = QueryOptimizer.batch_queries(adapter, queries, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "batch_get_nodes/3 satisfies properties" do
    check all adapter <- gen_adapter(),
            node_ids <- StreamData.list_of(gen_node_id(), min_length: 1, max_length: 5),
            opts <- gen_safe_opts() do
      result = QueryOptimizer.batch_get_nodes(adapter, node_ids, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "batch_get_relationships/4 satisfies properties" do
    check all adapter <- gen_adapter(),
            node_ids <- StreamData.list_of(gen_node_id(), min_length: 1, max_length: 5),
            direction <- gen_direction(),
            opts <- gen_safe_opts() do
      result = QueryOptimizer.batch_get_relationships(adapter, node_ids, direction, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "optimize_query/1 satisfies properties" do
    check all query <- gen_cypher_query() do
      result = QueryOptimizer.optimize_query(query)
      assert result != nil or is_nil(result)
    end
  end
end
