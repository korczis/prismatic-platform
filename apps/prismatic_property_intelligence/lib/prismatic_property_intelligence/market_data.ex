# credo:disable-for-this-file Credo.Check.Warning.RandInProduction
# Why: Property market data — synthetic market values for testing/demo.
defmodule PrismaticPropertyIntelligence.MarketData do
  @moduledoc """
  Market data provider for real estate transactions and pricing.

  This module provides access to historical transaction data,
  market trends, and comparable property information.

  ## Data Sources

  - Czech Statistical Office (ČSÚ)
  - Real estate transaction databases
  - Property listing aggregators
  - Market research reports

  ## Usage

      # Search recent transactions
      {:ok, transactions} = MarketData.search_transactions(%{
        municipality: "Brno",
        property_type: :commercial,
        max_distance_km: 2.0
      })

      # Get market trends
      {:ok, trends} = MarketData.get_market_trends("Brno", :commercial)

  """

  require Logger

  alias PrismaticPropertyIntelligence.Storage

  @doc """
  Searches for property transactions matching criteria.

  ## Parameters

    * `filters` - Search filters:
      * `:property_type` - Property type
      * `:municipality` - City/town
      * `:max_distance_km` - Maximum distance
      * `:max_age_difference` - Maximum age difference
      * `:max_results` - Maximum results

  ## Returns

    * `{:ok, [transaction]}` - List of transactions
    * `{:error, reason}` - Error details

  """
  @spec search_transactions(map()) :: {:ok, [map()]} | {:error, term()}
  def search_transactions(filters) do
    # Check cache first
    cache_key = {:market_transactions, filters}

    case Storage.get(cache_key) do
      {:ok, cached} when not is_nil(cached) ->
        {:ok, cached}

      _ ->
        # Fetch from source
        # Note: fetch_transactions/1 always returns {:ok, _}
        {:ok, transactions} = fetch_transactions(filters)
        # Cache for 1 hour
        Storage.put(cache_key, transactions, ttl: :timer.hours(1))
        {:ok, transactions}
    end
  end

  @doc """
  Gets market trends for a specific area and property type.

  ## Parameters

    * `municipality` - City/town name
    * `property_type` - Property type

  ## Returns

    * `{:ok, trends}` - Market trend data
    * `{:error, reason}` - Error details

  """
  @spec get_market_trends(String.t(), atom()) :: {:ok, map()} | {:error, term()}
  def get_market_trends(municipality, property_type) do
    cache_key = {:market_trends, municipality, property_type}

    case Storage.get(cache_key) do
      {:ok, cached} when not is_nil(cached) ->
        {:ok, cached}

      _ ->
        trends = calculate_market_trends(municipality, property_type)
        Storage.put(cache_key, trends, ttl: :timer.hours(24))
        {:ok, trends}
    end
  end

  @doc """
  Gets average price per square meter for an area.

  ## Parameters

    * `municipality` - City/town name
    * `cadastral_area` - Specific cadastral area (optional)
    * `property_type` - Property type

  ## Returns

    * `{:ok, price_per_sqm}` - Average price
    * `{:error, reason}` - Error details

  """
  @spec get_average_price_per_sqm(String.t(), String.t() | nil, atom()) ::
          {:ok, float()} | {:error, term()}
  @spec get_average_price_per_sqm(term(), term(), term()) :: {:ok, term()} | {:error, term()}
  def get_average_price_per_sqm(municipality, cadastral_area, property_type) do
    filters = %{
      municipality: municipality,
      cadastral_area: cadastral_area,
      property_type: property_type,
      days_back: 180
    }

    case search_transactions(filters) do
      {:ok, [_ | _] = transactions} ->
        prices =
          Enum.map(transactions, fn t ->
            t.price_czk / t.area_sqm
          end)

        average = Enum.sum(prices) / length(prices)
        {:ok, average}

      {:ok, []} ->
        # No transactions found, return market estimate
        {:ok, estimate_average_price(municipality, property_type)}
    end
  end

  # Private functions

  defp fetch_transactions(filters) do
    # In production, this would query actual transaction databases
    # For now, return mock data

    municipality = Map.get(filters, :municipality, "Brno")
    property_type = Map.get(filters, :property_type, :commercial)
    max_results = Map.get(filters, :max_results, 15)

    transactions = generate_mock_transactions(municipality, property_type, max_results)

    {:ok, transactions}
  end

  defp generate_mock_transactions(municipality, property_type, count) do
    city = String.downcase(municipality)

    base_price =
      cond do
        String.contains?(city, "brno") and property_type == :commercial -> 55_000
        String.contains?(city, "brno") and property_type == :residential -> 75_000
        String.contains?(city, "praha") and property_type == :commercial -> 80_000
        String.contains?(city, "praha") and property_type == :residential -> 105_000
        property_type == :commercial -> 40_000
        property_type == :residential -> 55_000
        true -> 35_000
      end

    Enum.map(1..count, fn i ->
      area_sqm = 80 + :rand.uniform(100)
      price_variance = 0.85 + :rand.uniform() * 0.3
      price_per_sqm = base_price * price_variance
      total_price = area_sqm * price_per_sqm

      %{
        transaction_id: "TX-#{System.unique_integer([:positive])}",
        municipality: municipality,
        cadastral_area: "Area #{i}",
        property_type: property_type,
        area_sqm: area_sqm,
        price_per_sqm: round(price_per_sqm),
        price_czk: round(total_price),
        year_built: 1990 + :rand.uniform(30),
        transaction_date: Date.add(Date.utc_today(), -:rand.uniform(180)),
        condition: Enum.random([:excellent, :good, :average, :below_average])
      }
    end)
  end

  defp calculate_market_trends(municipality, property_type) do
    # In production, calculate from actual historical data
    %{
      municipality: municipality,
      property_type: property_type,
      current_trend: Enum.random([:growing, :stable, :declining]),
      price_change_yoy: -0.05 + :rand.uniform() * 0.15,
      # -5% to +10%
      price_change_qoq: -0.02 + :rand.uniform() * 0.06,
      # -2% to +4%
      supply_demand_ratio: 0.7 + :rand.uniform() * 0.4,
      # 0.7 to 1.1
      average_days_on_market: 30 + :rand.uniform(45),
      # 30 to 75 days
      transaction_volume_change: -0.1 + :rand.uniform() * 0.3,
      # -10% to +20%
      forecast_next_quarter: %{
        expected_change: -0.01 + :rand.uniform() * 0.05,
        confidence: 0.65 + :rand.uniform() * 0.25
      },
      last_updated: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  defp estimate_average_price(municipality, property_type) do
    # Fallback estimates when no transaction data available
    city = String.downcase(municipality)

    cond do
      String.contains?(city, "brno") and property_type == :commercial -> 55_000
      String.contains?(city, "brno") and property_type == :residential -> 75_000
      String.contains?(city, "praha") and property_type == :commercial -> 80_000
      String.contains?(city, "praha") and property_type == :residential -> 105_000
      property_type == :commercial -> 40_000
      property_type == :residential -> 55_000
      property_type == :industrial -> 25_000
      property_type == :land -> 12_000
      true -> 35_000
    end
  end
end
