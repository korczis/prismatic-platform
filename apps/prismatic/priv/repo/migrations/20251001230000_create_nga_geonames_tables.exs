defmodule Prismatic.Repo.Migrations.CreateNgaGeonamesTables do
  use Ecto.Migration

  @moduledoc """
  Comprehensive PostGIS-enabled schema for NGA GeoNames data.

  Optimized for:
  - 4+ million geolocated cities
  - High-performance spatial queries
  - Efficient batch loading and streaming inserts
  - Production-ready geospatial operations

  Spatial Query Support:
  - Point-in-polygon searches
  - Distance calculations (haversine, planar)
  - Nearest neighbor searches (KNN)
  - Bounding box queries
  - Spatial joins across datasets

  Performance Strategy:
  - GIST indexes for general spatial queries
  - BRIN indexes for time-series/bulk data
  - Partial indexes for common filters
  - Covering indexes for hot queries
  - Table partitioning ready (by country/region)
  """

  def up do
    # Enable PostGIS extension (idempotent)
    execute "CREATE EXTENSION IF NOT EXISTS postgis"
    execute "CREATE EXTENSION IF NOT EXISTS postgis_topology"
    # For fuzzy name matching
    execute "CREATE EXTENSION IF NOT EXISTS fuzzystrmatch"
    # For trigram text search
    execute "CREATE EXTENSION IF NOT EXISTS pg_trgm"

    # Create enum types for better data integrity and performance
    execute """
    CREATE TYPE feature_class AS ENUM (
      'A',  -- Administrative boundary (country, state, region)
      'H',  -- Hydrographic (stream, lake, bay)
      'L',  -- Area (parks, area)
      'P',  -- Populated place (city, village)
      'R',  -- Road/railroad
      'S',  -- Spot, building, farm
      'T',  -- Hypsographic (mountain, hill, rock)
      'U',  -- Undersea
      'V'   -- Vegetation (forest, heath)
    )
    """

    execute """
    CREATE TYPE data_source AS ENUM (
      'nga_geonames',
      'geonames_org',
      'openstreetmap',
      'user_contributed',
      'verified'
    )
    """

    # Main GeoNames table with PostGIS geometry column
    create table(:nga_geonames, primary_key: false) do
      add :id, :bigserial, primary_key: true
      add :feature_id, :bigint, null: false, comment: "NGA unique feature identifier"
      add :name, :string, null: false, comment: "Primary name of the feature"
      add :ascii_name, :string, comment: "ASCII-safe name for compatibility"

      add :alternate_names, :text,
        comment: "Comma-separated alternate names (JSON for complex cases)"

      # Geospatial data - WGS84 (SRID 4326)
      add :location, :geometry,
        null: false,
        comment: "PostGIS POINT geometry (longitude, latitude)"

      add :latitude, :decimal, precision: 10, scale: 7, null: false
      add :longitude, :decimal, precision: 10, scale: 7, null: false
      add :elevation_meters, :integer, comment: "Elevation in meters (can be negative)"

      # Administrative hierarchy
      add :country_code, :string, size: 2, null: false, comment: "ISO 3166-1 alpha-2"
      add :country_name, :string, comment: "Denormalized for query performance"

      add :admin1_code, :string,
        size: 20,
        comment: "Primary administrative division (state/province)"

      add :admin2_code, :string,
        size: 80,
        comment: "Secondary administrative division (county/district)"

      add :admin3_code, :string, size: 20, comment: "Tertiary administrative division"
      add :admin4_code, :string, size: 20, comment: "Quaternary administrative division"

      # Feature classification
      add :feature_class, :feature_class, null: false

      add :feature_code, :string,
        size: 10,
        null: false,
        comment: "Detailed feature type (e.g., PPL, PPLC)"

      add :feature_description, :string, comment: "Human-readable feature description"

      # Demographics and characteristics
      add :population, :bigint, comment: "Population count (if applicable)"
      add :population_year, :integer, comment: "Year of population data"
      add :timezone, :string, size: 40, comment: "Timezone identifier (e.g., America/New_York)"
      add :modification_date, :date, comment: "Last modification date from source"

      # Data quality and provenance
      add :data_source, :data_source, default: "nga_geonames", null: false

      add :confidence_score, :decimal,
        precision: 3,
        scale: 2,
        comment: "Data quality score 0.00-1.00"

      add :verification_status, :string, size: 20, default: "unverified"
      add :import_batch_id, :uuid, comment: "Batch identifier for bulk imports"

      # Full-text search optimization
      add :search_vector, :tsvector, comment: "Pre-computed search vector for name matching"

      # Audit fields
      timestamps(type: :utc_datetime_usec, null: false)
    end

    # ========================================================================
    # PRIMARY SPATIAL INDEX - GIST for general spatial queries
    # ========================================================================
    execute """
    CREATE INDEX nga_geonames_location_gist_idx
    ON nga_geonames
    USING GIST (location)
    """

    # ========================================================================
    # SPATIAL INDEXES - Optimized for specific query patterns
    # ========================================================================

    # BRIN index for bulk/streaming data with good spatial locality
    # Excellent for time-series or spatially clustered data
    execute """
    CREATE INDEX nga_geonames_location_brin_idx
    ON nga_geonames
    USING BRIN (location)
    WITH (pages_per_range = 128)
    """

    # Covering index for country-based spatial queries (most common)
    execute """
    CREATE INDEX nga_geonames_country_location_idx
    ON nga_geonames (country_code, feature_class)
    INCLUDE (name, population, location)
    """

    # ========================================================================
    # PERFORMANCE INDEXES - Standard B-tree for common queries
    # ========================================================================

    # Unique constraint on NGA feature ID
    create unique_index(:nga_geonames, [:feature_id], name: :nga_geonames_feature_id_unique_idx)

    # Composite index for administrative hierarchy queries
    create index(:nga_geonames, [:country_code, :admin1_code, :admin2_code],
             name: :nga_geonames_admin_hierarchy_idx
           )

    # Index for population-based queries (cities, urban areas)
    create index(:nga_geonames, [:feature_class, :population],
             where: "population IS NOT NULL AND population > 0",
             name: :nga_geonames_populated_places_idx
           )

    # Partial index for major cities (hot query path)
    create index(:nga_geonames, [:country_code, :population, :name],
             where: "feature_class = 'P' AND population > 100000",
             name: :nga_geonames_major_cities_idx
           )

    # Index for timezone-based queries
    create index(:nga_geonames, [:timezone],
             where: "timezone IS NOT NULL",
             name: :nga_geonames_timezone_idx
           )

    # ========================================================================
    # FULL-TEXT SEARCH INDEXES
    # ========================================================================

    # GIN index for full-text search on names
    execute """
    CREATE INDEX nga_geonames_search_vector_idx
    ON nga_geonames
    USING GIN (search_vector)
    """

    # Trigram index for fuzzy name matching
    execute """
    CREATE INDEX nga_geonames_name_trgm_idx
    ON nga_geonames
    USING GIN (name gin_trgm_ops)
    """

    execute """
    CREATE INDEX nga_geonames_ascii_name_trgm_idx
    ON nga_geonames
    USING GIN (ascii_name gin_trgm_ops)
    """

    # ========================================================================
    # TRIGGER FOR AUTOMATIC SEARCH VECTOR UPDATE
    # ========================================================================
    execute """
    CREATE OR REPLACE FUNCTION nga_geonames_search_vector_update()
    RETURNS TRIGGER AS $$
    BEGIN
      NEW.search_vector :=
        setweight(to_tsvector('english', COALESCE(NEW.name, '')), 'A') ||
        setweight(to_tsvector('english', COALESCE(NEW.ascii_name, '')), 'B') ||
        setweight(to_tsvector('english', COALESCE(NEW.alternate_names, '')), 'C') ||
        setweight(to_tsvector('english', COALESCE(NEW.country_name, '')), 'D');
      RETURN NEW;
    END;
    $$ LANGUAGE plpgsql;
    """

    execute """
    CREATE TRIGGER nga_geonames_search_vector_trigger
    BEFORE INSERT OR UPDATE ON nga_geonames
    FOR EACH ROW
    EXECUTE FUNCTION nga_geonames_search_vector_update();
    """

    # ========================================================================
    # ALTERNATE NAMES TABLE - Normalized structure for complex cases
    # ========================================================================
    create table(:nga_geonames_alternate_names, primary_key: false) do
      add :id, :bigserial, primary_key: true

      add :geoname_id, references(:nga_geonames, type: :bigint, on_delete: :delete_all),
        null: false

      add :alternate_name, :string, null: false
      add :language_code, :string, size: 7, comment: "ISO 639 language code"
      add :is_preferred, :boolean, default: false
      add :is_short, :boolean, default: false
      add :is_historic, :boolean, default: false

      timestamps(type: :utc_datetime_usec, null: false)
    end

    create index(:nga_geonames_alternate_names, [:geoname_id])
    create index(:nga_geonames_alternate_names, [:alternate_name])
    create index(:nga_geonames_alternate_names, [:language_code])

    execute """
    CREATE INDEX nga_geonames_alternate_names_trgm_idx
    ON nga_geonames_alternate_names
    USING GIN (alternate_name gin_trgm_ops)
    """

    # ========================================================================
    # SPATIAL RELATIONSHIPS TABLE - For complex polygons and boundaries
    # ========================================================================
    create table(:nga_geonames_boundaries, primary_key: false) do
      add :id, :bigserial, primary_key: true

      add :geoname_id, references(:nga_geonames, type: :bigint, on_delete: :delete_all),
        null: false

      add :boundary_type, :string, null: false, comment: "administrative, postal, natural"
      add :geometry, :geometry, null: false, comment: "POLYGON or MULTIPOLYGON geometry"
      add :area_sqkm, :decimal, precision: 15, scale: 2
      add :perimeter_km, :decimal, precision: 15, scale: 2

      timestamps(type: :utc_datetime_usec, null: false)
    end

    execute """
    CREATE INDEX nga_geonames_boundaries_geometry_gist_idx
    ON nga_geonames_boundaries
    USING GIST (geometry)
    """

    create index(:nga_geonames_boundaries, [:geoname_id])
    create index(:nga_geonames_boundaries, [:boundary_type])

    # ========================================================================
    # IMPORT STATISTICS TABLE - Track bulk loading performance
    # ========================================================================
    create table(:nga_geonames_import_batches, primary_key: false) do
      add :id, :uuid, primary_key: true
      add :batch_name, :string, null: false
      add :source_file, :string
      add :total_records, :bigint, default: 0
      add :successful_records, :bigint, default: 0
      add :failed_records, :bigint, default: 0
      add :processing_time_ms, :bigint
      add :status, :string, default: "pending", null: false
      add :error_log, :text
      add :metadata, :map, default: %{}

      timestamps(type: :utc_datetime_usec, null: false)
    end

    create index(:nga_geonames_import_batches, [:status])
    create index(:nga_geonames_import_batches, [:inserted_at])

    # ========================================================================
    # MATERIALIZED VIEW - Pre-computed statistics for dashboards
    # ========================================================================
    execute """
    CREATE MATERIALIZED VIEW nga_geonames_country_stats AS
    SELECT
      country_code,
      country_name,
      feature_class,
      COUNT(*) as feature_count,
      SUM(CASE WHEN population IS NOT NULL THEN 1 ELSE 0 END) as populated_count,
      SUM(population) as total_population,
      AVG(population) FILTER (WHERE population > 0) as avg_population,
      MIN(elevation_meters) as min_elevation,
      MAX(elevation_meters) as max_elevation,
      ST_Extent(location) as bounding_box,
      MAX(updated_at) as last_updated
    FROM nga_geonames
    GROUP BY country_code, country_name, feature_class
    """

    create index(:nga_geonames_country_stats, [:country_code])
    create index(:nga_geonames_country_stats, [:feature_class])

    # ========================================================================
    # HELPER FUNCTIONS - Common spatial operations
    # ========================================================================

    # Function: Find nearest cities to a point
    execute """
    CREATE OR REPLACE FUNCTION nga_find_nearest_cities(
      search_lat DECIMAL,
      search_lon DECIMAL,
      max_distance_km DECIMAL DEFAULT 100,
      limit_count INTEGER DEFAULT 10
    )
    RETURNS TABLE (
      id BIGINT,
      name TEXT,
      country_code TEXT,
      population BIGINT,
      distance_km DECIMAL,
      latitude DECIMAL,
      longitude DECIMAL
    ) AS $$
    BEGIN
      RETURN QUERY
      SELECT
        g.id,
        g.name::TEXT,
        g.country_code::TEXT,
        g.population,
        (ST_Distance(
          g.location::geography,
          ST_SetSRID(ST_MakePoint(search_lon, search_lat), 4326)::geography
        ) / 1000.0)::DECIMAL as distance_km,
        g.latitude,
        g.longitude
      FROM nga_geonames g
      WHERE g.feature_class = 'P'
        AND ST_DWithin(
          g.location::geography,
          ST_SetSRID(ST_MakePoint(search_lon, search_lat), 4326)::geography,
          max_distance_km * 1000
        )
      ORDER BY g.location <-> ST_SetSRID(ST_MakePoint(search_lon, search_lat), 4326)
      LIMIT limit_count;
    END;
    $$ LANGUAGE plpgsql STABLE;
    """

    # Function: Find places within bounding box
    execute """
    CREATE OR REPLACE FUNCTION nga_find_in_bbox(
      min_lat DECIMAL,
      min_lon DECIMAL,
      max_lat DECIMAL,
      max_lon DECIMAL,
      feature_class_filter feature_class DEFAULT NULL
    )
    RETURNS TABLE (
      id BIGINT,
      name TEXT,
      feature_class feature_class,
      latitude DECIMAL,
      longitude DECIMAL,
      population BIGINT
    ) AS $$
    BEGIN
      RETURN QUERY
      SELECT
        g.id,
        g.name::TEXT,
        g.feature_class,
        g.latitude,
        g.longitude,
        g.population
      FROM nga_geonames g
      WHERE ST_Within(
        g.location,
        ST_MakeEnvelope(min_lon, min_lat, max_lon, max_lat, 4326)
      )
        AND (feature_class_filter IS NULL OR g.feature_class = feature_class_filter)
      ORDER BY g.population DESC NULLS LAST;
    END;
    $$ LANGUAGE plpgsql STABLE;
    """

    # Function: Calculate distance between two cities
    execute """
    CREATE OR REPLACE FUNCTION nga_distance_between_cities(
      city1_id BIGINT,
      city2_id BIGINT
    )
    RETURNS DECIMAL AS $$
    DECLARE
      distance_km DECIMAL;
    BEGIN
      SELECT
        ST_Distance(g1.location::geography, g2.location::geography) / 1000.0
      INTO distance_km
      FROM nga_geonames g1
      CROSS JOIN nga_geonames g2
      WHERE g1.id = city1_id
        AND g2.id = city2_id;

      RETURN distance_km;
    END;
    $$ LANGUAGE plpgsql STABLE;
    """

    # Function: Refresh materialized view
    execute """
    CREATE OR REPLACE FUNCTION nga_refresh_country_stats()
    RETURNS VOID AS $$
    BEGIN
      REFRESH MATERIALIZED VIEW CONCURRENTLY nga_geonames_country_stats;
    END;
    $$ LANGUAGE plpgsql;
    """

    # ========================================================================
    # COMMENTS - Documentation for DBAs and developers
    # ========================================================================
    execute """
    COMMENT ON TABLE nga_geonames IS
    'NGA GeoNames database - 4+ million geolocated cities and features worldwide.
    Optimized for high-performance spatial queries with PostGIS.

    Query Performance Tips:
    - Use ST_DWithin for radius searches (uses spatial index)
    - Use <-> operator for KNN (k-nearest neighbor) queries
    - Use ST_Within for polygon containment queries
    - Filter by country_code first for best performance
    - Use feature_class to narrow down feature types

    Maintenance:
    - Run VACUUM ANALYZE after bulk imports
    - Refresh materialized view: SELECT nga_refresh_country_stats()
    - Monitor index usage: pg_stat_user_indexes
    '
    """

    execute """
    COMMENT ON COLUMN nga_geonames.location IS
    'PostGIS POINT geometry in WGS84 (SRID 4326).
    Format: POINT(longitude latitude)
    Indexed with GIST for spatial queries and BRIN for bulk operations.'
    """

    execute """
    COMMENT ON COLUMN nga_geonames.search_vector IS
    'Pre-computed full-text search vector for name matching.
    Automatically updated by trigger on INSERT/UPDATE.
    Use: WHERE search_vector @@ to_tsquery(''english'', ''search terms'')'
    """
  end

  def down do
    # Drop functions
    execute "DROP FUNCTION IF EXISTS nga_refresh_country_stats()"
    execute "DROP FUNCTION IF EXISTS nga_distance_between_cities(BIGINT, BIGINT)"

    execute "DROP FUNCTION IF EXISTS nga_find_in_bbox(DECIMAL, DECIMAL, DECIMAL, DECIMAL, feature_class)"

    execute "DROP FUNCTION IF EXISTS nga_find_nearest_cities(DECIMAL, DECIMAL, DECIMAL, INTEGER)"

    # Drop materialized view
    execute "DROP MATERIALIZED VIEW IF EXISTS nga_geonames_country_stats"

    # Drop tables (in reverse order due to foreign keys)
    drop table(:nga_geonames_import_batches)
    drop table(:nga_geonames_boundaries)
    drop table(:nga_geonames_alternate_names)

    # Drop trigger and function
    execute "DROP TRIGGER IF EXISTS nga_geonames_search_vector_trigger ON nga_geonames"
    execute "DROP FUNCTION IF EXISTS nga_geonames_search_vector_update()"

    drop table(:nga_geonames)

    # Drop enum types
    execute "DROP TYPE IF EXISTS data_source"
    execute "DROP TYPE IF EXISTS feature_class"

    # Note: We don't drop PostGIS extensions as they might be used by other tables
    # execute "DROP EXTENSION IF EXISTS pg_trgm"
    # execute "DROP EXTENSION IF EXISTS fuzzystrmatch"
    # execute "DROP EXTENSION IF EXISTS postgis_topology"
    # execute "DROP EXTENSION IF EXISTS postgis"
  end
end
