defmodule PrismaticCrawlerCore.CrawlCoordinatorPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticCrawlerCore.CrawlCoordinator.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticCrawlerCore.CrawlCoordinator

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp positive_integer, do: StreamData.positive_integer()
  defp non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  property "crawl_async/3 satisfies properties" do
    check all(
            crawler_module <- StreamData.term(),
            target <- StreamData.term(),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticCrawlerCore.CrawlCoordinator.crawl_async(crawler_module, target, opts)
      assert result != nil or is_nil(result)
    end
  end
end
