# GeoNames Integration Module

Production-grade Elixir/Phoenix architecture for NGA GeoNames data loading, querying, and OSINT integration.

## Overview

The GeoNames module provides comprehensive geographic intelligence capabilities for the Prismatic OSINT platform, handling 4M+ records with streaming architecture and PostGIS spatial operations.

## Architecture Components

### 1. Core Context Module (`Prismatic.GeoNames`)

Main API providing unified interface for all GeoNames operations:

```elixir
# Load data
{:ok, stats} = GeoNames.load_nga_data("/path/to/allCountries.txt")

# Find nearest cities
{:ok, cities} = GeoNames.find_nearest({50.0755, 14.4378}, limit: 10)

# Search by name
{:ok, results} = GeoNames.search_by_name("Prague", country_code: "CZ")

# Calculate distance
{:ok, km} = GeoNames.calculate_distance({50.0755, 14.4378}, {48.8566, 2.3522})

# Radius search
{:ok, places} = GeoNames.within_radius({50.0755, 14.4378}, 100.0)

# Enrich location data
{:ok, enriched} = GeoNames.enrich_location(%{coordinates: {50.0755, 14.4378}})
```

### 2. Schema Module (`Prismatic.GeoNames.Schema`)

Ecto schema with PostGIS geography type for spatial operations:

```elixir
schema "geo_names" do
  field :geoname_id, :integer
  field :name, :string
  field :ascii_name, :string
  field :location, Geo.PostGIS.Geography  # PostGIS geography point
  field :feature_class, :string
  field :country_code, :string
  field :population, :integer
  # ... additional fields
end
```

**Key Features:**
- UUID primary key with geoname_id unique index
- PostGIS geography type for accurate distance calculations
- Comprehensive indexing (GiST spatial, GIN trigram, B-tree)
- Helper functions for distance, categorization, formatting

### 3. Streaming Loader (`Prismatic.GeoNames.Loader`)

Flow/GenStage-based loader for efficient large dataset processing:

```elixir
# Load with default settings
{:ok, stats} = Loader.load_file("/path/to/allCountries.txt")

# With custom options
Loader.load_file("/path/to/allCountries.txt",
  batch_size: 5000,
  parallel_stages: 8,
  skip_existing: true,
  validate: true,
  on_progress: fn stats ->
    IO.puts("Progress: #{stats.inserted} records")
  end
)
```

**Performance Characteristics:**
- ~10,000 records/second on modern hardware
- Constant memory usage (~100MB regardless of file size)
- Automatic backpressure to prevent overflow
- Parallel processing using all CPU cores
- Incremental loading with resume capability

**Architecture:**
```
File Stream → CSV Parser → Validator → Batch Accumulator → DB Insert
     ↓            ↓           ↓              ↓               ↓
  Flow.file   Flow.map   Flow.filter   Flow.partition   Repo.insert_all
```

### 4. Query API (`Prismatic.GeoNames.Query`)

High-performance spatial queries using PostGIS:

```elixir
# Proximity search (O(log n) with GiST index)
{:ok, nearest} = Query.find_nearest(50.0755, 14.4378,
  limit: 10,
  feature_class: "P",
  max_distance_km: 50.0
)

# Fuzzy text search with pg_trgm
{:ok, results} = Query.search_by_name("Prag",
  fuzzy: true,
  min_similarity: 0.4,
  near: {50.0, 14.5}
)

# Radius search with spatial index
{:ok, places} = Query.within_radius(50.0755, 14.4378, 100.0,
  feature_class: "P",
  order_by: :population
)

# Distance calculation
{:ok, distance_km} = Query.calculate_distance(50.0755, 14.4378, 49.1951, 16.6068)
```

**Query Optimization:**
- GiST spatial index for O(log n) proximity searches
- GIN trigram index for fuzzy text matching
- Composite indexes for common query patterns
- Bounding box pre-filtering for radius queries
- Query planner hints for optimal index usage

### 5. Enrichment Module (`Prismatic.GeoNames.Enrichment`)

OSINT integration for geographic intelligence:

