+++
title = "PostgreSQL"
weight = 39
[extra]
category = "database"
description = "Advanced open-source relational database providing ACID transactions, extensible type system, full-text search, JSON support, and TimescaleDB extension for time-series data."
related_terms = ["otp", "beam", "ecto", "timescaledb", "redis"]
+++

## Definition

PostgreSQL is an advanced, open-source object-relational database management system (ORDBMS) with over 35 years of active development, originating from the POSTGRES project at the University of California, Berkeley in 1986. It is widely regarded as the most feature-complete open-source relational database available, combining full SQL compliance with advanced capabilities that many commercial databases lack---including native JSONB storage, full-text search, window functions, recursive CTEs, range types, array columns, and an extensible type system that allows developers to define custom data types, operators, and index methods.

PostgreSQL's architecture is built on Multi-Version Concurrency Control (MVCC), which enables high-throughput concurrent access by maintaining multiple versions of each row rather than using read locks. Writers never block readers, and readers never block writers, making PostgreSQL suitable for both OLTP (Online Transaction Processing) workloads with many concurrent short transactions and OLAP (Online Analytical Processing) workloads with complex long-running queries. The sophisticated query planner uses cost-based optimization with extensive statistics to choose execution strategies across nested loops, hash joins, merge joins, and parallel query execution.

The extension ecosystem is one of PostgreSQL's most distinguishing features. Extensions like PostGIS (geospatial), [TimescaleDB](@/glossary/timescaledb.md) (time-series), pg_trgm (trigram matching), pgvector (vector similarity search), and Citus (distributed tables) transform PostgreSQL into a specialized database for virtually any domain without sacrificing the core relational guarantees. This extensibility allows organizations to consolidate multiple specialized databases into a single PostgreSQL deployment, reducing operational complexity.

## Advanced Query Features

PostgreSQL provides query capabilities that go far beyond standard SQL, enabling complex analytical and hierarchical data processing within the database engine itself.

**Common Table Expressions (CTEs)** allow breaking complex queries into named, reusable subqueries that execute as temporary result sets within a single statement. Recursive CTEs enable traversal of hierarchical and graph-structured data.

```sql
-- Recursive CTE for hierarchical agent dependencies
WITH RECURSIVE agent_tree AS (
  -- Base case: top-level agents with no parent
  SELECT id, name, parent_id, 0 AS depth
  FROM agents
  WHERE parent_id IS NULL

  UNION ALL

  -- Recursive case: agents with parents in the tree
  SELECT a.id, a.name, a.parent_id, at.depth + 1
  FROM agents a
  INNER JOIN agent_tree at ON a.parent_id = at.id
)
SELECT * FROM agent_tree ORDER BY depth, name;
```

**Window Functions** perform calculations across sets of rows related to the current row without collapsing them into groups, enabling running totals, rankings, moving averages, and percentile calculations.

```sql
-- Security score trends with moving average
SELECT
  asset_id,
  measured_at,
  score,
  AVG(score) OVER (
    PARTITION BY asset_id
    ORDER BY measured_at
    ROWS BETWEEN 6 PRECEDING AND CURRENT ROW
  ) AS moving_avg_7day,
  RANK() OVER (PARTITION BY asset_id ORDER BY score DESC) AS score_rank
FROM security_scores;
```

**JSONB Operations** provide document-database capabilities within the relational model, supporting indexing, containment queries, and path-based access on binary JSON data.

| Feature | Description | Example |
|---------|-------------|---------|
| **Path Access** | Navigate nested JSON structures | `data->'config'->>'timeout'` |
| **Containment** | Check if JSONB contains another JSONB | `data @> '{"status": "active"}'` |
| **Existence** | Test key existence | `data ? 'email'` |
| **GIN Index** | Inverted index for fast JSONB queries | `CREATE INDEX ON t USING GIN (data)` |
| **jsonb_set** | Immutable update of nested paths | `jsonb_set(data, '{config,timeout}', '30')` |
| **jsonb_agg** | Aggregate rows into JSONB array | `SELECT jsonb_agg(row) FROM t` |

## Full-Text Search

PostgreSQL includes a built-in full-text search engine that converts text into searchable tokens (tsvector) and queries into search patterns (tsquery), with support for stemming, ranking, highlighting, and phrase matching across multiple languages.

```sql
-- Full-text search with ranking
SELECT
  id, title,
  ts_rank(search_vector, query) AS rank
FROM intelligence_reports,
  to_tsquery('english', 'vulnerability & critical & !patched') AS query
WHERE search_vector @@ query
ORDER BY rank DESC
LIMIT 20;

-- Create optimized search index
CREATE INDEX idx_reports_search ON intelligence_reports USING GIN (search_vector);
```

