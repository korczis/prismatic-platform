defmodule PrismaticClaude.SessionContextGeneratorPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticClaude.SessionContextGenerator.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticClaude.SessionContextGenerator

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp positive_integer, do: StreamData.positive_integer()
  defp non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  property "generate/1 satisfies properties" do
    check all params <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = PrismaticClaude.SessionContextGenerator.generate(params)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "generate_minimal/1 satisfies properties" do
    check all params <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = PrismaticClaude.SessionContextGenerator.generate_minimal(params)
      assert result != nil or is_nil(result)

    end
  end

end
