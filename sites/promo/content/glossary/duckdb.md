+++
title = "DuckDB"
weight = 48
[extra]
category = "storage"
description = "Embedded analytical database for columnar OLAP queries"
related_terms = ["adapter-pattern", "ets", "kuzudb", "connection-pooling", "postgresql", "meilisearch"]
+++

## Definition

DuckDB is an embedded analytical database engine optimized for Online Analytical Processing (OLAP) workloads. It uses columnar storage, vectorized query execution, and automatic parallelism to process analytical queries over large datasets with exceptional performance. As an in-process database, DuckDB requires no separate server, operates directly within the application process, and stores data in a single file or entirely in memory. DuckDB supports standard SQL with extensions for window functions, CTEs, lateral joins, and direct querying of external file formats including Parquet, CSV, JSON, and Arrow IPC. Its design philosophy prioritizes analytical query performance, developer ergonomics, and zero-configuration deployment.

DuckDB occupies a unique position in the database landscape: it provides the analytical query capabilities of column-oriented data warehouses (Snowflake, BigQuery, ClickHouse) in an embedded form factor similar to SQLite. This combination makes it ideal for analytical workloads that need to run alongside an application without the operational overhead of a separate database server.

## Overview

The relational database market has historically been divided between OLTP (Online Transaction Processing) systems optimized for high-concurrency point reads and writes, and OLAP systems optimized for complex analytical queries over large datasets. OLTP databases like PostgreSQL store data row-by-row, which is efficient for reading or writing entire records but inefficient for aggregations that touch only a few columns across millions of rows. OLAP databases like DuckDB store data column-by-column, which is highly efficient for analytical aggregations but less suited for single-record operations.

DuckDB's key innovation is bringing OLAP-grade analytical performance to an embedded, serverless form factor. Traditional OLAP databases require dedicated infrastructure, ETL pipelines, and operational expertise. DuckDB eliminates all of these requirements while delivering comparable analytical performance through three core technologies:

| Technology | Mechanism | Performance Impact |
|-----------|-----------|-------------------|
| **Columnar storage** | Data stored by column, not by row | 10-100x compression; only needed columns read from disk |
| **Vectorized execution** | Operations process batches of 1024+ values using SIMD | 5-20x faster than row-at-a-time processing |
| **Automatic parallelism** | Queries automatically parallelized across CPU cores | Near-linear scaling with core count |
| **Late materialization** | Defers row reconstruction until final result | Reduces memory usage and intermediate data size |
| **Adaptive indexing** | Automatically creates min-max indices on columnar segments | Skips irrelevant data segments during scans |
| **Zero-copy Parquet reading** | Directly queries Parquet files without import | Eliminates ETL latency and storage duplication |

## Technical Details

### Columnar Storage Architecture

In a row-oriented database, a table with columns (id, domain, score, grade) stores data as complete rows:

```
Row 1: [1, "example.com", 780, "B"]
Row 2: [2, "test.org", 850, "A"]
Row 3: [3, "insecure.net", 350, "F"]
```

In DuckDB's columnar storage, the same data is organized by column:

```
id column:     [1, 2, 3]
domain column: ["example.com", "test.org", "insecure.net"]
score column:  [780, 850, 350]
grade column:  ["B", "A", "F"]
```

This layout provides dramatic advantages for analytical queries. A query like `SELECT AVG(score) FROM ratings WHERE grade = 'A'` reads only the score and grade columns, skipping the id and domain columns entirely. For wide tables with dozens of columns, this reduces I/O by 90% or more.

### Vectorized Query Execution

DuckDB processes data in vectors (batches of values) rather than one row at a time. This enables modern CPUs to use SIMD (Single Instruction, Multiple Data) instructions that operate on multiple values simultaneously:

| Execution Model | Values per Operation | CPU Cache Utilization | Example |
|----------------|---------------------|----------------------|---------|
| **Row-at-a-time** | 1 | Poor (random access) | Traditional databases |
| **Vectorized** | 1024-2048 | Excellent (sequential) | DuckDB, Velox |
| **Compiled** | Full column | Excellent | Hyper, Umbra |

### SQL Capabilities

DuckDB supports a rich SQL dialect that goes beyond standard SQL:

```sql
-- Window functions for time-series analysis
SELECT
    domain,
    score,
    grade,
    LAG(score) OVER (PARTITION BY domain ORDER BY assessed_at) AS prev_score,
    score - LAG(score) OVER (PARTITION BY domain ORDER BY assessed_at) AS score_delta
FROM security_ratings
ORDER BY domain, assessed_at;

-- Direct Parquet file querying (no import needed)
SELECT domain, AVG(score) as avg_score
FROM read_parquet('easm_results/*.parquet')
GROUP BY domain
HAVING AVG(score) < 500;

-- Common Table Expressions with recursive queries
WITH RECURSIVE domain_hierarchy AS (
    SELECT domain, parent_domain, 1 AS depth
    FROM asset_inventory WHERE parent_domain IS NULL
    UNION ALL
    SELECT a.domain, a.parent_domain, h.depth + 1
    FROM asset_inventory a
    JOIN domain_hierarchy h ON a.parent_domain = h.domain
)
SELECT * FROM domain_hierarchy ORDER BY depth;
```

## Implementation in Prismatic Platform

Within the Prismatic Platform, DuckDB is integrated through the storage adapter pattern via `prismatic_storage_duckdb` for analytical workloads that exceed PostgreSQL's OLTP-optimized performance profile:

```elixir
defmodule PrismaticStorage.DuckDB.Adapter do
  @moduledoc """
  DuckDB storage adapter for analytical queries.
  Implements the PrismaticStorage.Adapter behaviour for OLAP workloads.
  """

  @behaviour PrismaticStorage.Adapter

  @spec query(String.t(), [term()]) :: {:ok, [map()]} | {:error, term()}
  def query(sql, params \\ []) do
    case Duckdbex.query(get_connection(), sql, params) do
      {:ok, result} ->
        {:ok, result_to_maps(result)}

      {:error, reason} ->
        {:error, {:duckdb_query_failed, reason}}
    end
  end

  @spec aggregate_security_metrics(String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def aggregate_security_metrics(domain, opts \\ []) do
    time_range = Keyword.get(opts, :time_range, "30 days")

    sql = """
    SELECT
      domain,
      COUNT(*) as assessment_count,
      AVG(score) as avg_score,
      MIN(score) as min_score,
      MAX(score) as max_score,
      STDDEV(score) as score_stddev,
      MODE(grade) as most_common_grade,
      PERCENTILE_CONT(0.95) WITHIN GROUP (ORDER BY score) as p95_score
    FROM security_ratings
    WHERE domain = $1
      AND assessed_at >= CURRENT_TIMESTAMP - INTERVAL '#{time_range}'
    GROUP BY domain
    """

    query(sql, [domain])
  end

  @spec import_parquet(String.t(), String.t()) :: {:ok, non_neg_integer()} | {:error, term()}
  def import_parquet(table_name, parquet_path) do
    sql = "CREATE TABLE IF NOT EXISTS #{table_name} AS SELECT * FROM read_parquet($1)"
    query(sql, [parquet_path])
  end

  defp get_connection do
    case Process.get(:duckdb_conn) do
      nil ->
        {:ok, db} = Duckdbex.open(config_path())
        {:ok, conn} = Duckdbex.connection(db)
        Process.put(:duckdb_conn, conn)
        conn

      conn ->
        conn
    end
  end

  defp config_path do
    Application.get_env(:prismatic_storage_duckdb, :database_path, ":memory:")
  end
end
```

### Use Cases within the Platform

| Use Case | Query Pattern | Why DuckDB Over PostgreSQL |
|----------|--------------|---------------------------|
| Security metrics aggregation | `AVG`, `PERCENTILE`, `STDDEV` over thousands of assets | 10-50x faster for large aggregations |
| Trend analysis | Window functions over time-series rating history | Columnar storage optimal for time-series scans |
| OSINT correlation | Cross-source joins on large intelligence datasets | Parallel hash joins on multi-million row datasets |
| Agent analytics | Aggregating execution metrics for 434 agents | In-memory analytical queries without DB round-trip |
| Export analytics | Parquet/CSV export of analysis results | Native format support without serialization overhead |
| Ad-hoc exploration | Interactive SQL on collected EASM data | Zero-setup analytical environment |

## Comparison with Alternatives

