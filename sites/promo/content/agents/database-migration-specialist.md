+++
title = "database-migration-specialist"
weight = 125
[extra]
domain = "infrastructure"
level = "L3"
description = "Safe database schema evolution with zero-downtime migration strategies"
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

The Database Migration Specialist is an L3 strategic authority operating within the Infrastructure domain of the Prismatic Platform. This agent manages safe database schema evolution through zero-downtime migration strategies, ensuring that [PostgreSQL](@/glossary/postgresql.md) schema changes can be applied to production databases without service interruption, data loss, or application errors. In a continuously deployed platform, database migrations are among the highest-risk operations, and this specialist ensures they are executed with surgical precision.

Schema evolution in a 90-app umbrella architecture requires particular care because multiple applications may share database tables or depend on specific schema structures. The Database Migration Specialist evaluates every migration for backward compatibility, ensuring that the migration can be applied while the current application version is running and that the subsequent application version works correctly with both the pre-migration and post-migration schema. This two-version compatibility requirement is the foundation of zero-downtime migration.

## Operational Domain

The agent operates at the database schema management layer, working with [Ecto](@/glossary/ecto.md) migrations in the [Elixir](@/glossary/elixir.md) ecosystem. It reviews migration scripts for safety, performance impact, and backward compatibility before they are approved for production execution. The specialist also manages migration sequencing across [umbrella application](@/glossary/umbrella-application.md)s, ensuring that cross-application schema dependencies are resolved in the correct order.

## Key Capabilities

- **Zero-downtime migration design** ensuring every schema change can be applied without service interruption by requiring backward-compatible migration steps that work with both old and new application code
- **Migration safety review** analyzing migration scripts for risky operations (table locks, column drops, type changes) and recommending safe alternatives such as concurrent index creation and multi-step column changes
- **Performance impact assessment** evaluating migration execution time on production-scale data volumes to prevent long-running migrations from degrading application performance
- **Cross-application dependency resolution** managing migration ordering across umbrella applications that share database tables or reference each other's schemas through foreign keys
- **Rollback strategy planning** ensuring every migration has a tested rollback path that can restore the previous schema state without data loss if issues are detected post-migration
- **Migration testing automation** executing migrations against production-representative datasets in staging environments to validate behavior before production application

## Authority Level

**L3** - [Strategic Command](@/glossary/strategic-command.md) - Multi-domain coordination with authority to approve or reject database migrations, mandate safety modifications, and sequence cross-application schema changes.

## Coordination

| Agent | Relationship | Domain |
|-------|-------------|--------|
| [database-architecture-specialist](@/agents/database-architecture-specialist.md) | Reviews schema design decisions that inform migration requirements | Infrastructure |
| [database-performance-specialist](@/agents/database-performance-specialist.md) | Assesses performance impact of proposed migrations on query patterns | Infrastructure |
| [deployment-commander-agent](@/agents/deployment-commander-agent.md) | Coordinates migration execution timing within deployment windows | Deployment |

## Enforcement

The Database Migration Specialist operates under the [NO MERCY, NO DOUBTS](@/glossary/no-mercy-no-doubts.md) doctrine. No migration reaches production without safety review and staging validation. Migrations that acquire exclusive locks on large tables are rejected and must be redesigned for concurrency safety. Every migration must have a tested rollback path. Migration execution in production is monitored in real time with automatic rollback if execution time exceeds projections by more than 2x.
