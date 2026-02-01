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

Prismatic Storage DuckDB implements the storage adapter protocol using DuckDB, an embedded analytical database. It provides columnar storage and vectorized query execution for analytical workloads like log analysis, time-series aggregation, and large-scale data exploration. DuckDB excels at OLAP queries over datasets that are too large for in-memory processing but do not warrant a full PostgreSQL deployment.

## Key Features

### Analytical Performance
- Columnar storage with compression
- Vectorized query execution
- Parallel query processing
- Zero-copy Parquet/CSV integration

### Query Capabilities
- Full SQL support with window functions
- JSON extraction and path queries
- Regular expression operations
- Pivot and unpivot operations

### Data Integration
- Direct Parquet file querying
- CSV import with type inference
- PostgreSQL foreign data wrapper
- Arrow interchange format

## Usage

```elixir
# Analytical query
{:ok, results} = PrismaticStorageDuckdb.query("""
  SELECT date_trunc('day', created_at) as day,
         count(*) as signals,
         avg(severity_score) as avg_severity
  FROM signals
  WHERE entity = 'example.com'
  GROUP BY 1
  ORDER BY 1
""")

# Import from Parquet
{:ok, _} = PrismaticStorageDuckdb.import("signals.parquet", :signals)
```
