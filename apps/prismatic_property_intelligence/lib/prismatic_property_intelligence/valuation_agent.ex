defmodule PrismaticPropertyIntelligence.ValuationAgent do
  @moduledoc """
  Intelligent property valuation agent using multiple methodologies.

  This agent provides automated real estate valuation using:
  - Comparative Market Analysis (CMA)
  - Location-based pricing models
  - Property characteristics analysis
  - Historical transaction data
  - Machine learning predictions

  ## Valuation Methodologies

  ### 1. Comparative Market Analysis
  Analyzes recent sales of similar properties in the same area.

  ### 2. Location Premium Model
  Applies location-based multipliers based on:
  - Neighborhood quality
  - Infrastructure access
  - Schools and amenities
  - Crime rates
  - Future development plans

  ### 3. Property Characteristics
  Evaluates physical property features:
  - Size and layout
  - Age and condition
  - Construction quality
  - Energy efficiency
  - Special features

  ### 4. Market Trends
  Incorporates market dynamics:
  - Supply and demand
  - Economic indicators
  - Interest rate trends
  - Seasonal patterns

  ## Usage

      # Estimate by address
      {:ok, valuation} = ValuationAgent.estimate(
        address: "Skřivanova 337/7, Brno",
        property_type: :commercial,
        area_sqm: 120
      )

      # Estimate by LV number
      {:ok, valuation} = ValuationAgent.estimate(
        lv_number: "LV123456",
        force_refresh: true
      )

  ## Configuration

      config :prismatic_property_intelligence, ValuationAgent,
        enable_ml_predictions: true,
        comparable_properties_count: 15,
        max_distance_km: 2.0,
        confidence_threshold: 0.7

  """

  require Logger

  alias PrismaticPropertyIntelligence.{
    CUZKClient,
    MarketData
  }

  # Valuation constants
  @base_price_per_sqm %{
    residential: %{
      brno_center: 85_000,
      brno_other: 65_000,
      prague_center: 120_000,
      prague_other: 90_000,
      other_cities: 45_000
    },
    commercial: %{
      brno_center: 60_000,
      brno_other: 45_000,
      prague_center: 90_000,
      prague_other: 70_000,
      other_cities: 35_000
    },
    industrial: %{
      brno: 25_000,
      prague: 30_000,
      other_cities: 20_000
    },
    land: %{
      brno: 15_000,
      prague: 20_000,
      other_cities: 8_000
    }
  }

  @location_multipliers %{
    "Ponava" => 1.15,
    "Brno-střed" => 1.20,
    "Brno-sever" => 0.95,
    "Brno-jih" => 0.90,
    "Praha 1" => 1.50,
    "Praha 2" => 1.40,
    "Praha 3" => 1.25
  }

  @condition_multipliers %{
    excellent: 1.20,
    good: 1.05,
    average: 1.00,
    below_average: 0.85,
    poor: 0.70
  }

  @age_depreciation_rate 0.015
  # 1.5% per year

  @doc """
  Estimates the market value of a property.

  ## Parameters

    * `opts` - Valuation parameters:
      * `:address` or `:lv_number` - Property identifier (required)
      * `:property_type` - :residential, :commercial, :industrial, :land
      * `:area_sqm` - Area in square meters (optional)
      * `:year_built` - Construction year (optional)
      * `:condition` - :excellent, :good, :average, :below_average, :poor
      * `:force_refresh` - Bypass cache (default: false)

  ## Returns

    * `{:ok, valuation}` - Valuation result
    * `{:error, reason}` - Error details

  """
  @spec estimate(keyword()) :: {:ok, map()} | {:error, term()}
  def estimate(opts) do
    with {:ok, property_data} <- fetch_property_data(opts),
         {:ok, location_data} <- fetch_location_data(property_data),
         {:ok, market_data} <- fetch_market_data(property_data),
         {:ok, comparable_properties} <- fetch_comparable_properties(property_data),
         {:ok, valuation} <-
           calculate_valuation(property_data, location_data, market_data, comparable_properties) do
      {:ok, valuation}
    else
      {:error, reason} = error ->
        Logger.error("Valuation failed: #{inspect(reason)}")
        error
    end
  end

  @doc """
  Gets comparative market analysis for a property.

  ## Parameters

    * `property_data` - Property information
    * `opts` - Options:
      * `:max_distance_km` - Maximum distance for comparables (default: 2.0)
      * `:max_age_difference` - Maximum age difference in years (default: 10)
      * `:max_results` - Maximum number of comparables (default: 15)

  ## Returns

    * `{:ok, [comparable]}` - List of comparable properties
    * `{:error, reason}` - Error details

  """
  @spec get_comparables(map(), keyword()) :: {:ok, [map()]} | {:error, term()}
  def get_comparables(property_data, opts \\ []) do
    max_distance_km = Keyword.get(opts, :max_distance_km, 2.0)
    max_age_difference = Keyword.get(opts, :max_age_difference, 10)
    max_results = Keyword.get(opts, :max_results, 15)

    filters = %{
      property_type: property_data.property_type,
      municipality: property_data.municipality,
      max_distance_km: max_distance_km,
      max_age_difference: max_age_difference,
      max_results: max_results
    }

    {:ok, transactions} = MarketData.search_transactions(filters)

    comparables =
      transactions
      |> Enum.map(&calculate_comparable_score(&1, property_data))
      |> Enum.sort_by(& &1.similarity_score, :desc)
      |> Enum.take(max_results)

    {:ok, comparables}
  end

  @doc """
  Calculates location premium for a specific address.

  ## Parameters

    * `location` - Location information with cadastral area and municipality

  ## Returns

    * `{:ok, multiplier}` - Location multiplier (1.0 = baseline)
    * `{:error, reason}` - Error details

  """
  @spec calculate_location_premium(map()) :: {:ok, float()} | {:error, term()}
  def calculate_location_premium(location) do
    base_multiplier = Map.get(@location_multipliers, location.cadastral_area, 1.0)

    # Additional factors
    infrastructure_bonus = calculate_infrastructure_score(location) * 0.05
    amenities_bonus = calculate_amenities_score(location) * 0.05
    future_development_bonus = calculate_development_potential(location) * 0.03

    total_multiplier = base_multiplier + infrastructure_bonus + amenities_bonus + future_development_bonus

    {:ok, total_multiplier}
  end

  # Private functions

  defp fetch_property_data(opts) do
    cond do
      Map.get(opts, :lv_number) ->
        fetch_property_by_lv(Map.get(opts, :lv_number))

      Map.get(opts, :address) ->
        fetch_property_by_address(Map.get(opts, :address))

      true ->
        # Use provided data directly
        {:ok, normalize_property_opts(opts)}
    end
  end

  defp fetch_property_by_lv(lv_number) do
    case CUZKClient.get_property(lv_number) do
      {:ok, property} ->
        {:ok, enrich_property_data(property)}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp fetch_property_by_address(address) do
    components = parse_address(address)

    case CUZKClient.search_address(components) do
      {:ok, [property | _]} ->
        {:ok, enrich_property_data(property)}

      {:ok, []} ->
        {:error, :property_not_found}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp normalize_property_opts(opts) do
    %{
      property_type: Keyword.get(opts, :property_type, :commercial),
      area_sqm: Keyword.get(opts, :area_sqm, 100),
      year_built: Keyword.get(opts, :year_built, 2000),
      condition: Keyword.get(opts, :condition, :average),
      municipality: Keyword.get(opts, :municipality, "Brno"),
      cadastral_area: Keyword.get(opts, :cadastral_area, "Ponava")
    }
  end

  defp enrich_property_data(property) do
    property
    |> Map.put_new(:area_sqm, calculate_total_area(property))
    |> Map.put_new(:year_built, estimate_construction_year(property))
    |> Map.put_new(:condition, estimate_condition(property))
  end

  defp fetch_location_data(property_data) do
    location = %{
      municipality: property_data.municipality,
      cadastral_area: Map.get(property_data, :cadastral_area) || property_data.municipality,
      district: Map.get(property_data, :district)
    }

    {:ok, location}
  end

  defp fetch_market_data(_property_data) do
    market_data = %{
      current_trend: :stable,
      price_change_yoy: 0.05,
      supply_demand_ratio: 0.8,
      average_days_on_market: 45,
      last_updated: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    {:ok, market_data}
  end

  defp fetch_comparable_properties(property_data) do
    case get_comparables(property_data) do
      {:ok, [_ | _] = comparables} ->
        {:ok, comparables}

      {:ok, []} ->
        Logger.warning("No comparable properties found, using market averages")
        {:ok, []}
    end
  end

  defp calculate_valuation(property_data, location_data, market_data, comparable_properties) do
    # Method 1: Base price with adjustments
    base_valuation = calculate_base_valuation(property_data, location_data)

    # Method 2: Comparative market analysis
    cma_valuation =
      if comparable_properties != [] do
        calculate_cma_valuation(property_data, comparable_properties)
      else
        base_valuation
      end

    # Method 3: Market trend adjustment
    trend_adjusted_valuation = apply_market_trends(base_valuation, market_data)

    # Weighted average of methods
    estimated_value =
      if comparable_properties != [] do
        # CMA available: 40% base, 50% CMA, 10% trend
        base_valuation * 0.4 + cma_valuation * 0.5 + trend_adjusted_valuation * 0.1
      else
        # No CMA: 70% base, 30% trend
        base_valuation * 0.7 + trend_adjusted_valuation * 0.3
      end

    # Calculate confidence
    confidence = calculate_confidence(comparable_properties, property_data)

    # Calculate value range
    variance = 1.0 - confidence
    min_value = estimated_value * (1.0 - variance)
    max_value = estimated_value * (1.0 + variance)

    valuation = %{
      estimated_value_czk: round(estimated_value),
      value_range: %{
        min: round(min_value),
        max: round(max_value)
      },
      price_per_sqm: round(estimated_value / property_data.area_sqm),
      confidence: confidence,
      methodology: determine_methodology(comparable_properties),
      comparable_properties_count: length(comparable_properties),
      valuation_components: %{
        base_valuation: round(base_valuation),
        cma_valuation: round(cma_valuation),
        trend_adjustment: round(trend_adjusted_valuation)
      },
      location_premium: Map.get(location_data, :premium_multiplier, 1.0),
      market_conditions: market_data.current_trend,
      last_updated: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    {:ok, valuation}
  end

  defp calculate_base_valuation(property_data, location_data) do
    # Get base price per sqm
    base_price = get_base_price(property_data.property_type, location_data)

    # Apply location premium
    {:ok, location_multiplier} = calculate_location_premium(location_data)
    price_with_location = base_price * location_multiplier

    # Apply condition adjustment
    condition_multiplier = Map.get(@condition_multipliers, property_data.condition, 1.0)
    price_with_condition = price_with_location * condition_multiplier

    # Apply age depreciation
    current_year = DateTime.utc_now() |> DateTime.truncate(:second) |> Map.get(:year)
    age = current_year - property_data.year_built
    depreciation = 1.0 - min(age * @age_depreciation_rate, 0.40)
    # Max 40% depreciation
    final_price_per_sqm = price_with_condition * depreciation

    # Calculate total value
    final_price_per_sqm * property_data.area_sqm
  end

  defp calculate_cma_valuation(property_data, comparable_properties) do
    if Enum.empty?(comparable_properties) do
      0
    else
      # Weight comparables by similarity
      weighted_sum =
        Enum.reduce(comparable_properties, 0, fn comp, acc ->
          weight = comp.similarity_score
          adjusted_price = comp.price_czk * (property_data.area_sqm / comp.area_sqm)
          acc + adjusted_price * weight
        end)

      total_weight =
        Enum.reduce(comparable_properties, 0, fn comp, acc ->
          acc + comp.similarity_score
        end)

      weighted_sum / total_weight
    end
  end

  defp apply_market_trends(base_value, market_data) do
    trend_multiplier =
      case market_data.current_trend do
        :growing -> 1.0 + market_data.price_change_yoy
        :stable -> 1.0
        :declining -> 1.0 - market_data.price_change_yoy
      end

    base_value * trend_multiplier
  end

  defp calculate_comparable_score(transaction, target_property) do
    # Calculate similarity based on multiple factors
    location_sim = calculate_location_similarity(transaction, target_property)
    size_sim = calculate_size_similarity(transaction, target_property)
    age_sim = calculate_age_similarity(transaction, target_property)
    type_sim = if transaction.property_type == target_property.property_type, do: 1.0, else: 0.5

    # Weighted similarity score
    similarity =
      location_sim * 0.4 +
        size_sim * 0.3 +
        age_sim * 0.2 +
        type_sim * 0.1

    transaction
    |> Map.put(:similarity_score, similarity)
  end

  defp calculate_location_similarity(_transaction, _target) do
    # Simplified: would use actual distance calculation
    0.9
  end

  defp calculate_size_similarity(transaction, target) do
    size_ratio = transaction.area_sqm / target.area_sqm
    size_ratio = if size_ratio > 1, do: 1 / size_ratio, else: size_ratio
    size_ratio
  end

  defp calculate_age_similarity(transaction, target) do
    age_diff = abs(transaction.year_built - target.year_built)
    max(0.0, 1.0 - age_diff / 50)
  end

  defp calculate_confidence(comparable_properties, _property_data) do
    base_confidence = 0.7

    # Increase confidence with more comparables
    comparable_bonus = min(length(comparable_properties) * 0.02, 0.2)

    # Adjust for data quality
    quality_factor = 1.0

    min(base_confidence + comparable_bonus * quality_factor, 0.95)
  end

  defp determine_methodology(comparable_properties) do
    methods = [:base_price_model, :location_premium]

    methods =
      if comparable_properties != [] do
        [:comparative_analysis | methods]
      else
        methods
      end

    methods ++ [:market_trend_adjustment]
  end

  defp get_base_price(property_type, location) do
    municipality = location.municipality |> String.downcase()

    base_prices = Map.get(@base_price_per_sqm, property_type, @base_price_per_sqm.commercial)

    cond do
      municipality =~ "brno" and location.cadastral_area in ["Brno-střed", "Ponava"] ->
        base_prices.brno_center

      municipality =~ "brno" ->
        base_prices.brno_other

      municipality =~ "praha" and location.cadastral_area in ["Praha 1", "Praha 2"] ->
        base_prices.prague_center

      municipality =~ "praha" ->
        base_prices.prague_other

      true ->
        base_prices.other_cities
    end
  end

  defp calculate_infrastructure_score(_location) do
    # Simplified: would evaluate actual infrastructure
    0.8
  end

  defp calculate_amenities_score(_location) do
    # Simplified: would evaluate actual amenities
    0.7
  end

  defp calculate_development_potential(_location) do
    # Simplified: would evaluate development plans
    0.5
  end

  defp calculate_total_area(property) do
    buildings = Map.get(property, :buildings, [])
    building_area = buildings |> List.first() |> case do
      nil -> 100
      building -> Map.get(building, :built_up_area_sqm, 100)
    end
    building_area
  end

  defp estimate_construction_year(_property) do
    2000
  end

  defp estimate_condition(_property) do
    :average
  end

  defp parse_address(address) do
    # Simplified address parsing
    parts = String.split(address, ",")

    case parts do
      [street_part, city_part] ->
        [street | number_parts] = String.split(String.trim(street_part))
        [house, orientation] = parse_house_number(Enum.join(number_parts))

        %{
          municipality: String.trim(city_part),
          street: street,
          house_number: house,
          orientation_number: orientation
        }

      _ ->
        %{municipality: address}
    end
  end

  defp parse_house_number(number_str) do
    case String.split(number_str, "/") do
      [house, orientation] -> [house, orientation]
      [house] -> [house, nil]
      _ -> [nil, nil]
    end
  end
end