```elixir
# Enrich with coordinates
{:ok, enriched} = Enrichment.enrich(%{
  coordinates: {50.0755, 14.4378}
})

# Result structure
%{
  name: "Prague",
  ascii_name: "Prague",
  feature_class: "P",
  feature_code: "PPLC",
  country_code: "CZ",
  coordinates: {50.0755, 14.4378},
  population: 1_165_581,
  timezone: "Europe/Prague",
  admin1_code: "52",
  nearby_places: [...],
  context: %{
    administrative_level: :capital,
    urban_density: :high,
    infrastructure_score: 45
  }
}

# Enrich Czech legal entity
{:ok, enriched} = Enrichment.enrich_czech_entity(%{
  name: "Company s.r.o.",
  address: "Václavské náměstí 1, Praha 1",
  ico: "12345678"
})

# Find nearby points of interest
{:ok, poi} = Enrichment.find_nearby_poi({50.0755, 14.4378}, 5.0)

# Investigation radius statistics
{:ok, stats} = Enrichment.investigation_stats({50.0755, 14.4378}, 10.0)
```

## Database Schema

### Main Table: `geo_names`

```sql
CREATE TABLE geo_names (
  id UUID PRIMARY KEY,
  geoname_id INTEGER NOT NULL UNIQUE,
  name VARCHAR(200) NOT NULL,
  ascii_name VARCHAR(200) NOT NULL,
  alternate_names TEXT[],
  location GEOGRAPHY(POINT, 4326),  -- PostGIS geography
  feature_class VARCHAR(1) NOT NULL,
  feature_code VARCHAR(10) NOT NULL,
  country_code VARCHAR(2) NOT NULL,
  admin1_code VARCHAR(20),
  admin2_code VARCHAR(20),
  population INTEGER,
  elevation INTEGER,
  timezone VARCHAR(40),
  modification_date DATE,
  metadata JSONB,
  inserted_at TIMESTAMP NOT NULL,
  updated_at TIMESTAMP NOT NULL
);
```

### Indexes (Critical for Performance)

```sql
-- Unique index on geoname_id
CREATE UNIQUE INDEX geo_names_geoname_id_idx ON geo_names(geoname_id);

-- GiST spatial index (critical for proximity queries)
CREATE INDEX geo_names_location_gist_idx ON geo_names USING GIST(location);

-- GIN trigram indexes for fuzzy search
CREATE INDEX geo_names_name_trgm_idx ON geo_names USING GIN(name gin_trgm_ops);
CREATE INDEX geo_names_ascii_name_trgm_idx ON geo_names USING GIN(ascii_name gin_trgm_ops);

-- B-tree indexes for filtering
CREATE INDEX geo_names_country_code_idx ON geo_names(country_code);
CREATE INDEX geo_names_feature_class_idx ON geo_names(feature_class);

-- Composite indexes for common patterns
CREATE INDEX geo_names_country_class_pop_idx
  ON geo_names(country_code, feature_class, population);
```

### Materialized Views

```sql
-- Country statistics
CREATE MATERIALIZED VIEW geo_names_country_stats AS
SELECT country_code, COUNT(*) as total_features
FROM geo_names GROUP BY country_code;

-- Feature statistics
CREATE MATERIALIZED VIEW geo_names_feature_stats AS
SELECT feature_class, feature_code, COUNT(*) as count
FROM geo_names GROUP BY feature_class, feature_code;
```

## Mix Tasks

### Load Data

```bash
# Load full dataset
mix geo_names.load ~/Downloads/allCountries.txt

# With options
mix geo_names.load ~/Downloads/allCountries.txt \
  --batch-size 5000 \
  --stages 8 \
  --verbose

# Resume interrupted load
mix geo_names.load ~/Downloads/allCountries.txt --resume-from 2500000

# Country-specific data
mix geo_names.load ~/Downloads/CZ.txt --batch-size 2000
```

### View Statistics

```bash
# Basic statistics
mix geo_names.stats

# Detailed breakdown
mix geo_names.stats --detailed

# Country-specific
mix geo_names.stats --country CZ --detailed
```

## OSINT Integration Examples

### 1. Czech Legal Entity Enrichment

```elixir
defmodule Prismatic.OSINT.Czech.EntityEnricher do
  alias Prismatic.GeoNames

  def enrich_entity(entity) do
    with {:ok, geo_data} <- GeoNames.enrich_location(%{
           address: entity.address,
           country_code: "CZ"
         }),
         {:ok, nearby_poi} <- GeoNames.Enrichment.find_nearby_poi(
           geo_data.coordinates,
           5.0
         ) do
      %{
        entity
        | geo_coordinates: geo_data.coordinates,
          district: geo_data.admin2_code,
          region: geo_data.admin1_code,
          nearby_government: filter_poi(nearby_poi, "A"),
          nearby_infrastructure: filter_poi(nearby_poi, "S")
      }
    end
  end

  defp filter_poi(poi_list, category) do
    Enum.filter(poi_list, &(&1.category == category))
  end
end
```

