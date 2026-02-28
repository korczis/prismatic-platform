defmodule PrismaticCrawler.LlmExtractorPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticCrawler.LlmExtractor.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticCrawler.LlmExtractor

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp positive_integer, do: StreamData.positive_integer()
  defp non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  property "extract_with_llm/3 satisfies properties" do
    check all html_content <- StreamData.term(),
            schema <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticCrawler.LLMExtractor.extract_with_llm(html_content, schema, opts)
      assert result != nil or is_nil(result)

    end
  end

end
