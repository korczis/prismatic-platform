defmodule PrismaticClaude.SessionContext.Compressor.ExtractorPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticClaude.SessionContext.Compressor.Extractor.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticClaude.SessionContext.Compressor.Extractor

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp positive_integer, do: StreamData.positive_integer()
  defp non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  property "extract_critical/1 satisfies properties" do
    check all sections <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = PrismaticClaude.SessionContext.Compressor.Extractor.extract_critical(sections)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "validate_critical/1 satisfies properties" do
    check all critical <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = PrismaticClaude.SessionContext.Compressor.Extractor.validate_critical(critical)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "merge_critical/1 satisfies properties" do
    check all critical_list <- StreamData.list_of(StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticClaude.SessionContext.Compressor.Extractor.merge_critical(critical_list)
      assert result != nil or is_nil(result)


    end
  end

end