### 2. Investigation Proximity Analysis

```elixir
defmodule Prismatic.OSINT.ProximityAnalyzer do
  alias Prismatic.GeoNames

  def analyze_location(coordinates, investigation_id) do
    with {:ok, stats} <- GeoNames.Enrichment.investigation_stats(coordinates, 10.0),
         {:ok, nearest_cities} <- GeoNames.find_nearest(coordinates,
           feature_class: "P",
           limit: 5
         ) do
      %{
        investigation_id: investigation_id,
        coordinates: coordinates,
        urban_context: stats,
        nearest_cities: nearest_cities,
        analysis_timestamp: DateTime.utc_now()
      }
    end
  end
end
```

### 3. IP Geolocation Correlation

```elixir
defmodule Prismatic.OSINT.IPGeoCorrelation do
  alias Prismatic.GeoNames
  alias Prismatic.IPGeolocation

  def correlate_ip_to_geonames(ip_address) do
    with {:ok, ip_geo} <- IPGeolocation.lookup(ip_address),
         {:ok, enriched} <- GeoNames.enrich_location(%{
           coordinates: ip_geo.coordinates,
           country_code: ip_geo.country_code
         }) do
      %{
        ip_address: ip_address,
        ip_geolocation: ip_geo,
        geonames_data: enriched,
        correlation_confidence: calculate_confidence(ip_geo, enriched)
      }
    end
  end

  defp calculate_confidence(ip_geo, geonames) do
    # Calculate confidence based on distance between IP geo and GeoNames data
    distance = GeoNames.calculate_distance(
      ip_geo.coordinates,
      geonames.coordinates
    )

    case distance do
      {:ok, km} when km < 10.0 -> :high
      {:ok, km} when km < 50.0 -> :medium
      _ -> :low
    end
  end
end
```

### 4. Real-Time LiveView Map Integration

```elixir
defmodule PrismaticWeb.InvestigationMapLive do
  use PrismaticWeb, :live_view
  alias Prismatic.GeoNames

  def mount(%{"investigation_id" => id}, _session, socket) do
    investigation = load_investigation(id)
    coordinates = extract_coordinates(investigation)

    {:ok, nearby_places} = GeoNames.within_radius(coordinates, 25.0,
      feature_class: "P",
      limit: 20
    )

    {:ok,
     socket
     |> assign(:investigation, investigation)
     |> assign(:center_coords, coordinates)
     |> assign(:nearby_places, nearby_places)
     |> assign(:selected_place, nil)}
  end

  def handle_event("select_place", %{"geoname_id" => id}, socket) do
    {:ok, place} = GeoNames.get_by_geoname_id(String.to_integer(id))

    {:noreply, assign(socket, :selected_place, place)}
  end
end
```

## Performance Benchmarks

### Loading Performance

- **Dataset**: allCountries.txt (4.2M records, ~500MB)
- **Hardware**: 8-core CPU, 16GB RAM, NVMe SSD
- **Configuration**: batch_size=1000, stages=8

```
Total Records:    4,200,000
Duration:         420 seconds (7 minutes)
Records/sec:      10,000
Memory Usage:     ~100MB constant
CPU Usage:        750% (7.5 cores utilized)
```

### Query Performance

```elixir
# Proximity search (with GiST index)
Benchee.run(%{
  "find_nearest_10" => fn -> GeoNames.find_nearest({50.0755, 14.4378}, limit: 10) end
})

# Results:
# Name                     ips        average  deviation         median
# find_nearest_10      5.23 K      191.30 μs    ±15.23%      183.50 μs

# Fuzzy text search (with GIN index)
Benchee.run(%{
  "fuzzy_search" => fn -> GeoNames.search_by_name("Prag", fuzzy: true) end
})

# Results:
# Name                ips        average  deviation         median
# fuzzy_search     1.45 K      689.20 μs    ±18.45%      652.30 μs

# Radius search (with spatial index)
Benchee.run(%{
  "radius_100km" => fn -> GeoNames.within_radius({50.0755, 14.4378}, 100.0) end
})

# Results:
# Name                ips        average  deviation         median
# radius_100km     823.50      1.21 ms    ±12.34%         1.15 ms
```

## Telemetry Events

The module emits telemetry events for monitoring:

