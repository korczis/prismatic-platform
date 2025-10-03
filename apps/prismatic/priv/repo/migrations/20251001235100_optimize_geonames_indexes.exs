defmodule Prismatic.Repo.Migrations.OptimizeGeonamesIndexes do
  use Ecto.Migration

  @moduledoc """
  Optimize NGA GeoNames table with strategic indexes.

  Performance improvements:
  - Composite index for country + feature queries
  - Spatial index for geographic searches
  - Full-text search index for name lookups
  - Partial index for active records only

  All indexes created CONCURRENTLY to avoid locking the table.
  """

  @disable_ddl_transaction true
  @disable_migration_lock true

  def up do
    # Composite index for common query pattern: filter by country and feature class
    # Use case: "Find all schools in Czech Republic"
    execute """
    CREATE INDEX CONCURRENTLY IF NOT EXISTS idx_nga_geonames_country_feature
    ON nga_geonames(country_code, feature_class, feature_code)
    """

    # Spatial index for geographic queries using PostGIS
    # Use case: "Find all places within 50km of Prague"
    # Note: Using 'location' column (not 'geom') as per actual schema
    execute """
    CREATE INDEX CONCURRENTLY IF NOT EXISTS idx_nga_geonames_location
    ON nga_geonames USING GIST (location)
    WHERE location IS NOT NULL
    """

    # Full-text search index using trigrams for fuzzy matching
    # Use case: "Find places with names similar to 'Prag'"
    execute """
    CREATE INDEX CONCURRENTLY IF NOT EXISTS idx_nga_geonames_name_trgm
    ON nga_geonames USING GIN (name gin_trgm_ops)
    """

    # Partial index for records sorted by modification date
    # Use case: "Show recently updated places"
    execute """
    CREATE INDEX CONCURRENTLY IF NOT EXISTS idx_nga_geonames_modification_date
    ON nga_geonames(modification_date DESC)
    WHERE modification_date IS NOT NULL
    """

    # Composite index for population-based queries
    # Use case: "Find largest cities in a country"
    execute """
    CREATE INDEX CONCURRENTLY IF NOT EXISTS idx_nga_geonames_country_population
    ON nga_geonames(country_code, population DESC)
    WHERE population > 0
    """

    # Index for administrative hierarchy queries
    # Use case: "Find all places in a specific admin division"
    execute """
    CREATE INDEX CONCURRENTLY IF NOT EXISTS idx_nga_geonames_admin_hierarchy
    ON nga_geonames(country_code, admin1_code, admin2_code)
    """
  end

  def down do
    execute "DROP INDEX CONCURRENTLY IF EXISTS idx_nga_geonames_admin_hierarchy"
    execute "DROP INDEX CONCURRENTLY IF EXISTS idx_nga_geonames_country_population"
    execute "DROP INDEX CONCURRENTLY IF EXISTS idx_nga_geonames_modification_date"
    execute "DROP INDEX CONCURRENTLY IF EXISTS idx_nga_geonames_name_trgm"
    execute "DROP INDEX CONCURRENTLY IF EXISTS idx_nga_geonames_location"
    execute "DROP INDEX CONCURRENTLY IF EXISTS idx_nga_geonames_country_feature"
  end
end
