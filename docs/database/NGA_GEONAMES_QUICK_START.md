# NGA GeoNames Quick Start Guide

## Overview

This guide will get you up and running with the NGA GeoNames PostGIS database for 4+ million geolocated cities in under 15 minutes.

## Prerequisites

- PostgreSQL 14+ with PostGIS extension
- Elixir 1.15+
- Prismatic Platform repository

## Step 1: Enable PostGIS Extension

Run the migration to set up PostGIS and create the schema:

```bash
cd /Users/korczis/dev/prismatic-platform
mix ecto.migrate
```

This creates:
- `nga_geonames` main table with spatial indexes
- `nga_geonames_alternate_names` for localized names
- `nga_geonames_boundaries` for polygon geometries
- `nga_geonames_import_batches` for tracking imports
- Helper functions for spatial queries
- Materialized view for statistics

## Step 2: Download NGA GeoNames Data

Download from official GeoNames source:

### Option A: All Countries (~4M records, 1.5GB compressed)

```bash
wget https://download.geonames.org/export/dump/allCountries.zip
unzip allCountries.zip
```

### Option B: Specific Country (e.g., Czech Republic)

```bash
wget https://download.geonames.org/export/dump/CZ.zip
unzip CZ.zip
```

### Option C: Sample Data for Testing

```bash
wget https://download.geonames.org/export/dump/cities15000.zip
unzip cities15000.zip
```

## Step 3: Import Data

### Quick Import (Single-threaded)

```elixir
# Start IEx
iex -S mix

# Import data
alias Prismatic.ReferenceData.Loaders.NgaGeonamesLoader

{:ok, stats} = NgaGeonamesLoader.import_file(
  "/path/to/allCountries.txt",
  batch_size: 5000,
  on_progress: fn stats ->
    IO.puts("Progress: #{stats.successful}/#{stats.total}")
  end
)

IO.inspect(stats)
# => %{
#   total_records: 4_000_000,
#   successful_records: 3_998_450,
#   failed_records: 1_550,
#   processing_time_ms: 480_000,  # ~8 minutes
#   batch_id: "..."
# }
```

### Fast Import (Parallel)

```elixir
{:ok, stats} = NgaGeonamesLoader.import_file_parallel(
  "/path/to/allCountries.txt",
  batch_size: 5000,
  stages: 8,  # Use 2x your CPU cores
  on_progress: fn stats ->
    IO.puts("Progress: #{stats.successful}/#{stats.total}")
  end
)

# ~3-4 minutes on 8-core system
```

### Import with Filters

```elixir
# Only major cities (population > 100k)
NgaGeonamesLoader.import_file(
  "/path/to/allCountries.txt",
  min_population: 100_000
)

# Only specific country
NgaGeonamesLoader.import_file(
  "/path/to/allCountries.txt",
  country_filter: "CZ"
)

# Only populated places
NgaGeonamesLoader.import_file(
  "/path/to/allCountries.txt",
  feature_class_filter: :P
)
```

## Step 4: Verify Installation

```elixir
alias Prismatic.ReferenceData.NgaGeoname

# Count total records
NgaGeoname.base_query() |> Repo.aggregate(:count)
# => 4_000_000

# Find Prague
prague = Repo.get_by(NgaGeoname, name: "Prague", country_code: "CZ")
IO.inspect(prague)

# Get statistics
NgaGeoname.refresh_statistics()
stats = NgaGeoname.country_statistics()
IO.inspect(Enum.take(stats, 5))
```

## Step 5: Run Basic Queries

### Find Nearest Cities

```elixir
# Find 10 nearest cities to Prague
results = NgaGeoname.find_nearest(50.0755, 14.4378, limit: 10)

Enum.each(results, fn city ->
  IO.puts("#{city.name}, #{city.country_code} - #{city.distance_km} km")
end)
```

### Search by Name (Fuzzy)

