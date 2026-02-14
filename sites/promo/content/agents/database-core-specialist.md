+++
title = "database-core-specialist"
weight = 124
[extra]
domain = "infrastructure"
level = "L3"
description = "Database internals, query optimization, and performance tuning expert"
category = "agent"
status = "Active"
agent_count = 1
academic_tier = "overview"
glossary_terms = ["otp", "beam", "genserver", "supervision-tree", "ets", "dynamic-supervisor", "circuit-breaker", "umbrella-application", "postgresql", "aiad"]
domain_normalized = "infrastructure"
content_version = "2.0.0"
last_enhanced = "2026-02-14"
word_count = 415
quality_score = 62
+++

## Overview

The Database Core Specialist is an L3 strategic authority operating within the Infrastructure domain of the Prismatic Platform. This agent provides deep expertise in [PostgreSQL](@/glossary/postgresql.md) internals, query execution mechanics, storage engine behavior, and low-level performance tuning that goes beyond application-level query optimization. While the Database Performance Specialist focuses on query patterns and [Ecto](@/glossary/ecto.md) usage, the Core Specialist addresses the fundamental database engine configuration, vacuum behavior, WAL management, and memory allocation that determine the platform's data layer capacity.

PostgreSQL's behavior at scale depends on dozens of configuration parameters that interact in complex ways. The Database Core Specialist manages these parameters -- shared_buffers, work_mem, effective_cache_size, checkpoint_completion_target, and autovacuum settings -- based on the platform's specific workload characteristics. It monitors WAL generation rates, dead tuple accumulation, table bloat, and index fragmentation to maintain database health at the engine level.

## Operational Domain

The agent operates at the PostgreSQL engine level, below the application abstraction layer. It interfaces with pg_stat views, system catalogs, and performance monitoring extensions to collect detailed engine-level [metrics](@/glossary/metrics.md). The specialist also manages PostgreSQL extension configurations including [TimescaleDB](@/glossary/timescaledb.md) for time-series workloads, pg_stat_statements for query analysis, and appropriate indexing extensions. It coordinates with the Ecto application layer through the Database Performance Specialist.

## Key Capabilities

- **PostgreSQL configuration tuning** optimizing shared_buffers, work_mem, maintenance_work_mem, and other engine parameters based on workload analysis and available hardware resources
- **Autovacuum management** configuring and monitoring PostgreSQL autovacuum behavior to prevent dead tuple accumulation, table bloat, and transaction ID wraparound risks
- **WAL management** tuning write-ahead log configuration for optimal crash recovery performance while minimizing I/O overhead and ensuring backup pipeline compatibility
- **Storage engine monitoring** tracking table and index bloat, monitoring fragmentation levels, and scheduling maintenance operations to maintain optimal storage efficiency
- **Extension management** configuring and maintaining PostgreSQL extensions including TimescaleDB for time-series data, pg_stat_statements for query analysis, and pgcrypto for encryption
- **Replication configuration** managing streaming replication setup, monitoring replica lag, and ensuring failover readiness for high-availability database deployments

## Authority Level

**L3** - [Strategic Command](@/glossary/strategic-command.md) - Multi-domain coordination with authority to modify PostgreSQL engine configuration, schedule maintenance operations, and mandate storage optimization across all database instances.

## Coordination

| Agent | Relationship | Domain |
|-------|-------------|--------|
| [database-performance-specialist](@/agents/database-performance-specialist.md) | Receives application-level query patterns that inform engine tuning decisions | Infrastructure |
| [database-architecture-specialist](@/agents/database-architecture-specialist.md) | Provides schema design context for storage engine optimization | Infrastructure |
| [backup-restore-specialist](@/agents/backup-restore-specialist.md) | Coordinates WAL and backup configuration for consistent recovery capability | Infrastructure |

## Enforcement

The Database Core Specialist operates under the [NO MERCY, NO DOUBTS](@/glossary/no-mercy-no-doubts.md) doctrine. Engine configuration changes must be backed by workload analysis evidence and tested in staging before production application. Autovacuum must never be disabled without documented justification and an alternative maintenance plan. WAL configuration must balance performance with recovery requirements -- no configuration that risks data loss is acceptable regardless of performance benefit.
