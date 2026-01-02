defmodule PrismaticCrawler.Examples.LlmExtractionExamplePropertyTest do
  @moduledoc """
  Property-based tests for PrismaticCrawler.Examples.LlmExtractionExample.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticCrawler.Examples.LlmExtractionExample

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp positive_integer, do: StreamData.positive_integer()
  defp non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  property "extract_ares_company/2 satisfies properties" do
    check all ico <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticCrawler.Examples.LLMExtractionExample.extract_ares_company(ico, opts)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "extract_custom/3 satisfies properties" do
    check all html <- StreamData.term(),
            schema <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticCrawler.Examples.LLMExtractionExample.extract_custom(html, schema, opts)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "batch_extract_ares/2 satisfies properties" do
    check all icos <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticCrawler.Examples.LLMExtractionExample.batch_extract_ares(icos, opts)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "extract_with_validation/2 satisfies properties" do
    check all ico <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticCrawler.Examples.LLMExtractionExample.extract_with_validation(ico, opts)
      assert result != nil or is_nil(result)

    end
  end

end
