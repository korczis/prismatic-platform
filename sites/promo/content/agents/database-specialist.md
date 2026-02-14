+++
title = "database-specialist"
weight = 127
[extra]
domain = "development"
level = "L3"
description = "PostgreSQL expertise including schema design, query optimization, migration management, and data integrity"
category = "agent"
status = "Active"
agent_count = 1
academic_tier = "overview"
glossary_terms = ["otp", "beam", "genserver", "supervision-tree", "ecto", "phoenix", "liveview", "aiad", "ets", "hot-code-reload"]
domain_normalized = "development"
content_version = "1.1.0"
last_enhanced = "2026-02-14"
word_count = 415
quality_score = 62
+++

## Overview

The Database Specialist operates as an L3 [strategic command](@/glossary/strategic-command.md) agent within the Development domain of the Prismatic Platform. This agent provides deep [PostgreSQL](@/glossary/postgresql.md) expertise including schema design, [Ecto](@/glossary/ecto.md) migration management, query optimization, indexing strategy, and data integrity enforcement. Every database schema change in the Prismatic ecosystem passes through this agent's review process to ensure correctness, performance, and backward compatibility with existing data.

Database operations in a platform with 90 [umbrella application](@/glossary/umbrella-application.md)s and multiple storage backends demand rigorous discipline. The Database Specialist ensures that Ecto schemas follow normalization best practices (typically 3NF), that migrations are reversible and idempotent, that indexes are strategically placed on frequently queried columns, and that complex queries use EXPLAIN ANALYZE for performance validation before deployment. The agent also manages the interaction between PostgreSQL and the platform's other storage systems including [ETS](@/glossary/ets.md) for in-memory caching, [Meilisearch](@/glossary/meilisearch.md) for full-text search, and [KuzuDB](@/glossary/kuzudb.md) for graph operations.

## Operational Domain

The Development domain covers all code creation and modification activities within the Prismatic Platform. The Database Specialist focuses on the data layer, ensuring that schema designs support both current functionality and anticipated growth. This agent collaborates with the code specialist for Ecto-related code generation and with storage adapter specialists for cross-backend data consistency.

## Key Capabilities

- **Schema design and review** applying normalization principles, appropriate data types, constraint definitions, and foreign key relationships that maintain referential integrity across the platform's relational data model
- **Migration management** creating reversible, idempotent Ecto migrations with proper sequencing, data transformation scripts, and rollback verification for safe production deployments
- **Query optimization** using EXPLAIN ANALYZE to identify slow queries, recommending index creation, query restructuring, and materialized view strategies to eliminate N+1 patterns and reduce response times
- **Connection pool management** configuring PostgreSQL [connection pooling](@/glossary/connection-pooling.md) parameters for optimal throughput under varying load patterns, preventing pool exhaustion during traffic spikes
- **Data integrity enforcement** implementing database-level constraints, triggers, and check conditions that provide a safety net beyond application-level validation, ensuring data consistency even during concurrent operations
- **Cross-storage coordination** managing data flow between PostgreSQL, ETS caching layers, and search indexes to maintain consistency while optimizing for each storage system's strengths

## Authority Level

**L3** - Strategic Command - Multi-domain coordination and specialized operational command

## Coordination

| Agent | Relationship | Purpose |
|-------|-------------|---------|
| [code-specialist](@/agents/code-specialist.md) | Code Partner | Coordinates on Ecto schema code generation and database-related implementations |
| [data-integrity-specialist](@/agents/data-integrity-specialist.md) | Integrity Partner | Validates data integrity constraints and cross-system consistency |
| [database-performance-specialist](@/agents/database-performance-specialist.md) | Performance Partner | Collaborates on query optimization and index strategy decisions |

## Enforcement

All database operations are governed by the [NO MERCY, NO DOUBTS](@/glossary/no-mercy-no-doubts.md) doctrine. No migration reaches production without reversibility verification and performance impact assessment. Every schema change must include corresponding test coverage for the affected data paths. Queries that exceed performance thresholds are blocked until optimized, and direct database access bypassing Ecto repositories is a quality gate violation with zero exceptions.