Unlike external search engines such as Elasticsearch, PostgreSQL's full-text search operates within the same transactional context as the rest of the data, guaranteeing that search results are always consistent with the current state of the database without synchronization delays.

## ACID Transactions and Isolation

PostgreSQL provides full ACID (Atomicity, Consistency, Isolation, Durability) transaction support with four isolation levels:

| Isolation Level | Dirty Read | Non-Repeatable Read | Phantom Read | Serialization Anomaly |
|-----------------|-----------|---------------------|--------------|----------------------|
| **Read Uncommitted** | Not possible | Possible | Possible | Possible |
| **Read Committed** (default) | Not possible | Possible | Possible | Possible |
| **Repeatable Read** | Not possible | Not possible | Not possible | Possible |
| **Serializable** | Not possible | Not possible | Not possible | Not possible |

Note that PostgreSQL's MVCC implementation means "Read Uncommitted" behaves identically to "Read Committed"---dirty reads are never possible. The Serializable isolation level uses Serializable Snapshot Isolation (SSI) to detect and prevent all anomalies without the performance penalty of traditional lock-based serializable isolation.

## Indexing Strategies

PostgreSQL offers multiple index types, each optimized for different query patterns:

| Index Type | Best For | Example Use Case |
|------------|----------|------------------|
| **B-tree** (default) | Equality and range queries | `WHERE score BETWEEN 700 AND 900` |
| **GIN** | Containment queries, full-text, JSONB | `WHERE tags @> ARRAY['critical']` |
| **GiST** | Geometric, range, full-text | `WHERE tsrange @> now()` |
| **BRIN** | Large ordered datasets | Time-series data with natural ordering |
| **Hash** | Equality-only lookups | `WHERE uuid = '...'` |
| **SP-GiST** | Non-balanced tree structures | IP address ranges, phone numbers |

**Partial indexes** index only rows matching a condition, reducing index size and maintenance cost for frequently filtered queries:

```sql
-- Index only active assets (partial index)
CREATE INDEX idx_active_assets ON assets (domain, last_seen)
WHERE status = 'active';

-- Covering index for common query pattern
CREATE INDEX idx_scores_covering ON security_scores (asset_id, measured_at)
INCLUDE (score, grade);
```

## Migration Strategy

Database schema changes in PostgreSQL-backed applications require careful migration management to ensure zero-downtime deployments and reversibility. [Ecto](@/glossary/ecto.md) provides a migration framework that tracks applied migrations and executes them in order.

```elixir
defmodule PrismaticStorage.Repo.Migrations.AddSecurityRatings do
  use Ecto.Migration

  def change do
    create table(:security_ratings) do
      add :asset_id, references(:assets, on_delete: :delete_all), null: false
      add :grade, :string, null: false
      add :score, :integer, null: false
      add :factors, :jsonb, default: "{}"
      add :measured_at, :utc_datetime_usec, null: false

      timestamps(type: :utc_datetime_usec)
    end

    create index(:security_ratings, [:asset_id, :measured_at])
    create index(:security_ratings, [:grade])
    create index(:security_ratings, [:factors], using: :gin)
  end
end
```

Key migration principles for zero-downtime deployments:

- **Additive changes first**: Add new columns as nullable, backfill data, then add constraints
- **Never rename columns**: Add new column, migrate data, update code, drop old column
- **Concurrent index creation**: Use `CREATE INDEX CONCURRENTLY` to avoid table locks
- **Reversible migrations**: Always implement both `up` and `down` (or use `change`)

## Context in Prismatic

PostgreSQL is the Prismatic Platform's primary persistent data store, accessed through [Ecto](@/glossary/ecto.md) repositories in the `prismatic_storage_ecto` adapter. The platform employs PostgreSQL across multiple domains:

**Structured Intelligence Data**: All intelligence records, agent state snapshots, compliance assessments, security ratings (A-F grades with numeric scores 300-900), user accounts, and immutable audit logs reside in PostgreSQL tables with strict schema enforcement.

**Semi-Structured Storage**: JSONB columns store flexible metadata---agent configuration, scan parameters, raw API responses, and evidence artifacts---that varies by record type but still requires queryable access and transactional consistency.

**Full-Text Search**: Content queries across intelligence reports, vulnerability descriptions, and compliance documentation use PostgreSQL's native full-text search with GIN indexes, avoiding the operational complexity of a separate search infrastructure.

**Time-Series Telemetry**: The [TimescaleDB](@/glossary/timescaledb.md) extension partitions telemetry data (security score histories, agent performance metrics, system health measurements) into time-based hypertables with automatic chunk management and compression.

