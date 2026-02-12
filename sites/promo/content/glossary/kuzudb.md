+++
title = "KuzuDB"
weight = 46
[extra]
category = "storage"
description = "Embedded graph database for relationship queries and knowledge graphs"
related_terms = ["adapter-pattern", "ets", "meilisearch", "blackboard", "duckdb", "garden", "postgresql"]
+++

## Definition

KuzuDB is an embeddable graph database optimized for relationship-heavy queries using the Cypher query language. It stores data as nodes and relationships in a property graph model, enabling efficient traversal of complex relationship networks without the JOIN overhead of relational databases. KuzuDB supports ACID transactions, columnar storage for graph analytics, and schema-based graph definitions. Its embedded architecture eliminates the operational overhead of a separate database server while providing full graph query capabilities.

## Context in Prismatic

Within the Prismatic Platform, KuzuDB is integrated through the `prismatic_storage_kuzu` adapter and the `kuzu-ex` Elixir SDK (a GARDEN Tier 2 active repository from the 22-repo legacy ecosystem). KuzuDB powers relationship queries for agent coordination networks across 434 agents, entity relationship mapping in OSINT investigations, and knowledge graph operations in the Blackboard system. Its embedded nature eliminates the operational overhead of a separate database server while providing graph query capabilities alongside PostgreSQL (relational), ETS (caching), DuckDB (analytical), and Meilisearch (search) in the 7-backend storage architecture.

## Key Characteristics

- **Cypher Query Language**: Industry-standard graph query language for expressive relationship traversal and pattern matching
- **Embedded Architecture**: Runs in-process without a separate server, simplifying deployment and eliminating network overhead
- **Property Graph Model**: Nodes and relationships carry arbitrary properties, enabling rich domain modeling
- **GARDEN Heritage**: `kuzu-ex` SDK originates from the GARDEN Tier 2 active repository ecosystem with 20+ years of knowledge

## Related Terms

- [Adapter Pattern](@/glossary/adapter-pattern.md) - Unified storage interface including KuzuDB as the graph adapter
- [Blackboard](@/glossary/blackboard.md) - Knowledge store leveraging KuzuDB for relationship-rich graph queries
- [GARDEN](@/glossary/garden.md) - Source of the `kuzu-ex` SDK and graph knowledge patterns
- [Meilisearch](@/glossary/meilisearch.md) - Complementary full-text search capability in the storage stack
- [DuckDB](@/glossary/duckdb.md) - Complementary analytical database for OLAP workloads
- [ETS](@/glossary/ets.md) - In-memory storage complementing KuzuDB for fast key-value access

## See Also

- [Architecture](@/architecture/_index.md) - Platform architecture overview
- [Technologies](@/technologies/_index.md) - Technology stack details
