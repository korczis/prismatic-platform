+++
title = "TimescaleDB"
weight = 12
[extra]
category = "infrastructure"
description = "PostgreSQL extension optimized for time-series data with automatic partitioning, compression, and continuous aggregates."
related_terms = ["postgresql", "metrics", "observability", "easm", "ecto", "timescaledb"]
+++

## Definition

TimescaleDB is an open-source [PostgreSQL](@/glossary/postgresql.md) extension that transforms PostgreSQL into a high-performance time-series database. It introduces hypertables -- automatically partitioned tables that split data by time intervals (called chunks) -- while maintaining full PostgreSQL compatibility. Applications interact with hypertables using standard SQL (INSERT, SELECT, JOIN, CTE, window functions), but the underlying storage engine is optimized for the write-heavy, time-ordered, range-query patterns that characterize time-series workloads.

The core insight behind TimescaleDB is that time-series data has different access patterns than transactional data. Writes are predominantly inserts (append-only, monotonically increasing timestamps). Reads are predominantly range scans (last hour, last day, last month). Old data is rarely modified but frequently aggregated. These patterns enable aggressive optimizations: automatic chunk-based partitioning eliminates index bloat on large tables, native columnar compression achieves 90%+ space savings on historical data, and continuous aggregates provide materialized views that auto-refresh without manual maintenance.

Because TimescaleDB is a PostgreSQL extension rather than a separate database, it inherits all of PostgreSQL's strengths: ACID transactions, advanced indexing (B-tree, GiST, GIN, BRIN), full-text search, JSON support, PostGIS geospatial queries, and the entire PostgreSQL ecosystem of tools, drivers, and operational knowledge. Applications can join time-series hypertables with regular relational tables in a single query, eliminating the data integration challenges that arise when time-series data lives in a separate specialized database.

## Core Concepts

### Hypertables

A hypertable is a TimescaleDB table that is automatically partitioned into chunks by time:

```sql
-- Create a regular PostgreSQL table
CREATE TABLE security_ratings (
    time        TIMESTAMPTZ NOT NULL,
    domain      TEXT NOT NULL,
    score       FLOAT NOT NULL,
    grade       CHAR(1) NOT NULL,
    details     JSONB
);

-- Convert to a hypertable (automatic time-based partitioning)
SELECT create_hypertable('security_ratings', 'time',
    chunk_time_interval => INTERVAL '1 day'
);

-- Queries work with standard SQL -- TimescaleDB optimizes internally
SELECT domain, avg(score), count(*)
FROM security_ratings
WHERE time > NOW() - INTERVAL '7 days'
GROUP BY domain
ORDER BY avg(score) DESC;
```

| Concept | Description | Benefit |
|---------|-----------|---------|
| **Hypertable** | Virtual table spanning multiple chunks | Standard SQL interface, automatic partitioning |
| **Chunk** | Physical partition covering a time interval | Efficient pruning, parallel query, independent compression |
| **Chunk interval** | Time range per chunk (e.g., 1 day, 1 hour) | Tunable based on data volume and query patterns |
| **Space partitioning** | Optional secondary partitioning (e.g., by domain) | Multi-tenant workloads, parallel ingest |

### Compression

TimescaleDB's native compression converts row-oriented chunks into columnar format, achieving dramatic space savings:

```sql
-- Enable compression on the hypertable
ALTER TABLE security_ratings SET (
    timescaledb.compress,
    timescaledb.compress_segmentby = 'domain',
    timescaledb.compress_orderby = 'time DESC'
);

-- Add a compression policy: compress chunks older than 7 days
SELECT add_compression_policy('security_ratings', INTERVAL '7 days');
```

| Aspect | Uncompressed | Compressed |
|--------|-------------|-----------|
| **Storage** | 100 GB | 5-10 GB (90-95% reduction) |
| **Write Speed** | Full speed | Read-only (must decompress to modify) |
| **Read Speed** | Standard PostgreSQL | Faster for analytical queries (columnar) |
| **Index Support** | All PostgreSQL indexes | Segment-based scanning |

