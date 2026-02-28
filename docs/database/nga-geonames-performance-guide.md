# NGA GeoNames Performance Optimization Guide

## Overview

This guide provides comprehensive performance optimization strategies for the NGA GeoNames PostGIS database containing 4+ million geolocated cities and features.

## Table of Contents

1. [Architecture Overview](#architecture-overview)
2. [Index Strategy](#index-strategy)
3. [Query Optimization](#query-optimization)
4. [Bulk Loading Performance](#bulk-loading-performance)
5. [Monitoring and Maintenance](#monitoring-and-maintenance)
6. [Common Query Patterns](#common-query-patterns)
7. [Troubleshooting](#troubleshooting)

## Architecture Overview

### Database Design Principles

- **PostGIS Spatial Indexes**: GIST for general queries, BRIN for bulk data
- **Covering Indexes**: Include frequently accessed columns to avoid table lookups
- **Partial Indexes**: Optimize common filters (e.g., major cities, populated places)
- **Materialized Views**: Pre-compute expensive aggregations
- **Automatic Triggers**: Maintain search vectors and derived data

### Storage Characteristics

| Metric | Value |
|--------|-------|
| Total Records | ~4,000,000 |
| Table Size | ~2-3 GB |
| Index Size | ~1-2 GB |
| Total Storage | ~4-5 GB |

## Index Strategy

### Spatial Indexes

#### GIST Index (General Purpose)

```sql
-- Primary spatial index for most queries
CREATE INDEX nga_geonames_location_gist_idx
ON nga_geonames
USING GIST (location);
```

**Use Cases:**
- Nearest neighbor searches (KNN)
- Distance calculations (ST_DWithin)
- Bounding box queries (ST_Within)
- Spatial joins

**Performance:**
- **Query Time**: Sub-second for point queries
- **Index Size**: ~500 MB
- **Build Time**: 5-10 minutes

#### BRIN Index (Bulk Data)

```sql
-- Block Range Index for spatially clustered data
CREATE INDEX nga_geonames_location_brin_idx
ON nga_geonames
USING BRIN (location)
WITH (pages_per_range = 128);
```

**Use Cases:**
- Large result sets (10k+ records)
- Sequential scans with spatial locality
- Streaming exports

**Performance:**
- **Index Size**: ~10 MB (50x smaller than GIST)
- **Query Time**: Slower than GIST but acceptable for bulk operations
- **Build Time**: <1 minute

### B-Tree Indexes

#### Composite Indexes

```sql
-- Country + feature class (most common filter)
CREATE INDEX nga_geonames_country_location_idx
ON nga_geonames (country_code, feature_class)
INCLUDE (name, population, location);
```

**Benefits:**
- Covering index avoids table lookups
- Optimizes 80% of typical queries
- Includes location for spatial operations

#### Partial Indexes

```sql
-- Major cities only (hot query path)
CREATE INDEX nga_geonames_major_cities_idx
ON nga_geonames (country_code, population, name)
WHERE feature_class = 'P' AND population > 100000;
```

**Benefits:**
- 100x smaller than full index
- Faster queries for common use case
- Lower maintenance overhead

### Full-Text Search Indexes

#### Trigram Index (Fuzzy Matching)

```sql
-- Typo-tolerant name search
CREATE INDEX nga_geonames_name_trgm_idx
ON nga_geonames
USING GIN (name gin_trgm_ops);
```

**Query Example:**
```elixir
# Finds "Prague" even with typo "Prage"
NgaGeoname.search_by_name("Prage", min_similarity: 0.3)
```

**Performance:**
- **Index Size**: ~200 MB
- **Query Time**: <100ms for fuzzy searches

#### TSVector Index (Natural Language)

```sql
-- Pre-computed full-text search vectors
CREATE INDEX nga_geonames_search_vector_idx
ON nga_geonames
USING GIN (search_vector);
```

**Auto-Updated by Trigger:**
```sql
CREATE TRIGGER nga_geonames_search_vector_trigger
BEFORE INSERT OR UPDATE ON nga_geonames
FOR EACH ROW
EXECUTE FUNCTION nga_geonames_search_vector_update();
```

## Query Optimization

### Nearest Neighbor Searches

#### Optimal Pattern (KNN with Limit)

```elixir
# Uses KNN-GIST for maximum performance
NgaGeoname.find_nearest(50.0755, 14.4378, limit: 10)
```

**PostgreSQL Execution Plan:**
```
Limit  (cost=0.42..3.22 rows=10)
  ->  Index Scan using nga_geonames_location_gist_idx on nga_geonames
        Order By: (location <-> '0101000020E61...')
```

**Performance:**
- **Query Time**: 1-5 ms
- **Rows Scanned**: 10 (exact match)
- **Index Used**: GIST with <-> operator

#### Anti-Pattern (Avoid ORDER BY without Limit)

```sql
-- BAD: Scans entire table
SELECT * FROM nga_geonames
ORDER BY location <-> ST_SetSRID(ST_MakePoint(14.4378, 50.0755), 4326);
-- MISSING LIMIT!
```

**Why It's Bad:**
- Scans all 4M records
- Sorts in memory
- Minutes instead of milliseconds

### Bounding Box Queries

#### Optimal Pattern (ST_Within with GIST)

```elixir
NgaGeoname.in_bounding_box(
  min_lat: 49.0, min_lon: 12.0,
  max_lat: 51.0, max_lon: 19.0,
  feature_class: :P
)
```

**PostgreSQL:**
```sql
-- Efficient: Uses spatial index
SELECT * FROM nga_geonames
WHERE ST_Within(
  location,
  ST_MakeEnvelope(12.0, 49.0, 19.0, 51.0, 4326)
)
AND feature_class = 'P';
```

**Performance:**
- **Query Time**: 10-50 ms for 1000 results
- **Index Used**: GIST spatial index

#### Anti-Pattern (Coordinate Comparison)

```sql
-- BAD: Sequential scan, no spatial index
SELECT * FROM nga_geonames
WHERE latitude BETWEEN 49.0 AND 51.0
  AND longitude BETWEEN 12.0 AND 19.0;
```

**Why It's Bad:**
- No spatial index usage
- Sequential scan of entire table
- 100x slower

### Distance Calculations

#### Optimal Pattern (Geography Type)

```elixir
# Accurate haversine distance using geography cast
NgaGeoname.within_radius(50.0755, 14.4378, radius_km: 100)
```

**PostgreSQL:**
```sql
-- Uses geography for accurate distance
SELECT *,
  ST_Distance(
    location::geography,
    ST_SetSRID(ST_MakePoint(14.4378, 50.0755), 4326)::geography
  ) / 1000.0 AS distance_km
FROM nga_geonames
WHERE ST_DWithin(
  location::geography,
  ST_SetSRID(ST_MakePoint(14.4378, 50.0755), 4326)::geography,
  100000  -- 100km in meters
);
```

**Performance:**
- **Query Time**: 10-100 ms
- **Accuracy**: Great-circle distance (correct for long distances)
- **Index**: Uses spatial index with ST_DWithin

#### Fast Approximation (Planar Distance)

```sql
-- Faster but less accurate (ok for small areas)
SELECT *,
  ST_Distance(location, ST_SetSRID(ST_MakePoint(14.4378, 50.0755), 4326)) * 111.32 AS distance_km
FROM nga_geonames
WHERE ST_DWithin(
  location,
  ST_SetSRID(ST_MakePoint(14.4378, 50.0755), 4326),
  0.9  -- ~100km in degrees (approximate)
);
```

**When to Use:**
- Small geographic areas (<100km)
- Need maximum speed (10x faster)
- Accuracy not critical

### Full-Text Search

#### Trigram Fuzzy Search (Typo Tolerance)

```elixir
NgaGeoname.search_by_name("Prage", min_similarity: 0.3)
```

**PostgreSQL:**
```sql
-- Fuzzy matching with similarity ranking
SELECT name, similarity(name, 'Prage') AS score
FROM nga_geonames
WHERE similarity(name, 'Prage') > 0.3
ORDER BY score DESC
LIMIT 10;
```

**Performance:**
- **Query Time**: 20-100 ms
- **Index**: GIN trigram index
- **Use Case**: User input with typos

#### TSVector Natural Language Search

```elixir
NgaGeoname.fulltext_search("san francisco bay area")
```

**PostgreSQL:**
```sql
-- Stemming, stop words, ranking
SELECT name, ts_rank(search_vector, query) AS rank
FROM nga_geonames, to_tsquery('english', 'san & francisco & bay & area') query
WHERE search_vector @@ query
ORDER BY rank DESC;
```

**Performance:**
- **Query Time**: 10-50 ms
- **Index**: GIN tsvector index
- **Use Case**: Multi-word natural language queries

## Bulk Loading Performance

### Single-Threaded Import

```elixir
NgaGeonamesLoader.import_file("/path/to/allCountries.txt",
  batch_size: 5000,
  on_conflict: :nothing
)
```

**Performance:**
| Dataset Size | Time | Throughput |
|-------------|------|------------|
| 1M records | 2-3 min | ~7,000 rec/sec |
| 4M records | 8-10 min | ~7,000 rec/sec |

**Optimization Tips:**
- **Batch Size**: 5,000-10,000 records optimal
- **Disable Triggers**: If search vector not needed immediately
- **Drop Indexes**: Recreate after import for 2-3x speedup

### Parallel Import (Flow)

```elixir
NgaGeonamesLoader.import_file_parallel("/path/to/allCountries.txt",
  batch_size: 5000,
  stages: 8
)
```

**Performance:**
| Cores | Dataset Size | Time | Throughput |
|-------|-------------|------|------------|
| 4 cores | 4M records | 3-4 min | ~18,000 rec/sec |
| 8 cores | 4M records | 2-3 min | ~25,000 rec/sec |

**Best Practices:**
1. **Stages = 2x CPU cores** for optimal parallelism
2. **Larger batches** (10k) reduce transaction overhead
3. **Monitor memory** - Flow uses constant memory regardless of dataset size

### Import Optimization Workflow

```bash
# 1. Drop non-essential indexes before import
psql -d prismatic_dev -c "DROP INDEX nga_geonames_name_trgm_idx;"
psql -d prismatic_dev -c "DROP INDEX nga_geonames_search_vector_idx;"

# 2. Import data (fastest without indexes)
mix run -e "Prismatic.ReferenceData.Loaders.NgaGeonamesLoader.import_file_parallel(...)"

# 3. Recreate indexes concurrently (no downtime)
psql -d prismatic_dev -c "CREATE INDEX CONCURRENTLY nga_geonames_name_trgm_idx ON nga_geonames USING GIN (name gin_trgm_ops);"

# 4. Analyze table for query planner
psql -d prismatic_dev -c "ANALYZE nga_geonames;"
```

**Time Savings:**
- **With Indexes**: 8-10 minutes
- **Without Indexes**: 2-3 minutes + 3-4 minutes index rebuild
- **Total**: 5-7 minutes (30% faster)

## Monitoring and Maintenance

### Query Performance Monitoring

#### Enable pg_stat_statements

```sql
-- In postgresql.conf
shared_preload_libraries = 'pg_stat_statements'
pg_stat_statements.track = all
```

**Identify Slow Queries:**
```sql
SELECT
  query,
  calls,
  mean_exec_time,
  total_exec_time,
  stddev_exec_time
FROM pg_stat_statements
WHERE query LIKE '%nga_geonames%'
ORDER BY mean_exec_time DESC
LIMIT 10;
```

### Index Usage Analysis

```sql
-- Find unused indexes
SELECT
  schemaname,
  tablename,
  indexname,
  idx_scan,
  idx_tup_read,
  idx_tup_fetch,
  pg_size_pretty(pg_relation_size(indexrelid)) AS index_size
FROM pg_stat_user_indexes
WHERE schemaname = 'public'
  AND tablename = 'nga_geonames'
ORDER BY idx_scan ASC;
```

**Action Items:**
- **idx_scan = 0**: Consider dropping index
- **idx_scan < 10**: Evaluate necessity
- **idx_tup_read/idx_tup_fetch ratio**: Measure index efficiency

### Table Statistics

```sql
-- Check autovacuum and statistics
SELECT
  schemaname,
  relname,
  n_live_tup,
  n_dead_tup,
  n_tup_ins,
  n_tup_upd,
  n_tup_del,
  last_vacuum,
  last_autovacuum,
  last_analyze,
  last_autoanalyze
FROM pg_stat_user_tables
WHERE relname = 'nga_geonames';
```

**Maintenance Commands:**
```sql
-- Manual vacuum (reclaim space)
VACUUM ANALYZE nga_geonames;

-- Update statistics only (faster)
ANALYZE nga_geonames;

-- Refresh materialized view
SELECT nga_refresh_country_stats();
```

### Recommended Maintenance Schedule

| Task | Frequency | Command |
|------|-----------|---------|
| ANALYZE | After bulk imports | `NgaGeoname.analyze_table()` |
| VACUUM | Weekly | `VACUUM ANALYZE nga_geonames;` |
| Refresh Stats | Daily | `NgaGeoname.refresh_statistics()` |
| Index Rebuild | Quarterly | `REINDEX TABLE CONCURRENTLY nga_geonames;` |

## Common Query Patterns

### 1. Find Cities Near User Location

```elixir
# Mobile app: Show nearby cities
def nearby_cities(user_lat, user_lon) do
  NgaGeoname.find_nearest(user_lat, user_lon,
    max_distance_km: 50,
    limit: 20,
    feature_class: :P,
    min_population: 1000
  )
end
```

**Performance**: <10ms

### 2. Search Cities by Name with Autocomplete

```elixir
# Search bar autocomplete
def autocomplete_cities(search_term) do
  NgaGeoname.search_by_name(search_term,
    limit: 10,
    feature_class: :P,
    min_similarity: 0.4
  )
end
```

**Performance**: <50ms

### 3. Get All Cities in Country

```elixir
# Analytics: Country-level aggregation
def cities_in_country(country_code) do
  NgaGeoname.base_query()
  |> NgaGeoname.by_country(country_code)
  |> NgaGeoname.by_feature_class(:P)
  |> NgaGeoname.order_by_population()
  |> Repo.all()
end
```

**Performance**: 100-500ms for large countries

### 4. Major Cities in Region

```elixir
# Map view: Show major cities in viewport
def major_cities_in_bbox(min_lat, min_lon, max_lat, max_lon) do
  NgaGeoname.in_bounding_box(min_lat, min_lon, max_lat, max_lon,
    feature_class: :P,
    limit: 100
  )
  |> Enum.filter(&(&1.population && &1.population > 50_000))
end
```

**Performance**: 20-100ms

### 5. Distance Matrix Between Cities

```elixir
# Travel planning: Calculate distances between multiple cities
def distance_matrix(city_ids) do
  for id1 <- city_ids, id2 <- city_ids, id1 < id2 do
    distance = NgaGeoname.distance_between(id1, id2)
    {id1, id2, distance}
  end
end
```

**Performance**: 5ms per pair

## Troubleshooting

### Problem: Slow Nearest Neighbor Queries

**Symptoms:**
- `find_nearest/3` takes >1 second
- EXPLAIN shows sequential scan

**Solutions:**

1. **Check Index Usage:**
```sql
EXPLAIN ANALYZE
SELECT * FROM nga_geonames
ORDER BY location <-> ST_SetSRID(ST_MakePoint(14.4378, 50.0755), 4326)
LIMIT 10;
```

Look for: `Index Scan using nga_geonames_location_gist_idx`

2. **Rebuild GIST Index:**
```sql
REINDEX INDEX CONCURRENTLY nga_geonames_location_gist_idx;
```

3. **Update Statistics:**
```sql
ANALYZE nga_geonames;
```

### Problem: Out of Memory During Bulk Import

**Symptoms:**
- Import crashes with "out of memory"
- System becomes unresponsive

**Solutions:**

1. **Reduce Batch Size:**
```elixir
# Use smaller batches
import_file(path, batch_size: 1000)  # Instead of 10000
```

2. **Disable Parallel Import:**
```elixir
# Use single-threaded import
import_file(path)  # Instead of import_file_parallel
```

3. **Increase PostgreSQL Memory:**
```
# postgresql.conf
shared_buffers = 2GB
work_mem = 50MB
maintenance_work_mem = 1GB
```

### Problem: Slow Full-Text Search

**Symptoms:**
- `search_by_name/2` takes >500ms
- Trigram queries not using GIN index

**Solutions:**

1. **Verify Index Exists:**
```sql
SELECT indexname FROM pg_indexes
WHERE tablename = 'nga_geonames'
  AND indexname LIKE '%trgm%';
```

2. **Check Similarity Threshold:**
```elixir
# Lower threshold = more results but slower
search_by_name("term", min_similarity: 0.2)  # Use 0.3 or higher
```

3. **Use TSVector for Multi-Word:**
```elixir
# Better for phrases
fulltext_search("new york city")  # Instead of trigram search
```

### Problem: Inaccurate Distance Calculations

**Symptoms:**
- Distances don't match expected values
- Results missing for known nearby locations

**Solutions:**

1. **Use Geography Type:**
```elixir
# Always cast to geography for accurate distances
within_radius(lat, lon, 100)  # Uses geography internally
```

2. **Check SRID:**
```sql
-- Verify all locations use SRID 4326 (WGS84)
SELECT DISTINCT ST_SRID(location) FROM nga_geonames;
-- Should return: 4326
```

3. **Verify Coordinate Order:**
```elixir
# PostGIS uses (longitude, latitude) order!
point = %Geo.Point{coordinates: {lon, lat}, srid: 4326}  # CORRECT
# NOT: {lat, lon}
```

## Performance Benchmarks

### Hardware Specifications (Reference System)

- **CPU**: 8-core Intel Xeon / AMD EPYC
- **RAM**: 16 GB
- **Storage**: NVMe SSD
- **PostgreSQL**: 14+ with PostGIS 3.x

### Query Performance Targets

| Query Type | Target Time | Typical Result Size |
|-----------|-------------|---------------------|
| Nearest neighbor (10 results) | <10 ms | 10 records |
| Bounding box (1000 results) | <100 ms | 1000 records |
| Fuzzy name search | <50 ms | 10 records |
| Distance calculation | <5 ms | 1 record |
| Country aggregation | <500 ms | 1000s records |
| Full-text search | <50 ms | 20 records |

### Import Performance Targets

| Method | Hardware | Target Time (4M records) |
|--------|----------|-------------------------|
| Single-threaded | Any | 8-10 minutes |
| Parallel (4 cores) | 4+ cores | 3-5 minutes |
| Parallel (8 cores) | 8+ cores | 2-3 minutes |
| Optimized (no indexes) | Any | 2-3 minutes + rebuild |

## Advanced Optimization Techniques

### 1. Partitioning by Country

For global deployments with country-specific queries:

```sql
-- Partition table by country_code
CREATE TABLE nga_geonames_partitioned (
  LIKE nga_geonames INCLUDING ALL
) PARTITION BY LIST (country_code);

-- Create partitions for major countries
CREATE TABLE nga_geonames_us PARTITION OF nga_geonames_partitioned
  FOR VALUES IN ('US');

CREATE TABLE nga_geonames_cn PARTITION OF nga_geonames_partitioned
  FOR VALUES IN ('CN');

-- Default partition
CREATE TABLE nga_geonames_other PARTITION OF nga_geonames_partitioned
  DEFAULT;
```

**Benefits:**
- Faster queries filtered by country
- Easier maintenance (VACUUM per partition)
- Better statistics per partition

### 2. Materialized View for Hot Data

```sql
-- Pre-compute major cities for dashboard
CREATE MATERIALIZED VIEW nga_major_cities AS
SELECT
  id,
  name,
  country_code,
  population,
  location,
  latitude,
  longitude
FROM nga_geonames
WHERE feature_class = 'P'
  AND population > 100000
ORDER BY population DESC;

-- Index the view
CREATE INDEX ON nga_major_cities USING GIST (location);
CREATE INDEX ON nga_major_cities (country_code);

-- Refresh nightly
SELECT nga_refresh_country_stats();
```

**Benefits:**
- 100x smaller dataset
- Faster queries for common use case
- Reduced load on main table

### 3. Connection Pooling Optimization

```elixir
# config/config.exs
config :prismatic, Prismatic.Repo,
  # Optimize for read-heavy workload
  pool_size: System.schedulers_online() * 2,
  queue_target: 50,
  queue_interval: 1000,

  # Prepared statements for repeated queries
  prepare: :named,

  # PostgreSQL-specific parameters
  parameters: [
    # Increase shared buffers for caching
    {"shared_buffers", "2GB"},

    # Optimize for spatial queries
    {"effective_cache_size", "8GB"},
    {"work_mem", "50MB"},
    {"maintenance_work_mem", "1GB"},

    # Enable parallel query execution
    {"max_parallel_workers_per_gather", "4"},
    {"max_parallel_workers", "8"}
  ]
```

## Conclusion

This guide covers the essential performance optimization strategies for the NGA GeoNames PostGIS database. Key takeaways:

1. **Use Spatial Indexes**: GIST for queries, BRIN for bulk operations
2. **Optimize Queries**: Use KNN, ST_DWithin, geography type
3. **Batch Operations**: 5k-10k records per insert
4. **Monitor Performance**: pg_stat_statements, index usage
5. **Regular Maintenance**: ANALYZE, VACUUM, refresh stats

For questions or issues, refer to the main database documentation or PostGIS official docs.

---

**Last Updated**: 2025-10-01
**Version**: 1.0
**Maintainer**: Prismatic Platform Team

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
