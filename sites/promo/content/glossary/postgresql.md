+++
title = "PostgreSQL"
weight = 39
[extra]
category = "database"
description = "Advanced open-source relational database providing ACID transactions, extensible type system, full-text search, JSON support, and TimescaleDB extension for time-series data."
related_terms = ["otp", "beam", "ecto", "timescaledb", "redis"]
+++

## Definition

PostgreSQL is an advanced, open-source object-relational database management system known for its reliability, feature completeness, and extensibility. It provides full ACID transaction support, sophisticated query planning, an extensible type system, native JSON/JSONB support, full-text search, and a rich extension ecosystem including PostGIS (geospatial), TimescaleDB (time-series), and pg_trgm (trigram matching).

PostgreSQL's Multi-Version Concurrency Control (MVCC) enables high-throughput concurrent access without read locks, making it suitable for both OLTP and analytical workloads.

## Context in Prismatic

PostgreSQL is the Prismatic Platform's primary persistent data store, accessed through Ecto repositories in the `prismatic_storage_ecto` adapter. All structured data -- intelligence records, agent state snapshots, compliance assessments, security ratings, user accounts, and audit logs -- is stored in PostgreSQL. The platform uses PostgreSQL's JSONB columns for semi-structured data, its full-text search for content queries, and TimescaleDB extension for time-series telemetry data.

## Key Aspects

| Aspect | Description |
|--------|-------------|
| **ACID Transactions** | Full transactional integrity with serializable isolation |
| **MVCC** | Concurrent reads without blocking writes |
| **Extensibility** | Custom types, operators, functions, and extensions |
| **JSONB** | Binary JSON storage with indexing and querying |
| **Full-Text Search** | Built-in text search with ranking and stemming |
| **Extensions** | TimescaleDB, PostGIS, pg_trgm, and hundreds more |

## Related Terms

- [OTP](@/glossary/otp.md) - Runtime managing database connection pools
- [BEAM](@/glossary/beam.md) - Virtual machine hosting Ecto-PostgreSQL connections

## See Also

- [Technologies](@/technologies/_index.md) - Full technology stack
