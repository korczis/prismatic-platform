defmodule PrismaticPropertyIntelligence do
  @moduledoc """
  Czech Property Intelligence System for automated real estate data collection and analysis.

  This module provides comprehensive property intelligence capabilities including:
  - Cadastral registry data extraction
  - Property ownership verification
  - Real estate valuation and market analysis
  - Title deed and encumbrance verification
  - Historical transaction tracking

  ## Architecture

  The system consists of four main layers:

  1. **Client Layer** - HTTP clients for Czech government registries
     - ČÚZK Cadastral Client (nahlizenidokn.cuzk.cz)
     - Justice.cz Property Records
     - Municipal registries

  2. **Crawler Layer** - Automated data collection engines
     - Property Crawler for systematic data gathering
     - Title Deed Crawler for ownership verification
     - Transaction History Crawler

  3. **Agent Layer** - Intelligent data processing and analysis
     - Property Valuation Agent
     - Ownership Verification Agent
     - Risk Assessment Agent

  4. **Storage Layer** - Data persistence and caching
     - PostgreSQL for structured property data
     - Redis for caching and rate limiting
     - Meilisearch for property search

  ## Usage

      # Initialize property search
      {:ok, properties} = PrismaticPropertyIntelligence.search_by_owner(
        name: "Tomáš Rašovský",
        birth_date: ~D[1969-11-15]
      )

      # Get property details
      {:ok, details} = PrismaticPropertyIntelligence.get_property_details(
        list_of_ownership_number: "LV12345"
      )

      # Estimate property value
      {:ok, valuation} = PrismaticPropertyIntelligence.estimate_value(
        address: "Skřivanova 337/7, Brno",
        property_type: :commercial
      )

  ## Configuration

      config :prismatic_property_intelligence,
        cuzk_base_url: "https://nahlizenidokn.cuzk.cz",
        rate_limit_per_minute: 30,
        cache_ttl_hours: 24,
        enable_automatic_valuation: true

  """

  alias PrismaticPropertyIntelligence.{
    CUZKClient,
    PropertyCrawler,
    Storage,
    ValuationAgent
  }

  require Logger

  @doc """
  Searches for all properties owned by a person.

  ## Parameters

    * `opts` - Search options:
      * `:name` - Full name of the owner (required)
      * `:birth_date` - Date of birth as `Date` struct (optional but recommended)
      * `:include_history` - Include historical ownership (default: false)
      * `:include_encumbrances` - Include liens and encumbrances (default: true)

  ## Returns

    * `{:ok, [property]}` - List of properties found
    * `{:error, reason}` - Error details

  ## Examples

      iex> PrismaticPropertyIntelligence.search_by_owner(
      ...>   name: "Tomáš Rašovský",
      ...>   birth_date: ~D[1969-11-15]
      ...> )
      {:ok, [
        %{
          list_of_ownership: "LV12345",
          cadastral_area: "Ponava",
          address: "Skřivanova 337/7",
          property_type: :commercial,
          ownership_share: "1/1"
        }
      ]}

  """
  @spec search_by_owner(keyword()) :: {:ok, [map()]} | {:error, term()}
  def search_by_owner(opts) do
    with {:ok, _} <- validate_search_params(opts),
         {:ok, properties} <- CUZKClient.search_owner(opts),
         {:ok, enriched} <- enrich_properties(properties, opts) do
      {:ok, enriched}
    end
  end

  @doc """
  Retrieves complete details for a property by List of Ownership number.

  ## Parameters

    * `lv_number` - List of Ownership (LV) number as string

  ## Returns

    * `{:ok, property_details}` - Complete property information
    * `{:error, reason}` - Error details

  ## Examples

      iex> PrismaticPropertyIntelligence.get_property_details("LV12345")
      {:ok, %{
        list_of_ownership: "LV12345",
        cadastral_area: "Ponava",
        municipality: "Brno",
        parcels: [
          %{number: "123/45", area_sqm: 500, type: :built_up_area}
        ],
        buildings: [
          %{number: "337", address: "Skřivanova 337/7", built_up_area_sqm: 250}
        ],
        owners: [
          %{name: "Mgr. Tomáš Rašovský", share: "1/1", birth_date: ~D[1969-11-15]}
        ],
        encumbrances: [],
        easements: [],
        restrictions: []
      }}

  """
  @spec get_property_details(String.t()) :: {:ok, map()} | {:error, term()}
  def get_property_details(lv_number) when is_binary(lv_number) do
    with {:ok, cached} <- check_cache(lv_number),
         property <- cached || fetch_and_cache_property(lv_number) do
      {:ok, property}
    end
  end

  @doc """
  Searches properties by address.

  ## Parameters

    * `opts` - Address components:
      * `:municipality` - City/town name (required)
      * `:cadastral_area` - Cadastral area name (optional)
      * `:street` - Street name (optional)
      * `:house_number` - House number (optional)
      * `:orientation_number` - Orientation number (optional)

  ## Returns

    * `{:ok, [property]}` - List of matching properties
    * `{:error, reason}` - Error details

  ## Examples

      iex> PrismaticPropertyIntelligence.search_by_address(
      ...>   municipality: "Brno",
      ...>   cadastral_area: "Ponava",
      ...>   street: "Skřivanova",
      ...>   house_number: "337",
      ...>   orientation_number: "7"
      ...> )
      {:ok, [%{list_of_ownership: "LV12345", ...}]}

  """
  @spec search_by_address(keyword()) :: {:ok, [map()]} | {:error, term()}
  def search_by_address(opts) do
    CUZKClient.search_address(opts)
  end

  @doc """
  Estimates the market value of a property.

  Uses multiple valuation methods:
  - Comparative market analysis
  - Location-based pricing
  - Property characteristics analysis
  - Historical transaction data

  ## Parameters

    * `opts` - Valuation parameters:
      * `:address` or `:lv_number` - Property identifier (required)
      * `:property_type` - :residential, :commercial, :industrial, :land
      * `:area_sqm` - Area in square meters (optional)
      * `:year_built` - Construction year (optional)
      * `:condition` - :excellent, :good, :average, :poor (optional)

  ## Returns

    * `{:ok, valuation}` - Valuation result with range and confidence
    * `{:error, reason}` - Error details

  ## Examples

      iex> PrismaticPropertyIntelligence.estimate_value(
      ...>   address: "Skřivanova 337/7, Brno",
      ...>   property_type: :commercial,
      ...>   area_sqm: 120
      ...> )
      {:ok, %{
        estimated_value_czk: 7_200_000,
        value_range: %{min: 6_000_000, max: 8_400_000},
        price_per_sqm: 60_000,
        confidence: 0.85,
        methodology: [:comparative_analysis, :location_premium],
        comparable_properties: 15,
        last_updated: ~U[2025-01-15 10:30:00Z]
      }}

  """
  @spec estimate_value(keyword()) :: {:ok, map()} | {:error, term()}
  def estimate_value(opts) do
    ValuationAgent.estimate(opts)
  end

  @doc """
  Crawls and updates property data for a given owner or address.

  This is an asynchronous operation that:
  1. Fetches latest data from cadastral registry
  2. Enriches with market data
  3. Performs valuation analysis
  4. Stores results in database

  ## Parameters

    * `target` - Either `{:owner, name, birth_date}` or `{:address, components}`
    * `opts` - Crawler options:
      * `:force_refresh` - Bypass cache (default: false)
      * `:deep_crawl` - Include related properties (default: false)
      * `:async` - Run asynchronously (default: true)

  ## Returns

    * `{:ok, job_id}` - Job ID for async operations
    * `{:ok, result}` - Immediate result for sync operations
    * `{:error, reason}` - Error details

  ## Examples

      iex> PrismaticPropertyIntelligence.crawl_and_update(
      ...>   {:owner, "Tomáš Rašovský", ~D[1969-11-15]},
      ...>   force_refresh: true
      ...> )
      {:ok, "job-uuid-1234"}

  """
  @spec crawl_and_update(tuple(), keyword()) :: {:ok, String.t() | map()} | {:error, term()}
  def crawl_and_update(target, opts \\ []) do
    PropertyCrawler.crawl(target, opts)
  end

  @doc """
  Retrieves property ownership history.

  ## Parameters

    * `lv_number` - List of Ownership number
    * `opts` - Options:
      * `:from_date` - Start date for history (optional)
      * `:to_date` - End date for history (optional)

  ## Returns

    * `{:ok, [history_entry]}` - List of ownership changes
    * `{:error, reason}` - Error details

  """
  @spec get_ownership_history(String.t(), keyword()) :: {:ok, [map()]} | {:error, term()}
  def get_ownership_history(lv_number, opts \\ []) do
    CUZKClient.get_history(lv_number, opts)
  end

  @doc """
  Verifies property ownership for a given person.

  ## Parameters

    * `person` - Person details (name and birth date)
    * `lv_number` - List of Ownership number to verify

  ## Returns

    * `{:ok, verification_result}` - Ownership verification details
    * `{:error, reason}` - Error details

  ## Examples

      iex> PrismaticPropertyIntelligence.verify_ownership(
      ...>   %{name: "Tomáš Rašovský", birth_date: ~D[1969-11-15]},
      ...>   "LV12345"
      ...> )
      {:ok, %{
        is_owner: true,
        ownership_share: "1/1",
        ownership_type: :sole_owner,
        registration_date: ~D[2021-05-15],
        verified_at: ~U[2025-01-15 10:30:00Z]
      }}

  """
  @spec verify_ownership(map(), String.t()) :: {:ok, map()} | {:error, term()}
  def verify_ownership(person, lv_number) do
    with {:ok, property} <- get_property_details(lv_number),
         {:ok, result} <- check_ownership(property, person) do
      {:ok, result}
    end
  end

  # Private functions

  defp validate_search_params(opts) do
    cond do
      is_nil(Map.get(opts, :name)) ->
        {:error, :name_required}

      String.length(Map.get(opts, :name)) < 3 ->
        {:error, :name_too_short}

      true ->
        {:ok, :valid}
    end
  end

  defp enrich_properties(properties, opts) do
    include_valuation = Keyword.get(opts, :include_valuation, false)

    enriched =
      Enum.map(properties, fn property ->
        enriched = property

        enriched =
          if include_valuation do
            case estimate_value(lv_number: property.list_of_ownership) do
              {:ok, valuation} -> Map.put(enriched, :valuation, valuation)
              _ -> enriched
            end
          else
            enriched
          end

        enriched
      end)

    {:ok, enriched}
  end

  defp check_cache(lv_number) do
    case Storage.get({:property, lv_number}) do
      {:ok, nil} -> {:ok, nil}
      {:ok, cached} -> {:ok, cached}
      {:error, _} -> {:ok, nil}
    end
  end

  defp fetch_and_cache_property(lv_number) do
    with {:ok, property} <- CUZKClient.get_property(lv_number),
         :ok <- Storage.put({:property, lv_number}, property, ttl: :timer.hours(24)) do
      property
    else
      {:error, reason} ->
        Logger.error("Failed to fetch property #{lv_number}: #{inspect(reason)}")
        {:error, reason}
    end
  end

  defp check_ownership(property, person) do
    owner_match =
      Enum.find(property.owners, fn owner ->
        names_match?(owner.name, person.name) and
          (is_nil(person.birth_date) or owner.birth_date == person.birth_date)
      end)

    if owner_match do
      {:ok,
       %{
         is_owner: true,
         ownership_share: owner_match.share,
         ownership_type: determine_ownership_type(owner_match.share),
         registration_date: owner_match.registration_date,
         verified_at: DateTime.utc_now() |> DateTime.truncate(:second)
       }}
    else
      {:ok,
       %{
         is_owner: false,
         verified_at: DateTime.utc_now() |> DateTime.truncate(:second)
       }}
    end
  end

  defp names_match?(name1, name2) do
    normalize_name(name1) == normalize_name(name2)
  end

  defp normalize_name(name) do
    name
    |> String.downcase()
    |> String.replace(~r/\s+/, " ")
    |> String.trim()
  end

  defp determine_ownership_type("1/1"), do: :sole_owner
  defp determine_ownership_type(_), do: :co_owner
end
