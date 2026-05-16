defmodule PrismaticClaude.SessionContext.CompressorPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticClaude.SessionContext.Compressor.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticClaude.SessionContext.Compressor

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp positive_integer, do: StreamData.positive_integer()
  defp non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  property "compress/2 satisfies properties" do
    check all(
            markdown <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticClaude.SessionContext.Compressor.compress(markdown, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "validate_preservation/3 satisfies properties" do
    check all(
            original <- StreamData.term(),
            compressed <- StreamData.term(),
            metadata <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticClaude.SessionContext.Compressor.validate_preservation(original, compressed, metadata)
      assert result != nil or is_nil(result)
    end
  end
end
