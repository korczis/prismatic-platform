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

[Prismatic Storage](@/glossary/prismatic-storage.md) [DuckDB](@/glossary/duckdb.md) implements the platform's storage adapter [protocol](@/glossary/protocol.md) using [DuckDB](@/glossary/duckdb.md), an embedded analytical database optimized for columnar storage and vectorized query execution. It serves analytical workloads such as log analysis, time-series aggregation, [OSINT](@/glossary/osint.md) data exploration, and large-scale security metric computation -- use cases where the columnar layout and parallel query engine deliver orders-of-magnitude performance improvements over row-oriented databases.

DuckDB fills a specific niche in the platform's storage architecture. Datasets that are too large for in-memory [ETS](@/glossary/ets.md) processing but do not warrant the operational overhead of a dedicated [PostgreSQL](@/glossary/postgresql.md) instance can be served efficiently by DuckDB's embedded engine. The adapter supports zero-copy integration with Parquet and CSV files, enabling direct analytical queries over data exports from other platform components without requiring explicit import steps.

The adapter implements the same storage [behaviour](@/glossary/behaviour.md) defined in [Prismatic Storage Core](@/apps/prismatic-storage-core.md), making it interchangeable with other storage backends through the platform's [adapter pattern](@/glossary/adapter-pattern.md). Applications can switch between ETS, [Ecto](@/glossary/ecto.md)/PostgreSQL, and DuckDB storage by changing a configuration value, without modifying business logic.

## Architecture

```
Application Layer → Storage Adapter Protocol → DuckDB Adapter
        ↓                    ↓                       ↓
  Business Logic      Protocol Dispatch        DuckDB Engine
  Query Interface     Adapter Selection        Columnar Storage
  Result Mapping      Error Handling           Vectorized Execution
        ↓                                          ↓
  External Data ← Zero-Copy Integration → Parquet/CSV/Arrow
```

The adapter uses NIF bindings to the DuckDB C library, with query execution managed through a supervised [OTP](@/glossary/otp.md) process pool to prevent long-running analytical queries from blocking other operations.

## Key Features

### Analytical Performance
- Columnar storage with automatic compression (LZ4, Zstd)
- Vectorized query execution for batch processing efficiency
- Parallel query processing across all available CPU cores
- Zero-copy Parquet, CSV, and Arrow interchange format integration

### Query Capabilities
- Full SQL support including window functions and CTEs
- JSON extraction with path queries for semi-structured data
- Regular expression operations for [pattern matching](@/glossary/pattern-matching.md) in text fields
- Pivot and unpivot operations for flexible data reshaping

### Data Integration
- Direct Parquet file querying without import overhead
- CSV import with automatic type [inference](@/glossary/inference.md) and schema detection
- PostgreSQL foreign data wrapper for cross-database queries
- Arrow interchange format for interoperability with Python analytics tools

## Usage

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

# Import from Parquet file
{:ok, _} = PrismaticStorageDuckdb.import("signals.parquet", :signals)

# Direct query over external Parquet without import
{:ok, results} = PrismaticStorageDuckdb.query("""
  SELECT * FROM read_parquet('exports/osint_*.parquet')
  WHERE severity >= 7
""")

# Export query results to Parquet
{:ok, path} = PrismaticStorageDuckdb.export(:signals, "output.parquet",
  format: :parquet, compression: :zstd)
```

## Integration Points

- **[Prismatic Storage Core](@/apps/prismatic-storage-core.md)** -- Implements the core storage adapter behaviour
- **[Prismatic Signals](@/apps/prismatic-signals.md)** -- Analytical queries over signal history
- **[Prismatic OSINT Core](@/apps/prismatic-osint-core.md)** -- Large-scale OSINT data exploration
- **[Prismatic Monte Carlo](@/apps/prismatic-monte-carlo.md)** -- Simulation result storage and analysis

## Related Components

- [Prismatic Storage ETS](@/apps/prismatic-storage-ets.md) -- In-memory adapter for hot path data
- [Prismatic Storage Ecto](@/apps/prismatic-storage-ecto.md) -- PostgreSQL adapter for transactional workloads
- [Prismatic Storage](@/apps/prismatic-storage.md) -- Unified storage coordination layer

## Related Agents

- [Adapter Pattern Specialist](@/agents/adapter-pattern-specialist.md) -- Designs the DuckDB storage adapter ensuring compliance with the platform's trait-based protocol system
- [Architecture Review Specialist](@/agents/architecture-review-specialist.md) -- Reviews the columnar storage architecture for analytical query optimization and NIF integration safety
- [Consolidation Architect](@/agents/consolidation-architect.md) -- Coordinates DuckDB's role within the multi-adapter storage ecosystem for data lifecycle management

## Related Capabilities

- [Cross-Domain Flexibility](@/capabilities/cross-domain-flexibility.md) -- DuckDB serves analytical workloads across OSINT, security metrics, and simulation result domains
- [Multi-Paradigm Solving](@/capabilities/multi-paradigm-solving.md) -- Columnar analytics combined with zero-copy Parquet integration for flexible data processing approaches
- [Quality Gates](@/capabilities/quality-gates.md) -- Contract testing framework ensuring DuckDB adapter compliance with storage protocol specifications
