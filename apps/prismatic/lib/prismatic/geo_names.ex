defmodule Prismatic.GeoNames do
  @moduledoc """
  Main context module for NGA GeoNames data operations.

  This module provides a high-level API for working with NGA GeoNames data including:

  - Loading and importing GeoNames data files
  - Spatial queries using PostGIS
  - Geographic enrichment for OSINT investigations
  - Distance calculations and proximity searches
  - Integration with Czech legal entity geolocation

  ## Data Source

  NGA GeoNames data contains 4M+ geographic features worldwide including cities,
  administrative divisions, natural features, and points of interest.

  ## Architecture

  The GeoNames system uses a streaming architecture to handle large datasets efficiently:

  1. **Streaming Loader** - `Prismatic.GeoNames.Loader` uses Flow/GenStage for backpressure-aware import
  2. **PostGIS Storage** - Spatial data stored in PostgreSQL with PostGIS extension
  3. **Query API** - Spatial and full-text search operations
  4. **Enrichment Pipeline** - Integration with OSINT workflows

  ## Examples

      # Load NGA data file
      {:ok, stats} = GeoNames.load_nga_data("/path/to/nga_data.txt")

      # Find nearest cities
      {:ok, cities} = GeoNames.find_nearest({50.0755, 14.4378}, limit: 10)

      # Search by name with spatial bounds
      {:ok, results} = GeoNames.search_by_name("Prague",
        country_code: "CZ",
        feature_class: "P"  # Populated places
      )

      # Calculate distance between coordinates
      {:ok, distance_km} = GeoNames.calculate_distance(
        {50.0755, 14.4378},  # Prague
        {48.8566, 2.3522}     # Paris
      )

      # Find all cities within radius
      {:ok, cities} = GeoNames.within_radius({50.0755, 14.4378}, 100.0)

      # Enrich OSINT data with geographic information
      {:ok, enriched} = GeoNames.enrich_location(%{
        address: "Nové Město, Prague",
        country_code: "CZ"
      })
  """

  require Logger
  alias Prismatic.Repo
  alias Prismatic.GeoNames.{Loader, Query, Enrichment, Schema}

  @type coordinates :: {latitude :: float(), longitude :: float()}
  @type feature_class :: String.t()
  @type country_code :: String.t()
  @type distance_km :: float()

  @doc """
  Load NGA GeoNames data from a file.

  Uses streaming architecture with Flow/GenStage to handle large datasets
  efficiently without loading entire file into memory.

  ## Options

    * `:batch_size` - Number of records to process per batch (default: 1000)
    * `:parallel_stages` - Number of parallel processing stages (default: System.schedulers_online())
    * `:skip_existing` - Skip records that already exist (default: true)
    * `:validate` - Validate data before insertion (default: true)
    * `:on_progress` - Callback function receiving progress updates

  ## Examples

      {:ok, stats} = GeoNames.load_nga_data("/path/to/nga_data.txt")
      # => {:ok, %{
      #   total: 4_123_456,
      #   inserted: 4_100_000,
      #   updated: 20_000,
      #   skipped: 3_456,
      #   errors: 0,
      #   duration_ms: 125_000
      # }}

      # With progress callback
      GeoNames.load_nga_data("/path/to/nga_data.txt",
        on_progress: fn stats ->
          IO.puts("Progress: \#{stats.processed}/\#{stats.total} (\#{stats.percent}%)")
        end
      )
  """
  @spec load_nga_data(Path.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def load_nga_data(file_path, opts \\ []) do
    Loader.load_file(file_path, opts)
  end

  @doc """
  Find the nearest geographic features to given coordinates.

  Uses PostGIS spatial indexing for efficient proximity search.

  ## Options

    * `:limit` - Maximum number of results (default: 10)
    * `:feature_class` - Filter by feature class (e.g., "P" for populated places)
    * `:feature_code` - Filter by feature code (e.g., "PPL" for populated place)
    * `:country_code` - Filter by ISO country code
    * `:max_distance_km` - Maximum distance in kilometers

  ## Examples

      # Find 10 nearest cities to Prague
      {:ok, cities} = GeoNames.find_nearest({50.0755, 14.4378}, limit: 10)

      # Find nearest populated places within 50km
      {:ok, places} = GeoNames.find_nearest(
        {50.0755, 14.4378},
        feature_class: "P",
        max_distance_km: 50.0
      )
  """
  @spec find_nearest(coordinates(), keyword()) :: {:ok, [Schema.t()]} | {:error, term()}
  def find_nearest({lat, lon}, opts \\ []) when is_float(lat) and is_float(lon) do
    Query.find_nearest(lat, lon, opts)
  end

  @doc """
  Search for geographic features by name.

  Combines full-text search with spatial filtering using PostGIS and pg_trgm.

  ## Options

    * `:country_code` - Filter by ISO country code
    * `:feature_class` - Filter by feature class
    * `:feature_code` - Filter by specific feature code
    * `:near` - Coordinates {lat, lon} to sort by proximity
    * `:limit` - Maximum results (default: 100)
    * `:fuzzy` - Enable fuzzy matching (default: true)

  ## Examples

      # Search for Prague
      {:ok, results} = GeoNames.search_by_name("Prague")

      # Search with filters
      {:ok, cities} = GeoNames.search_by_name("Prague",
        country_code: "CZ",
        feature_class: "P",
        limit: 10
      )

      # Fuzzy search sorted by proximity
      {:ok, results} = GeoNames.search_by_name("Prag",
        near: {50.0, 14.5},
        fuzzy: true
      )
  """
  @spec search_by_name(String.t(), keyword()) :: {:ok, [Schema.t()]} | {:error, term()}
  def search_by_name(name, opts \\ []) when is_binary(name) do
    Query.search_by_name(name, opts)
  end

  @doc """
  Calculate great circle distance between two coordinates.

  Uses the Haversine formula to calculate distance along the surface of a sphere.
  Returns distance in kilometers.

  ## Examples

      # Distance from Prague to Paris
      {:ok, distance_km} = GeoNames.calculate_distance(
        {50.0755, 14.4378},  # Prague
        {48.8566, 2.3522}     # Paris
      )
      # => {:ok, 885.4}
  """
  @spec calculate_distance(coordinates(), coordinates()) :: {:ok, distance_km()} | {:error, term()}
  def calculate_distance({lat1, lon1}, {lat2, lon2})
      when is_float(lat1) and is_float(lon1) and is_float(lat2) and is_float(lon2) do
    Query.calculate_distance(lat1, lon1, lat2, lon2)
  end

  @doc """
  Find all geographic features within a radius from a point.

  Returns all features within the specified radius, sorted by distance.

  ## Options

    * `:feature_class` - Filter by feature class
    * `:feature_code` - Filter by feature code
    * `:country_code` - Filter by ISO country code
    * `:limit` - Maximum results (default: 1000)

  ## Examples

      # Find all cities within 100km of Prague
      {:ok, cities} = GeoNames.within_radius(
        {50.0755, 14.4378},
        100.0,
        feature_class: "P"
      )
  """
  @spec within_radius(coordinates(), distance_km(), keyword()) ::
          {:ok, [Schema.t()]} | {:error, term()}
  def within_radius({lat, lon}, radius_km, opts \\ [])
      when is_float(lat) and is_float(lon) and is_number(radius_km) do
    Query.within_radius(lat, lon, radius_km, opts)
  end

  @doc """
  Enrich location data with GeoNames information.

  Integrates with OSINT enrichment pipeline to add geographic context
  to investigation data.

  ## Input Data

  The input map should contain one or more of:

    * `:coordinates` - {lat, lon} tuple
    * `:address` - Free-text address
    * `:place_name` - Name of place
    * `:country_code` - ISO country code
    * `:postal_code` - Postal/ZIP code

  ## Examples

      # Enrich with coordinates
      {:ok, enriched} = GeoNames.enrich_location(%{
        coordinates: {50.0755, 14.4378}
      })

      # Enrich with address
      {:ok, enriched} = GeoNames.enrich_location(%{
        address: "Nové Město, Prague",
        country_code: "CZ"
      })

      # Returns enriched data
      # => {:ok, %{
      #   name: "Prague",
      #   ascii_name: "Prague",
      #   feature_class: "P",
      #   feature_code: "PPLC",
      #   country_code: "CZ",
      #   admin1_code: "52",
      #   population: 1_165_581,
      #   elevation: 202,
      #   timezone: "Europe/Prague",
      #   coordinates: {50.0755, 14.4378},
      #   nearby_places: [...]
      # }}
  """
  @spec enrich_location(map()) :: {:ok, map()} | {:error, term()}
  def enrich_location(location_data) when is_map(location_data) do
    Enrichment.enrich(location_data)
  end

  @doc """
  Get geographic feature by GeoNames ID.

  ## Examples

      {:ok, feature} = GeoNames.get_by_geoname_id(3067696)
      # => {:ok, %Schema{name: "Prague", ...}}
  """
  @spec get_by_geoname_id(integer()) :: {:ok, Schema.t()} | {:error, :not_found}
  def get_by_geoname_id(geoname_id) when is_integer(geoname_id) do
    Query.get_by_geoname_id(geoname_id)
  end

  @doc """
  List all countries in the GeoNames database.

  Returns a list of unique country codes with feature counts.

  ## Examples

      {:ok, countries} = GeoNames.list_countries()
      # => {:ok, [
      #   %{country_code: "CZ", count: 45_123, name: "Czech Republic"},
      #   %{country_code: "SK", count: 38_456, name: "Slovakia"},
      #   ...
      # ]}
  """
  @spec list_countries() :: {:ok, [map()]}
  def list_countries do
    Query.list_countries()
  end

  @doc """
  Get statistics about the GeoNames database.

  ## Examples

      {:ok, stats} = GeoNames.statistics()
      # => {:ok, %{
      #   total_features: 4_123_456,
      #   countries: 252,
      #   feature_classes: %{
      #     "A" => 123_456,  # Administrative
      #     "P" => 987_654,  # Populated places
      #     "H" => 234_567,  # Hydrographic
      #     ...
      #   },
      #   last_updated: ~U[2025-01-15 10:30:00Z]
      # }}
  """
  @spec statistics() :: {:ok, map()}
  def statistics do
    Query.statistics()
  end

  @doc """
  Validate GeoNames data file format.

  Checks if a file is in valid NGA GeoNames format before loading.

  ## Examples

      {:ok, info} = GeoNames.validate_file("/path/to/nga_data.txt")
      # => {:ok, %{
      #   format: :nga_geonames,
      #   version: "1.0",
      #   estimated_records: 4_123_456,
      #   file_size_mb: 512.5
      # }}
  """
  @spec validate_file(Path.t()) :: {:ok, map()} | {:error, term()}
  def validate_file(file_path) do
    Loader.validate_file(file_path)
  end

  @doc """
  Refresh materialized views and update statistics.

  Should be run after loading new data to update search indexes
  and spatial statistics.

  ## Examples

      :ok = GeoNames.refresh_views()
  """
  @spec refresh_views() :: :ok | {:error, term()}
  def refresh_views do
    Query.refresh_views()
  end
end
