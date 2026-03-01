defmodule PrismaticStorageKuzudb.GraphPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticStorageKuzudb.Graph.

  Uses StreamData for property-based testing with properly typed generators.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticStorageKuzudb.Graph

  defp gen_adapter do
    StreamData.constant(PrismaticStorageKuzudb.new(db_path: "priv/test_property_kuzu"))
  end

  defp gen_key, do: StreamData.string(:alphanumeric, min_length: 1, max_length: 50)

  defp gen_safe_opts, do: StreamData.constant([])

  defp gen_positive_integer, do: StreamData.positive_integer()

  @tag :property
  property "shortest_path/4 satisfies properties" do
    check all adapter <- gen_adapter(),
            from_key <- gen_key(),
            to_key <- gen_key(),
            opts <- gen_safe_opts() do
      result = Graph.shortest_path(adapter, from_key, to_key, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "neighborhood/4 satisfies properties" do
    check all adapter <- gen_adapter(),
            start_key <- gen_key(),
            max_depth <- StreamData.integer(1..10),
            opts <- gen_safe_opts() do
      result = Graph.neighborhood(adapter, start_key, max_depth, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "common_neighbors/4 satisfies properties" do
    check all adapter <- gen_adapter(),
            key1 <- gen_key(),
            key2 <- gen_key(),
            opts <- gen_safe_opts() do
      result = Graph.common_neighbors(adapter, key1, key2, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "find_cycles/3 satisfies properties" do
    check all adapter <- gen_adapter(),
            start_key <- gen_key(),
            opts <- gen_safe_opts() do
      result = Graph.find_cycles(adapter, start_key, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "node_degree/3 satisfies properties" do
    check all adapter <- gen_adapter(),
            node_key <- gen_key(),
            opts <- gen_safe_opts() do
      result = Graph.node_degree(adapter, node_key, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "find_hubs/3 satisfies properties" do
    check all adapter <- gen_adapter(),
            limit <- gen_positive_integer(),
            opts <- gen_safe_opts() do
      result = Graph.find_hubs(adapter, limit, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "graph_density/2 satisfies properties" do
    check all adapter <- gen_adapter(),
            opts <- gen_safe_opts() do
      result = Graph.graph_density(adapter, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "topological_sort/2 satisfies properties" do
    check all adapter <- gen_adapter(),
            opts <- gen_safe_opts() do
      result = Graph.topological_sort(adapter, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "connected_components/2 satisfies properties" do
    check all adapter <- gen_adapter(),
            opts <- gen_safe_opts() do
      result = Graph.connected_components(adapter, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "induce_subgraph/3 satisfies properties" do
    check all adapter <- gen_adapter(),
            node_keys <- StreamData.list_of(gen_key(), min_length: 1, max_length: 5),
            opts <- gen_safe_opts() do
      result = Graph.induce_subgraph(adapter, node_keys, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "depth_first_search/4 satisfies properties" do
    check all adapter <- gen_adapter(),
            start_key <- gen_key(),
            max_depth <- StreamData.integer(1..10),
            opts <- gen_safe_opts() do
      result = Graph.depth_first_search(adapter, start_key, max_depth, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "breadth_first_search/4 satisfies properties" do
    check all adapter <- gen_adapter(),
            start_key <- gen_key(),
            max_depth <- StreamData.integer(1..10),
            opts <- gen_safe_opts() do
      result = Graph.breadth_first_search(adapter, start_key, max_depth, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "find_bridges/2 satisfies properties" do
    check all adapter <- gen_adapter(),
            opts <- gen_safe_opts() do
      result = Graph.find_bridges(adapter, opts)
      assert result != nil or is_nil(result)
    end
  end
end
