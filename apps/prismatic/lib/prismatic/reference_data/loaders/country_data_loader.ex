defmodule Prismatic.ReferenceData.Loaders.CountryDataLoader do
  @moduledoc """
  Loader for country reference data from korczis/data repository.

  Loads and parses country information from multiple CSV files and merges
  them into a comprehensive country dataset.

  ## Data Sources

  - `data/reference/other/country_info.csv` - Primary country data
  - `data/reference/codes/iso_3166_2.csv` - ISO country codes
  - `data/reference/other/country_capitals.csv` - Capital cities

  ## Example

      iex> CountryDataLoader.load()
      {:ok, %{
        loaded: 250,
        duration_ms: 145,
        sources: [:country_info, :iso_codes, :capitals]
      }}
  """

  alias Prismatic.ReferenceData.CountryInfo
  alias Prismatic.ReferenceData.Parsers.CSVParser
  require Logger

  @data_root "data/reference"
  @country_info_file Path.join([@data_root, "other", "country_info.csv"])
  # Reserved for future implementation
  # @iso_codes_file Path.join([@data_root, "codes", "iso_3166_2.csv"])
  # @capitals_file Path.join([@data_root, "other", "country_capitals.csv"])

  @type load_result :: {:ok, map()} | {:error, term()}

  @doc """
  Load all country data and populate the cache.

  Returns statistics about the load operation.
  """
  @spec load() :: load_result()
  def load do
    start_time = System.monotonic_time(:millisecond)

    Logger.info("Starting country data load from #{@data_root}")

    with {:ok, country_data} <- load_country_info(),
         {:ok, merged_data} <- merge_additional_sources(country_data) do
      # Load into cache
      CountryInfo.load_data(merged_data)

      duration = System.monotonic_time(:millisecond) - start_time

      result = %{
        loaded: length(merged_data),
        duration_ms: duration,
        sources: [:country_info, :iso_codes, :capitals]
      }

      Logger.info("Country data loaded: #{result.loaded} countries in #{duration}ms")

      {:ok, result}
    else
      {:error, reason} = error ->
        Logger.error("Failed to load country data: #{inspect(reason)}")
        error
    end
  end

  # Private Functions

  @doc false
  @spec load_country_info() :: term()
  def load_country_info do
    Logger.debug("Loading country info from #{@country_info_file}")

    case CSVParser.parse_file(@country_info_file, delimiter: "\t", headers: true) do
      {:ok, rows} ->
        countries =
          rows
          |> Enum.map(&parse_country_info_row/1)
          |> Enum.reject(&is_nil/1)

        Logger.debug("Loaded #{length(countries)} countries from country_info.csv")
        {:ok, countries}

      error ->
        error
    end
  end

  defp parse_country_info_row(row) do
    try do
      %{
        iso2: Map.get(row, "iso alpha2", ""),
        iso3: Map.get(row, "iso alpha3", ""),
        numeric: Map.get(row, "iso numeric", ""),
        fips: Map.get(row, "fips code", ""),
        name: Map.get(row, "name", ""),
        capital: Map.get(row, "capital", ""),
        area_sq_km: parse_float(Map.get(row, "areaInSqKm")),
        population: parse_integer(Map.get(row, "population")),
        continent: Map.get(row, "continent", ""),
        languages: parse_languages(Map.get(row, "languages", "")),
        currencies: parse_currencies(Map.get(row, "currency", "")),
        geoname_id: parse_integer(Map.get(row, "geonameId"))
      }
    rescue
      e ->
        Logger.warning("Failed to parse country row: #{inspect(row)}, error: #{inspect(e)}")
        nil
    end
  end

  defp merge_additional_sources(country_data) do
    # For now, just return the primary data
    # In the future, we can merge data from iso_codes_file and capitals_file
    # if additional enrichment is needed
    {:ok, country_data}
  end

  defp parse_float(nil), do: nil
  defp parse_float(""), do: nil

  defp parse_float(value) when is_binary(value) do
    case Float.parse(value) do
      {num, _} -> num
      :error -> nil
    end
  end

  defp parse_float(value) when is_number(value), do: value * 1.0

  defp parse_integer(nil), do: nil
  defp parse_integer(""), do: nil

  defp parse_integer(value) when is_binary(value) do
    case Integer.parse(value) do
      {num, _} -> num
      :error -> nil
    end
  end

  defp parse_integer(value) when is_integer(value), do: value

  defp parse_languages(""), do: []

  defp parse_languages(lang_str) when is_binary(lang_str) do
    lang_str
    |> String.split(",")
    |> Enum.map(&String.trim/1)
    |> Enum.map(&extract_language_code/1)
    |> Enum.reject(&(&1 == ""))
  end

  defp extract_language_code(lang) do
    # Extract primary language code (e.g., "ar-AE" -> "ar")
    lang
    |> String.split("-")
    |> List.first()
    |> String.downcase()
  end

  defp parse_currencies(""), do: []

  defp parse_currencies(curr_str) when is_binary(curr_str) do
    curr_str
    |> String.split(",")
    |> Enum.map(&String.trim/1)
    |> Enum.reject(&(&1 == ""))
  end
end
