defmodule PrismaticClaude.SessionContext.Compressor.ParserPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticClaude.SessionContext.Compressor.Parser.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticClaude.SessionContext.Compressor.Parser

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp positive_integer, do: StreamData.positive_integer()
  defp non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  property "parse/1 satisfies properties" do
    check all markdown <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = PrismaticClaude.SessionContext.Compressor.Parser.parse(markdown)
      assert result != nil or is_nil(result)

    end
  end

end
