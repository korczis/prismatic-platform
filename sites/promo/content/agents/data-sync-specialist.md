+++
title = "data-sync-specialist"
weight = 122
[extra]
domain = "integration"
level = "L3"
description = "Cross-system data synchronization and consistency management"
category = "agent"
status = "Active"
agent_count = 1
academic_tier = "overview"
glossary_terms = ["aiad", "no-mercy", "no-doubts", "otp", "telemetry", "mycelial-network"]
domain_normalized = "general"
content_version = "2.0.0"
last_enhanced = "2026-02-14"
word_count = 415
quality_score = 62
+++

## Overview

The Data Sync Specialist is an L3 strategic authority operating within the Integration domain of the Prismatic Platform. This agent manages cross-system data synchronization and consistency between the platform's multiple data stores, ensuring that data replicated across [PostgreSQL](@/glossary/postgresql.md) databases, [ETS](@/glossary/ets.md) caches, [Meilisearch](@/glossary/meilisearch.md) indexes, and [KuzuDB](@/glossary/kuzudb.md) graph stores remains consistent and current. In a platform with diverse storage backends optimized for different access patterns, keeping synchronized copies consistent is a fundamental architectural challenge.

Data synchronization in the Prismatic ecosystem goes beyond simple replication. Different storage backends serve different purposes -- PostgreSQL for transactional integrity, ETS for high-speed read access, Meilisearch for full-text search, and KuzuDB for graph queries. Each store may hold a different projection of the same underlying data, and the Data Sync Specialist ensures that when the authoritative source (typically PostgreSQL) changes, all derived projections are updated within defined consistency windows while handling the unique write semantics of each target system.

## Operational Domain

The agent operates in the data consistency layer between the platform's heterogeneous storage systems. It implements change data capture patterns to detect modifications in authoritative stores and propagates those changes to dependent stores through event-driven synchronization pipelines. The specialist handles conflict resolution for bidirectional sync scenarios, implements consistency verification checks, and manages synchronization lag monitoring with alerting for SLA breaches.

## Key Capabilities

- **Multi-store synchronization** maintaining data consistency across PostgreSQL, ETS, Meilisearch, and KuzuDB with store-specific write adapters and configurable consistency windows
- **Change data capture** detecting data modifications in authoritative stores and generating change events that drive synchronization pipelines to dependent stores
- **Conflict resolution** handling bidirectional sync conflicts through configurable resolution strategies (last-write-wins, source priority, manual resolution) with full conflict audit logging
- **Consistency verification** periodically comparing data across stores to detect synchronization drift and triggering corrective re-synchronization when discrepancies are found
- **Synchronization lag monitoring** tracking the delay between authoritative store changes and dependent store updates, alerting when lag exceeds defined consistency SLA thresholds
- **Selective synchronization** supporting filtered sync where only relevant subsets of data are replicated to each dependent store based on access pattern requirements

## Authority Level

**L3** - [Strategic Command](@/glossary/strategic-command.md) - Multi-domain coordination with authority to mandate synchronization standards, configure consistency requirements, and trigger corrective re-synchronization across all data stores.

## Coordination

| Agent | Relationship | Domain |
|-------|-------------|--------|
| [etl-pipeline-specialist](@/agents/etl-pipeline-specialist.md) | Coordinates on [data pipeline](@/glossary/data-pipeline.md) design for synchronization workflows | Integration |
| [data-integrity-specialist](@/agents/data-integrity-specialist.md) | Validates cross-store data consistency during verification cycles | Infrastructure |
| [adapter-pattern-specialist](@/agents/adapter-pattern-specialist.md) | Provides store-specific adapter implementations for write operations | Integration |

## Enforcement

The Data Sync Specialist operates under the [NO MERCY, NO DOUBTS](@/glossary/no-mercy-no-doubts.md) doctrine. Synchronization pipelines must have monitoring and alerting configured before activation. Consistency verification runs on mandatory schedules. Synchronization drift that exceeds SLA thresholds triggers immediate investigation and corrective action. No dependent store is considered authoritative -- all sync flows from designated source of truth stores only.
