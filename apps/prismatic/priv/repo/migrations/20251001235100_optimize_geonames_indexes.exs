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
    WHERE deleted_at IS NULL
    """

    # Spatial index for geographic queries using PostGIS
    # Use case: "Find all places within 50km of Prague"
    execute """
    CREATE INDEX CONCURRENTLY IF NOT EXISTS idx_nga_geonames_geom
    ON nga_geonames USING GIST (geom)
    WHERE geom IS NOT NULL AND deleted_at IS NULL
    """

    # Full-text search index using trigrams for fuzzy matching
    # Use case: "Find places with names similar to 'Prag'"
    execute """
    CREATE INDEX CONCURRENTLY IF NOT EXISTS idx_nga_geonames_name_trgm
    ON nga_geonames USING GIN (name gin_trgm_ops)
    WHERE deleted_at IS NULL
    """

    # Partial index for active records sorted by update time
    # Use case: "Show recently updated places"
    execute """
    CREATE INDEX CONCURRENTLY IF NOT EXISTS idx_nga_geonames_active_updated
    ON nga_geonames(updated_at DESC)
    WHERE deleted_at IS NULL
    """

    # Composite index for population-based queries
    # Use case: "Find largest cities in a country"
    execute """
    CREATE INDEX CONCURRENTLY IF NOT EXISTS idx_nga_geonames_country_population
    ON nga_geonames(country_code, population DESC)
    WHERE deleted_at IS NULL AND population > 0
    """

    # Index for administrative hierarchy queries
    # Use case: "Find all places in a specific admin division"
    execute """
    CREATE INDEX CONCURRENTLY IF NOT EXISTS idx_nga_geonames_admin_hierarchy
    ON nga_geonames(country_code, admin1_code, admin2_code)
    WHERE deleted_at IS NULL
    """
  end

  def down do
    execute "DROP INDEX CONCURRENTLY IF EXISTS idx_nga_geonames_admin_hierarchy"
    execute "DROP INDEX CONCURRENTLY IF EXISTS idx_nga_geonames_country_population"
    execute "DROP INDEX CONCURRENTLY IF EXISTS idx_nga_geonames_active_updated"
    execute "DROP INDEX CONCURRENTLY IF EXISTS idx_nga_geonames_name_trgm"
    execute "DROP INDEX CONCURRENTLY IF EXISTS idx_nga_geonames_geom"
    execute "DROP INDEX CONCURRENTLY IF EXISTS idx_nga_geonames_country_feature"
  end
end
