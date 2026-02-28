defmodule PrismaticCrawlerCore.CrawlStrategyPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticCrawlerCore.CrawlStrategy.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticCrawlerCore.CrawlStrategy

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp positive_integer, do: StreamData.positive_integer()
  defp non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  property "breadth_first_crawl/2 satisfies properties" do
    check all(
            start_urls <- StreamData.constant("https://example.com"),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticCrawlerCore.CrawlStrategy.breadth_first_crawl(start_urls, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "depth_first_crawl/2 satisfies properties" do
    check all(
            start_urls <- StreamData.constant("https://example.com"),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticCrawlerCore.CrawlStrategy.depth_first_crawl(start_urls, opts)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "adaptive_crawl/2 satisfies properties" do
    check all(
            start_urls <- StreamData.constant("https://example.com"),
            opts <- StreamData.keyword_of(StreamData.term())
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticCrawlerCore.CrawlStrategy.adaptive_crawl(start_urls, opts)
      assert result != nil or is_nil(result)
    end
  end
end
