+++
title = "Prismatic Storage DuckDB"
weight = 40
[extra]
icon = "table-cells"
color = "orange"
description = "DuckDB adapter for analytical queries and columnar data processing"
category = "Storage"
files = "75"
status = "Development"
+++

## Overview

[Prismatic Storage](@/glossary/prismatic-storage.md) [DuckDB](@/glossary/duckdb.md) implements the platform's storage adapter [protocol](@/glossary/protocol.md) using DuckDB, an embedded analytical database optimized for columnar storage and vectorized query execution. It serves analytical workloads such as log analysis, time-series aggregation, [OSINT](@/glossary/osint.md) data exploration, and large-scale security metric computation -- use cases where the columnar layout and parallel query engine deliver orders-of-magnitude performance improvements over row-oriented databases.

DuckDB fills a specific niche in the platform's storage architecture. Datasets that are too large for in-memory [ETS](@/glossary/ets.md) processing but do not warrant the operational overhead of a dedicated [PostgreSQL](@/glossary/postgresql.md) instance can be served efficiently by DuckDB's embedded engine. The adapter supports zero-copy integration with Parquet and CSV files, enabling direct analytical queries over data exports from other platform components without requiring explicit import steps. The `duckdbex` library provides native NIF bindings to the DuckDB C library, with query execution managed through a supervised [OTP](@/glossary/otp.md) process pool.

The adapter implements the Storable, Identifiable, Queryable, and Streamable traits defined in [Prismatic Storage Core](@/apps/prismatic-storage-core.md), making it interchangeable with other storage backends through the platform's [adapter pattern](@/glossary/adapter-pattern.md). Applications can switch between ETS, [Ecto](@/glossary/ecto.md)/PostgreSQL, and DuckDB storage by changing a configuration value, without modifying business logic.

## Architecture

```
Application Layer --> Storage Adapter Protocol --> DuckDB Adapter
        |                    |                       |
  Business Logic      Protocol Dispatch        DuckDB Engine (duckdbex NIF)
  Query Interface     Adapter Selection        Columnar Storage
  Result Mapping      Error Handling           Vectorized Execution
        |                                          |
  External Data <-- Zero-Copy Integration --> Parquet/CSV/Arrow
```

The adapter is implemented as an OTP application (`PrismaticStorage.DuckDB.Application`) with a supervised connection pool. The connection pool manages access to the embedded DuckDB database file, serializing write operations while allowing concurrent read access through DuckDB's MVCC isolation. The query engine translates both structured API calls and raw SQL queries into DuckDB operations, with results serialized back through the adapter protocol's standard `{:ok, result}` / `{:error, reason}` tuple pattern.

## Key Modules

| Module | Purpose |
|--------|---------|
| `PrismaticStorage.DuckDB` | Main adapter module implementing Storage Core traits |
| `PrismaticStorage.DuckDB.Application` | OTP Application with supervised connection pool |
| `PrismaticStorage.DuckDB.Connection` | Managed DuckDB connection lifecycle |
| `PrismaticStorage.DuckDB.Query` | SQL query builder and result parser |
| `PrismaticStorage.DuckDB.Import` | Parquet/CSV import with schema detection |
| `PrismaticStorage.DuckDB.Export` | Query result export to Parquet/CSV formats |

## Configuration

```elixir
config :prismatic_storage_duckdb, PrismaticStorage.DuckDB,
  path: "priv/data/analytics.duckdb",
  memory_limit: "4GB",
  threads: 4,
  timeout: 15_000
```

## API Reference

```elixir
# Analytical query with aggregation
{:ok, results} = PrismaticStorageDuckdb.query("""
  SELECT date_trunc('day', created_at) as day,
         count(*) as signals,
         avg(severity_score) as avg_severity
  FROM signals
  WHERE entity = 'example.com'
  GROUP BY 1
  ORDER BY 1
""")

# Direct query over external Parquet without import
{:ok, results} = PrismaticStorageDuckdb.query("""
  SELECT * FROM read_parquet('exports/osint_*.parquet')
  WHERE severity >= 7
""")

# Import from Parquet file
{:ok, _} = PrismaticStorageDuckdb.import("signals.parquet", :signals)

# Export query results to Parquet with compression
{:ok, path} = PrismaticStorageDuckdb.export(:signals, "output.parquet",
  format: :parquet, compression: :zstd)

# Standard adapter protocol operations
:ok = PrismaticStorageDuckdb.put(adapter, "metrics:2024-01", %{visits: 10_000})
{:ok, data} = PrismaticStorageDuckdb.get(adapter, "metrics:2024-01")
```

## Testing

```bash
mix test apps/prismatic_storage_duckdb/test
mix test apps/prismatic_storage_duckdb/test --cover
```

| Test Category | Tests | What It Verifies |
|--------------|-------|------------------|
| Adapter Contract | Shared suite | Storable, Identifiable, Queryable, Streamable compliance |
| SQL Queries | 12 | Aggregation, window functions, CTEs |
| Parquet I/O | 8 | Import/export correctness, compression |
| Concurrency | 6 | Read/write isolation under concurrent access |

## Integration Points

- **[Prismatic Storage Core](@/apps/prismatic-storage-core.md)** -- Implements the core storage adapter behaviour and trait contracts
- **[Prismatic Signals](@/apps/prismatic-signals.md)** -- Analytical queries over historical signal data
- **[Prismatic OSINT Core](@/apps/prismatic-osint-core.md)** -- Large-scale OSINT data exploration and aggregation
- **[Prismatic Monte Carlo](@/apps/prismatic-monte-carlo.md)** -- Simulation result storage and statistical analysis

## NABLA Compliance

DuckDB operations carry full provenance metadata through telemetry events. Query results include source file paths for Parquet-based queries and table identifiers for internal queries, satisfying the Provenance Mandatory axiom. The analytical nature of DuckDB queries inherently supports Signal Plurality by enabling aggregation across multiple data sources in a single query. Time Decay is naturally modeled through SQL temporal functions (`date_trunc`, window functions) that weight recent observations appropriately.

## Performance

| Metric | Value |
|--------|-------|
| Analytical queries vs row-based DBs | 10-100x faster |
| Data compression ratio | 5-10x |
| Parallel query threads | Configurable (default: 4) |
| Parquet read throughput | Hundreds of MB/s |
| Memory-efficient streaming | Constant memory for large datasets |

## Related Resources

- [Prismatic Storage ETS](@/apps/prismatic-storage-ets.md) -- In-memory adapter for hot path data
- [Prismatic Storage Ecto](@/apps/prismatic-storage-ecto.md) -- PostgreSQL adapter for transactional workloads
- [Prismatic Storage](@/apps/prismatic-storage.md) -- Unified storage coordination layer
