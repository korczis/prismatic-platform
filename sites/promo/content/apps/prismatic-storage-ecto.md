+++
title = "Prismatic Storage Ecto"
weight = 37
[extra]
icon = "server-stack"
color = "blue"
description = "PostgreSQL storage adapter via Ecto for persistent relational data"
category = "Storage"
files = "140"
status = "Production"
+++

## Overview

[Prismatic Storage](@/glossary/prismatic-storage.md) [Ecto](@/glossary/ecto.md) implements the storage adapter [protocol](@/glossary/protocol.md) using Ecto with [PostgreSQL](@/glossary/postgresql.md) as the backend. It provides ACID-compliant persistent storage for entities, relationships, [audit trail](@/glossary/audit-trail.md)s, and any data requiring durability and complex querying. As the platform's authoritative data store, PostgreSQL serves as the source of truth from which all other storage layers ([ETS](@/apps/prismatic-storage-ets.md), [Redis](@/apps/prismatic-storage-redis.md), [Meilisearch](@/apps/prismatic-storage-meilisearch.md)) derive their data.

The adapter manages [connection pooling](@/glossary/connection-pooling.md) through DBConnection, handles schema migrations with rollback support, and provides both structured Ecto queries and raw SQL access for complex analytical workloads. Multi-tenant data isolation ensures that intelligence from different organizations remains strictly separated at the database level.

PostgreSQL's advanced features -- JSONB columns for semi-structured intelligence data, array types for tag collections, Common Table Expressions for recursive queries, and window functions for analytical reporting -- are fully leveraged through the adapter's query interface rather than being abstracted away behind a least-common-denominator API.

## Architecture

```
Application Code
       |
  PrismaticStorageCore Behaviour (Protocol)
       |
  Ecto Adapter
       |
  +----+----+----+
  |         |         |
Query     Migration  Multi-Tenant
Builder   Manager    Isolator
  |         |         |
  +----+----+----+
       |
  Ecto.Repo (Connection Pool via DBConnection)
       |
  +----+----+
  |         |
Primary   Read
(Write)   Replicas
```

The adapter separates write operations (routed to the primary database) from read operations (distributed across read replicas when configured). The Migration Manager handles schema evolution across all tenants, and the Multi-Tenant Isolator ensures that queries are scoped to the correct tenant context through row-level security policies and schema-based isolation.

## Key Features

### PostgreSQL Integration
- Full PostgreSQL feature support including JSONB, arrays, CTEs, and window functions
- Connection pooling with DBConnection for configurable pool size and overflow
- Automatic migration management with up/down rollback support
- Read replica distribution for query [load balancing](@/glossary/load-balancing.md)
- Advisory locks for distributed coordination across database connections

### Query Capabilities
- Complex joins and aggregations through Ecto's composable query interface
- Full-text search integration using PostgreSQL `tsvector` and `tsquery`
- JSONB path queries for semi-structured intelligence data (entity metadata, raw [OSINT](@/glossary/osint.md))
- Window functions for time-series analytics and ranking operations
- Recursive CTEs for hierarchical data traversal (organizational structures)

### Data Management
- Schema migration with rollback support and migration status tracking
- Multi-tenant data isolation via row-level security and schema separation
- Soft delete with audit trail preserving complete entity history
- Batch operations with `Repo.stream/2` for memory-efficient large dataset processing
- Upsert support for idempotent entity ingestion from OSINT sources

## Usage

```elixir
# Store an entity via the adapter protocol
PrismaticStorageEcto.put(:entities, %{
  id: "e-123",
  type: :domain,
  name: "example.com",
  risk_score: 72,
  metadata: %{"registrar" => "Example Registrar", "created" => "2020-01-15"}
})

# Complex query with filtering, ordering, and pagination
{:ok, results} = PrismaticStorageEcto.query(:entities,
  where: [type: :domain, risk_level: :high],
  order_by: [desc: :updated_at],
  limit: 100,
  offset: 0
)

# Aggregate statistics across entity types
{:ok, stats} = PrismaticStorageEcto.aggregate(:entities,
  group_by: :type,
  count: true,
  avg: :risk_score
)
# => {:ok, [%{type: :domain, count: 4_320, avg_risk_score: 42.7}, ...]}

# JSONB path query for semi-structured metadata
{:ok, registrar_results} = PrismaticStorageEcto.query(:entities,
  where: [type: :domain],
  jsonb_filter: {"metadata", "registrar", "Example Registrar"},
  select: [:name, :risk_score]
)

# Batch streaming for large dataset export
PrismaticStorageEcto.stream(:entities, where: [type: :domain])
|> Stream.map(&transform_for_export/1)
|> Stream.into(csv_writer)
|> Stream.run()
```

## Integration Points

Every storage adapter in the platform ultimately derives from or synchronizes with the Ecto layer. [Redis](@/apps/prismatic-storage-redis.md) cache entries are populated from PostgreSQL queries on cache miss. [Meilisearch](@/apps/prismatic-storage-meilisearch.md) indexes are synchronized from PostgreSQL entity tables on a configurable interval. [KuzuDB](@/apps/prismatic-storage-kuzudb.md) graph nodes reference PostgreSQL entity IDs as their canonical identifiers. [Prismatic Auth](@/apps/prismatic-auth.md) persists user accounts, API keys, and audit logs through the Ecto adapter.

## Related Components

- [Prismatic Storage Core](@/apps/prismatic-storage-core.md) -- Adapter protocol definition
- [Prismatic Storage ETS](@/apps/prismatic-storage-ets.md) -- L1 in-memory cache
- [Prismatic Storage Redis](@/apps/prismatic-storage-redis.md) -- L2 distributed cache
- [Prismatic Storage Meilisearch](@/apps/prismatic-storage-meilisearch.md) -- Full-text search index
- [Prismatic Storage KuzuDB](@/apps/prismatic-storage-kuzudb.md) -- Graph relationship storage

## Related Agents

- [Adapter Pattern Specialist](@/agents/adapter-pattern-specialist.md) -- Ensures Ecto adapter conforms to the PrismaticStorageCore protocol contract
- [Architecture Review Specialist](@/agents/architecture-review-specialist.md) -- Reviews database schema design, migration strategies, and query optimization
- [Elixir Architect](@/agents/elixir-architect.md) -- Validates Ecto repository patterns and connection pool configuration

## Related Capabilities

- [Cross-Domain Flexibility](@/capabilities/cross-domain-flexibility.md) -- PostgreSQL serves as the authoritative store across all platform domains
- [Quality Gates](@/capabilities/quality-gates.md) -- Contract tests verify adapter protocol compliance and transaction safety
- [Telemetry Integration](@/capabilities/telemetry-integration.md) -- Query latency and connection pool metrics emitted for performance monitoring
