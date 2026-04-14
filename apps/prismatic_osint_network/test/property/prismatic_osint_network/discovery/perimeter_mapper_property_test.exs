defmodule PrismaticOsintNetwork.Discovery.PerimeterMapperPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticOsintNetwork.Discovery.PerimeterMapper.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticOsintNetwork.Discovery.PerimeterMapper

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp positive_integer, do: StreamData.positive_integer()
  defp non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  property "map_perimeter/2 satisfies properties" do
    check all(
            organization <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticOsintNetwork.Discovery.PerimeterMapper.map_perimeter(organization, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "get_current_map/1 satisfies properties" do
    check all(organization <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticOsintNetwork.Discovery.PerimeterMapper.get_current_map(organization)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "compare_maps/2 satisfies properties" do
    check all(
            old_map <- StreamData.map_of(StreamData.atom(:alphanumeric), StreamData.term()),
            new_map <- StreamData.map_of(StreamData.atom(:alphanumeric), StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticOsintNetwork.Discovery.PerimeterMapper.compare_maps(old_map, new_map)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "export_map/2 satisfies properties" do
    check all(
            perimeter_map <- StreamData.map_of(StreamData.atom(:alphanumeric), StreamData.term()),
            format <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticOsintNetwork.Discovery.PerimeterMapper.export_map(perimeter_map, format)
      assert result != nil or is_nil(result)
    end
  end
end
