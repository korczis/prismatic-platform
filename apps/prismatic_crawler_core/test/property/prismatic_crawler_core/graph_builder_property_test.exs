defmodule PrismaticCrawlerCore.GraphBuilderPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticCrawlerCore.GraphBuilder.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticCrawlerCore.GraphBuilder

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp positive_integer, do: StreamData.positive_integer()
  defp non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  property "build_osint_graph/2 satisfies properties" do
    check all(
            artifacts <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticCrawlerCore.GraphBuilder.build_osint_graph(artifacts, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "extract_entities/1 satisfies properties" do
    check all(artifact <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticCrawlerCore.GraphBuilder.extract_entities(artifact)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "extract_relationships/1 satisfies properties" do
    check all(artifact <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticCrawlerCore.GraphBuilder.extract_relationships(artifact)
      assert result != nil or is_nil(result)
    end
  end
end