| Database | Type | Deployment | Best For | Prismatic Role |
|----------|------|------------|----------|---------------|
| **DuckDB** | Embedded OLAP | In-process | Analytical aggregations, ad-hoc queries | Analytical workloads |
| **PostgreSQL** | Server OLTP/OLAP | External server | Transactional data, ACID writes | Source of truth |
| **SQLite** | Embedded OLTP | In-process | Simple key-value, local storage | Not used (DuckDB preferred) |
| **ClickHouse** | Server OLAP | External server | High-volume time-series ingestion | Too heavy for platform scale |
| **ETS** | In-memory KV | BEAM native | Fast key-value lookups, caching | Real-time cache |
| **Meilisearch** | Search engine | External server | Full-text search, typo tolerance | Search workloads |
| **KuzuDB** | Graph database | Embedded | Relationship traversal, graph analytics | Graph queries |

## Best Practices

1. **Use DuckDB for Analytics, PostgreSQL for Transactions**: DuckDB excels at read-heavy analytical queries over large datasets. PostgreSQL remains the correct choice for ACID transactional writes, concurrent multi-user access, and primary data storage.

2. **Leverage Direct File Queries**: DuckDB can query Parquet, CSV, and JSON files directly without importing. Use this capability for ad-hoc analysis of exported data, log files, and external intelligence feeds.

3. **Configure Memory Limits**: DuckDB will use all available memory by default. In an embedded context alongside BEAM processes, configure explicit memory limits to prevent resource contention: `SET memory_limit = '2GB'`.

4. **Use In-Memory for Ephemeral Analytics**: For queries over data that exists in PostgreSQL or ETS, load into DuckDB in-memory tables rather than persisting to DuckDB storage. This avoids data synchronization complexity.

5. **Batch Ingestion for Performance**: When loading data into DuckDB, use bulk operations (COPY, INSERT...SELECT) rather than single-row inserts. DuckDB's columnar storage is optimized for batch writes.

6. **Index Strategy**: DuckDB automatically creates lightweight min-max indices on column segments. Unlike PostgreSQL, explicit index creation is rarely necessary and can be counterproductive for scan-heavy workloads.

## Use Cases

- **Security Rating Trend Analysis**: Computing rolling averages, percentiles, and standard deviations of security scores across thousands of assessed organizations over time.

- **OSINT Dataset Correlation**: Joining large intelligence datasets from multiple sources (DNS records, certificate transparency, Shodan results) for cross-source correlation analysis.

- **Agent Performance Analytics**: Aggregating execution metrics, success rates, and duration distributions across the platform's 434 AIAD agents for optimization insights.

- **Compliance Reporting**: Generating aggregated compliance statistics for NIS2 and ZKB assessments across an organization's asset portfolio.

- **Quality Metrics Analysis**: Analyzing quality gate results, test coverage trends, and code health metrics across the platform's 89 umbrella applications.

- **Export and Visualization**: Producing Parquet exports of analytical results for consumption by external visualization tools and business intelligence platforms.

## Related Concepts

- [Adapter Pattern](@/glossary/adapter-pattern.md) - Unified storage interface including DuckDB as the OLAP adapter
- [ETS](@/glossary/ets.md) - Complementary in-memory storage for caching and fast key-value access
- [KuzuDB](@/glossary/kuzudb.md) - Graph database complementing DuckDB for relationship queries
- [PostgreSQL](@/glossary/postgresql.md) - Primary relational OLTP database that DuckDB supplements for analytics
- [Meilisearch](@/glossary/meilisearch.md) - Full-text search engine complementing DuckDB's analytical capabilities
- [EASM](@/glossary/easm.md) - Domain generating analytical workloads processed by DuckDB
- [Broadway](@/glossary/broadway.md) - Data pipeline feeding analytical data into DuckDB
- [Connection Pooling](@/glossary/connection-pooling.md) - Resource management pattern for database connections

## See Also

- [prismatic_storage_duckdb](../../../apps/prismatic_storage_duckdb/README.md) -- DuckDB storage adapter for analytical queries
- [prismatic_storage_core](../../../apps/prismatic_storage_core/README.md) -- Core storage behaviour definitions
- [prismatic_dd](../../../apps/prismatic_dd/README.md) -- Due diligence analytics using DuckDB
- [prismatic_storage_ecto](../../../apps/prismatic_storage_ecto/README.md) -- PostgreSQL adapter for OLTP workloads

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)