### Continuous Aggregates

Continuous aggregates are materialized views that automatically and incrementally refresh as new data arrives:

```sql
-- Create a continuous aggregate for hourly security score averages
CREATE MATERIALIZED VIEW security_ratings_hourly
WITH (timescaledb.continuous) AS
SELECT
    time_bucket('1 hour', time) AS bucket,
    domain,
    avg(score) AS avg_score,
    min(score) AS min_score,
    max(score) AS max_score,
    count(*) AS measurement_count
FROM security_ratings
GROUP BY bucket, domain;

-- Add a refresh policy: update every hour, covering the last 2 hours
SELECT add_continuous_aggregate_policy('security_ratings_hourly',
    start_offset => INTERVAL '2 hours',
    end_offset => INTERVAL '1 hour',
    schedule_interval => INTERVAL '1 hour'
);

-- Query the aggregate (fast -- reads pre-computed data)
SELECT domain, avg_score
FROM security_ratings_hourly
WHERE bucket > NOW() - INTERVAL '24 hours'
ORDER BY avg_score DESC;
```

### Retention Policies

Automated data lifecycle management through retention policies:

```sql
-- Automatically drop chunks older than 1 year
SELECT add_retention_policy('security_ratings', INTERVAL '1 year');

-- Keep raw data for 30 days, aggregated data for 2 years
SELECT add_retention_policy('security_ratings', INTERVAL '30 days');
SELECT add_retention_policy('security_ratings_hourly', INTERVAL '2 years');
```

## TimescaleDB Functions

| Function | Purpose | Example |
|----------|---------|---------|
| **`time_bucket()`** | Group timestamps into fixed intervals | `time_bucket('5 minutes', time)` |
| **`first()` / `last()`** | First/last value in a time bucket | `first(score, time)` |
| **`time_bucket_gapfill()`** | Fill missing time intervals with values | Interpolation for dashboards |
| **`histogram()`** | Create histogram of values | Distribution analysis |
| **`approximate_row_count()`** | Fast approximate count | Dashboard counters |
| **`chunks_detailed_size()`** | Per-chunk storage statistics | Capacity planning |

## Implementation in Prismatic Platform

The Prismatic Platform uses TimescaleDB for all time-series data workloads, integrated through [Ecto](@/glossary/ecto.md) and the platform's storage adapter layer:

- **Security Rating History**: The [Perimeter](@/glossary/easm.md) module stores historical security ratings (A-F grades with numeric 300-900 scores) as time-series data. Each domain's rating is tracked over time, enabling trend analysis ("has example.com's score improved this quarter?") and regression detection ("alert when a score drops more than 50 points").
- **Compliance Assessment Snapshots**: NIS2 and ZKB compliance assessment results are stored as time-series records, providing an audit trail for regulatory reporting and enabling compliance trend visualization.
- **Quality [Metric](@/glossary/metrics.md) Trends**: Platform quality metrics (13 quality domains, QDP scores, test coverage) are stored in TimescaleDB for long-term trend analysis. Continuous aggregates power the quality dashboard's hourly, daily, and weekly trend views.
- **Telemetry Event Streams**: High-volume telemetry events (agent execution metrics, storage adapter latencies, API response times) are stored in hypertables with automatic compression for historical data.
- **Asset Discovery Timelines**: Attack surface changes over time -- new domains discovered, certificates expiring, services appearing or disappearing -- are tracked as time-series events for change detection and alerting.
- **[Observability](@/glossary/observability.md) Infrastructure**: TimescaleDB serves as the storage backend for the platform's metrics pillar, complementing [structured logging](@/glossary/structured-logging.md) (text-based) and [distributed tracing](@/glossary/distributed-tracing.md) (span-based) with efficient numeric time-series storage.

## Ecto Integration

TimescaleDB works seamlessly with Ecto through standard PostgreSQL adapter:

