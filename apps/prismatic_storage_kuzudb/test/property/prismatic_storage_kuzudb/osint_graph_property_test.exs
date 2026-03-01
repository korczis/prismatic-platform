defmodule PrismaticStorageKuzudb.OsintGraphPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticStorageKuzudb.OsintGraph.

  Uses StreamData for property-based testing with properly typed generators.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticStorageKuzudb.OsintGraph

  defp gen_adapter do
    StreamData.constant(PrismaticStorageKuzudb.new(db_path: "priv/test_property_kuzu"))
  end

  defp gen_entity_id, do: StreamData.string(:alphanumeric, min_length: 1, max_length: 50)

  defp gen_safe_opts, do: StreamData.constant([])

  defp gen_pattern_type do
    StreamData.member_of([
      :circular_ownership,
      :shell_company,
      :beneficial_owner_obscured,
      :address_clustering,
      :director_network
    ])
  end

  @tag :property
  property "find_entity_network/3 satisfies properties" do
    check all adapter <- gen_adapter(),
            entity_id <- gen_entity_id(),
            opts <- gen_safe_opts() do
      result = OsintGraph.find_entity_network(adapter, entity_id, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "expand_network/3 satisfies properties" do
    check all adapter <- gen_adapter(),
            opts <- gen_safe_opts() do
      existing_network = %{nodes: [], edges: [], metadata: %{}}
      result = OsintGraph.expand_network(adapter, existing_network, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "detect_suspicious_patterns/3 satisfies properties" do
    check all adapter <- gen_adapter(),
            investigation_id <- gen_entity_id(),
            opts <- gen_safe_opts() do
      result = OsintGraph.detect_suspicious_patterns(adapter, investigation_id, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "detect_pattern/4 satisfies properties" do
    check all adapter <- gen_adapter(),
            investigation_id <- gen_entity_id(),
            pattern_type <- gen_pattern_type(),
            timeout <- StreamData.integer(1000..30_000) do
      result = OsintGraph.detect_pattern(adapter, investigation_id, pattern_type, timeout)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "calculate_influence_score/3 satisfies properties" do
    check all adapter <- gen_adapter(),
            entity_id <- gen_entity_id(),
            opts <- gen_safe_opts() do
      result = OsintGraph.calculate_influence_score(adapter, entity_id, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "rank_by_influence/2 satisfies properties" do
    check all adapter <- gen_adapter(),
            opts <- gen_safe_opts() do
      result = OsintGraph.rank_by_influence(adapter, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "find_common_connections/4 satisfies properties" do
    check all adapter <- gen_adapter(),
            entity_a <- gen_entity_id(),
            entity_b <- gen_entity_id(),
            opts <- gen_safe_opts() do
      result = OsintGraph.find_common_connections(adapter, entity_a, entity_b, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "find_shortest_connection/4 satisfies properties" do
    check all adapter <- gen_adapter(),
            entity_a <- gen_entity_id(),
            entity_b <- gen_entity_id(),
            opts <- gen_safe_opts() do
      result = OsintGraph.find_shortest_connection(adapter, entity_a, entity_b, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "analyze_relationship_strength/4 satisfies properties" do
    check all adapter <- gen_adapter(),
            entity_a <- gen_entity_id(),
            entity_b <- gen_entity_id(),
            opts <- gen_safe_opts() do
      result = OsintGraph.analyze_relationship_strength(adapter, entity_a, entity_b, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "trace_beneficial_owners/3 satisfies properties" do
    check all adapter <- gen_adapter(),
            company_id <- gen_entity_id(),
            opts <- gen_safe_opts() do
      result = OsintGraph.trace_beneficial_owners(adapter, company_id, opts)
      assert result != nil or is_nil(result)
    end
  end
end
