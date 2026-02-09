+++
title = "KuzuDB"
weight = 46
[extra]
description = "Embedded graph database for relationship queries and knowledge graphs"
category = "storage"
related_terms = ["adapter-pattern", "ets", "meilisearch", "blackboard", "duckdb", "garden"]
+++

## Definition

KuzuDB is an embeddable graph database optimized for relationship-heavy queries using the Cypher query language. It stores data as nodes and relationships in a property graph model, enabling efficient traversal of complex relationship networks without the JOIN overhead of relational databases.

## Context

Within the Prismatic Platform, KuzuDB is integrated through the `prismatic_storage_kuzu` adapter and the `kuzu-ex` Elixir SDK (a GARDEN Tier 2 active repository). KuzuDB powers relationship queries for agent coordination networks, entity relationship mapping in OSINT investigations, and knowledge graph operations in the Blackboard system. Its embedded nature eliminates the operational overhead of a separate database server while providing graph query capabilities alongside the platform's PostgreSQL relational store.

## See Also

- [Adapter Pattern](/glossary/adapter-pattern/) - Unified storage interface including KuzuDB
- [Blackboard](/glossary/blackboard/) - Knowledge store leveraging graph relationships
- [GARDEN](/glossary/garden/) - Source of kuzu-ex SDK
- [Meilisearch](/glossary/meilisearch/) - Complementary search capability