**Multi-Repository Architecture**: The platform uses multiple Ecto repositories for workload isolation---separating transactional OLTP queries from analytical OLAP queries and background job processing, each with its own [connection pool](@/glossary/connection-pooling.md) configuration.

```elixir
# Ecto query with JSONB and full-text search
def search_assets(query_string, filters) do
  from(a in Asset,
    where: a.search_vector |> fragment("@@ to_tsquery('english', ?)", ^query_string),
    where: fragment("? @> ?", a.metadata, ^filters),
    order_by: [desc: fragment("ts_rank(?, to_tsquery('english', ?))",
      a.search_vector, ^query_string)],
    limit: 50
  )
  |> Repo.all()
end
```

## Performance Tuning

| Parameter | Purpose | Typical Setting |
|-----------|---------|-----------------|
| `shared_buffers` | Memory for caching data pages | 25% of system RAM |
| `effective_cache_size` | Planner estimate of OS cache | 50-75% of system RAM |
| `work_mem` | Memory per sort/hash operation | 64-256MB (per operation) |
| `maintenance_work_mem` | Memory for VACUUM, CREATE INDEX | 512MB-1GB |
| `max_connections` | Maximum concurrent connections | 100-200 (use pooling) |
| `random_page_cost` | Planner cost for random I/O | 1.1 (SSD) to 4.0 (HDD) |

The `EXPLAIN ANALYZE` command reveals the query planner's chosen execution strategy and actual runtime statistics, essential for identifying performance bottlenecks:

```sql
EXPLAIN (ANALYZE, BUFFERS, FORMAT TEXT)
SELECT a.domain, sr.grade, sr.score
FROM assets a
JOIN security_ratings sr ON sr.asset_id = a.id
WHERE sr.measured_at > NOW() - INTERVAL '7 days'
ORDER BY sr.score DESC
LIMIT 100;
```

## PostgreSQL vs Redis

PostgreSQL and [Redis](@/glossary/redis.md) serve complementary roles in the Prismatic Platform:

| Aspect | PostgreSQL | Redis |
|--------|------------|-------|
| **Storage** | Disk-based with buffer cache | In-memory with optional persistence |
| **Data Model** | Relational with schemas | Key-value with data structures |
| **Transactions** | Full ACID with isolation levels | Limited (single-command atomic) |
| **Query Language** | Full SQL | Command-based |
| **Latency** | 1-10ms typical | <0.1ms typical |
| **Durability** | Guaranteed (WAL) | Configurable (RDB/AOF/none) |
| **Use Case** | Authoritative data, complex queries | Caching, sessions, real-time state |

The platform follows the principle that PostgreSQL is the source of truth for all persistent data, while Redis serves as an acceleration layer for frequently accessed data and ephemeral state.

## Related Terms

- [Ecto](@/glossary/ecto.md) - Elixir database wrapper providing the query DSL and migration framework for PostgreSQL
- [TimescaleDB](@/glossary/timescaledb.md) - Time-series extension adding hypertables, compression, and continuous aggregates
- [Connection Pooling](@/glossary/connection-pooling.md) - Pool management for PostgreSQL connections via DBConnection
- [Redis](@/glossary/redis.md) - In-memory cache complementing PostgreSQL for ephemeral data
- [BEAM](@/glossary/beam.md) - Virtual machine hosting Ecto processes that connect to PostgreSQL
- [Adapter Pattern](@/glossary/adapter-pattern.md) - Storage adapter abstraction allowing PostgreSQL swap with other backends
- [Data Pipeline](@/glossary/data-pipeline.md) - ETL processes loading data into PostgreSQL
- [Encryption at Rest](@/glossary/encryption-at-rest.md) - Data protection for PostgreSQL storage volumes
- [Event Sourcing](@/glossary/event-sourcing.md) - Pattern storing events in PostgreSQL append-only tables
- [Distributed System](@/glossary/distributed-system.md) - Architecture requiring coordinated database access
- [Vector Database](@/glossary/vector-database.md) - Similarity search capability available via pgvector extension

## See Also

- [prismatic_storage_ecto](../../../apps/prismatic_storage_ecto/README.md) -- Ecto/PostgreSQL storage adapter
- [prismatic_storage_core](../../../apps/prismatic_storage_core/README.md) -- Storage behaviour definitions
- [prismatic_perimeter](../../../apps/prismatic_perimeter/README.md) -- EASM data persisted in PostgreSQL
- [prismatic_osint_core](../../../apps/prismatic_osint_core/README.md) -- OSINT records stored in PostgreSQL
- [prismatic_audit](../../../apps/prismatic_audit/README.md) -- Audit trail stored in PostgreSQL
- [Architecture](@/architecture/_index.md) -- Platform data architecture and storage patterns
- [Apps](@/apps/_index.md) -- Applications using PostgreSQL storage

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)