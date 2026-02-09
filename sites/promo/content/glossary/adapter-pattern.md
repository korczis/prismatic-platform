+++
title = "Adapter Pattern"
weight = 45
[extra]
description = "Unified storage interface abstracting 7 backend technologies"
category = "storage"
related_terms = ["behaviour", "protocol", "ets", "kuzudb", "meilisearch", "duckdb", "ecto", "connection-pooling", "openapi-spec", "umbrella-application"]
+++

## Definition

The Adapter Pattern in the Prismatic Platform is a storage architecture that provides a unified interface across seven backend technologies. A core behaviour definition in `prismatic_storage_core` specifies the contract, and each adapter implements it for a specific backend. This enables application code to operate against a stable API while storage backends can be swapped or combined transparently.

## Context

The platform's storage adapters include: ETS (in-memory), Ecto/PostgreSQL (relational), Meilisearch (full-text search), KuzuDB (graph), DuckDB (analytical OLAP), Redis (caching), and file-based storage. Each adapter lives in its own umbrella application (`prismatic_storage_ets`, `prismatic_storage_ecto`, etc.) and conforms to the contract test suite via `PrismaticStorage.AdapterContractTest`. This pattern enables features like transparent caching (ETS in front of PostgreSQL) and multi-backend queries (graph + relational).

## See Also

- [Behaviour](/glossary/behaviour/) - Contract mechanism for adapters
- [ETS](/glossary/ets/) - In-memory storage adapter
- [KuzuDB](/glossary/kuzudb/) - Graph database adapter
- [Meilisearch](/glossary/meilisearch/) - Full-text search adapter
