defmodule Prismatic.ReferenceData.CountryInfo do
  @moduledoc """
  Country information lookup module.

  Provides access to comprehensive country metadata including ISO codes,
  capitals, population, languages, currencies, and more.

  Data is cached in ETS for fast lookups after initial load.

  ## Examples

  Illustrative rather than `iex>` doctests: the shapes elide fields with `...`,
  which is not valid Elixir, and the lookups need the ETS cache populated. As
  `iex>` blocks they could not compile, and that failure took the whole
  `Prismatic.ReferenceData.CountryInfo` test module down with it.

      CountryInfo.get_country("CZ")
      #=> {:ok, %{iso2: "CZ", iso3: "CZE", name: "Czech Republic",
      #=>         capital: "Prague", continent: "EU", population: 10_516_707,
      #=>         languages: ["cs"], currencies: ["CZK"]}}

      CountryInfo.search_by_continent("EU")
      #=> {:ok, [%{iso2: "CZ", name: "Czech Republic"}, ...]}
  """

  alias Prismatic.ReferenceData.Cache
  require Logger

  @type country_code :: String.t()
  @type country_info :: %{
          iso2: String.t(),
          iso3: String.t(),
          numeric: String.t(),
          fips: String.t(),
          name: String.t(),
          capital: String.t(),
          area_sq_km: float() | nil,
          population: integer() | nil,
          continent: String.t(),
          languages: [String.t()],
          currencies: [String.t()],
          geoname_id: integer() | nil
        }

  @doc """
  Get country information by ISO2, ISO3, or country name.

  Performs case-insensitive lookup and normalizes country codes to uppercase.

  ## Examples

  Illustrative rather than `iex>` doctests: the shapes elide fields with `...`,
  which is not valid Elixir, and the lookups need the ETS cache populated. As
  `iex>` blocks they could not compile, and that failure took the whole
  `Prismatic.ReferenceData.CountryInfo` test module down with it.

      get_country("CZ")
      #=> {:ok, %{iso2: "CZ", name: "Czech Republic", ...}}

      get_country("CZE")
      #=> {:ok, %{iso2: "CZ", iso3: "CZE", name: "Czech Republic", ...}}

      get_country("czech republic")
      #=> {:ok, %{iso2: "CZ", name: "Czech Republic", ...}}
  """
  @spec get_country(String.t()) :: {:ok, country_info()} | {:error, :not_found}
  def get_country(identifier) when is_binary(identifier) do
    normalized = String.upcase(String.trim(identifier))

    case Cache.get(:country_info, normalized) do
      {:ok, info} ->
        {:ok, info}

      :miss ->
        # Try searching by name (case-insensitive)
        search_by_name(identifier)
    end
  end

  @doc """
  Get all countries.

  Returns a list of all country information maps.
  """
  @spec all_countries() :: {:ok, [country_info()]}
  def all_countries do
    case Cache.get(:country_info, :__all_countries__) do
      {:ok, countries} -> {:ok, countries}
      :miss -> {:error, :not_loaded}
    end
  end

  @doc """
  Search countries by continent code.

  ## Continent Codes

  - `"AF"` - Africa
  - `"AS"` - Asia
  - `"EU"` - Europe
  - `"NA"` - North America
  - `"OC"` - Oceania
  - `"SA"` - South America
  - `"AN"` - Antarctica

  ## Examples

  Illustrative rather than `iex>` doctests: the shapes elide fields with `...`,
  which is not valid Elixir, and the lookups need the ETS cache populated. As
  `iex>` blocks they could not compile, and that failure took the whole
  `Prismatic.ReferenceData.CountryInfo` test module down with it.

      search_by_continent("EU")
      #=> {:ok, [%{iso2: "CZ", name: "Czech Republic"}, ...]}
  """
  @spec search_by_continent(String.t()) :: {:ok, [country_info()]}
  def search_by_continent(continent_code) do
    case all_countries() do
      {:ok, countries} ->
        filtered =
          countries
          |> Enum.filter(fn country ->
            String.upcase(country.continent) == String.upcase(continent_code)
          end)

        {:ok, filtered}

      error ->
        error
    end
  end

  @doc """
  Search countries by language code.

  ## Examples

  Illustrative rather than `iex>` doctests: the shapes elide fields with `...`,
  which is not valid Elixir, and the lookups need the ETS cache populated. As
  `iex>` blocks they could not compile, and that failure took the whole
  `Prismatic.ReferenceData.CountryInfo` test module down with it.

      search_by_language("cs")
      #=> {:ok, [%{iso2: "CZ", name: "Czech Republic"}]}

      search_by_language("en")
      #=> {:ok, [%{iso2: "US", name: "United States"},
      #=>        %{iso2: "GB", name: "United Kingdom"}, ...]}
  """
  @spec search_by_language(String.t()) :: {:ok, [country_info()]}
  def search_by_language(language_code) do
    case all_countries() do
      {:ok, countries} ->
        filtered =
          countries
          |> Enum.filter(fn country ->
            Enum.any?(country.languages, fn lang ->
              String.starts_with?(lang, language_code)
            end)
          end)

        {:ok, filtered}

      error ->
        error
    end
  end

  @doc """
  Get country by capital city name.

  ## Examples

  Illustrative rather than `iex>` doctests: the shapes elide fields with `...`,
  which is not valid Elixir, and the lookups need the ETS cache populated. As
  `iex>` blocks they could not compile, and that failure took the whole
  `Prismatic.ReferenceData.CountryInfo` test module down with it.

      get_by_capital("Prague")
      #=> {:ok, %{iso2: "CZ", name: "Czech Republic", capital: "Prague"}}
  """
  @spec get_by_capital(String.t()) :: {:ok, country_info()} | {:error, :not_found}
  def get_by_capital(capital_name) do
    case all_countries() do
      {:ok, countries} ->
        normalized_capital = String.downcase(capital_name)

        case Enum.find(countries, fn country ->
               String.downcase(country.capital || "") == normalized_capital
             end) do
          nil -> {:error, :not_found}
          country -> {:ok, country}
        end

      error ->
        error
    end
  end

  @doc """
  Load country data into cache from reference data files.

  This is typically called at application startup by the loader.
  """
  @spec load_data([country_info()]) :: :ok
  def load_data(countries) when is_list(countries) do
    Logger.info("Loading #{length(countries)} countries into cache")

    # Cache by ISO2
    Enum.each(countries, fn country ->
      Cache.put(:country_info, country.iso2, country, ttl: :infinity)
    end)

    # Cache by ISO3
    Enum.each(countries, fn country ->
      Cache.put(:country_info, country.iso3, country, ttl: :infinity)
    end)

    # Cache by name (lowercase for search)
    Enum.each(countries, fn country ->
      name_key = String.downcase(country.name)
      Cache.put(:country_info, name_key, country, ttl: :infinity)
    end)

    # Cache all countries list
    Cache.put(:country_info, :__all_countries__, countries, ttl: :infinity)

    Logger.info("Country data loaded successfully")
    :ok
  end

  # Private Functions

  defp search_by_name(name) do
    normalized_name = String.downcase(name)

    case Cache.get(:country_info, normalized_name) do
      {:ok, info} -> {:ok, info}
      :miss -> {:error, :not_found}
    end
  end
end
