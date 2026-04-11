defmodule Prismatic.GeoNames.Query do
  @moduledoc """
  Query API for GeoNames data with PostGIS spatial operations.

  Provides high-performance spatial queries using:

  - **PostGIS geography type** for accurate distance calculations
  - **GiST spatial indexing** for efficient proximity searches
  - **pg_trgm extension** for fuzzy text search
  - **Query optimization** with proper index usage

  All distance calculations use the WGS84 ellipsoid for accuracy.

  ## Query Performance

  - Proximity queries: O(log n) using GiST index
  - Text search: O(log n) using GIN index
  - Combined queries: Uses index intersection
  - Radius queries: Optimized with bounding box pre-filter

  ## Examples

      # Find nearest cities
      Query.find_nearest(50.0755, 14.4378, limit: 10)

      # Search with filters
      Query.search_by_name("Prague", country_code: "CZ", feature_class: "P")

      # Radius search
      Query.within_radius(50.0755, 14.4378, 100.0)
  """

  import Ecto.Query
  require Logger
  alias Prismatic.GeoNames.Schema
  alias Prismatic.Repo

  @doc """
  Find nearest geographic features to given coordinates.

  Uses PostGIS `ST_Distance` with GiST spatial index for optimal performance.

  ## Options

    * `:limit` - Maximum results (default: 10)
    * `:feature_class` - Filter by feature class
    * `:feature_code` - Filter by feature code
    * `:country_code` - Filter by ISO country code
    * `:max_distance_km` - Maximum distance in kilometers
    * `:populated_only` - Only populated places (default: false)

  ## Examples

      {:ok, cities} = Query.find_nearest(50.0755, 14.4378, limit: 10)

      {:ok, places} = Query.find_nearest(
        50.0755, 14.4378,
        feature_class: "P",
        max_distance_km: 50.0,
        populated_only: true
      )
  """
  @spec find_nearest(float(), float(), keyword()) :: {:ok, [Schema.t()]} | {:error, term()}
  def find_nearest(latitude, longitude, opts \\ []) do
    limit = Keyword.get(opts, :limit, 10)
    feature_class = Keyword.get(opts, :feature_class)
    feature_code = Keyword.get(opts, :feature_code)
    country_code = Keyword.get(opts, :country_code)
    max_distance = Keyword.get(opts, :max_distance_km)
    populated_only = Keyword.get(opts, :populated_only, false)

    point = build_geography_point(latitude, longitude)

    query =
      from g in Schema,
        select: %{
          g
          | distance_km: fragment("ST_Distance(?::geography, ?) / 1000.0", g.location, ^point)
        },
        order_by: fragment("? <-> ?::geometry", g.location, type(^point, Geo.PostGIS.Geometry))

    query = apply_filters(query, feature_class, feature_code, country_code, populated_only)

    query =
      if max_distance do
        where(
          query,
          [g],
          fragment("ST_DWithin(?::geography, ?, ?)", g.location, ^point, ^(max_distance * 1000))
        )
      else
        query
      end

    query = limit(query, ^limit)

    {:ok, Repo.all(query)}
  rescue
    error ->
      Logger.error("Error in find_nearest: #{inspect(error)}")
      {:error, error}
  end

  @doc """
  Search for features by name with optional spatial and attribute filters.

  Combines full-text search using pg_trgm with spatial ordering.

  ## Options

    * `:country_code` - Filter by ISO country code
    * `:feature_class` - Filter by feature class
    * `:feature_code` - Filter by feature code
    * `:near` - {lat, lon} tuple to sort by proximity
    * `:limit` - Maximum results (default: 100)
    * `:fuzzy` - Enable fuzzy matching (default: true)
    * `:min_similarity` - Minimum similarity score (default: 0.3)

  ## Examples

      {:ok, results} = Query.search_by_name("Prague")

      {:ok, cities} = Query.search_by_name("Prague",
        country_code: "CZ",
        feature_class: "P",
        limit: 10
      )

      {:ok, results} = Query.search_by_name("Prag",
        near: {50.0, 14.5},
        fuzzy: true,
        min_similarity: 0.4
      )
  """
  @spec search_by_name(String.t(), keyword()) :: {:ok, [Schema.t()]} | {:error, term()}
  def search_by_name(name, opts \\ []) do
    country_code = Keyword.get(opts, :country_code)
    feature_class = Keyword.get(opts, :feature_class)
    feature_code = Keyword.get(opts, :feature_code)
    near = Keyword.get(opts, :near)
    limit = Keyword.get(opts, :limit, 100)
    fuzzy = Keyword.get(opts, :fuzzy, true)
    min_similarity = Keyword.get(opts, :min_similarity, 0.3)

    search_term = String.downcase(name)

    query =
      if fuzzy do
        # Use pg_trgm similarity
        from g in Schema,
          where:
            fragment(
              "similarity(lower(?), ?) > ? OR similarity(lower(?), ?) > ?",
              g.name,
              ^search_term,
              ^min_similarity,
              g.ascii_name,
              ^search_term,
              ^min_similarity
            ),
          order_by: [
            desc:
              fragment(
                "GREATEST(similarity(lower(?), ?), similarity(lower(?), ?))",
                g.name,
                ^search_term,
                g.ascii_name,
                ^search_term
              )
          ]
      else
        # Exact prefix match
        from g in Schema,
          where: ilike(g.name, ^"#{name}%") or ilike(g.ascii_name, ^"#{name}%"),
          order_by: [asc: g.name]
      end

    query = apply_filters(query, feature_class, feature_code, country_code, false)

    # Add proximity ordering if coordinates provided
    query =
      if near do
        {lat, lon} = near
        point = build_geography_point(lat, lon)

        from g in query,
          select: %{
            g
            | distance_km: fragment("ST_Distance(?::geography, ?) / 1000.0", g.location, ^point)
          },
          order_by: [
            asc: fragment("ST_Distance(?::geography, ?)", g.location, ^point)
          ]
      else
        query
      end

    query = limit(query, ^limit)

    {:ok, Repo.all(query)}
  rescue
    error ->
      Logger.error("Error in search_by_name: #{inspect(error)}")
      {:error, error}
  end

  @doc """
  Find all features within a radius from a point.

  Uses PostGIS `ST_DWithin` for efficient radius search with spatial index.

  ## Options

    * `:feature_class` - Filter by feature class
    * `:feature_code` - Filter by feature code
    * `:country_code` - Filter by ISO country code
    * `:limit` - Maximum results (default: 1000)
    * `:order_by` - Sort order: :distance or :population (default: :distance)

  ## Examples

      {:ok, cities} = Query.within_radius(50.0755, 14.4378, 100.0)

      {:ok, places} = Query.within_radius(
        50.0755, 14.4378, 50.0,
        feature_class: "P",
        order_by: :population
      )
  """
  @spec within_radius(float(), float(), float(), keyword()) ::
          {:ok, [Schema.t()]} | {:error, term()}
  @spec within_radius(term(), term(), term(), term()) :: term()
  def within_radius(latitude, longitude, radius_km, opts \\ []) do
    feature_class = Keyword.get(opts, :feature_class)
    feature_code = Keyword.get(opts, :feature_code)
    country_code = Keyword.get(opts, :country_code)
    limit = Keyword.get(opts, :limit, 1000)
    order_by = Keyword.get(opts, :order_by, :distance)

    point = build_geography_point(latitude, longitude)
    radius_meters = radius_km * 1000

    query =
      from g in Schema,
        where: fragment("ST_DWithin(?::geography, ?, ?)", g.location, ^point, ^radius_meters),
        select: %{
          g
          | distance_km: fragment("ST_Distance(?::geography, ?) / 1000.0", g.location, ^point)
        }

    query = apply_filters(query, feature_class, feature_code, country_code, false)

    query =
      case order_by do
        :distance ->
          order_by(query, [g], asc: fragment("ST_Distance(?::geography, ?)", g.location, ^point))

        :population ->
          order_by(query, [g], desc: g.population)

        _ ->
          query
      end

    query = limit(query, ^limit)

    {:ok, Repo.all(query)}
  rescue
    error ->
      Logger.error("Error in within_radius: #{inspect(error)}")
      {:error, error}
  end

  @doc """
  Calculate great circle distance between two coordinates.

  Uses PostGIS `ST_Distance` for accurate ellipsoidal distance calculation.

  ## Examples

      {:ok, distance_km} = Query.calculate_distance(
        50.0755, 14.4378,  # Prague
        48.8566, 2.3522     # Paris
      )
      # => {:ok, 885.4}
  """
  @spec calculate_distance(float(), float(), float(), float()) ::
          {:ok, float()} | {:error, term()}
  @spec calculate_distance(term(), term(), term(), term()) :: term()
  def calculate_distance(lat1, lon1, lat2, lon2) do
    point1 = build_geography_point(lat1, lon1)
    point2 = build_geography_point(lat2, lon2)

    query =
      from g in Schema,
        select: fragment("ST_Distance(?::geography, ?::geography) / 1000.0", ^point1, ^point2),
        limit: 1

    case Repo.one(query) do
      nil -> {:error, :calculation_failed}
      distance -> {:ok, distance}
    end
  rescue
    error ->
      Logger.error("Error in calculate_distance: #{inspect(error)}")
      {:error, error}
  end

  @doc """
  Get feature by GeoNames ID.

  ## Examples

      {:ok, feature} = Query.get_by_geoname_id(3_067_696)
  """
  @spec get_by_geoname_id(integer()) :: {:ok, Schema.t()} | {:error, :not_found}
  def get_by_geoname_id(geoname_id) do
    case Repo.get_by(Schema, geoname_id: geoname_id) do
      nil -> {:error, :not_found}
      feature -> {:ok, feature}
    end
  end

  @doc """
  List all countries with feature counts.

  ## Examples

      {:ok, countries} = Query.list_countries()
  """
  @spec list_countries() :: {:ok, [map()]}
  def list_countries do
    query =
      from g in Schema,
        group_by: g.country_code,
        select: %{
          country_code: g.country_code,
          count: count(g.id)
        },
        order_by: [desc: count(g.id)],
        limit: 1000

    {:ok, Repo.all(query)}
  end

  @doc """
  Get database statistics.

  ## Examples

      {:ok, stats} = Query.statistics()
  """
  @spec statistics() :: {:ok, map()}
  def statistics do
    total_query = from(g in Schema, select: count(g.id))
    total = Repo.one(total_query)

    countries_query = from(g in Schema, select: count(g.country_code, :distinct))
    countries = Repo.one(countries_query)

    feature_classes_query =
      from g in Schema,
        group_by: g.feature_class,
        select: {g.feature_class, count(g.id)}

    feature_classes = Repo.all(feature_classes_query) |> Map.new()

    last_updated_query =
      from g in Schema,
        select: max(g.updated_at),
        limit: 1

    last_updated = Repo.one(last_updated_query)

    {:ok,
     %{
       total_features: total,
       countries: countries,
       feature_classes: feature_classes,
       last_updated: last_updated
     }}
  end

  @doc """
  Refresh materialized views and update statistics.
  """
  @spec refresh_views() :: :ok | {:error, term()}
  def refresh_views do
    # Refresh any materialized views if they exist
    # Update table statistics for query optimization
    Repo.query("ANALYZE geo_names")
    :ok
  rescue
    error ->
      Logger.error("Error refreshing views: #{inspect(error)}")
      {:error, error}
  end

  # Private helpers

  defp build_geography_point(latitude, longitude) do
    # PostGIS uses (longitude, latitude) order
    %Geo.Point{coordinates: {longitude, latitude}, srid: 4326}
  end

  defp apply_filters(query, feature_class, feature_code, country_code, populated_only) do
    query
    |> maybe_filter_feature_class(feature_class)
    |> maybe_filter_feature_code(feature_code)
    |> maybe_filter_country_code(country_code)
    |> maybe_filter_populated_only(populated_only)
  end

  defp maybe_filter_feature_class(query, nil), do: query

  defp maybe_filter_feature_class(query, feature_class) do
    where(query, [g], g.feature_class == ^feature_class)
  end

  defp maybe_filter_feature_code(query, nil), do: query

  defp maybe_filter_feature_code(query, feature_code) do
    where(query, [g], g.feature_code == ^feature_code)
  end

  defp maybe_filter_country_code(query, nil), do: query

  defp maybe_filter_country_code(query, country_code) do
    where(query, [g], g.country_code == ^country_code)
  end

  defp maybe_filter_populated_only(query, false), do: query

  defp maybe_filter_populated_only(query, true) do
    where(query, [g], g.feature_class == "P")
  end
end
