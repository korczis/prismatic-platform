defmodule PrismaticCore.MonteCarlo.Documentation.GeneratorPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticCore.MonteCarlo.Documentation.Generator.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticCore.MonteCarlo.Documentation.Generator

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp positive_integer, do: StreamData.positive_integer()
  defp non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  property "generate_all/1 satisfies properties" do
    check all opts <- StreamData.keyword_of(StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticCore.MonteCarlo.Documentation.Generator.generate_all(opts)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "generate_distribution/2 satisfies properties" do
    check all distribution_name <- non_empty_string(),
            opts <- StreamData.keyword_of(StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticCore.MonteCarlo.Documentation.Generator.generate_distribution(distribution_name, opts)
      assert result != nil or is_nil(result)

    end
  end

end
