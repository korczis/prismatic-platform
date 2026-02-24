+++
title = "Index Scan"
weight = 50
[extra]
description = "Database query execution strategy that uses an index to efficiently locate and retrieve matching rows without scanning entire tables."
category = "database"
related_terms = ["sequential-scan", "query-optimization", "postgresql", "ecto"]
complexity_level = "intermediate"
platform_integration = "core"
author = "Tomas Korcak (korczis)"
reading_time = "5 min"
date_created = "2026-02-23"
date_modified = "2026-02-23"
keywords = ["index scan", "database", "query optimization", "PostgreSQL", "glossary", "Prismatic Platform"]
tags = ["glossary", "database"]
quality_score = 75
see_also = ["capabilities", "architecture"]
image = "/images/sections/glossary.png"
image_alt = "Index Scan - Prismatic Platform"
+++

## Definition & Overview

An index scan is a database query execution strategy where the database engine uses a pre-built index structure (typically a B-tree) to locate matching rows efficiently, rather than reading every row in the table sequentially. When a query includes a WHERE clause that matches an indexed column, the query planner may choose an index scan to dramatically reduce the number of disk pages that need to be read. This is one of the most fundamental performance optimization techniques in relational database systems.

In PostgreSQL, which underpins the Prismatic Platform's persistent storage layer, the query planner automatically decides between sequential scans, index scans, index-only scans, and bitmap index scans based on table statistics, index availability, and estimated cost. An index scan traverses the B-tree index to find pointers to matching rows, then fetches those rows from the heap (the main table storage). For highly selective queries (those returning a small fraction of rows), index scans provide orders-of-magnitude performance improvements over full table scans.

Understanding index scans is essential for anyone building or operating data-intensive applications. The Prismatic Platform processes millions of OSINT records, DD entity records, and security assessment data points, making efficient data retrieval a critical operational requirement. Proper indexing strategy directly impacts whether queries complete in milliseconds or seconds.

## Technical Deep Dive

PostgreSQL supports several types of index scans, each optimized for different access patterns. The standard index scan reads the index to find tuple identifiers (TIDs) and then fetches the corresponding heap tuples. An index-only scan can satisfy a query entirely from the index without touching the heap, provided the index covers all required columns and the visibility map confirms all tuples on the page are visible. A bitmap index scan builds an in-memory bitmap of matching pages, sorts them by physical location, and then reads them sequentially, which is efficient for moderately selective queries.

The decision between scan types is driven by PostgreSQL's cost-based optimizer. Key factors include the selectivity of the predicate (what fraction of rows match), the correlation between index order and physical table order, the size of the table relative to available memory, and whether the index covers all columns needed by the query. The `random_page_cost` and `seq_page_cost` configuration parameters also influence these decisions.

```sql
-- Create an index on the entity_type column for DD entities
CREATE INDEX idx_dd_entities_type ON dd_entities (entity_type);

-- PostgreSQL will use an index scan for selective queries
EXPLAIN ANALYZE
SELECT id, name, entity_type
FROM dd_entities
WHERE entity_type = 'person'
LIMIT 100;

-- Output shows: Index Scan using idx_dd_entities_type on dd_entities
--   Index Cond: (entity_type = 'person')
--   Rows Removed by Filter: 0
--   Planning Time: 0.15 ms
--   Execution Time: 0.42 ms

-- Composite index for multi-column lookups
CREATE INDEX idx_dd_entities_type_status
ON dd_entities (entity_type, status)
WHERE status = 'active';
```

Partial indexes (with a WHERE clause on the index definition) are particularly powerful for Prismatic Platform workloads where queries frequently filter on status or category columns. A partial index on active records can be dramatically smaller than a full index, improving both scan performance and maintenance overhead.

The `EXPLAIN ANALYZE` command is indispensable for verifying that PostgreSQL actually uses your indexes. Without it, you might create indexes that the planner never selects because the table is too small, the selectivity is too low, or statistics are stale. Running `ANALYZE` on tables after bulk loads ensures the planner has accurate statistics.

## Architecture & Implementation

In the Prismatic Platform, index scan optimization is a cross-cutting concern that affects multiple subsystems. The DD pipeline's `dd_entities` table uses composite indexes on `(entity_type, source_slug)` for efficient source-specific queries. The OSINT tool execution history uses indexes on `(tool_slug, executed_at)` for chronological lookups. The Academy topic registry, while primarily ETS-based for sub-millisecond access, falls back to PostgreSQL indexes for persistence and recovery scenarios.

Ecto migrations in the platform follow a strict indexing protocol: every foreign key gets an index, every column used in WHERE clauses for common queries gets evaluated for indexing, and all indexes are created concurrently in production to avoid table locks. The platform uses `CREATE INDEX CONCURRENTLY` exclusively for production deployments to maintain availability during schema changes.

The ETS layer provides an additional optimization tier. For data that is read far more frequently than written, the platform loads indexed PostgreSQL data into ETS tables at startup, achieving sub-microsecond lookups. The ToolRegistry, TopicRegistry, and SourceRegistry all follow this pattern, using PostgreSQL as the durable backing store with ETS as the hot cache.

## Usage in Prismatic Platform

The platform's Ecto schemas and migrations demonstrate disciplined index management:

```elixir
defmodule PrismaticDd.Repo.Migrations.AddEntityIndexes do
  use Ecto.Migration

  def change do
    # Composite index for type + source filtering
    create index(:dd_entities, [:entity_type, :source_slug],
      concurrently: true
    )

    # Partial index for active entities only
    create index(:dd_entities, [:name],
      where: "status = 'active'",
      concurrently: true,
      name: :idx_dd_entities_active_name
    )

    # GIN index for JSONB attribute queries
    create index(:dd_entities, [:attributes],
      using: :gin,
      concurrently: true
    )
  end
end
```

Query modules use Ecto's query DSL, which generates SQL that benefits from these indexes:

```elixir
defmodule PrismaticDd.Queries.EntityQuery do
  @moduledoc """
  Optimized entity queries leveraging index scans.
  """

  import Ecto.Query

  alias PrismaticDd.Schemas.EntityRecord

  @spec by_type_and_source(String.t(), String.t()) :: Ecto.Query.t()
  def by_type_and_source(entity_type, source_slug) do
    from e in EntityRecord,
      where: e.entity_type == ^entity_type,
      where: e.source_slug == ^source_slug,
      order_by: [desc: e.updated_at],
      select: [:id, :name, :entity_type, :attributes]
  end

  @spec active_by_name(String.t()) :: Ecto.Query.t()
  def active_by_name(name_pattern) do
    from e in EntityRecord,
      where: e.status == "active",
      where: ilike(e.name, ^"%#{name_pattern}%"),
      limit: 50
  end
end
```

Performance monitoring through telemetry ensures index scans remain effective as data volumes grow. The platform tracks query execution times and alerts when queries exceed the 100ms threshold, which often indicates a missing or unused index.

## Cross-References

- [PostgreSQL](@/glossary/postgresql.md) - Primary database engine using B-tree indexes
- [Ecto](@/glossary/ecto.md) - Elixir database wrapper generating indexed queries
- **Query Optimization** - Broader optimization strategies
- [ETS](@/glossary/ets.md) - In-memory alternative for hot-path data access
- [Performance](@/glossary/performance.md) - Platform-wide performance standards

---
**Created by [Tomas Korcak (korczis)](https://github.com/korczis)** | [GitHub](https://github.com/korczis/prismatic-platform)
