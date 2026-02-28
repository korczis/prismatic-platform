# CLAUDE.md - Prismatic Storage DuckDB Adapter

## Overview

`prismatic_storage_duckdb` is an analytics-optimized storage adapter using DuckDB, an embedded OLAP database. Ideal for analytical queries, time-series data, and large dataset processing.

## Purpose

- **Analytical Queries** - Columnar storage optimized for OLAP workloads
- **Embedded Database** - No server required, runs in-process
- **Parquet Support** - Native import/export of Parquet files
- **SQL Interface** - Full SQL support for complex analytics
- **Zero Configuration** - Works out of the box

## Implemented Traits

| Trait | Functions |
|-------|-----------|
| **Storable** | `get/3`, `put/3`, `delete/3` |
| **Identifiable** | `validate_key/1`, `normalize_key/1`, `generate_key/0` |
| **Queryable** | `query/2`, `count/2` |
| **Streamable** | `stream/2`, `stream_into/3` |

## Usage

```elixir
# Create adapter
adapter = PrismaticStorageDuckdb.new(path: "analytics.duckdb")

# Store analytics data
:ok = PrismaticStorageDuckdb.put(adapter, "metrics:2024-01", %{
  visits: 10000,
  conversions: 500,
  revenue: 25000.00
})

# Query all data
{:ok, all} = PrismaticStorageDuckdb.query(adapter, :all)

# Stream large datasets
PrismaticStorageDuckdb.stream(adapter)
|> Stream.filter(fn {k, _v} -> String.starts_with?(k, "metrics:") end)
|> Enum.to_list()
```

## Use Cases

- **Analytics Data** - Time-series metrics and KPIs
- **Data Warehousing** - Historical data storage
- **Report Generation** - Complex analytical queries
- **ETL Pipelines** - Data transformation workflows
- **Batch Processing** - Large dataset operations

## Dependencies

- `prismatic_storage_core` - Core traits and protocols
- `duckdbex` - DuckDB Elixir bindings
- `jason` - JSON encoding

## Configuration

```elixir
config :prismatic_storage_duckdb, PrismaticStorageDuckdb,
  path: "priv/data/analytics.duckdb",
  memory_limit: "4GB",
  threads: 4
```

## Testing

```bash
cd apps/prismatic_storage_duckdb
mix test
```

## Performance

- **Analytical queries**: 10-100x faster than row-based DBs
- **Compression**: 5-10x data compression
- **Memory efficient**: Streaming for large datasets

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
