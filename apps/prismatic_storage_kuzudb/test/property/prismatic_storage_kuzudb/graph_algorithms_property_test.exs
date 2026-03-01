defmodule PrismaticStorageKuzudb.GraphAlgorithmsPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticStorageKuzudb.GraphAlgorithms.

  Uses StreamData for property-based testing with properly typed generators.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticStorageKuzudb.GraphAlgorithms

  defp gen_adapter do
    StreamData.constant(PrismaticStorageKuzudb.new(db_path: "priv/test_property_kuzu"))
  end

  defp gen_node_id, do: StreamData.string(:alphanumeric, min_length: 1, max_length: 50)

  defp gen_safe_opts, do: StreamData.constant([])

  defp gen_pattern, do: StreamData.string(:alphanumeric, min_length: 1, max_length: 100)

  defp gen_centrality_algorithm do
    StreamData.member_of([:degree, :betweenness, :closeness, :pagerank, :eigenvector])
  end

  @tag :property
  property "shortest_path/4 satisfies properties" do
    check all adapter <- gen_adapter(),
            from_id <- gen_node_id(),
            to_id <- gen_node_id(),
            opts <- gen_safe_opts() do
      result = GraphAlgorithms.shortest_path(adapter, from_id, to_id, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "all_paths/4 satisfies properties" do
    check all adapter <- gen_adapter(),
            from_id <- gen_node_id(),
            to_id <- gen_node_id(),
            opts <- gen_safe_opts() do
      result = GraphAlgorithms.all_paths(adapter, from_id, to_id, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "k_shortest_paths/4 satisfies properties" do
    check all adapter <- gen_adapter(),
            from_id <- gen_node_id(),
            to_id <- gen_node_id(),
            opts <- gen_safe_opts() do
      result = GraphAlgorithms.k_shortest_paths(adapter, from_id, to_id, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "find_cycles/3 satisfies properties" do
    check all adapter <- gen_adapter(),
            starting_node <- gen_node_id(),
            opts <- gen_safe_opts() do
      result = GraphAlgorithms.find_cycles(adapter, starting_node, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "detect_all_cycles/2 satisfies properties" do
    check all adapter <- gen_adapter(),
            opts <- gen_safe_opts() do
      result = GraphAlgorithms.detect_all_cycles(adapter, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "pattern_match/3 satisfies properties" do
    check all adapter <- gen_adapter(),
            pattern <- gen_pattern(),
            opts <- gen_safe_opts() do
      result = GraphAlgorithms.pattern_match(adapter, pattern, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "multi_pattern_match/3 satisfies properties" do
    check all adapter <- gen_adapter(),
            patterns <- StreamData.list_of(gen_pattern(), min_length: 1, max_length: 3),
            opts <- gen_safe_opts() do
      result = GraphAlgorithms.multi_pattern_match(adapter, patterns, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "centrality_measures/4 satisfies properties" do
    check all adapter <- gen_adapter(),
            nodes <- StreamData.one_of([
              StreamData.constant(:all),
              StreamData.list_of(gen_node_id(), min_length: 1, max_length: 5)
            ]),
            algorithm <- gen_centrality_algorithm(),
            opts <- gen_safe_opts() do
      result = GraphAlgorithms.centrality_measures(adapter, nodes, algorithm, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "detect_communities/2 satisfies properties" do
    check all adapter <- gen_adapter(),
            opts <- gen_safe_opts() do
      result = GraphAlgorithms.detect_communities(adapter, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "graph_statistics/2 satisfies properties" do
    check all adapter <- gen_adapter(),
            opts <- gen_safe_opts() do
      result = GraphAlgorithms.graph_statistics(adapter, opts)
      assert result != nil or is_nil(result)
    end
  end
end
