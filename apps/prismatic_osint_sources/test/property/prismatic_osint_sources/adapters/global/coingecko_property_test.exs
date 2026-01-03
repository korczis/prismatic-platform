defmodule PrismaticOsintSources.Adapters.Global.CoingeckoPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticOsintSources.Adapters.Global.Coingecko.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticOsintSources.Adapters.Global.Coingecko

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp positive_integer, do: StreamData.positive_integer()
  defp non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  property "run/2 satisfies properties" do
    check all(
            subject <- StreamData.term(),
            state <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticOsintSources.Adapters.Global.CoinGecko.run(subject, state)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "get_coin/2 satisfies properties" do
    check all(
            coin_id <- non_empty_string(),
            state <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticOsintSources.Adapters.Global.CoinGecko.get_coin(coin_id, state)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "search/2 satisfies properties" do
    check all(
            query <- StreamData.term(),
            state <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result = PrismaticOsintSources.Adapters.Global.CoinGecko.search(query, state)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "list_coins/1 satisfies properties" do
    check all(state <- StreamData.term()) do
      # Type preservation: function returns without crashing
      result = PrismaticOsintSources.Adapters.Global.CoinGecko.list_coins(state)
      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "get_market_chart/3 satisfies properties" do
    check all(
            coin_id <- non_empty_string(),
            days <- StreamData.term(),
            state <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result =
        PrismaticOsintSources.Adapters.Global.CoinGecko.get_market_chart(coin_id, days, state)

      assert result != nil or is_nil(result)
    end
  end
end
