+++
title = "DuckDB"
weight = 48
[extra]
category = "storage"
description = "Embedded analytical database for columnar OLAP queries"
related_terms = ["adapter-pattern", "ets", "kuzudb", "connection-pooling", "postgresql", "meilisearch"]
+++

## Definition

DuckDB is an embedded analytical database engine optimized for Online Analytical Processing (OLAP) workloads. It uses columnar storage, vectorized query execution, and automatic parallelism to process analytical queries over large datasets efficiently. As an in-process database, it requires no separate server and operates directly within the application process. DuckDB supports standard SQL and can directly query Parquet, CSV, and JSON files without importing, making it ideal for ad-hoc analytical workloads alongside transactional databases.

## Context in Prismatic

Within the Prismatic Platform, DuckDB is integrated through the storage adapter pattern via `prismatic_storage_duckdb` for analytical workloads that exceed PostgreSQL's OLTP-optimized performance profile. Use cases include aggregating security metrics across thousands of EASM assets, computing trend analysis for Security Rating history, processing large-scale OSINT correlation datasets, and generating analytics for the 434-agent ecosystem. DuckDB complements PostgreSQL (transactional), ETS (caching), KuzuDB (graph), and Meilisearch (search) in the platform's 7-backend storage architecture.

## Key Characteristics

- **Columnar Storage**: Data stored column-wise for efficient analytical aggregations, achieving orders of magnitude speedup over row-based databases
- **In-Process Execution**: Embedded directly in the application process, eliminating network overhead and simplifying deployment
- **Vectorized Queries**: SIMD-accelerated query execution processes data in batches for maximum throughput on modern CPUs
- **Multi-Format Ingestion**: Directly queries Parquet, CSV, and JSON files without ETL, enabling ad-hoc analysis of external data

## Related Terms

- [Adapter Pattern](@/glossary/adapter-pattern.md) - Unified storage interface including DuckDB as the OLAP adapter
- [ETS](@/glossary/ets.md) - Complementary in-memory storage for caching and fast key-value access
- [KuzuDB](@/glossary/kuzudb.md) - Graph database complementing DuckDB for relationship queries
- [PostgreSQL](@/glossary/postgresql.md) - Primary relational OLTP database that DuckDB supplements for analytics
- [EASM](@/glossary/easm.md) - Domain generating analytical workloads processed by DuckDB
- [Meilisearch](@/glossary/meilisearch.md) - Full-text search engine complementing DuckDB's analytical capabilities

## See Also

- [Architecture](@/architecture/_index.md) - Platform architecture overview
- [Technologies](@/technologies/_index.md) - Technology stack details
