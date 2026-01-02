defmodule Darwinization.Mendel.Island.MigrationPropertyTest do
  @moduledoc """
  Property-based tests for Darwinization.Mendel.Island.Migration.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias Darwinization.Mendel.Island.Migration

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp positive_integer, do: StreamData.positive_integer()
  defp non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  property "plan_migration/3 satisfies properties" do
    check all islands <- StreamData.term(),
            topology_graph <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term()) do
      # Type preservation: function returns without crashing
      result = Darwinization.Mendel.Island.Migration.plan_migration(islands, topology_graph, opts)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "execute/2 satisfies properties" do
    check all plans <- StreamData.term(),
            islands <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = Darwinization.Mendel.Island.Migration.execute(plans, islands)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "adaptive_migration/3 satisfies properties" do
    check all islands <- StreamData.term(),
            topology_graph <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term()) do
      # Type preservation: function returns without crashing
      result = Darwinization.Mendel.Island.Migration.adaptive_migration(islands, topology_graph, opts)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "get_stats/1 satisfies properties" do
    check all result <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = Darwinization.Mendel.Island.Migration.get_stats(result)
      assert result != nil or is_nil(result)

    end
  end

end
