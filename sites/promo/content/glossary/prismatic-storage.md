+++
title = "Prismatic Storage"
weight = 48
[extra]
category = "storage"
description = "Pluggable storage layer with adapter pattern for multiple backends"
related_terms = ["ets", "ecto", "postgresql", "meilisearch", "kuzudb", "redis"]
+++

## Definition

Prismatic Storage is the platform's pluggable storage abstraction layer consisting of a core traits/protocols/behaviours package (`prismatic_storage_core`) and multiple backend adapters. The architecture uses the adapter pattern to provide a unified interface across ETS (in-memory), Ecto/PostgreSQL (relational), Meilisearch (full-text search), KuzuDB (graph), and Redis (caching) backends. Each adapter implements the storage contract, enabling backend swapping without changing business logic. The contract test macro ensures all adapters satisfy the same behavioral guarantees.

## Context in Prismatic

Within the Prismatic Platform's 89-app umbrella, the storage layer spans multiple applications: `prismatic_storage_core` defines traits, protocols, and behaviours; `prismatic_storage_ets`, `prismatic_storage_ecto`, `prismatic_storage_meilisearch`, and `prismatic_storage_kuzudb` provide backend implementations. The `use PrismaticStorage.AdapterContractTest` macro generates standardized test suites ensuring all adapters pass identical contract tests. This architecture allows applications to declare storage requirements through behaviours while the deployment configuration selects the appropriate backend.

## Key Characteristics

- **Adapter Pattern**: Unified interface with swappable backends for different storage requirements
- **Contract Testing**: Macro-generated test suites verify all adapters satisfy the same behavioral guarantees
- **Multi-Backend**: ETS for fast caching, PostgreSQL for persistence, Meilisearch for search, KuzuDB for graphs
- **Behaviour-Based**: Storage contracts defined as Elixir behaviours with `@callback` specifications

## Related Terms

- [ETS](@/glossary/ets.md) - In-memory storage backend for high-speed data access
- [Ecto](@/glossary/ecto.md) - Database toolkit powering the relational storage adapter
- [PostgreSQL](@/glossary/postgresql.md) - Primary persistent storage backend
- [Meilisearch](@/glossary/meilisearch.md) - Full-text search backend for document retrieval
- [KuzuDB](@/glossary/kuzudb.md) - Graph database backend for relationship queries

## See Also

- [Architecture](@/architecture/_index.md) - Platform architecture overview
- [Technologies](@/technologies/_index.md) - Technology stack details