```elixir
defmodule PrismaticStorage.SecurityRating do
  use Ecto.Schema
  import Ecto.Query

  schema "security_ratings" do
    field :time, :utc_datetime_usec
    field :domain, :string
    field :score, :float
    field :grade, :string
    field :details, :map
  end

  @doc "Get average scores per domain over the last N days"
  def average_scores(days \\ 7) do
    from(r in __MODULE__,
      where: r.time > ago(^days, "day"),
      group_by: r.domain,
      select: %{
        domain: r.domain,
        avg_score: avg(r.score),
        min_score: min(r.score),
        max_score: max(r.score),
        count: count(r.id)
      },
      order_by: [desc: avg(r.score)]
    )
  end

  @doc "Detect score regressions exceeding threshold"
  def detect_regressions(threshold \\ 50.0) do
    from(r in __MODULE__,
      join: prev in __MODULE__,
      on: r.domain == prev.domain,
      where: r.time > ago(1, "day"),
      where: prev.time > ago(2, "day") and prev.time <= ago(1, "day"),
      group_by: r.domain,
      having: avg(fragment("?", prev.score)) - avg(r.score) > ^threshold,
      select: %{
        domain: r.domain,
        current_avg: avg(r.score),
        previous_avg: avg(fragment("?", prev.score)),
        drop: avg(fragment("?", prev.score)) - avg(r.score)
      }
    )
  end
end
```

## TimescaleDB vs. Alternatives

| Feature | TimescaleDB | InfluxDB | Prometheus | Standard PostgreSQL |
|---------|------------|----------|-----------|-------------------|
| **SQL Support** | Full PostgreSQL SQL | InfluxQL / Flux | PromQL | Full SQL |
| **Joins** | Yes (with any PG table) | Limited | No | Yes |
| **Compression** | Native (90%+) | Native | TSDB format | Manual (TOAST) |
| **Continuous Agg** | Native | Continuous queries | Recording rules | Materialized views (manual refresh) |
| **Ecosystem** | PostgreSQL tools + extensions | Specialized | Specialized | Full PostgreSQL |
| **Scale** | Billions of rows | Billions of points | Millions of time series | Degrades at scale |
| **Learning Curve** | Low (SQL) | Medium (new query language) | Medium (PromQL) | Low (SQL) |

## Performance Characteristics

| Workload | Standard PostgreSQL | TimescaleDB | Improvement |
|----------|-------------------|-------------|------------|
| **Insert rate** | ~50K rows/sec | ~200K rows/sec | 4x (chunk-based parallel inserts) |
| **Time range query** | Full table scan or large index | Chunk pruning | 10-100x faster |
| **Aggregation (recent)** | Query raw data | Continuous aggregate | 100-1000x faster |
| **Storage (1 year)** | 100 GB | 5-10 GB | 10-20x smaller |
| **Old data deletion** | Row-by-row DELETE | DROP CHUNK | Near-instant |

## Related Terms

- [PostgreSQL](@/glossary/postgresql.md) - Foundation database that TimescaleDB extends
- [Metrics](@/glossary/metrics.md) - Numeric measurements stored in TimescaleDB time series
- [Observability](@/glossary/observability.md) - TimescaleDB as metrics storage backend
- [EASM](@/glossary/easm.md) - Security data with time-series storage requirements
- [Ecto](@/glossary/ecto.md) - Elixir database library for TimescaleDB integration
- [Structured Logging](@/glossary/structured-logging.md) - Complementary text-based event storage
- [Distributed Tracing](@/glossary/distributed-tracing.md) - Complementary span-based request tracking
- [QDP](@/glossary/qdp.md) - Quality metrics tracked as time series for trend analysis
- [Autoheal](@/glossary/autoheal.md) - Healing operations informed by metric trends
- [Broadway](@/glossary/broadway.md) - Data pipeline producing time-series events for storage

## See Also

- [Architecture](@/architecture/_index.md) - Platform data storage architecture
- [Technologies](@/technologies/_index.md) - Database technology stack
- [Capabilities](@/capabilities/_index.md) - Time-series analysis and trend detection capabilities
