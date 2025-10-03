defmodule Prismatic.Repo.Migrations.CreateGeoNames do
  use Ecto.Migration

  def up do
    # Ensure PostGIS extension is available
    execute "CREATE EXTENSION IF NOT EXISTS postgis"
    execute "CREATE EXTENSION IF NOT EXISTS pg_trgm"

    # Create geo_names table
    create table(:geo_names, primary_key: false) do
      add :id, :uuid, primary_key: true, default: fragment("gen_random_uuid()")

      # Core identification
      add :geoname_id, :integer, null: false, comment: "NGA GeoNames ID"
      add :name, :string, null: false, comment: "Primary name in local language"
      add :ascii_name, :string, null: false, comment: "ASCII transliteration of name"

      add :alternate_names, {:array, :string},
        default: [],
        comment: "Alternate names and spellings"

      # Spatial data - PostGIS geography type (WGS84)
      add :location, :geography, null: true, comment: "PostGIS geography point (SRID 4326)"

      # Classification
      add :feature_class, :string, null: false, comment: "Feature class (A/P/H/L/R/S/T/U/V)"
      add :feature_code, :string, null: false, comment: "Specific feature code"
      add :country_code, :string, null: false, comment: "ISO 3166-1 alpha-2 country code"

      # Administrative hierarchy
      add :cc2, {:array, :string}, default: [], comment: "Alternate country codes"
      add :admin1_code, :string, comment: "First-level administrative division code"
      add :admin2_code, :string, comment: "Second-level administrative division code"
      add :admin3_code, :string, comment: "Third-level administrative division code"
      add :admin4_code, :string, comment: "Fourth-level administrative division code"

      # Demographic and geographic data
      add :population, :integer, comment: "Population if applicable"
      add :elevation, :integer, comment: "Elevation in meters"
      add :dem, :integer, comment: "Digital elevation model"
      add :timezone, :string, comment: "IANA timezone identifier"

      # Metadata
      add :modification_date, :date, comment: "Last modification date from source"
      add :metadata, :map, default: %{}, comment: "Additional metadata"

      timestamps(type: :utc_datetime_usec)
    end

    # Create indexes for optimal query performance

    # Unique index on geoname_id (primary lookup)
    create unique_index(:geo_names, [:geoname_id])

    # GiST spatial index for proximity queries (critical for performance)
    execute """
    CREATE INDEX geo_names_location_gist_idx
    ON geo_names
    USING GIST (location)
    """

    # GIN trigram indexes for fuzzy text search
    execute """
    CREATE INDEX geo_names_name_trgm_idx
    ON geo_names
    USING GIN (name gin_trgm_ops)
    """

    execute """
    CREATE INDEX geo_names_ascii_name_trgm_idx
    ON geo_names
    USING GIN (ascii_name gin_trgm_ops)
    """

    # B-tree indexes for filtering
    create index(:geo_names, [:country_code])
    create index(:geo_names, [:feature_class])
    create index(:geo_names, [:feature_code])
    create index(:geo_names, [:admin1_code])
    create index(:geo_names, [:admin2_code])

    # Composite indexes for common query patterns
    create index(:geo_names, [:country_code, :feature_class])

    create index(:geo_names, [:country_code, :feature_class, :population],
             name: :geo_names_country_class_pop_idx
           )

    # Index for populated places queries
    create index(:geo_names, [:feature_class],
             where: "feature_class = 'P'",
             name: :geo_names_populated_places_idx
           )

    # Partial index for major cities (population > 100k)
    create index(:geo_names, [:country_code, :population],
             where: "population > 100000",
             name: :geo_names_major_cities_idx
           )

    # Create materialized view for country statistics
    execute """
    CREATE MATERIALIZED VIEW geo_names_country_stats AS
    SELECT
      country_code,
      COUNT(*) as total_features,
      COUNT(CASE WHEN feature_class = 'P' THEN 1 END) as populated_places,
      MAX(population) as max_population,
      SUM(population) as total_population
    FROM geo_names
    GROUP BY country_code
    """

    create index(:geo_names_country_stats, [:country_code], unique: true)

    # Create materialized view for feature class statistics
    execute """
    CREATE MATERIALIZED VIEW geo_names_feature_stats AS
    SELECT
      feature_class,
      feature_code,
      COUNT(*) as count,
      AVG(population) FILTER (WHERE population IS NOT NULL) as avg_population
    FROM geo_names
    GROUP BY feature_class, feature_code
    ORDER BY count DESC
    """

    create index(:geo_names_feature_stats, [:feature_class, :feature_code])
  end

  def down do
    # Drop materialized views
    execute "DROP MATERIALIZED VIEW IF EXISTS geo_names_feature_stats"
    execute "DROP MATERIALIZED VIEW IF EXISTS geo_names_country_stats"

    # Drop table (indexes are automatically dropped)
    drop table(:geo_names)
  end
end
