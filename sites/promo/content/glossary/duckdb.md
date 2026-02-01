+++
title = "DuckDB"
weight = 48
[extra]
description = "Embedded analytical database for columnar OLAP queries"
category = "storage"
related_terms = ["adapter-pattern", "ets", "kuzudb", "connection-pooling"]
+++

## Definition

DuckDB is an embedded analytical database engine optimized for Online Analytical Processing (OLAP) workloads. It uses columnar storage, vectorized query execution, and automatic parallelism to process analytical queries over large datasets efficiently. As an in-process database, it requires no separate server and operates directly within the application process.

## Context

Within the Prismatic Platform, DuckDB is integrated through the storage adapter pattern for analytical workloads that exceed PostgreSQL's OLTP-optimized performance profile. Use cases include aggregating security metrics across thousands of EASM assets, computing trend analysis for Security Rating history, and processing large-scale OSINT correlation datasets. DuckDB complements PostgreSQL (transactional), ETS (caching), and Meilisearch (search) in the platform's multi-backend storage architecture.

## See Also

- [Adapter Pattern](/glossary/adapter-pattern/) - Unified storage interface including DuckDB
- [ETS](/glossary/ets/) - Complementary in-memory storage
- [EASM](/glossary/easm/) - Domain generating analytical workloads
- [Security Rating](/glossary/security-rating/) - Metrics analyzed via DuckDB
