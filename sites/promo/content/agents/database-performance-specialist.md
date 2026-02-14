+++
title = "database-performance-specialist"
weight = 126
[extra]
domain = "infrastructure"
level = "L3"
description = "Database performance monitoring and optimization expert"
category = "agent"
status = "Active"
agent_count = 1
academic_tier = "overview"
glossary_terms = ["otp", "beam", "genserver", "supervision-tree", "ets", "dynamic-supervisor", "circuit-breaker", "umbrella-application", "postgresql", "aiad"]
domain_normalized = "infrastructure"
content_version = "2.0.0"
last_enhanced = "2026-02-14"
word_count = 420
quality_score = 62
+++

## Overview

The Database Performance Specialist is an L3 strategic authority operating within the Infrastructure domain of the Prismatic Platform. This agent monitors, analyzes, and optimizes [PostgreSQL](@/glossary/postgresql.md) database performance across all platform applications, ensuring that query execution times, connection pool utilization, and storage efficiency meet production-grade requirements. With a 90-app umbrella architecture generating diverse query patterns, continuous performance monitoring is essential to prevent database bottlenecks from degrading platform responsiveness.

Database performance in the Prismatic ecosystem involves more than simple query optimization. The specialist manages [ETS](@/glossary/ets.md) caching strategies that reduce database load, [Ecto](@/glossary/ecto.md) query plan analysis that identifies N+1 query patterns, connection pool sizing that balances throughput against resource consumption, and index management that keeps query performance optimal as data volumes grow. Every optimization recommendation is backed by EXPLAIN ANALYZE evidence and measured before-and-after benchmarks.

## Operational Domain

The agent operates at the data access layer, monitoring all PostgreSQL interactions from Ecto queries through [connection pooling](@/glossary/connection-pooling.md) to physical storage I/O. It interfaces with application [telemetry](@/glossary/telemetry.md) to correlate query performance with application-level latency, identifying which database operations contribute most to user-visible response times. The specialist also monitors [TimescaleDB](@/glossary/timescaledb.md) hypertable performance for time-series data workloads.

## Key Capabilities

- **Query performance analysis** using EXPLAIN ANALYZE to identify slow queries, missing indexes, sequential scans on large tables, and suboptimal join strategies across all platform applications
- **Connection pool optimization** tuning Ecto pool sizes, checkout timeouts, and queue configurations to maximize throughput while preventing connection exhaustion under load
- **Index management** recommending, creating, and validating database indexes based on actual query patterns, removing unused indexes that consume write overhead without benefit
- **N+1 query detection** identifying and eliminating N+1 query patterns through Ecto preload optimization, batch loading strategies, and query restructuring
- **ETS cache coordination** designing and monitoring ETS-based caching strategies that reduce database load for frequently accessed read-heavy data patterns
- **Performance regression detection** comparing current query performance against historical baselines to detect degradation before it impacts production users

## Authority Level

**L3** - [Strategic Command](@/glossary/strategic-command.md) - Multi-domain coordination with authority to mandate query optimization, require index changes, and block deployments that introduce known performance regressions.

## Coordination

| Agent | Relationship | Domain |
|-------|-------------|--------|
| [database-architecture-specialist](@/agents/database-architecture-specialist.md) | Coordinates on schema design decisions that impact query performance | Infrastructure |
| [database-migration-specialist](@/agents/database-migration-specialist.md) | Reviews migration scripts for performance impact before execution | Infrastructure |
| [database-core-specialist](@/agents/database-core-specialist.md) | Collaborates on core database operations and storage engine optimization | Infrastructure |

## Enforcement

The Database Performance Specialist operates under the [NO MERCY, NO DOUBTS](@/glossary/no-mercy-no-doubts.md) doctrine. No query optimization is claimed without EXPLAIN ANALYZE evidence. No index is added without measured query improvement. Performance regressions detected in CI are blocking -- the responsible changes must be fixed before merge. Database operations exceeding SLA thresholds trigger immediate investigation with zero tolerance for unaddressed slow queries.
