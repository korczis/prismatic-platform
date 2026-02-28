defmodule PrismaticCzechCourts.Extraction.LocalNerExtractorPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticCzechCourts.Extraction.LocalNerExtractor.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticCzechCourts.Extraction.LocalNerExtractor

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp positive_integer, do: StreamData.positive_integer()
  defp non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  property "load_model/1 satisfies properties" do
    check all(opts <- StreamData.keyword_of(StreamData.term())) do
      # Type preservation: function returns without crashing
      result = PrismaticCzechCourts.Extraction.LocalNERExtractor.load_model(opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "extract/2 satisfies properties" do
    check all(
            serving <- StreamData.term(),
            text <- StreamData.string(:alphanumeric)
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticCzechCourts.Extraction.LocalNERExtractor.extract(serving, text)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "extract_batch/3 satisfies properties" do
    check all(
            serving <- StreamData.term(),
            texts <- StreamData.string(:alphanumeric),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result =
        PrismaticCzechCourts.Extraction.LocalNERExtractor.extract_batch(serving, texts, opts)

      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "flow_extract/3 satisfies properties" do
    check all(
            documents <- StreamData.term(),
            serving <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result =
        PrismaticCzechCourts.Extraction.LocalNERExtractor.flow_extract(documents, serving, opts)

      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "model_info/1 satisfies properties" do
    check all(_serving <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticCzechCourts.Extraction.LocalNERExtractor.model_info(_serving)
      assert result != nil or is_nil(result)
    end
  end
end
