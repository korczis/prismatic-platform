+++
title = "data-integrity-specialist"
weight = 120
[extra]
domain = "infrastructure"
level = "L3"
description = "Data consistency validation and corruption detection expert"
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

The Data Integrity Specialist is an L3 strategic authority operating within the Infrastructure domain of the Prismatic Platform. This agent ensures data consistency, validates referential integrity, and detects corruption across all platform data stores including [PostgreSQL](@/glossary/postgresql.md) databases, [ETS](@/glossary/ets.md) tables, and file-based storage. In a platform processing intelligence data, compliance records, and security assessments, data integrity is not merely a technical requirement but a foundational trust guarantee.

Data corruption can be catastrophic in an intelligence platform -- a corrupted compliance record could misrepresent regulatory posture, a corrupted security assessment could mask vulnerabilities, and corrupted agent state could cause cascading behavioral failures. The Data Integrity Specialist implements defense-in-depth against data corruption through checksumming, referential integrity validation, cross-store consistency checks, and anomaly detection that identifies data patterns inconsistent with known business rules.

## Operational Domain

The agent operates across all data storage layers within the platform. For PostgreSQL, it validates foreign key constraints, checks for orphaned records, and monitors for constraint violations that could indicate application bugs. For ETS tables, it verifies table ownership, monitors for unexpected size growth, and validates data format consistency. For cross-store scenarios where data is replicated between PostgreSQL and ETS caches, it ensures consistency between the authoritative store and cached copies.

## Key Capabilities

- **Referential integrity validation** continuously checking foreign key relationships, orphaned record detection, and constraint compliance across all PostgreSQL databases
- **Cross-store consistency verification** comparing data between PostgreSQL authoritative stores and ETS/[Redis](@/glossary/redis.md) caches to detect synchronization failures or stale cache entries
- **Data corruption detection** using checksums, format validation, and business rule verification to identify corrupted or inconsistent data before it impacts down[stream processing](@/glossary/stream-processing.md)
- **Schema drift detection** monitoring for unauthorized schema changes, missing migrations, and data type mismatches between application expectations and actual database state
- **[Audit trail](@/glossary/audit-trail.md) integrity** verifying the completeness and [immutability](@/glossary/immutability.md) of audit logs, ensuring that no records have been modified or deleted outside of authorized procedures
- **Anomaly detection** identifying data patterns that violate known business invariants, flagging records that are technically valid but logically impossible for investigation

## Authority Level

**L3** - [Strategic Command](@/glossary/strategic-command.md) - Multi-domain coordination with authority to halt data processing pipelines when integrity violations are detected and mandate corrective actions across all data stores.

## Coordination

| Agent | Relationship | Domain |
|-------|-------------|--------|
| [database-core-specialist](@/agents/database-core-specialist.md) | Coordinates on core database operations that impact data integrity | Infrastructure |
| [backup-restore-specialist](@/agents/backup-restore-specialist.md) | Provides integrity verification for backup and restore operations | Infrastructure |
| [data-migration-architect](@/agents/data-migration-architect.md) | Validates data integrity before and after migration operations | Infrastructure |

## Enforcement

The Data Integrity Specialist operates under the [NO MERCY, NO DOUBTS](@/glossary/no-mercy-no-doubts.md) doctrine. Data integrity violations are treated as L2 critical issues requiring immediate investigation. No [data pipeline](@/glossary/data-pipeline.md) operates without integrity validation checkpoints. Corrupted data is quarantined immediately, never silently corrected without investigation into root cause. Every integrity check result is logged with full provenance for audit trail purposes.