```elixir
# Finds "Prague" even with typos
results = NgaGeoname.search_by_name("Prage", limit: 5)

Enum.each(results, fn city ->
  IO.puts("#{city.name} (similarity: #{city.similarity})")
end)
```

### Bounding Box Query

```elixir
# Find cities in Czech Republic bounding box
results = NgaGeoname.in_bounding_box(
  48.5, 12.0,  # min_lat, min_lon (southwest corner)
  51.1, 18.9,  # max_lat, max_lon (northeast corner)
  feature_class: :P,
  limit: 100
)

IO.puts("Found #{length(results)} cities in Czech Republic")
```

### Distance Between Cities

```elixir
# Get city IDs
prague = Repo.get_by(NgaGeoname, name: "Prague", country_code: "CZ")
vienna = Repo.get_by(NgaGeoname, name: "Vienna", country_code: "AT")

# Calculate distance
distance = NgaGeoname.distance_between(prague.id, vienna.id)
IO.puts("Distance: #{distance} km")
# => Distance: 265 km (approximately)
```

## Step 6: Integrate into Your Application

### Phoenix Controller

```elixir
defmodule PrismaticWeb.LocationController do
  use PrismaticWeb, :controller

  alias Prismatic.ReferenceData.NgaGeoname

  def nearby_cities(conn, %{"lat" => lat, "lon" => lon}) do
    lat = String.to_float(lat)
    lon = String.to_float(lon)

    cities = NgaGeoname.find_nearest(lat, lon,
      max_distance_km: 100,
      limit: 20,
      feature_class: :P
    )

    json(conn, %{cities: cities})
  end

  def search(conn, %{"q" => query}) do
    results = NgaGeoname.search_by_name(query,
      limit: 10,
      min_similarity: 0.4
    )

    json(conn, %{results: results})
  end
end
```

### LiveView Component

```elixir
defmodule PrismaticWeb.LocationSearchLive do
  use PrismaticWeb, :live_view

  alias Prismatic.ReferenceData.NgaGeoname

  def mount(_params, _session, socket) do
    {:ok, assign(socket, search: "", results: [])}
  end

  def handle_event("search", %{"search" => search}, socket) do
    results = if String.length(search) >= 3 do
      NgaGeoname.search_by_name(search, limit: 10)
    else
      []
    end

    {:noreply, assign(socket, search: search, results: results)}
  end

  def render(assigns) do
    ~H"""
    <div>
      <form phx-change="search">
        <input
          type="text"
          name="search"
          value={@search}
          placeholder="Search cities..."
          autocomplete="off"
        />
      </form>

      <ul>
        <%= for city <- @results do %>
          <li>
            <%= city.name %>, <%= city.country_code %>
            <%= if city.population do %>
              (pop: <%= Number.Delimit.number_to_delimited(city.population) %>)
            <% end %>
          </li>
        <% end %>
      </ul>
    </div>
    """
  end
end
```

## Common Use Cases

### 1. Geocoding (Address → Coordinates)

```elixir
def geocode(city_name, country_code) do
  NgaGeoname.base_query()
  |> NgaGeoname.by_country(country_code)
  |> NgaGeoname.search_by_name(city_name, limit: 1)
  |> List.first()
  |> case do
    nil -> {:error, :not_found}
    city -> {:ok, {city.latitude, city.longitude}}
  end
end
```

### 2. Reverse Geocoding (Coordinates → Address)

```elixir
def reverse_geocode(lat, lon) do
  NgaGeoname.find_nearest(lat, lon, limit: 1)
  |> List.first()
  |> case do
    nil -> {:error, :not_found}
    city -> {:ok, "#{city.name}, #{city.country_code}"}
  end
end
```

### 3. Autocomplete Search

```elixir
def autocomplete(search_term) do
  NgaGeoname.search_by_name(search_term,
    limit: 10,
    min_similarity: 0.4
  )
  |> Enum.map(fn city ->
    %{
      label: "#{city.name}, #{city.country_name}",
      value: city.id,
      coords: {city.latitude, city.longitude}
    }
  end)
end
```

