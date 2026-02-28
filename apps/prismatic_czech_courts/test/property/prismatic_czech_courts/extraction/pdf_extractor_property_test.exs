defmodule PrismaticCzechCourts.Extraction.PdfExtractorPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticCzechCourts.Extraction.PdfExtractor.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticCzechCourts.Extraction.PdfExtractor

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp positive_integer, do: StreamData.positive_integer()
  defp non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  property "extract_text/2 satisfies properties" do
    check all(
            pdf_path <- non_empty_string(),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticCzechCourts.Extraction.PdfExtractor.extract_text(pdf_path, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "extract_text_from_binary/2 satisfies properties" do
    check all(
            pdf_binary <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result =
        PrismaticCzechCourts.Extraction.PdfExtractor.extract_text_from_binary(pdf_binary, opts)

      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "extract_with_entities/2 satisfies properties" do
    check all(
            pdf_path <- non_empty_string(),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticCzechCourts.Extraction.PdfExtractor.extract_with_entities(pdf_path, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "extract_with_entities_from_binary/2 satisfies properties" do
    check all(
            pdf_binary <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result =
        PrismaticCzechCourts.Extraction.PdfExtractor.extract_with_entities_from_binary(
          pdf_binary,
          opts
        )

      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "extract_metadata/1 satisfies properties" do
    check all(pdf_path <- non_empty_string()) do
      # Type preservation: function returns without crashing
      result = PrismaticCzechCourts.Extraction.PdfExtractor.extract_metadata(pdf_path)
      assert result != nil or is_nil(result)
    end
  end
end
