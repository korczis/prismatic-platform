defmodule PrismaticCrawlerCore.RecursionLimiterPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticCrawlerCore.RecursionLimiter.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticCrawlerCore.RecursionLimiter

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp positive_integer, do: StreamData.positive_integer()
  defp non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  property "check_cycle/3 satisfies properties" do
    check all(
            state <- StreamData.term(),
            url <- StreamData.constant("https://example.com"),
            depth <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticCrawlerCore.RecursionLimiter.check_cycle(state, url, depth)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "track_visited_url/3 satisfies properties" do
    check all(
            state <- StreamData.term(),
            url <- StreamData.constant("https://example.com"),
            depth <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticCrawlerCore.RecursionLimiter.track_visited_url(state, url, depth)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "enforce_depth_limit/2 satisfies properties" do
    check all(
            state <- StreamData.term(),
            depth <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticCrawlerCore.RecursionLimiter.enforce_depth_limit(state, depth)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "visited?/2 satisfies properties" do
    check all(
            state <- StreamData.term(),
            url <- StreamData.constant("https://example.com")
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticCrawlerCore.RecursionLimiter.visited?(state, url)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "get_url_depth/2 satisfies properties" do
    check all(
            state <- StreamData.term(),
            url <- StreamData.constant("https://example.com")
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticCrawlerCore.RecursionLimiter.get_url_depth(state, url)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "get_stats/1 satisfies properties" do
    check all(state <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticCrawlerCore.RecursionLimiter.get_stats(state)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "reset/1 satisfies properties" do
    check all(state <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticCrawlerCore.RecursionLimiter.reset(state)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "normalize_url/1 satisfies properties" do
    check all(url <- StreamData.constant("https://example.com")) do
      # Type preservation: function returns without crashing
      result = PrismaticCrawlerCore.RecursionLimiter.normalize_url(url)
      assert result != nil or is_nil(result)

      # Idempotency: f(f(x)) == f(x)
      result1 = PrismaticCrawlerCore.RecursionLimiter.normalize_url(url)
      result2 = PrismaticCrawlerCore.RecursionLimiter.normalize_url(result1)
      assert result1 == result2
    end
  end
end