### 4. Find Cities in Radius

```elixir
def cities_in_radius(center_lat, center_lon, radius_km) do
  NgaGeoname.within_radius(center_lat, center_lon, radius_km,
    feature_class: :P,
    min_population: 10_000
  )
  |> Enum.sort_by(& &1.population, :desc)
end
```

### 5. Major Cities by Country

```elixir
def major_cities_by_country(country_code) do
  NgaGeoname.base_query()
  |> NgaGeoname.by_country(country_code)
  |> NgaGeoname.major_cities()
  |> NgaGeoname.order_by_population()
  |> Repo.all()
end
```

## Performance Tips

### 1. Always Use Spatial Indexes

```elixir
# GOOD: Uses spatial index (KNN)
NgaGeoname.find_nearest(lat, lon, limit: 10)

# BAD: Sequential scan
NgaGeoname.base_query()
|> order_by([g], fragment("? <-> ?", g.location, ^point))
# MISSING LIMIT!
```

### 2. Filter Before Spatial Operations

```elixir
# GOOD: Filter first, then spatial query
NgaGeoname.base_query()
|> NgaGeoname.by_country("CZ")  # Uses B-tree index
|> NgaGeoname.find_nearest(lat, lon, limit: 10)  # Uses spatial index

# LESS OPTIMAL: Spatial query on entire dataset
NgaGeoname.find_nearest(lat, lon, limit: 10)
|> Enum.filter(&(&1.country_code == "CZ"))
```

### 3. Use Covering Indexes

```elixir
# Covering index includes name, population, location
NgaGeoname.base_query()
|> NgaGeoname.by_country("CZ")
|> select([g], %{name: g.name, population: g.population})
# No table lookup needed!
```

### 4. Refresh Statistics After Bulk Import

```elixir
# After importing data
NgaGeoname.analyze_table()
NgaGeoname.refresh_statistics()
```

## Troubleshooting

### Import Fails with Memory Error

**Solution**: Reduce batch size

```elixir
NgaGeonamesLoader.import_file(path, batch_size: 1000)  # Instead of 5000
```

### Queries Are Slow

**Solution**: Check indexes and statistics

```sql
-- Verify spatial index exists
SELECT indexname FROM pg_indexes WHERE tablename = 'nga_geonames';

-- Update statistics
ANALYZE nga_geonames;
```

### Inaccurate Distance Calculations

**Solution**: Use geography type (automatically handled by NgaGeoname module)

```elixir
# Correct: Uses geography for accurate distances
NgaGeoname.within_radius(lat, lon, radius_km)
```

### Missing Results in Queries

**Solution**: Check coordinate order (longitude, latitude)

```elixir
# PostGIS uses (longitude, latitude) order
point = %Geo.Point{coordinates: {lon, lat}, srid: 4326}  # CORRECT
# NOT: {lat, lon}
```

## Next Steps

1. **Read Performance Guide**: [/Users/korczis/dev/prismatic-platform/docs/database/nga-geonames-performance-guide.md](./nga-geonames-performance-guide.md)
2. **Review Migration**: [/Users/korczis/dev/prismatic-platform/apps/prismatic/priv/repo/migrations/20251001230000_create_nga_geonames_tables.exs](../../apps/prismatic/priv/repo/migrations/20251001230000_create_nga_geonames_tables.exs)
3. **Explore Schema**: [/Users/korczis/dev/prismatic-platform/apps/prismatic/lib/prismatic/reference_data/nga_geoname.ex](../../apps/prismatic/lib/prismatic/reference_data/nga_geoname.ex)
4. **Run Tests**: `mix test test/prismatic/reference_data/nga_geoname_test.exs`

## Support

For issues or questions:
- Check [Performance Guide](./nga-geonames-performance-guide.md)
- Review [PostGIS Documentation](https://postgis.net/documentation/)
- Search existing issues in repository

---

**Last Updated**: 2025-10-01
**Version**: 1.0
**Maintainer**: Prismatic Platform Team

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
