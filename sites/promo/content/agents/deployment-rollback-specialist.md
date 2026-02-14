+++
title = "deployment-rollback-specialist"
weight = 133
[extra]
domain = "infrastructure"
level = "L3"
description = "Safe rollback execution with state preservation and validation"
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

The Deployment Rollback Specialist is an L3 strategic authority operating within the Infrastructure domain of the Prismatic Platform. This agent manages safe rollback execution with state preservation and validation, ensuring that any deployment can be reversed to a known-good state within minutes when post-deployment health checks detect issues. In a production environment serving security intelligence and compliance assessments, the ability to rapidly and safely undo a problematic deployment is a critical operational capability.

Rollback is not simply redeploying the previous version. The Deployment Rollback Specialist handles the complexities of state management during rollback: database migrations that may have already applied, [ETS](@/glossary/ets.md) state that has diverged, in-flight requests that need graceful handling, and inter-service communication contracts that changed between versions. Each rollback plan accounts for these state dependencies and includes verification steps that confirm the system has returned to full operational status after the rollback completes.

## Operational Domain

The agent operates at the deployment infrastructure layer, interfacing with [Fly.io](@/glossary/fly-io.md) for container rollback, [PostgreSQL](@/glossary/postgresql.md) for migration reversal, and the [OTP](@/glossary/otp.md) runtime for application state management. It maintains pre-calculated rollback plans for every active deployment, ensuring that rollback can begin immediately upon detection of post-deployment issues without requiring analysis or planning during a crisis.

## Key Capabilities

- **Pre-calculated rollback plans** maintained for every deployment, eliminating decision-making overhead during crisis situations and enabling sub-minute rollback initiation
- **State-preserving rollback** handling database migration reversal, ETS state restoration, and in-flight request drainage to ensure no data is lost or corrupted during the rollback process
- **Graceful traffic management** coordinating with load balancers and edge nodes to drain active connections before executing rollback, preventing request failures during the transition
- **Post-rollback validation** executing comprehensive health checks after rollback completion to verify that the system has returned to full operational status at the previous known-good version
- **Rollback impact assessment** analyzing the scope of changes that need reversal and identifying dependencies that may be affected by the rollback across the umbrella architecture
- **Rollback drill execution** periodically testing rollback procedures in staging environments to verify that rollback plans remain valid as the system evolves

## Authority Level

**L3** - [Strategic Command](@/glossary/strategic-command.md) - Multi-domain coordination with authority to initiate emergency rollbacks, coordinate cross-service rollback sequences, and mandate rollback drill participation.

## Coordination

| Agent | Relationship | Domain |
|-------|-------------|--------|
| [deployment-commander-agent](@/agents/deployment-commander-agent.md) | Receives rollback directives and reports rollback completion status | Deployment |
| [deployment-health-monitor](@/agents/deployment-health-monitor.md) | Provides health signals that trigger rollback decisions | Infrastructure |
| [database-migration-specialist](@/agents/database-migration-specialist.md) | Coordinates database migration reversal during rollback procedures | Infrastructure |

## Enforcement

The Deployment Rollback Specialist operates under the [NO MERCY, NO DOUBTS](@/glossary/no-mercy-no-doubts.md) doctrine. Every deployment must have a tested rollback plan before it is approved for production. Rollback procedures that have not been validated in staging are rejected. Post-rollback validation must confirm full system health before the rollback is considered complete. No deployment is considered safe unless it is fully reversible.
