+++
title = "PostgreSQL"
weight = 30
[extra]
category = "database"
description = "Advanced open-source relational database with rich extension ecosystem and enterprise-grade reliability"
url = "https://www.postgresql.org"
version = "16+"
icon = "postgres"
color = "blue"
+++

## Overview

PostgreSQL is the primary persistent data store for the Prismatic Platform, handling all relational data including user accounts, security assessments, compliance records, agent configurations, and intelligence analysis results. PostgreSQL's advanced features -- JSONB columns, full-text search, window functions, CTEs, and its rich extension ecosystem -- make it the ideal foundation for the platform's complex data requirements.

The Prismatic Platform leverages PostgreSQL's ACID compliance and row-level security for multi-tenant data isolation, its LISTEN/NOTIFY mechanism for real-time event propagation, and its extensive indexing options (B-tree, GIN, GiST, BRIN) for query performance optimization across millions of intelligence records.

PostgreSQL's extension ecosystem is critical to the platform: [TimescaleDB](@/glossary/timescaledb.md) adds time-series capabilities for [metrics](@/glossary/metrics.md) and [telemetry](@/glossary/telemetry.md), pgvector enables AI [embedding](@/glossary/embedding.md) storage, and PostGIS supports geospatial intelligence operations.

## Key Features

- **ACID Compliance**: Full transactional integrity with serializable isolation
- **JSONB**: Binary JSON storage with indexing and query operators
- **Full-Text Search**: Built-in text search with ranking and stemming
- **Extensions**: TimescaleDB, pgvector, PostGIS, pg_stat_statements
- **Window Functions**: Advanced analytical queries over result partitions
- **Partitioning**: Table partitioning for managing large datasets
- **Logical Replication**: Selective data replication across instances

## Platform Integration

PostgreSQL stores all persistent data through [Ecto](@/glossary/ecto.md) repositories.

```elixir
# Complex intelligence query using Ecto + PostgreSQL
defmodule PrismaticPerimeter.Queries.AssetRisk do
  import Ecto.Query

  def high_risk_assets(domain, opts \\ []) do
    threshold = Keyword.get(opts, :threshold, 7.0)

    from(a in Asset,
      join: v in assoc(a, :vulnerabilities),
      where: a.domain == ^domain and v.cvss_score >= ^threshold,
      group_by: a.id,
      select: %{
        asset: a,
        vuln_count: count(v.id),
        max_severity: max(v.cvss_score),
        avg_severity: avg(v.cvss_score)
      },
      order_by: [desc: max(v.cvss_score)]
    )
    |> Repo.all()
  end
end
```

## Configuration

```elixir
config :prismatic, PrismaticStorage.Repo,
  username: System.get_env("DB_USER", "postgres"),
  password: System.get_env("DB_PASS", "postgres"),
  database: System.get_env("DB_NAME", "prismatic_dev"),
  hostname: System.get_env("DB_HOST", "localhost"),
  port: String.to_integer(System.get_env("DB_PORT", "5432")),
  pool_size: 20,
  queue_target: 5000,
  queue_interval: 1000
```

## Related Technologies

- [Ecto](@/technologies/ecto.md) - Database wrapper and query interface
- [TimescaleDB](@/technologies/timescaledb.md) - Time-series extension
- [KuzuDB](@/technologies/kuzudb.md) - Graph database complement
- [Redis](@/technologies/redis.md) - Caching layer

## Related Apps

- [prismatic_storage_ecto](@/apps/prismatic-storage-ecto.md) - PostgreSQL adapter
- [prismatic_storage_core](@/apps/prismatic-storage-core.md) - Storage abstractions
