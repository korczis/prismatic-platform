+++
title = "Adapter Pattern"
weight = 45
[extra]
category = "storage"
description = "Unified storage interface abstracting 7 backend technologies"
related_terms = ["behaviour", "protocol", "ets", "kuzudb", "meilisearch", "duckdb", "ecto", "connection-pooling", "openapi-spec", "umbrella-application"]
+++

## Definition

The Adapter Pattern in the Prismatic Platform is a storage architecture that provides a unified interface across seven backend technologies. A core behaviour definition in `prismatic_storage_core` specifies the contract, and each adapter implements it for a specific backend. This enables application code to operate against a stable API while storage backends can be swapped or combined transparently. The pattern leverages Elixir behaviours for compile-time contract enforcement and property-based testing for runtime validation.

## Context in Prismatic

The platform's storage adapters include: ETS (in-memory), Ecto/PostgreSQL (relational), Meilisearch (full-text search), KuzuDB (graph), DuckDB (analytical OLAP), Redis (caching), and file-based storage. Each adapter lives in its own umbrella application (`prismatic_storage_ets`, `prismatic_storage_ecto`, etc.) and conforms to the contract test suite via `PrismaticStorage.AdapterContractTest`. This pattern enables features like transparent caching (ETS in front of PostgreSQL) and multi-backend queries (graph + relational). With 89 umbrella apps, the adapter pattern ensures consistent storage access regardless of the underlying technology.

## Key Characteristics

- **Behaviour-Based Contracts**: Each adapter implements `@callback` definitions from `prismatic_storage_core`, verified at compile time by Dialyzer
- **Contract Test Suite**: `PrismaticStorage.AdapterContractTest` provides a reusable test harness that validates any adapter against the full interface specification
- **Backend Composition**: Adapters can be layered (ETS cache in front of PostgreSQL) or combined (graph + relational queries) transparently
- **Zero Coupling**: Application code depends only on the abstract interface, never on a specific storage technology

## Related Terms

- [Behaviour](@/glossary/behaviour.md) - Contract mechanism enforcing adapter compliance at compile time
- [ETS](@/glossary/ets.md) - In-memory storage adapter for high-speed caching
- [KuzuDB](@/glossary/kuzudb.md) - Graph database adapter for relationship queries
- [Meilisearch](@/glossary/meilisearch.md) - Full-text search adapter for content discovery
- [DuckDB](@/glossary/duckdb.md) - Analytical OLAP adapter for columnar queries
- [Connection Pooling](@/glossary/connection-pooling.md) - Resource management for database adapters

## See Also

- [Architecture](@/architecture/_index.md) - Platform architecture overview
- [Technologies](@/technologies/_index.md) - Technology stack details
