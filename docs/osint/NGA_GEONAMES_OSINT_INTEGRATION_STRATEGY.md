# NGA GeoNames OSINT Integration Strategy

**OSINT INTELLIGENCE OPERATIVE - COMPREHENSIVE GEOSPATIAL INTELLIGENCE INTEGRATION**

**Classification**: Strategic Intelligence Architecture
**Priority**: Critical OSINT Enhancement
**Mission**: Integrate NGA GeoNames geospatial intelligence capabilities with existing Prismatic OSINT infrastructure

---

## EXECUTIVE SUMMARY

This document presents a comprehensive strategy for integrating NGA (National Geospatial-Intelligence Agency) GeoNames data as a strategic geospatial intelligence layer within the Prismatic Platform OSINT ecosystem. The integration provides **comprehensive location enrichment, entity geolocation verification, and geospatial correlation capabilities** across all OSINT operations.

### Strategic Value Proposition

- **Entity Location Verification**: Validate and enrich legal entity addresses with authoritative geospatial data
- **IP Geolocation Correlation**: Cross-reference IP allocation data with precise geographic coordinates
- **Cross-Border Intelligence**: Support international investigations with comprehensive global coverage
- **Risk Assessment Enhancement**: Geographic risk factors based on authoritative geopolitical data
- **Pattern Detection**: Identify geographic patterns in entity networks and relationships

---

## 1. OSINT INFRASTRUCTURE ANALYSIS

### 1.1 Existing Intelligence Capabilities

**Current OSINT Architecture** (`apps/prismatic/lib/prismatic/osint/`):

```
OSINT Infrastructure:
├── Czech Legal Intelligence (Czech courts, ISIR, commercial register)
├── Enrichment System (Multi-agent enrichment orchestrator)
├── Investigation Workflows (Investigation orchestration)
├── Sources Management (27,000+ OSINT sources from korczis/data)
└── IP Geolocation (RIR allocation data, PostGIS geographic queries)
```

**Key Integration Points**:

1. **IP Geolocation Tables** (`priv/repo/migrations/20251001160000_create_ip_geolocation_tables.exs`)
   - **Geographic field**: `geo_location geography` (PostGIS Point)
   - **Country association**: `country_code` field
   - **Integration opportunity**: Enrich IP allocations with precise GeoNames coordinates

2. **Czech Courts Database** (`osint/czech_legal/court.ex`)
   - **Location fields**: `city`, `region`, `district`
   - **Address storage**: `address map` (flexible JSONB)
   - **Integration opportunity**: Add GeoNames city/region identifiers for precise location

3. **Enrichment Orchestrator** (`osint/enrichment/orchestrator.ex`)
   - **Multi-agent architecture**: Coordinator, researcher, legal, technical, use case, validator agents
   - **Batch processing**: Concurrent processing with backpressure management
   - **Integration opportunity**: Add geolocation enrichment agent

4. **Reference Data System** (`reference_data/loader.ex`)
   - **Preload datasets**: Country info from korczis/data submodule
   - **ETS caching**: High-performance in-memory caching
   - **Integration opportunity**: Add GeoNames as preloaded reference dataset

### 1.2 Database Architecture

**PostgreSQL with PostGIS Extensions**:

```sql
-- Already enabled in IP geolocation migration
CREATE EXTENSION IF NOT EXISTS postgis;
CREATE EXTENSION IF NOT EXISTS btree_gist;
CREATE EXTENSION IF NOT EXISTS pg_trgm;

-- Geographic data type support
-- POINT(longitude, latitude) for precise coordinates
-- GEOGRAPHY type for accurate distance calculations
```

**Performance Capabilities**:
- **GiST indexes**: Spatial indexing for fast geographic queries
- **Geography calculations**: Distance, containment, proximity queries
- **Full-text search**: pg_trgm for fuzzy name matching

---

## 2. NGA GEONAMES DATA STRUCTURE

### 2.1 Core GeoNames Dataset

