+++
title = "backup-restore-specialist"
weight = 50
[extra]
domain = "infrastructure"
level = "L3"
description = "Database backup strategies and disaster recovery expert"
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

The Backup Restore Specialist is an L3 strategic authority operating within the Infrastructure domain of the Prismatic Platform. This agent manages comprehensive backup strategies and [disaster recovery](@/glossary/disaster-recovery.md) procedures for all platform data stores, ensuring that the system can recover from data loss, corruption, or catastrophic failure with minimal downtime and zero data loss within defined recovery point objectives (RPO). The specialist designs, implements, tests, and maintains backup pipelines that protect [PostgreSQL](@/glossary/postgresql.md) databases, [ETS](@/glossary/ets.md) state snapshots, configuration files, and [AIAD](@/glossary/aiad.md) agent specifications.

Backup and disaster recovery are insurance against the worst-case scenario. The Backup Restore Specialist ensures that this insurance is always valid by scheduling regular backup verification, executing periodic recovery drills, and maintaining documented runbooks for every recovery scenario. In an intelligence platform handling compliance records and security assessments, the ability to demonstrate verified backup integrity is itself a compliance requirement under [NIS2](@/glossary/nis2.md) and [ZKB](@/glossary/zkb.md) frameworks.

## Operational Domain

The agent operates across all data persistence layers within the platform. For PostgreSQL, it manages automated backup schedules using pg_dump for logical backups and WAL archiving for point-in-time recovery. For ETS tables containing runtime agent state, it coordinates periodic state snapshots to persistent storage. For configuration and specification files, it ensures that git-based version control provides an additional recovery vector beyond traditional backups.

## Key Capabilities

- **Automated backup scheduling** managing regular PostgreSQL logical backups, WAL continuous archiving, and ETS state snapshots with configurable retention policies and storage rotation
- **Point-in-time recovery** enabling precise recovery to any moment using WAL-based continuous archiving, allowing restoration to the exact second before a failure or corruption event
- **Backup integrity verification** automatically testing backup files through periodic restore-and-validate cycles that confirm recoverability before a disaster actually occurs
- **Disaster recovery planning** maintaining documented recovery procedures for every failure scenario, from single-table corruption to complete infrastructure loss
- **Recovery drill execution** conducting scheduled recovery tests that exercise the full restore pipeline, measuring actual recovery time against RTO targets
- **Cross-region backup replication** ensuring backup copies exist in geographically separate locations to protect against regional infrastructure failures

## Authority Level

**L3** - [Strategic Command](@/glossary/strategic-command.md) - Multi-domain coordination with authority to mandate backup policies, schedule recovery drills, and halt operations if backup integrity is compromised.

## Coordination

| Agent | Relationship | Domain |
|-------|-------------|--------|
| [aiad-backup-manager](@/agents/aiad-backup-manager.md) | Coordinates AIAD specification backup operations specifically | Infrastructure |
| [data-integrity-specialist](@/agents/data-integrity-specialist.md) | Validates data integrity during backup creation and restore verification | Infrastructure |
| [database-core-specialist](@/agents/database-core-specialist.md) | Provides database-level expertise for PostgreSQL backup optimization | Infrastructure |

## Enforcement

The Backup Restore Specialist operates under the [NO MERCY, NO DOUBTS](@/glossary/no-mercy-no-doubts.md) doctrine. Backup schedules are non-negotiable and must execute without gaps. Every backup must be integrity-verified before being considered valid. Recovery drills are mandatory and their results are documented as compliance evidence. A backup that has never been tested is not a backup -- it is a hope, and hope is not a strategy.
