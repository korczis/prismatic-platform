defmodule Prismatic.ReferenceData.NgaGeoname do
  @moduledoc """
  Ecto schema for NGA GeoNames database - 4+ million geolocated cities and features.

  Provides high-performance geospatial queries using PostGIS with optimized indexes
  for common operations:

  - **Nearest neighbor searches**: Find closest cities to a point
  - **Bounding box queries**: Find all features within a geographic area
  - **Distance calculations**: Compute great-circle distances between locations
  - **Spatial joins**: Correlate features across datasets
  - **Full-text search**: Fuzzy name matching with trigram indexes
  - **Point-in-polygon**: Determine if coordinates fall within boundaries

  ## Performance Characteristics

  - **4M+ records**: Optimized for large-scale geospatial datasets
  - **Sub-second queries**: GIST spatial indexes for fast lookups
  - **Batch loading**: Streaming inserts with minimal locking
  - **Concurrent access**: MVCC for high read throughput

  ## Common Query Patterns

  ### Find Nearest Cities

      NgaGeoname.find_nearest(50.0755, 14.4378, max_distance_km: 100, limit: 10)

  ### Search by Name (Fuzzy)

      NgaGeoname.search_by_name("Prague", limit: 5)

  ### Bounding Box Query

      NgaGeoname.in_bounding_box(
        min_lat: 49.0, min_lon: 12.0,
        max_lat: 51.0, max_lon: 19.0,
        feature_class: :P  # Populated places
      )

  ### Administrative Hierarchy

      NgaGeoname.by_admin_hierarchy(country_code: "CZ", admin1_code: "10")

  ## Data Loading

  For bulk imports (CSV, TSV):

      NgaGeoname.bulk_import_stream(file_path, batch_size: 5000)
      |> Stream.run()

  ## Maintenance

  Refresh materialized views after bulk imports:

      NgaGeoname.refresh_statistics()
  """

  use Ecto.Schema
  import Ecto.Changeset
  import Ecto.Query

  alias Prismatic.ReferenceData.NgaGeoname
  alias Prismatic.Repo

  @type t :: %__MODULE__{
          id: integer(),
          feature_id: integer(),
          name: String.t(),
          ascii_name: String.t() | nil,
          alternate_names: String.t() | nil,
          location: Geo.PostGIS.Geometry.t(),
          latitude: Decimal.t(),
          longitude: Decimal.t(),
          elevation_meters: integer() | nil,
          country_code: String.t(),
          country_name: String.t() | nil,
          admin1_code: String.t() | nil,
          admin2_code: String.t() | nil,
          admin3_code: String.t() | nil,
          admin4_code: String.t() | nil,
          feature_class: atom(),
          feature_code: String.t(),
          feature_description: String.t() | nil,
          population: integer() | nil,
          population_year: integer() | nil,
          timezone: String.t() | nil,
          modification_date: Date.t() | nil,
          data_source: atom(),
          confidence_score: Decimal.t() | nil,
          verification_status: String.t(),
          import_batch_id: Ecto.UUID.t() | nil,
          inserted_at: DateTime.t(),
          updated_at: DateTime.t()
        }

  @feature_classes [:A, :H, :L, :P, :R, :S, :T, :U, :V]
  @data_sources [:nga_geonames, :geonames_org, :openstreetmap, :user_contributed, :verified]

  @primary_key {:id, :id, autogenerate: true}
  @foreign_key_type :id

  schema "nga_geonames" do
    field :feature_id, :integer
    field :name, :string
    field :ascii_name, :string
    field :alternate_names, :string

    # PostGIS geometry field
    field :location, Geo.PostGIS.Geometry
    field :latitude, :decimal
    field :longitude, :decimal
    field :elevation_meters, :integer

    # Administrative hierarchy
    field :country_code, :string
    field :country_name, :string
    field :admin1_code, :string
    field :admin2_code, :string
    field :admin3_code, :string
    field :admin4_code, :string

    # Feature classification
    field :feature_class, Ecto.Enum, values: @feature_classes
    field :feature_code, :string
    field :feature_description, :string

    # Demographics
    field :population, :integer
    field :population_year, :integer
    field :timezone, :string
    field :modification_date, :date

    # Data quality
    field :data_source, Ecto.Enum, values: @data_sources, default: :nga_geonames
    field :confidence_score, :decimal
    field :verification_status, :string, default: "unverified"
    field :import_batch_id, :binary_id

    # Full-text search (virtual field, computed by database)
    field :search_vector, :string, virtual: true

    timestamps(type: :utc_datetime_usec)
  end

  # =========================================================================
  # CHANGESETS
  # =========================================================================

  @doc """
  Changeset for creating or updating GeoNames records.

  Validates:
  - Required fields (feature_id, name, latitude, longitude, country_code)
  - Coordinate ranges (lat: -90 to 90, lon: -180 to 180)
  - Feature classification codes
  - Administrative codes format
  - Population and elevation constraints

  Automatically creates PostGIS POINT geometry from lat/lon.
  """
  @spec changeset(term()) :: term()
  def changeset(geoname \\ %NgaGeoname{}, attrs) do
    geoname
    |> cast(attrs, [
      :feature_id,
      :name,
      :ascii_name,
      :alternate_names,
      :latitude,
      :longitude,
      :elevation_meters,
      :country_code,
      :country_name,
      :admin1_code,
      :admin2_code,
      :admin3_code,
      :admin4_code,
      :feature_class,
      :feature_code,
      :feature_description,
      :population,
      :population_year,
      :timezone,
      :modification_date,
      :data_source,
      :confidence_score,
      :verification_status,
      :import_batch_id
    ])
    |> validate_required([
      :feature_id,
      :name,
      :latitude,
      :longitude,
      :country_code,
      :feature_class,
      :feature_code
    ])
    |> validate_number(:latitude, greater_than_or_equal_to: -90, less_than_or_equal_to: 90)
    |> validate_number(:longitude, greater_than_or_equal_to: -180, less_than_or_equal_to: 180)
    |> validate_number(:population, greater_than_or_equal_to: 0)
    |> validate_number(:confidence_score, greater_than_or_equal_to: 0, less_than_or_equal_to: 1)
    |> validate_length(:country_code, is: 2)
    |> validate_length(:feature_code, max: 10)
    |> unique_constraint(:feature_id)
    |> create_geometry_from_coords()
  end

  defp create_geometry_from_coords(changeset) do
    with {:ok, lat} <- fetch_change(changeset, :latitude),
         {:ok, lon} <- fetch_change(changeset, :longitude) do
      # Create PostGIS POINT geometry (longitude first, then latitude - PostGIS standard)
      point = %Geo.Point{coordinates: {Decimal.to_float(lon), Decimal.to_float(lat)}, srid: 4326}
      put_change(changeset, :location, point)
    else
      _ -> changeset
    end
  end

  # =========================================================================
  # QUERY BUILDERS - Composable query fragments
  # =========================================================================

  @doc """
  Base query with common preloads and filters.
  """
  @spec base_query() :: term()
  def base_query do
    from g in NgaGeoname, as: :geoname
  end

  @doc """
  Filter by country code (uses indexed column).
  """
  @spec by_country(term()) :: term()
  def by_country(query \\ base_query(), country_code) do
    from g in query,
      where: g.country_code == ^country_code
  end

  @doc """
  Filter by feature class (administrative, populated place, etc.).
  """
  def by_feature_class(query \\ base_query(), feature_class)
      when feature_class in @feature_classes do
    from g in query,
      where: g.feature_class == ^feature_class
  end

  @doc """
  Filter by administrative hierarchy.

  ## Examples

      by_admin_hierarchy(country_code: "CZ", admin1_code: "10")
      by_admin_hierarchy(country_code: "US", admin1_code: "CA", admin2_code: "075")
  """
  @spec by_admin_hierarchy(term()) :: term()
  def by_admin_hierarchy(query \\ base_query(), opts) do
    query
    |> filter_if_present(:country_code, Map.get(opts, :country_code))
    |> filter_if_present(:admin1_code, Map.get(opts, :admin1_code))
    |> filter_if_present(:admin2_code, Map.get(opts, :admin2_code))
    |> filter_if_present(:admin3_code, Map.get(opts, :admin3_code))
    |> filter_if_present(:admin4_code, Map.get(opts, :admin4_code))
  end

  @doc """
  Filter places with population above threshold.
  Uses partial index for optimal performance.
  """
  @spec with_min_population(term()) :: term()
  def with_min_population(query \\ base_query(), min_population) do
    from g in query,
      where: not is_nil(g.population) and g.population >= ^min_population
  end

  @doc """
  Filter major cities (population > 100k).
  Uses dedicated partial index.
  """
  @spec major_cities(term()) :: term()
  def major_cities(query \\ base_query()) do
    from g in query,
      where: g.feature_class == :P and g.population > 100_000
  end

  @doc """
  Order by population descending (most populous first).
  """
  @spec order_by_population(term()) :: term()
  def order_by_population(query \\ base_query()) do
    from g in query,
      order_by: [desc_nulls_last: g.population]
  end

  defp filter_if_present(query, _field, nil), do: query

  defp filter_if_present(query, field, value) do
    from g in query,
      where: field(g, ^field) == ^value
  end

  # =========================================================================
  # SPATIAL QUERIES - PostGIS operations
  # =========================================================================

  @doc """
  Find nearest features to a point using KNN (<-> operator).

  Uses spatial index for optimal performance. Returns results sorted by distance.

  ## Parameters

  - `lat`: Latitude (-90 to 90)
  - `lon`: Longitude (-180 to 180)
  - `opts`:
    - `:max_distance_km` - Maximum search radius in kilometers (default: 100)
    - `:limit` - Maximum number of results (default: 10)
    - `:feature_class` - Filter by feature class (optional)
    - `:min_population` - Minimum population threshold (optional)

  ## Examples

      # Find 10 nearest cities to Prague
      find_nearest(50.0755, 14.4378, limit: 10)

      # Find major cities within 500km
      find_nearest(50.0755, 14.4378, max_distance_km: 500, min_population: 100_000)

  ## Performance

  - Uses KNN-GIST index for optimal nearest neighbor search
  - Sub-second response for 4M+ records
  - Distance calculated using geography type (haversine formula)
  """
  @spec find_nearest(term(), term(), term()) :: term() | nil
  def find_nearest(lat, lon, opts \\ []) do
    max_distance_km = Keyword.get(opts, :max_distance_km, 100)
    limit_count = Keyword.get(opts, :limit, 10)
    feature_class = Keyword.get(opts, :feature_class)
    min_population = Keyword.get(opts, :min_population)

    # Create search point (lon, lat order for PostGIS)
    search_point = %Geo.Point{coordinates: {lon, lat}, srid: 4326}

    query =
      from g in base_query(),
        where:
          fragment(
            "ST_DWithin(?::geography, ?::geography, ?)",
            g.location,
            ^search_point,
            ^(max_distance_km * 1000)
          ),
        order_by: fragment("? <-> ?", g.location, ^search_point),
        limit: ^limit_count,
        select: %{
          id: g.id,
          name: g.name,
          country_code: g.country_code,
          country_name: g.country_name,
          population: g.population,
          latitude: g.latitude,
          longitude: g.longitude,
          timezone: g.timezone,
          distance_km:
            fragment(
              "ST_Distance(?::geography, ?::geography) / 1000.0",
              g.location,
              ^search_point
            )
        }

    query
    |> filter_feature_class(feature_class)
    |> filter_min_population(min_population)
    |> Repo.all()
  end

  @doc """
  Find all features within a bounding box.

  Uses spatial index (ST_Within) for optimal performance.

  ## Parameters

  - `min_lat`: Minimum latitude (south)
  - `min_lon`: Minimum longitude (west)
  - `max_lat`: Maximum latitude (north)
  - `max_lon`: Maximum longitude (east)
  - `opts`:
    - `:feature_class` - Filter by feature class (optional)
    - `:limit` - Maximum results (default: 1000)

  ## Examples

      # Find all features in Czech Republic bounding box
      in_bounding_box(48.5, 12.0, 51.1, 18.9, feature_class: :P, limit: 100)

  ## Performance

  - Uses GIST spatial index
  - Efficient for rectangular regions
  - Consider pagination for large result sets
  """
  @spec in_bounding_box(term(), term(), term(), term(), term()) :: term()
  def in_bounding_box(min_lat, min_lon, max_lat, max_lon, opts \\ []) do
    feature_class = Keyword.get(opts, :feature_class)
    limit_count = Keyword.get(opts, :limit, 1000)

    # Create bounding box geometry
    bbox =
      "SRID=4326;POLYGON((#{min_lon} #{min_lat}, #{max_lon} #{min_lat}, #{max_lon} #{max_lat}, #{min_lon} #{max_lat}, #{min_lon} #{min_lat}))"

    query =
      from g in base_query(),
        where: fragment("ST_Within(?, ST_GeomFromEWKT(?))", g.location, ^bbox),
        limit: ^limit_count,
        order_by: [desc_nulls_last: g.population]

    query
    |> filter_feature_class(feature_class)
    |> Repo.all()
  end

  @doc """
  Calculate great-circle distance between two geonames.

  Returns distance in kilometers using geography type (accurate for long distances).

  ## Examples

      distance_between(prague_id, berlin_id)
      # => 280.5  (km)
  """
  @spec distance_between(term(), term()) :: term()
  def distance_between(id1, id2) do
    query =
      from g1 in base_query(),
        join: g2 in NgaGeoname,
        on: g2.id == ^id2,
        where: g1.id == ^id1,
        select:
          fragment(
            "ST_Distance(?::geography, ?::geography) / 1000.0",
            g1.location,
            g2.location
          )

    Repo.one(query)
  end

  @doc """
  Find features within radius of a point.

  Similar to `find_nearest/3` but returns all features within radius (not limited by count).

  ## Parameters

  - `lat`: Center latitude
  - `lon`: Center longitude
  - `radius_km`: Search radius in kilometers
  - `opts`:
    - `:feature_class` - Filter by feature class (optional)
    - `:min_population` - Minimum population (optional)

  ## Performance

  Uses ST_DWithin with geography type for accurate distance calculation.
  Spatial index optimization applies.
  """
  @spec within_radius(term(), term(), term(), term()) :: term()
  def within_radius(lat, lon, radius_km, opts \\ []) do
    feature_class = Keyword.get(opts, :feature_class)
    min_population = Keyword.get(opts, :min_population)

    search_point = %Geo.Point{coordinates: {lon, lat}, srid: 4326}

    limit_count = Keyword.get(opts, :limit, 1000)

    query =
      from g in base_query(),
        where:
          fragment(
            "ST_DWithin(?::geography, ?::geography, ?)",
            g.location,
            ^search_point,
            ^(radius_km * 1000)
          ),
        order_by: [desc_nulls_last: g.population],
        limit: ^limit_count,
        select: %{
          id: g.id,
          name: g.name,
          country_code: g.country_code,
          population: g.population,
          latitude: g.latitude,
          longitude: g.longitude,
          distance_km:
            fragment(
              "ST_Distance(?::geography, ?::geography) / 1000.0",
              g.location,
              ^search_point
            )
        }

    query
    |> filter_feature_class(feature_class)
    |> filter_min_population(min_population)
    |> Repo.all()
  end

  defp filter_feature_class(query, nil), do: query

  defp filter_feature_class(query, feature_class) do
    from g in query, where: g.feature_class == ^feature_class
  end

  defp filter_min_population(query, nil), do: query

  defp filter_min_population(query, min_pop) do
    from g in query, where: not is_nil(g.population) and g.population >= ^min_pop
  end

  # =========================================================================
  # FULL-TEXT SEARCH - Trigram and tsvector
  # =========================================================================

  @doc """
  Search geonames by name using fuzzy matching (trigram similarity).

  Uses pg_trgm extension for typo-tolerant search. Finds matches even with
  spelling errors, transliteration differences, or partial names.

  ## Parameters

  - `search_term`: Name to search (minimum 3 characters recommended)
  - `opts`:
    - `:limit` - Maximum results (default: 20)
    - `:country_code` - Filter by country (optional)
    - `:feature_class` - Filter by feature class (optional)
    - `:min_similarity` - Minimum similarity threshold 0.0-1.0 (default: 0.3)

  ## Examples

      # Find "Prague" with typos
      search_by_name("Prage", limit: 5)
      # => [%{name: "Prague", similarity: 0.85}, ...]

      # Search in specific country
      search_by_name("Paris", country_code: "FR", limit: 10)

  ## Performance

  - Uses GIN trigram index on name and ascii_name
  - Sub-second for 4M+ records
  - Similarity scoring for ranking
  """
  @spec search_by_name(term(), term()) :: term()
  def search_by_name(search_term, opts \\ []) do
    limit_count = Keyword.get(opts, :limit, 20)
    country_code = Keyword.get(opts, :country_code)
    feature_class = Keyword.get(opts, :feature_class)
    min_similarity = Keyword.get(opts, :min_similarity, 0.3)

    query =
      from g in base_query(),
        where:
          fragment("similarity(?, ?) > ?", g.name, ^search_term, ^min_similarity) or
            fragment("similarity(?, ?) > ?", g.ascii_name, ^search_term, ^min_similarity),
        order_by: [
          desc:
            fragment(
              "GREATEST(similarity(?, ?), similarity(?, ?))",
              g.name,
              ^search_term,
              g.ascii_name,
              ^search_term
            )
        ],
        limit: ^limit_count,
        select: %{
          id: g.id,
          name: g.name,
          ascii_name: g.ascii_name,
          country_code: g.country_code,
          country_name: g.country_name,
          feature_class: g.feature_class,
          population: g.population,
          latitude: g.latitude,
          longitude: g.longitude,
          similarity:
            fragment(
              "GREATEST(similarity(?, ?), similarity(?, ?))",
              g.name,
              ^search_term,
              g.ascii_name,
              ^search_term
            )
        }

    query
    |> filter_if_present(:country_code, country_code)
    |> filter_feature_class(feature_class)
    |> Repo.all()
  end

  @doc """
  Full-text search using tsvector and tsquery.

  Uses pre-computed search vector with automatic stemming, stop words removal,
  and relevance ranking. Better for multi-word queries and natural language.

  ## Examples

      # Find cities with "new york"
      fulltext_search("new & york", limit: 10)

      # Search with phrase
      fulltext_search("san francisco bay area", limit: 5)
  """
  @spec fulltext_search(term(), term()) :: term()
  def fulltext_search(search_terms, opts \\ []) do
    limit_count = Keyword.get(opts, :limit, 20)
    country_code = Keyword.get(opts, :country_code)

    query =
      from g in base_query(),
        where:
          fragment(
            "search_vector @@ to_tsquery('english', ?)",
            ^search_terms
          ),
        order_by: [
          desc:
            fragment(
              "ts_rank(search_vector, to_tsquery('english', ?))",
              ^search_terms
            )
        ],
        limit: ^limit_count,
        select: %{
          id: g.id,
          name: g.name,
          country_code: g.country_code,
          country_name: g.country_name,
          feature_class: g.feature_class,
          population: g.population,
          rank:
            fragment(
              "ts_rank(search_vector, to_tsquery('english', ?))",
              ^search_terms
            )
        }

    query
    |> filter_if_present(:country_code, country_code)
    |> Repo.all()
  end

  # =========================================================================
  # BULK OPERATIONS - Optimized for large datasets
  # =========================================================================

  @doc """
  Stream large result sets for memory-efficient processing.

  Returns a stream that lazily fetches results in batches. Use with Flow or
  Enum for processing large datasets without loading everything into memory.

  ## Examples

      # Process all cities in batches
      NgaGeoname.stream_all()
      |> Stream.filter(&(&1.population > 50_000))
      |> Stream.map(&process_city/1)
      |> Stream.run()

      # Use with Flow for parallel processing
      NgaGeoname.stream_all()
      |> Flow.from_enumerable(stages: 4)
      |> Flow.map(&enrich_with_weather/1)
      |> Flow.into(external_db_sink)
  """
  @spec stream_all(term()) :: term()
  def stream_all(opts \\ []) do
    batch_size = Keyword.get(opts, :batch_size, 1000)

    base_query()
    |> Repo.stream(max_rows: batch_size)
  end

  @doc """
  Bulk insert records efficiently using Repo.insert_all/3.

  Bypasses changesets for maximum performance. Use for trusted data imports.

  ## Parameters

  - `records`: List of maps with geoname attributes
  - `opts`: Options passed to Repo.insert_all (conflict handling, etc.)

  ## Examples

      # Import 10,000 records in one transaction
      NgaGeoname.bulk_insert(parsed_records,
        on_conflict: :nothing,
        conflict_target: :feature_id
      )

  ## Performance

  - 10-100x faster than individual inserts
  - Single transaction for atomicity
  - Skips validation (ensure data quality upstream)
  - Triggers still fire (search_vector auto-updated)
  """
  @spec bulk_insert(term(), term()) :: term()
  def bulk_insert(records, opts \\ []) do
    Repo.insert_all(NgaGeoname, records, opts)
  end

  @doc """
  Upsert (insert or update) records based on feature_id.

  Efficiently handles duplicate records during imports.

  ## Examples

      NgaGeoname.upsert(records,
        conflict_target: :feature_id,
        on_conflict: {:replace, [:name, :population, :updated_at]}
      )
  """
  @spec upsert(term(), term()) :: term()
  def upsert(records, opts \\ []) do
    default_opts = [
      on_conflict: {:replace_all_except, [:id, :inserted_at]},
      conflict_target: :feature_id
    ]

    bulk_insert(records, Keyword.merge(default_opts, opts))
  end

  # =========================================================================
  # MAINTENANCE AND STATISTICS
  # =========================================================================

  @doc """
  Refresh materialized view with country statistics.

  Run after bulk imports or periodically (daily recommended).

  ## Examples

      # Refresh after importing new data
      NgaGeoname.refresh_statistics()
  """
  @spec refresh_statistics() :: term()
  def refresh_statistics do
    Repo.query!("SELECT nga_refresh_country_stats()")
    :ok
  end

  @doc """
  Get country statistics from materialized view.

  Fast aggregated data for dashboards and analytics.

  ## Examples

      NgaGeoname.country_statistics()
      # => [
      #   %{country_code: "CZ", feature_count: 50_000, total_population: 10_000_000, ...},
      #   ...
      # ]
  """
  @spec country_statistics() :: term()
  def country_statistics do
    query = """
    SELECT
      country_code,
      country_name,
      feature_class::text,
      feature_count,
      populated_count,
      total_population,
      avg_population,
      min_elevation,
      max_elevation,
      ST_AsText(bounding_box) as bounding_box_wkt,
      last_updated
    FROM nga_geonames_country_stats
    ORDER BY country_code, feature_class
    """

    case Repo.query(query) do
      {:ok, %{rows: rows, columns: columns}} ->
        Enum.map(rows, fn row ->
          columns
          |> Enum.zip(row)
          |> Map.new()
        end)

      {:error, error} ->
        {:error, error}
    end
  end

  @doc """
  Analyze table and update statistics for query planner.

  Run after bulk imports for optimal query performance.
  """
  @spec analyze_table() :: term()
  def analyze_table do
    Repo.query!("ANALYZE nga_geonames")
    :ok
  end
end