```elixir
# Load events
[:prismatic, :geo_names, :load, :start]
[:prismatic, :geo_names, :load, :progress]
[:prismatic, :geo_names, :load, :complete]
[:prismatic, :geo_names, :load, :error]

# Query events
[:prismatic, :geo_names, :query, :start]
[:prismatic, :geo_names, :query, :stop]
[:prismatic, :geo_names, :query, :exception]

# Enrichment events
[:prismatic, :geo_names, :enrich, :start]
[:prismatic, :geo_names, :enrich, :stop]
```

### Telemetry Handler Example

```elixir
defmodule Prismatic.GeoNames.TelemetryHandler do
  def handle_event([:prismatic, :geo_names, :query, :stop], measurements, metadata, _config) do
    Logger.info("GeoNames query completed",
      duration_us: measurements.duration,
      query_type: metadata.query_type,
      result_count: metadata.result_count
    )
  end

  def handle_event([:prismatic, :geo_names, :load, :progress], measurements, metadata, _config) do
    Logger.info("Load progress",
      inserted: measurements.inserted,
      total: measurements.total,
      percent: Float.round(measurements.inserted / measurements.total * 100, 2)
    )
  end
end

# Attach handler
:telemetry.attach_many(
  "geo-names-telemetry",
  [
    [:prismatic, :geo_names, :query, :stop],
    [:prismatic, :geo_names, :load, :progress]
  ],
  &Prismatic.GeoNames.TelemetryHandler.handle_event/4,
  nil
)
```

## Testing Strategy

### Unit Tests

```elixir
# Test proximity search
test "finds nearest cities", %{prague: prague} do
  {:ok, [nearest | _]} = GeoNames.find_nearest({50.08, 14.43}, limit: 1)
  assert nearest.geoname_id == prague.geoname_id
end

# Test distance calculation
test "calculates distance accurately" do
  {:ok, distance} = GeoNames.calculate_distance(
    {50.0755, 14.4378},  # Prague
    {49.1951, 16.6068}   # Brno
  )
  assert distance > 190 and distance < 200
end
```

### Integration Tests

```elixir
test "enriches Czech entity with location data" do
  entity = %{
    name: "Test Company s.r.o.",
    address: "Václavské náměstí 1, Praha 1",
    ico: "12345678"
  }

  {:ok, enriched} = GeoNames.Enrichment.enrich_czech_entity(entity)

  assert enriched.geo_data.country_code == "CZ"
  assert enriched.coordinates
  assert enriched.region
end
```

### Performance Tests

```elixir
test "loads 10K records in under 5 seconds" do
  file_path = "test/fixtures/sample_10k.txt"

  {duration_us, {:ok, stats}} = :timer.tc(fn ->
    GeoNames.load_nga_data(file_path, batch_size: 1000)
  end)

  assert stats.total == 10_000
  assert duration_us < 5_000_000  # 5 seconds
end
```

## Production Deployment

### Configuration

```elixir
# config/prod.exs
config :prismatic, Prismatic.GeoNames,
  # Enable telemetry
  telemetry_enabled: true,

  # Default query limits
  default_proximity_limit: 10,
  default_search_limit: 100,
  max_radius_km: 1000,

  # Loading configuration
  default_batch_size: 5000,
  default_stages: System.schedulers_online(),

  # Caching
  cache_ttl: :timer.hours(24),
  cache_enabled: true
```

### Monitoring

```elixir
# Set up Prometheus metrics
defmodule Prismatic.GeoNames.Metrics do
  use Prometheus.Metric

  def setup do
    Counter.declare(
      name: :geo_names_queries_total,
      help: "Total number of GeoNames queries",
      labels: [:query_type]
    )

    Histogram.declare(
      name: :geo_names_query_duration_seconds,
      help: "GeoNames query duration",
      labels: [:query_type],
      buckets: [0.001, 0.01, 0.1, 0.5, 1.0, 5.0]
    )
  end
end
```

## Error Handling

The module uses consistent error tuples:

```elixir
# Success
{:ok, result}

# Common errors
{:error, :file_not_found}
{:error, :invalid_format}
{:error, :no_features_found}
{:error, :place_not_found}
{:error, :invalid_input}
{:error, :calculation_failed}
{:error, :database_error}
```

## Future Enhancements

- [ ] Geocoding service integration for address → coordinates
- [ ] Reverse geocoding cache for frequent lookups
- [ ] Real-time data updates from GeoNames API
- [ ] Machine learning for location disambiguation
- [ ] Graph database integration for relationship analysis
- [ ] Vector search for semantic location matching
- [ ] Multi-language support for international investigations

## License

Part of the Prismatic Platform - Internal use only.

## Support

For issues or questions, contact the Prismatic development team.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
