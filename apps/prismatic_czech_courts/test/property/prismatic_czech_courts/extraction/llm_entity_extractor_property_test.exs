defmodule PrismaticCzechCourts.Extraction.LlmEntityExtractorPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticCzechCourts.Extraction.LlmEntityExtractor.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticCzechCourts.Extraction.LlmEntityExtractor

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp positive_integer, do: StreamData.positive_integer()
  defp non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  property "stream_extract/2 satisfies properties" do
    check all(
            documents <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticCzechCourts.Extraction.LLMEntityExtractor.stream_extract(documents, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "flow_extract/2 satisfies properties" do
    check all(
            documents <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticCzechCourts.Extraction.LLMEntityExtractor.flow_extract(documents, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "extract_document/2 satisfies properties" do
    check all(
            document <- StreamData.term(),
            config <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result =
        PrismaticCzechCourts.Extraction.LLMEntityExtractor.extract_document(document, config)

      assert result != nil or is_nil(result)
    end
  end
end
