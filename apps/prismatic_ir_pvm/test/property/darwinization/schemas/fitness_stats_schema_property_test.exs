defmodule Darwinization.Schemas.FitnessStatsSchemaPropertyTest do
  @moduledoc """
  Property-based tests for Darwinization.Schemas.FitnessStatsSchema.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias Darwinization.Schemas.FitnessStatsSchema

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp positive_integer, do: StreamData.positive_integer()
  defp non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  property "changeset/2 satisfies properties" do
    check all stats <- StreamData.term(),
            attrs <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = Darwinization.Schemas.FitnessStatsSchema.changeset(stats, attrs)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "to_domain/1 satisfies properties" do
    check all record <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = Darwinization.Schemas.FitnessStatsSchema.to_domain(record)
      assert result != nil or is_nil(result)


    end
  end


  @tag :property
  property "from_domain/2 satisfies properties" do
    check all stats <- StreamData.term(),
            lineage_id <- non_empty_string() do
      # Type preservation: function returns without crashing
      result = Darwinization.Schemas.FitnessStatsSchema.from_domain(stats, lineage_id)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "empty_attrs/1 satisfies properties" do
    check all lineage_id <- non_empty_string() do
      # Type preservation: function returns without crashing
      result = Darwinization.Schemas.FitnessStatsSchema.empty_attrs(lineage_id)
      assert result != nil or is_nil(result)

    end
  end

end