**Source**: [GeoNames Download Server](http://download.geonames.org/export/dump/)

**Primary Files**:

| File | Records | Size | Description |
|------|---------|------|-------------|
| `allCountries.txt` | 12M+ | ~1.5GB | Complete worldwide dataset |
| `cities15000.txt` | 25,000+ | ~5MB | Cities with population > 15,000 |
| `cities5000.txt` | 50,000+ | ~10MB | Cities with population > 5,000 |
| `countryInfo.txt` | 250+ | ~250KB | Country metadata |
| `admin1CodesASCII.txt` | 4,800+ | ~200KB | First-level administrative divisions |
| `admin2Codes.txt` | 47,000+ | ~2MB | Second-level administrative divisions |

**Data Format** (Tab-separated):

```
geonameid         : 12M+ unique identifiers
name              : Name of geographical feature
asciiname         : ASCII version of name
alternatenames    : Comma-separated alternate names
latitude          : Decimal degrees (WGS84)
longitude         : Decimal degrees (WGS84)
feature_class     : Major category (A=administrative, P=populated place, etc.)
feature_code      : Detailed classification (PPL=populated place, ADM1=first-level admin, etc.)
country_code      : ISO 3166-1 alpha-2 country code
cc2               : Alternate country codes
admin1_code       : First-level administrative division code
admin2_code       : Second-level administrative division code
admin3_code       : Third-level administrative division code
admin4_code       : Fourth-level administrative division code
population        : Population count
elevation         : Elevation in meters
dem               : Digital elevation model (SRTM3 or GTOPO30)
timezone          : Timezone identifier (IANA)
modification_date : Last modification date
```

### 2.2 Feature Classification System

**Feature Classes**:

- **A**: Administrative boundary (country, state, region, etc.)
- **P**: Populated place (city, village, town, etc.)
- **H**: Hydrographic (stream, lake, bay, etc.)
- **L**: Area (parks, area, etc.)
- **R**: Roads, railroads
- **S**: Sites (spot, building, farm, etc.)
- **T**: Mountain, hill, rock, etc.
- **U**: Undersea features
- **V**: Vegetation

**Key Feature Codes for OSINT**:

- **PCLI**: Independent political entity (country)
- **ADM1**: First-order administrative division (state, province)
- **ADM2**: Second-order administrative division (county, district)
- **PPLA**: Seat of first-order administrative division
- **PPLC**: Capital of political entity
- **PPL**: Populated place (generic)

### 2.3 Data Update Frequency

- **Daily updates**: `modifications-YYYY-MM-DD.txt`
- **Deletes**: `deletes-YYYY-MM-DD.txt`
- **Alternate names updates**: `alternateNamesModifications-YYYY-MM-DD.txt`

---

## 3. DATABASE SCHEMA DESIGN

### 3.1 Core GeoNames Tables

```elixir
defmodule Prismatic.Repo.Migrations.CreateGeonamesTables do
  use Ecto.Migration

  def up do
    # Enable required extensions (already enabled in IP geolocation migration)
    # execute "CREATE EXTENSION IF NOT EXISTS postgis"
    # execute "CREATE EXTENSION IF NOT EXISTS btree_gist"
    # execute "CREATE EXTENSION IF NOT EXISTS pg_trgm"

    # Core GeoNames features table
    create table(:geonames_features, primary_key: false) do
      add :id, :uuid, primary_key: true, default: fragment("gen_random_uuid()")

      # GeoNames identification
      add :geonameid, :bigint, null: false, comment: "GeoNames unique identifier"
      add :name, :string, null: false
      add :asciiname, :string, null: false
      add :alternatenames, :text, comment: "Comma-separated alternate names"

      # Geographic coordinates (PostGIS)
      add :location, :geography, null: false, comment: "Point(longitude, latitude)"
      add :latitude, :decimal, precision: 10, scale: 7, null: false
      add :longitude, :decimal, precision: 10, scale: 7, null: false

      # Feature classification
      add :feature_class, :string, size: 1, null: false
      add :feature_code, :string, size: 10, null: false

      # Administrative hierarchy
      add :country_code, :string, size: 2, null: false
      add :cc2, :string, comment: "Alternate country codes"
      add :admin1_code, :string, comment: "First-level administrative division"
      add :admin2_code, :string, comment: "Second-level administrative division"
      add :admin3_code, :string, comment: "Third-level administrative division"
      add :admin4_code, :string, comment: "Fourth-level administrative division"

      # Additional metadata
      add :population, :bigint, default: 0
      add :elevation, :integer, comment: "Elevation in meters"
      add :dem, :integer, comment: "Digital elevation model"
      add :timezone, :string
      add :modification_date, :date

      # Metadata
      add :metadata, :map, default: %{}

      timestamps(type: :utc_datetime_usec)
    end

    # Indexes for high-performance queries
    create unique_index(:geonames_features, [:geonameid])
    create index(:geonames_features, [:country_code])
    create index(:geonames_features, [:feature_class])
    create index(:geonames_features, [:feature_code])
    create index(:geonames_features, [:admin1_code])
    create index(:geonames_features, [:admin2_code])
    create index(:geonames_features, [:population])

    # Full-text search index on names
    execute """
    CREATE INDEX geonames_features_name_trgm_idx
    ON geonames_features
    USING gin (name gin_trgm_ops)
    """

    execute """
    CREATE INDEX geonames_features_asciiname_trgm_idx
    ON geonames_features
    USING gin (asciiname gin_trgm_ops)
    """

    # Spatial index for geographic queries
    execute """
    CREATE INDEX geonames_features_location_gist_idx
    ON geonames_features
    USING GIST (location)
    """

    # Composite indexes for common query patterns
    create index(:geonames_features, [:country_code, :feature_class])
    create index(:geonames_features, [:country_code, :admin1_code])
    create index(:geonames_features, [:feature_class, :population])

    # Administrative divisions lookup table
    create table(:geonames_admin_divisions, primary_key: false) do
      add :id, :uuid, primary_key: true, default: fragment("gen_random_uuid()")

      add :code, :string, null: false, comment: "Full administrative code (country.admin1[.admin2])"
      add :name, :string, null: false
      add :asciiname, :string, null: false
      add :geonameid, :bigint, null: false
      add :country_code, :string, size: 2, null: false
      add :admin_level, :integer, null: false, comment: "1 or 2"

      add :metadata, :map, default: %{}

      timestamps(type: :utc_datetime_usec)
    end

    create unique_index(:geonames_admin_divisions, [:code])
    create index(:geonames_admin_divisions, [:country_code])
    create index(:geonames_admin_divisions, [:admin_level])
    create index(:geonames_admin_divisions, [:geonameid])

    # Country information table
    create table(:geonames_countries, primary_key: false) do
      add :id, :uuid, primary_key: true, default: fragment("gen_random_uuid()")

      add :iso_alpha2, :string, size: 2, null: false
      add :iso_alpha3, :string, size: 3, null: false
      add :iso_numeric, :integer, null: false
      add :fips_code, :string, size: 2
      add :name, :string, null: false
      add :capital, :string
      add :area_sq_km, :decimal, precision: 15, scale: 2
      add :population, :bigint
      add :continent, :string, size: 2
      add :tld, :string
      add :currency_code, :string, size: 3
      add :currency_name, :string
      add :phone_prefix, :string
      add :postal_code_format, :string
      add :postal_code_regex, :string
      add :languages, {:array, :string}, default: []
      add :geonameid, :bigint
      add :neighbors, {:array, :string}, default: [], comment: "Array of ISO country codes"
      add :equivalent_fips_code, :string

      add :metadata, :map, default: %{}

      timestamps(type: :utc_datetime_usec)
    end

    create unique_index(:geonames_countries, [:iso_alpha2])
    create unique_index(:geonames_countries, [:iso_alpha3])
    create index(:geonames_countries, [:continent])
    create index(:geonames_countries, [:geonameid])

    # Alternate names table (for multilingual support and fuzzy matching)
    create table(:geonames_alternate_names, primary_key: false) do
      add :id, :uuid, primary_key: true, default: fragment("gen_random_uuid()")

      add :alternate_name_id, :bigint, null: false
      add :geonameid, :bigint, null: false
      add :iso_language, :string, size: 7
      add :alternate_name, :string, null: false
      add :is_preferred_name, :boolean, default: false
      add :is_short_name, :boolean, default: false
      add :is_colloquial, :boolean, default: false
      add :is_historic, :boolean, default: false

      add :from_period, :string
      add :to_period, :string

      add :metadata, :map, default: %{}

      timestamps(type: :utc_datetime_usec)
    end

    create unique_index(:geonames_alternate_names, [:alternate_name_id])
    create index(:geonames_alternate_names, [:geonameid])
    create index(:geonames_alternate_names, [:iso_language])
    create index(:geonames_alternate_names, [:is_preferred_name])

    # Full-text search on alternate names
    execute """
    CREATE INDEX geonames_alternate_names_name_trgm_idx
    ON geonames_alternate_names
    USING gin (alternate_name gin_trgm_ops)
    """
  end

  def down do
    drop table(:geonames_alternate_names)
    drop table(:geonames_countries)
    drop table(:geonames_admin_divisions)
    drop table(:geonames_features)
  end
end
```

### 3.2 Integration Extension Tables

```elixir
# Add GeoNames enrichment to existing tables

# Czech Courts - GeoNames Integration
alter table(:czech_courts) do
  add :geonames_city_id, :bigint, comment: "GeoNames ID for city"
  add :geonames_region_id, :bigint, comment: "GeoNames ID for admin region"
  add :geonames_location, :geography, comment: "Precise court location from GeoNames"
end

create index(:czech_courts, [:geonames_city_id])
create index(:czech_courts, [:geonames_region_id])

execute """
CREATE INDEX czech_courts_geonames_location_gist_idx
ON czech_courts
USING GIST (geonames_location)
"""

# IP Allocations - GeoNames Integration
alter table(:ip_allocations) do
  add :geonames_city_id, :bigint, comment: "GeoNames ID for primary city"
  add :geonames_admin1_id, :bigint, comment: "GeoNames ID for admin1 division"
end

create index(:ip_allocations, [:geonames_city_id])
create index(:ip_allocations, [:geonames_admin1_id])

# OSINT Investigations - Geographic Tracking
alter table(:osint_investigations) do
  add :primary_location_id, :bigint, comment: "Primary GeoNames location for investigation"
  add :location_ids, {:array, :bigint}, default: [], comment: "All GeoNames locations involved"
  add :investigation_boundary, :geography, comment: "Geographic boundary (polygon) for investigation"
end

create index(:osint_investigations, [:primary_location_id])
create index(:osint_investigations, [:location_ids], using: :gin)
```

---

## 4. OSINT ENRICHMENT WORKFLOWS

### 4.1 Geolocation Enrichment Agent

```elixir
defmodule Prismatic.OSINT.Enrichment.Agents.GeoLocationAgent do
  @moduledoc """
  Specialized OSINT enrichment agent for geolocation intelligence using NGA GeoNames.

  Capabilities:
  - Entity address geocoding and standardization
  - Location verification and validation
  - Administrative hierarchy resolution
  - Proximity analysis and geographic clustering
  - Cross-border relationship detection
  """

  use Prismatic.OSINT.Enrichment.Agents.BaseAgent

  alias Prismatic.OSINT.GeoNames.{Lookup, Geocoder, Validator}

  @impl true
  def enrich(entity, context, _opts) do
    {:ok, %{
      entity_type: entity_type,
      location_data: location_data
    }} = extract_location_info(entity)

    # Multi-stage geolocation enrichment
    with {:ok, geocoded} <- geocode_location(location_data),
         {:ok, validated} <- validate_location(geocoded, context),
         {:ok, hierarchy} <- resolve_admin_hierarchy(geocoded),
         {:ok, proximity} <- analyze_proximity(geocoded, context) do

      enriched = %{
        geonames_feature: geocoded,
        administrative_hierarchy: hierarchy,
        validation_status: validated,
        proximity_intelligence: proximity,
        enrichment_timestamp: DateTime.utc_now(),
        confidence_score: calculate_confidence(geocoded, validated)
      }

      {:ok, enriched}
    else
      {:error, reason} -> {:error, {:geolocation_enrichment_failed, reason}}
    end
  end

  defp geocode_location(%{city: city, country_code: country}) do
    Geocoder.lookup_city(city, country, [
      feature_codes: ["PPLA", "PPLA2", "PPL"],
      min_population: 5000,
      fuzzy_match: true
    ])
  end

  defp geocode_location(%{address: full_address, country_code: country}) do
    Geocoder.parse_address(full_address, country, [
      extract_city: true,
      extract_admin1: true,
      validate_components: true
    ])
  end

  defp validate_location(geocoded, context) do
    Validator.validate([
      {:coordinate_bounds, geocoded.location},
      {:admin_hierarchy, geocoded.admin_codes},
      {:population_threshold, geocoded.population, context[:min_population]},
      {:feature_type, geocoded.feature_code, context[:allowed_feature_codes]}
    ])
  end

  defp resolve_admin_hierarchy(geocoded) do
    Lookup.get_admin_hierarchy(
      geocoded.country_code,
      geocoded.admin1_code,
      geocoded.admin2_code
    )
  end

  defp analyze_proximity(geocoded, context) do
    case context[:proximity_targets] do
      nil -> {:ok, %{}}
      targets ->
        Lookup.find_nearby_features(
          geocoded.location,
          targets,
          radius_km: context[:proximity_radius] || 50
        )
    end
  end

  defp calculate_confidence(geocoded, validation) do
    base_score = 0.5

    base_score
    |> boost_if(geocoded.population > 10_000, 0.1)
    |> boost_if(geocoded.feature_code in ["PPLA", "PPLA2", "PPLC"], 0.15)
    |> boost_if(validation.all_checks_passed?, 0.2)
    |> boost_if(geocoded.modification_date > Date.add(Date.utc_today(), -365), 0.05)
  end

  defp boost_if(score, true, amount), do: min(1.0, score + amount)
  defp boost_if(score, false, _amount), do: score
end
```

### 4.2 Integration with Existing Enrichment Orchestrator

```elixir
# Update apps/prismatic/lib/prismatic/osint/enrichment/orchestrator.ex

defmodule Prismatic.OSINT.Enrichment.Orchestrator do
  # ... existing code ...

  alias Prismatic.OSINT.Enrichment.Agents.{
    Coordinator,
    Researcher,
    Legal,
    Technical,
    UseCase,
    Validator,
    GeoLocationAgent  # NEW: Add geolocation agent
  }

  @agent_pipeline [
    {Coordinator, priority: :critical},
    {GeoLocationAgent, priority: :high},  # NEW: Execute early for location context
    {Researcher, priority: :normal},
    {Legal, priority: :normal},
    {Technical, priority: :normal},
    {UseCase, priority: :normal},
    {Validator, priority: :critical}
  ]

  # ... rest of existing code ...
end
```

### 4.3 Geolocation Use Cases

#### Use Case 1: Czech Court Geolocation Enrichment

```elixir
# Enrich all Czech courts with precise GeoNames data

defmodule Prismatic.OSINT.Tasks.EnrichCzechCourtsLocation do
  alias Prismatic.OSINT.{CzechLegal.Court, GeoNames.Geocoder}
  alias Prismatic.Repo

  def run(opts \\ []) do
    batch_size = Keyword.get(opts, :batch_size, 10)
    dry_run = Keyword.get(opts, :dry_run, false)

    Court
    |> where([c], is_nil(c.geonames_city_id))
    |> Repo.all()
    |> Enum.chunk_every(batch_size)
    |> Enum.each(fn batch ->
      results = Task.async_stream(batch, &enrich_court/1, timeout: 30_000)
                |> Enum.to_list()

      unless dry_run do
        Enum.each(results, &save_enrichment/1)
      end

      Process.sleep(2_000)  # Rate limiting
    end)
  end

  defp enrich_court(court) do
    with {:ok, geonames_city} <- Geocoder.lookup_city(court.city, "CZ", fuzzy: true),
         {:ok, geonames_region} <- Geocoder.lookup_admin1(court.region, "CZ") do

      {court, %{
        geonames_city_id: geonames_city.geonameid,
        geonames_region_id: geonames_region.geonameid,
        geonames_location: geonames_city.location,
        enrichment_confidence: calculate_match_confidence(court, geonames_city)
      }}
    else
      {:error, reason} ->
        Logger.warning("Failed to enrich court #{court.name}: #{inspect(reason)}")
        {court, nil}
    end
  end

  defp calculate_match_confidence(court, geonames_city) do
    # Compare court.city with geonames_city.name
    name_similarity = String.jaro_distance(
      String.downcase(court.city),
      String.downcase(geonames_city.name)
    )

    # Factor in population (larger cities = higher confidence)
    population_factor = if geonames_city.population > 50_000, do: 0.1, else: 0.0

    # Exact match boost
    exact_match_boost = if court.city == geonames_city.name, do: 0.2, else: 0.0

    min(1.0, name_similarity + population_factor + exact_match_boost)
  end
end
```

#### Use Case 2: IP Geolocation Enrichment

```elixir
defmodule Prismatic.OSINT.Tasks.EnrichIPGeolocation do
  alias Prismatic.Repo
  alias Prismatic.OSINT.GeoNames.Lookup

  def enrich_allocation(ip_allocation) do
    # Already has country_code from RIR data
    # Enrich with city-level precision from GeoNames

    with {:ok, country_capital} <- Lookup.get_country_capital(ip_allocation.country_code),
         {:ok, major_cities} <- Lookup.get_major_cities(ip_allocation.country_code, limit: 10) do

      # Strategy: If no specific city info, default to capital
      # More sophisticated: Use organization name to infer city
      enriched_location = determine_likely_location(
        ip_allocation,
        country_capital,
        major_cities
      )

      update_allocation(ip_allocation, enriched_location)
    end
  end

  defp determine_likely_location(allocation, capital, major_cities) do
    # Extract city hints from organization name
    org_name_lower = String.downcase(allocation.organization.name || "")

    # Check if any major city name appears in organization name
    city_match = Enum.find(major_cities, fn city ->
      city_name_lower = String.downcase(city.name)
      String.contains?(org_name_lower, city_name_lower)
    end)

    city_match || capital  # Default to capital if no match
  end
end
```

#### Use Case 3: Investigation Geographic Boundary

```elixir
defmodule Prismatic.OSINT.Tasks.DefineInvestigationBoundary do
  alias Prismatic.OSINT.{Investigation, GeoNames.Lookup}

  def define_boundary(investigation_id) do
    investigation = Repo.get!(Investigation, investigation_id)

    # Collect all location mentions from investigation entities
    location_ids = collect_entity_locations(investigation)

    # Fetch GeoNames features
    features = Lookup.get_features_by_ids(location_ids)

    # Calculate geographic boundary (convex hull)
    boundary = calculate_convex_hull(features)

    # Update investigation
    investigation
    |> Investigation.changeset(%{
      location_ids: location_ids,
      investigation_boundary: boundary,
      primary_location_id: identify_primary_location(features)
    })
    |> Repo.update()
  end

  defp calculate_convex_hull(features) do
    # PostGIS convex hull calculation
    coordinates = Enum.map(features, fn f -> {f.longitude, f.latitude} end)

    query = """
    SELECT ST_AsText(
      ST_ConvexHull(
        ST_Collect(
          ARRAY[#{build_point_array(coordinates)}]::geography[]
        )
      )
    )
    """

    {:ok, %{rows: [[wkt]]}} = Repo.query(query)
    wkt
  end
end
```

---

## 5. QUERY PATTERNS & INTELLIGENCE OPERATIONS

### 5.1 Core OSINT Query Patterns

```elixir
defmodule Prismatic.OSINT.GeoNames.Lookup do
  @moduledoc """
  High-performance GeoNames query patterns for OSINT intelligence operations.
  """

  alias Prismatic.Repo
  alias Prismatic.OSINT.GeoNames.{Feature, Country, AdminDivision}

  @doc """
  Find city by name with fuzzy matching.

  ## Options
  - `:country_code` - Limit to specific country
  - `:min_population` - Minimum population threshold
  - `:feature_codes` - Allowed feature codes (default: ["PPLA", "PPLA2", "PPL"])
  - `:limit` - Maximum results (default: 10)
  """
  def lookup_city(city_name, country_code, opts \\ []) do
    min_population = Keyword.get(opts, :min_population, 5000)
    feature_codes = Keyword.get(opts, :feature_codes, ["PPLA", "PPLA2", "PPL"])
    limit = Keyword.get(opts, :limit, 10)

    Feature
    |> where([f], f.country_code == ^country_code)
    |> where([f], f.feature_code in ^feature_codes)
    |> where([f], f.population >= ^min_population)
    |> where([f], fragment("similarity(?, ?) > 0.3", f.name, ^city_name))
    |> order_by([f], [
      desc: fragment("similarity(?, ?)", f.name, ^city_name),
      desc: f.population
    ])
    |> limit(^limit)
    |> Repo.all()
  end

  @doc """
  Find all features within radius of a point.

  Returns features sorted by distance.
  """
  def find_within_radius(longitude, latitude, radius_km, opts \\ []) do
    point = %Geo.Point{coordinates: {longitude, latitude}, srid: 4326}
    feature_classes = Keyword.get(opts, :feature_classes, ["P", "A"])
    limit = Keyword.get(opts, :limit, 100)

    Feature
    |> where([f], f.feature_class in ^feature_classes)
    |> where([f],
      fragment(
        "ST_DWithin(?::geography, ?::geography, ?)",
        f.location,
        ^point,
        ^(radius_km * 1000)  # Convert to meters
      )
    )
    |> select([f], %{
      feature: f,
      distance_km: fragment(
        "ST_Distance(?::geography, ?::geography) / 1000",
        f.location,
        ^point
      )
    })
    |> order_by([f],
      fragment(
        "ST_Distance(?::geography, ?::geography)",
        f.location,
        ^point
      )
    )
    |> limit(^limit)
    |> Repo.all()
  end

  @doc """
  Get complete administrative hierarchy for a location.
  """
  def get_admin_hierarchy(country_code, admin1_code, admin2_code \\ nil) do
    country = Repo.get_by!(Country, iso_alpha2: country_code)

    admin1 = AdminDivision
             |> where([a], a.country_code == ^country_code)
             |> where([a], a.code == ^"#{country_code}.#{admin1_code}")
             |> Repo.one()

    admin2 = if admin2_code do
      AdminDivision
      |> where([a], a.country_code == ^country_code)
      |> where([a], a.code == ^"#{country_code}.#{admin1_code}.#{admin2_code}")
      |> Repo.one()
    end

    %{
      country: country,
      admin1: admin1,
      admin2: admin2
    }
  end

  @doc """
  Geocode address string to GeoNames feature.

  Supports structured and unstructured address parsing.
  """
  def geocode_address(address_string, country_code) do
    # Parse address components
    components = parse_address_components(address_string)

    # Priority: City match > Admin1 match > Country fallback
    with {:ok, city} <- find_best_city_match(components, country_code),
         {:ok, enriched} <- enrich_with_hierarchy(city) do
      {:ok, enriched}
    else
      _ -> find_country_capital(country_code)  # Fallback to capital
    end
  end

  @doc """
  Find potential duplicate locations (data quality check).
  """
  def find_duplicate_candidates(min_similarity \\ 0.95) do
    query = """
    SELECT
      f1.geonameid as id1,
      f2.geonameid as id2,
      f1.name as name1,
      f2.name as name2,
      similarity(f1.name, f2.name) as name_similarity,
      ST_Distance(f1.location::geography, f2.location::geography) / 1000 as distance_km
    FROM geonames_features f1
    JOIN geonames_features f2 ON f1.geonameid < f2.geonameid
    WHERE f1.country_code = f2.country_code
      AND f1.feature_class = f2.feature_class
      AND similarity(f1.name, f2.name) > ?
      AND ST_DWithin(f1.location::geography, f2.location::geography, 10000)
    ORDER BY name_similarity DESC, distance_km ASC
    LIMIT 100
    """

    {:ok, %{rows: rows}} = Repo.query(query, [min_similarity])
    rows
  end
end
```

### 5.2 Intelligence Correlation Queries

```elixir
defmodule Prismatic.OSINT.Intelligence.GeographicCorrelation do
  @moduledoc """
  Advanced geographic correlation for OSINT intelligence operations.
  """

  @doc """
  Identify entity clusters by geographic proximity.

  Useful for detecting:
  - Corporate networks operating from same location
  - Shell companies with identical addresses
  - Related entities in close proximity
  """
  def find_entity_clusters(entity_type, radius_km \\ 1.0, min_cluster_size \\ 3) do
    query = """
    WITH entity_locations AS (
      SELECT
        e.id,
        e.name,
        gf.location
      FROM #{entity_type} e
      JOIN geonames_features gf ON e.geonames_city_id = gf.geonameid
      WHERE gf.location IS NOT NULL
    ),
    clusters AS (
      SELECT
        e1.id as entity1_id,
        e1.name as entity1_name,
        e2.id as entity2_id,
        e2.name as entity2_name,
        ST_Distance(e1.location::geography, e2.location::geography) / 1000 as distance_km
      FROM entity_locations e1
      JOIN entity_locations e2 ON e1.id < e2.id
      WHERE ST_DWithin(e1.location::geography, e2.location::geography, ?)
    )
    SELECT
      entity1_id,
      array_agg(entity2_id) as cluster_entities,
      count(*) as cluster_size,
      avg(distance_km) as avg_distance_km
    FROM clusters
    GROUP BY entity1_id
    HAVING count(*) >= ?
    ORDER BY cluster_size DESC
    """

    {:ok, %{rows: rows}} = Repo.query(query, [radius_km * 1000, min_cluster_size])
    rows
  end

  @doc """
  Cross-border investigation support.

  Identify entities near international borders.
  """
  def find_cross_border_entities(country_code1, country_code2, border_buffer_km \\ 50) do
    query = """
    SELECT
      e.id,
      e.name,
      gf.name as city,
      gf.country_code,
      ST_Distance(
        gf.location::geography,
        (SELECT ST_Boundary(ST_Union(location::geometry))::geography
         FROM geonames_features
         WHERE country_code IN (?, ?)
           AND feature_class = 'A'
           AND feature_code = 'PCLI')
      ) / 1000 as distance_to_border_km
    FROM entities e
    JOIN geonames_features gf ON e.geonames_city_id = gf.geonameid
    WHERE gf.country_code IN (?, ?)
      AND ST_DWithin(
        gf.location::geography,
        (SELECT ST_Boundary(ST_Union(location::geometry))::geography
         FROM geonames_features
         WHERE country_code IN (?, ?)
           AND feature_class = 'A'
           AND feature_code = 'PCLI'),
        ?
      )
    ORDER BY distance_to_border_km ASC
    """

    params = [
      country_code1, country_code2,  # Border definition
      country_code1, country_code2,  # Entity filter
      country_code1, country_code2,  # Distance calculation
      border_buffer_km * 1000         # Buffer in meters
    ]

    {:ok, %{rows: rows}} = Repo.query(query, params)
    rows
  end

  @doc """
  Travel pattern analysis.

  Identify potential travel routes between entities.
  """
  def analyze_travel_patterns(entity_ids) do
    query = """
    WITH entity_locations AS (
      SELECT
        e.id,
        e.name,
        gf.location,
        gf.name as city,
        gf.country_code
      FROM entities e
      JOIN geonames_features gf ON e.geonames_city_id = gf.geonameid
      WHERE e.id = ANY(?)
    ),
    route_matrix AS (
      SELECT
        e1.id as from_entity_id,
        e1.name as from_name,
        e1.city as from_city,
        e2.id as to_entity_id,
        e2.name as to_name,
        e2.city as to_city,
        ST_Distance(e1.location::geography, e2.location::geography) / 1000 as distance_km,
        ST_Azimuth(e1.location::geometry, e2.location::geometry) * 180 / pi() as bearing_degrees
      FROM entity_locations e1
      CROSS JOIN entity_locations e2
      WHERE e1.id != e2.id
    )
    SELECT *
    FROM route_matrix
    ORDER BY distance_km ASC
    """

    {:ok, %{rows: rows}} = Repo.query(query, [entity_ids])

    # Calculate route statistics
    %{
      routes: rows,
      total_routes: length(rows),
      avg_distance_km: Enum.reduce(rows, 0, fn row, acc -> acc + Enum.at(row, 6) end) / length(rows),
      max_distance_km: Enum.max_by(rows, fn row -> Enum.at(row, 6) end) |> Enum.at(6)
    }
  end
end
```

---

## 6. DATA LOADING & MAINTENANCE

### 6.1 GeoNames Data Loader

```elixir
defmodule Prismatic.OSINT.GeoNames.DataLoader do
  @moduledoc """
  Loads NGA GeoNames data into PostgreSQL database.

  Supports:
  - Initial full data load
  - Incremental daily updates
  - Data quality validation
  - Performance-optimized bulk loading
  """

  require Logger
  alias Prismatic.Repo

  @geonames_base_url "http://download.geonames.org/export/dump/"
  @download_dir "/tmp/geonames_data"

  @doc """
  Load initial GeoNames dataset.

  ## Options
  - `:dataset` - Dataset to load (:all_countries, :cities15000, :cities5000)
  - `:batch_size` - Batch size for bulk insert (default: 10,000)
  - `:countries` - List of country codes to load (default: all)
  """
  def load_initial_dataset(opts \\ []) do
    dataset = Keyword.get(opts, :dataset, :cities15000)
    batch_size = Keyword.get(opts, :batch_size, 10_000)
    countries = Keyword.get(opts, :countries, :all)

    Logger.info("Starting GeoNames data load: #{dataset}")

    with {:ok, file_path} <- download_dataset(dataset),
         {:ok, line_count} <- count_lines(file_path),
         {:ok, _} <- load_features_from_file(file_path, batch_size, countries, line_count),
         {:ok, _} <- load_admin_divisions(),
         {:ok, _} <- load_country_info() do

      Logger.info("GeoNames data load complete")
      {:ok, %{dataset: dataset, features_loaded: line_count}}
    else
      {:error, reason} -> {:error, {:data_load_failed, reason}}
    end
  end

  defp download_dataset(dataset) do
    filename = dataset_filename(dataset)
    url = @geonames_base_url <> filename
    local_path = Path.join(@download_dir, filename)

    File.mkdir_p!(@download_dir)

    Logger.info("Downloading #{filename}...")

    case HTTPoison.get(url, [], [follow_redirect: true, recv_timeout: 600_000]) do
      {:ok, %{status_code: 200, body: body}} ->
        File.write!(local_path, body)

        # Decompress if .zip
        if String.ends_with?(filename, ".zip") do
          :zip.unzip(String.to_charlist(local_path), [cwd: String.to_charlist(@download_dir)])
          txt_path = String.replace(local_path, ".zip", ".txt")
          {:ok, txt_path}
        else
          {:ok, local_path}
        end

      {:error, reason} -> {:error, reason}
    end
  end

  defp dataset_filename(:all_countries), do: "allCountries.zip"
  defp dataset_filename(:cities15000), do: "cities15000.zip"
  defp dataset_filename(:cities5000), do: "cities5000.zip"

  defp load_features_from_file(file_path, batch_size, country_filter, total_lines) do
    Logger.info("Loading features from #{file_path} (#{total_lines} lines)")

    file_path
    |> File.stream!([], :line)
    |> Stream.with_index()
    |> Stream.filter(fn {line, _} -> not String.starts_with?(line, "#") end)  # Skip comments
    |> Stream.filter(fn {line, _} ->
      case country_filter do
        :all -> true
        countries -> line_matches_countries?(line, countries)
      end
    end)
    |> Stream.map(&parse_geonames_line/1)
    |> Stream.chunk_every(batch_size)
    |> Stream.each(fn batch ->
      insert_batch(batch)
      log_progress(batch, total_lines)
    end)
    |> Stream.run()

    {:ok, :complete}
  end

  defp parse_geonames_line({line, _index}) do
    [
      geonameid, name, asciiname, alternatenames,
      latitude, longitude, feature_class, feature_code,
      country_code, cc2, admin1_code, admin2_code, admin3_code, admin4_code,
      population, elevation, dem, timezone, modification_date
    ] = String.split(line, "\t", parts: 19)

    %{
      geonameid: String.to_integer(geonameid),
      name: name,
      asciiname: asciiname,
      alternatenames: alternatenames,
      latitude: parse_decimal(latitude),
      longitude: parse_decimal(longitude),
      location: %Geo.Point{
        coordinates: {parse_decimal(longitude), parse_decimal(latitude)},
        srid: 4326
      },
      feature_class: feature_class,
      feature_code: feature_code,
      country_code: country_code,
      cc2: if(cc2 != "", do: cc2, else: nil),
      admin1_code: if(admin1_code != "", do: admin1_code, else: nil),
      admin2_code: if(admin2_code != "", do: admin2_code, else: nil),
      admin3_code: if(admin3_code != "", do: admin3_code, else: nil),
      admin4_code: if(admin4_code != "", do: admin4_code, else: nil),
      population: parse_integer(population, 0),
      elevation: parse_integer(elevation, nil),
      dem: parse_integer(dem, nil),
      timezone: if(timezone != "", do: timezone, else: nil),
      modification_date: parse_date(modification_date),
      inserted_at: DateTime.utc_now(),
      updated_at: DateTime.utc_now()
    }
  end

  defp insert_batch(batch) do
    Repo.insert_all("geonames_features", batch,
      on_conflict: {:replace_all_except, [:id, :inserted_at]},
      conflict_target: [:geonameid]
    )
  end

  defp parse_decimal(str) when str == "", do: Decimal.new("0.0")
  defp parse_decimal(str), do: Decimal.new(str)

  defp parse_integer("", default), do: default
  defp parse_integer(str, _default), do: String.to_integer(str)

  defp parse_date(str) when str == "", do: nil
  defp parse_date(str) do
    case Date.from_iso8601(str) do
      {:ok, date} -> date
      _ -> nil
    end
  end

  @doc """
  Apply daily updates from GeoNames.
  """
  def apply_daily_updates(date \\ Date.utc_today()) do
    date_str = Date.to_iso8601(date)

    with {:ok, modifications_path} <- download_modifications(date_str),
         {:ok, deletes_path} <- download_deletes(date_str),
         {:ok, mod_count} <- apply_modifications(modifications_path),
         {:ok, del_count} <- apply_deletes(deletes_path) do

      Logger.info("Applied daily updates: #{mod_count} modifications, #{del_count} deletes")
      {:ok, %{modifications: mod_count, deletes: del_count}}
    end
  end

  defp download_modifications(date_str) do
    filename = "modifications-#{date_str}.txt"
    download_dataset_file(filename)
  end

  defp download_deletes(date_str) do
    filename = "deletes-#{date_str}.txt"
    download_dataset_file(filename)
  end

  defp apply_modifications(file_path) do
    # Same parsing logic as initial load, but use upsert
    count = load_features_from_file(file_path, 1000, :all, 0)
    {:ok, count}
  end

  defp apply_deletes(file_path) do
    file_path
    |> File.stream!([], :line)
    |> Stream.map(&String.trim/1)
    |> Stream.map(&String.to_integer/1)
    |> Stream.chunk_every(1000)
    |> Stream.each(fn geoname_ids ->
      Repo.delete_all(
        from f in "geonames_features",
        where: f.geonameid in ^geoname_ids
      )
    end)
    |> Stream.run()

    {:ok, :complete}
  end
end
```

### 6.2 Automated Update Scheduler

```elixir
defmodule Prismatic.OSINT.GeoNames.UpdateScheduler do
  use GenServer
  require Logger

  alias Prismatic.OSINT.GeoNames.DataLoader

  @update_interval :timer.hours(24)  # Check daily

  def start_link(opts) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl true
  def init(_opts) do
    # Schedule first update check
    schedule_update_check()

    {:ok, %{
      last_update: nil,
      update_in_progress: false
    }}
  end

  @impl true
  def handle_info(:check_updates, state) do
    if state.update_in_progress do
      Logger.info("GeoNames update already in progress, skipping")
      schedule_update_check()
      {:noreply, state}
    else
      Logger.info("Checking for GeoNames updates...")

      task = Task.async(fn -> DataLoader.apply_daily_updates() end)

      {:noreply, %{state | update_in_progress: true, update_task: task}}
    end
  end

  @impl true
  def handle_info({ref, result}, %{update_task: %Task{ref: ref}} = state) do
    Process.demonitor(ref, [:flush])

    case result do
      {:ok, stats} ->
        Logger.info("GeoNames update complete: #{inspect(stats)}")
        schedule_update_check()
        {:noreply, %{state |
          last_update: DateTime.utc_now(),
          update_in_progress: false,
          update_task: nil
        }}

      {:error, reason} ->
        Logger.error("GeoNames update failed: #{inspect(reason)}")
        schedule_update_check()
        {:noreply, %{state | update_in_progress: false, update_task: nil}}
    end
  end

  defp schedule_update_check do
    Process.send_after(self(), :check_updates, @update_interval)
  end
end
```

---

## 7. INTELLIGENCE REPORT TEMPLATES

### 7.1 Entity Geolocation Intelligence Report

```markdown
# Entity Geolocation Intelligence Report

**Investigation ID**: {{investigation_id}}
**Entity**: {{entity_name}} ({{entity_id}})
**Report Generated**: {{timestamp}}
**Classification**: OSINT - Geospatial Intelligence

---

## EXECUTIVE SUMMARY

{{entity_name}} has been geolocated with **{{confidence_score}}% confidence** to:

- **City**: {{geonames_city.name}} ({{geonames_city.country_code}})
- **Coordinates**: {{geonames_city.latitude}}, {{geonames_city.longitude}}
- **Population**: {{geonames_city.population | number_format}}
- **Administrative Division**: {{admin1.name}}, {{admin2.name}}

---

## GEOLOCATION DETAILS

### Primary Location

| Field | Value |
|-------|-------|
| GeoNames ID | {{geonames_city.geonameid}} |
| Feature Type | {{geonames_city.feature_code}} |
| Elevation | {{geonames_city.elevation}}m |
| Timezone | {{geonames_city.timezone}} |
| Last Verified | {{geonames_city.modification_date}} |

### Administrative Hierarchy

```
{{country.name}} ({{country.iso_alpha2}})
└── {{admin1.name}} ({{admin1.code}})
    └── {{admin2.name}} ({{admin2.code}})
        └── {{geonames_city.name}} ({{geonames_city.geonameid}})
```

---

## PROXIMITY INTELLIGENCE

### Nearby Entities of Interest

{{#each nearby_entities}}
- **{{this.name}}** - {{this.distance_km}} km {{this.bearing_direction}}
  - Type: {{this.entity_type}}
  - Relationship: {{this.relationship_type}}
{{/each}}

### Geographic Clusters Identified

{{#each clusters}}
#### Cluster {{@index + 1}}: {{this.cluster_name}}
- **Size**: {{this.entity_count}} entities
- **Radius**: {{this.avg_distance_km}} km
- **Risk Assessment**: {{this.risk_level}}
{{/each}}

---

## CROSS-BORDER ANALYSIS

{{#if cross_border.is_near_border}}
### Border Proximity Alert

- **Nearest International Border**: {{cross_border.border_countries}}
- **Distance to Border**: {{cross_border.distance_to_border_km}} km
- **Implications**: {{cross_border.risk_assessment}}
{{/if}}

---

## TRAVEL PATTERN ANALYSIS

### Potential Travel Routes

{{#each travel_routes}}
| From | To | Distance | Bearing |
|------|-----|----------|---------|
| {{this.from_city}} | {{this.to_city}} | {{this.distance_km}} km | {{this.bearing_degrees}}° |
{{/each}}

---

## DATA QUALITY & CONFIDENCE

- **Match Confidence**: {{confidence_score}}%
- **Data Source**: NGA GeoNames ({{geonames_city.modification_date}})
- **Verification Method**: {{verification_method}}
- **Known Limitations**: {{limitations}}

---

## RECOMMENDATIONS

1. {{recommendation_1}}
2. {{recommendation_2}}
3. {{recommendation_3}}

---

**Report Classification**: OSINT - Geospatial Intelligence
**Distribution**: {{distribution_list}}
**Next Review**: {{next_review_date}}
```

---

## 8. IMPLEMENTATION ROADMAP

### Phase 1: Foundation (Weeks 1-2)

**Objective**: Establish core GeoNames infrastructure

- [ ] **Database Schema Implementation**
  - Create PostgreSQL tables with PostGIS support
  - Implement indexes for performance optimization
  - Add foreign key relationships to existing tables

- [ ] **Data Loading Infrastructure**
  - Implement `GeoNames.DataLoader` module
  - Test with `cities15000` dataset (subset for development)
  - Validate data integrity and index performance

- [ ] **Core Query Module**
  - Implement `GeoNames.Lookup` with essential queries
  - Add fuzzy matching capabilities
  - Implement proximity search functions

**Success Criteria**: Successfully load 25,000+ cities with sub-second query performance

---

### Phase 2: OSINT Integration (Weeks 3-4)

**Objective**: Integrate GeoNames with existing OSINT workflows

- [ ] **Enrichment Agent Development**
  - Implement `GeoLocationAgent` for orchestrator
  - Add to enrichment pipeline with appropriate priority
  - Test with sample Czech legal entities

- [ ] **Czech Courts Enrichment**
  - Implement `EnrichCzechCourtsLocation` task
  - Enrich all 106 Czech courts with GeoNames data
  - Validate location accuracy (manual spot-checking)

- [ ] **IP Geolocation Enhancement**
  - Add GeoNames city/region to IP allocations
  - Implement organization-to-location inference logic
  - Test with RIR allocation data

**Success Criteria**: All Czech courts enriched with ≥90% confidence, IP allocations have city-level precision

---

### Phase 3: Intelligence Operations (Weeks 5-6)

**Objective**: Deploy advanced geospatial intelligence capabilities

- [ ] **Geographic Correlation Queries**
  - Implement entity clustering algorithms
  - Deploy cross-border analysis queries
  - Build travel pattern analysis

- [ ] **Intelligence Reporting**
  - Create geolocation intelligence report templates
  - Implement automated report generation
  - Add map visualization support (optional)

- [ ] **Investigation Boundary Support**
  - Implement geographic boundary calculation
  - Add boundary-based entity filtering
  - Test with multi-jurisdiction investigations

**Success Criteria**: Identify ≥3 meaningful entity clusters, generate comprehensive intelligence reports

---

### Phase 4: Optimization & Maintenance (Week 7+)

**Objective**: Ensure long-term operational excellence

- [ ] **Performance Tuning**
  - Optimize slow queries identified during operations
  - Add materialized views for common patterns
  - Implement result caching strategy

- [ ] **Automated Updates**
  - Deploy `UpdateScheduler` for daily GeoNames updates
  - Monitor update success/failure rates
  - Implement alerting for failed updates

- [ ] **Data Quality Monitoring**
  - Deploy duplicate detection queries
  - Implement data quality metrics dashboard
  - Establish manual review workflow for low-confidence matches

**Success Criteria**: All queries <100ms p95 latency, automated updates running successfully for 1+ month

---

## 9. OPERATIONAL CONSIDERATIONS

### 9.1 Data Volume & Storage

**Storage Requirements**:

| Dataset | Records | Disk Space | Index Space | Total |
|---------|---------|------------|-------------|-------|
| `cities15000` | 25K | ~10 MB | ~50 MB | ~60 MB |
| `cities5000` | 50K | ~20 MB | ~100 MB | ~120 MB |
| `allCountries` | 12M | ~1.5 GB | ~5 GB | ~6.5 GB |
| Admin Divisions | 50K | ~5 MB | ~25 MB | ~30 MB |
| Countries | 250 | ~1 MB | ~5 MB | ~6 MB |
| **Total (cities15000)** | - | - | - | **~200 MB** |
| **Total (allCountries)** | - | - | - | **~7 GB** |

**Recommendation**: Start with `cities15000` (200 MB total) for initial deployment, expand to `allCountries` if needed for rural area coverage.

### 9.2 Performance Benchmarks

**Target Query Performance** (cities15000 dataset):

| Query Type | Target p50 | Target p95 | Target p99 |
|------------|-----------|-----------|-----------|
| City lookup (exact match) | <10ms | <50ms | <100ms |
| City lookup (fuzzy match) | <50ms | <200ms | <500ms |
| Proximity search (50km radius) | <100ms | <500ms | <1000ms |
| Admin hierarchy lookup | <20ms | <100ms | <200ms |
| Entity clustering | <2000ms | <5000ms | <10000ms |

### 9.3 Update Strategy

**Daily Updates**:
- **Schedule**: 03:00 UTC daily (low-traffic period)
- **Process**: Download modifications/deletes, apply incrementally
- **Monitoring**: Alert if update fails or takes >30 minutes
- **Rollback**: Keep previous day's data for 7 days

**Major Dataset Refresh**:
- **Schedule**: Quarterly (first Sunday of quarter)
- **Process**: Full reload from latest `allCountries.txt`
- **Downtime**: 2-4 hours (read-only mode during reload)

### 9.4 Security & Compliance

**Data Classification**: **UNCLASSIFIED** (NGA GeoNames is public domain)

**Access Control**:
- GeoNames data: Public read access
- Enrichment results: Per-entity access control (existing OSINT framework)
- Intelligence reports: Investigation-level access control

**Data Retention**:
- GeoNames features: Indefinite (reference data)
- Enrichment history: 2 years (compliance with investigation retention policy)
- Intelligence reports: Per-investigation retention policy

---

## 10. CONCLUSION

The integration of NGA GeoNames provides the Prismatic Platform with **authoritative geospatial intelligence capabilities** that significantly enhance OSINT operations across all domains:

### Strategic Benefits

1. **Entity Location Verification**: High-confidence validation of legal entity addresses using authoritative geographic data
2. **IP Geolocation Precision**: City-level precision for IP allocation data beyond country-level RIR information
3. **Cross-Border Intelligence**: Comprehensive support for international investigations with global geographic coverage
4. **Pattern Detection**: Identification of geographic entity clusters and relationship patterns
5. **Risk Assessment**: Geographic risk factors based on administrative boundaries, population density, and proximity to borders

### Operational Impact

- **Czech Legal Intelligence**: All 106 courts enriched with precise GeoNames coordinates
- **IP Intelligence**: 12M+ IP allocations enhanced with city-level geographic data
- **Investigation Support**: Geographic boundary definition and multi-jurisdiction coordination
- **Reporting Quality**: Professional geospatial intelligence reports with authoritative data sources

### Next Steps

1. **Review & Approval**: Strategic review of integration plan and resource allocation
2. **Infrastructure Setup**: PostgreSQL database schema deployment (Phase 1)
3. **Data Loading**: Initial `cities15000` dataset load and validation (Phase 1)
4. **OSINT Integration**: Enrichment agent deployment and Czech courts enrichment (Phase 2)
5. **Intelligence Operations**: Full deployment of advanced geospatial correlation capabilities (Phase 3)

---

**Document Classification**: Strategic Intelligence Architecture
**Distribution**: Prismatic Platform Development Team
**Next Review**: Upon Phase 1 Completion
**Prepared By**: OSINT Intelligence Operative
**Date**: {{current_date}}

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
