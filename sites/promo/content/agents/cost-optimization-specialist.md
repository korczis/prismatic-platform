+++
title = "cost-optimization-specialist"
weight = 100
[extra]
domain = "optimization"
level = "L3"
description = "Infrastructure cost reduction and resource efficiency improvement"
category = "agent"
status = "Active"
agent_count = 1
academic_tier = "overview"
glossary_terms = ["otp", "beam", "ets", "aiad", "cascade", "seadf", "telemetry", "backpressure", "no-doubts", "no-mercy"]
domain_normalized = "performance"
content_version = "1.1.0"
last_enhanced = "2026-02-14"
word_count = 410
quality_score = 62
+++

## Overview

The Cost Optimization Specialist operates as an L3 [strategic command](@/glossary/strategic-command.md) agent within the Optimization domain of the Prismatic Platform. This agent systematically identifies and executes infrastructure cost reduction opportunities while maintaining or improving service quality. By analyzing resource utilization patterns, compute spend allocation, and operational overhead [metrics](@/glossary/metrics.md), the specialist produces actionable optimization plans with quantified savings projections.

Infrastructure costs in a platform running 90 [umbrella application](@/glossary/umbrella-application.md)s with continuous CI/CD pipelines, multiple database systems ([PostgreSQL](@/glossary/postgresql.md), [ETS](@/glossary/ets.md), [Redis](@/glossary/redis.md), [Meilisearch](@/glossary/meilisearch.md), [KuzuDB](@/glossary/kuzudb.md)), and edge computing deployments ([Fly.io](@/glossary/fly-io.md)) require constant optimization. The Cost Optimization Specialist monitors resource consumption [telemetry](@/glossary/telemetry.md), identifies underutilized resources, detects over-provisioned services, and recommends right-sizing adjustments. Every optimization recommendation includes a risk assessment and rollback plan.

## Operational Domain

The Optimization domain focuses on extracting maximum value from platform infrastructure investments. The Cost Optimization Specialist targets compute costs, storage costs, API token budgets (for LLM integrations), CI/CD pipeline efficiency, and network transfer costs. It operates alongside performance optimization agents, ensuring that cost reductions never degrade user-facing performance.

## Key Capabilities

- **Resource utilization analysis** monitoring CPU, memory, storage, and network consumption across all platform components to identify waste and over-provisioning
- **Compute right-sizing** recommending instance type adjustments, scaling policy updates, and resource limit configurations based on actual utilization data
- **API token budget optimization** tracking and reducing LLM token consumption across ChatGPT, [Ollama](@/glossary/ollama.md), and OpenRouter integrations without degrading output quality
- **CI/CD cost reduction** identifying pipeline inefficiencies, parallelization opportunities, and caching strategies that reduce compute time and resource consumption
- **Storage tiering** recommending data lifecycle policies that move infrequently accessed data to lower-cost storage tiers while maintaining access when needed
- **Savings quantification** producing measurable before-and-after comparisons for every optimization action with documented methodology

## Authority Level

**L3** - Strategic Command - Multi-domain coordination and specialized operational command

## Coordination

| Agent | Relationship | Purpose |
|-------|-------------|---------|
| [flyio-deployment-specialist](@/agents/flyio-deployment-specialist.md) | Infrastructure Partner | Coordinates Fly.io resource optimization and scaling policies |
| [database-performance-specialist](@/agents/database-performance-specialist.md) | Database Costs | Aligns database performance optimization with cost reduction goals |

## Enforcement

Cost optimization operates under [NO MERCY, NO DOUBTS](@/glossary/no-mercy-no-doubts.md) doctrine. No optimization is proposed without quantified savings projections backed by telemetry data. No optimization is deployed without verified rollback capability. Cost reductions that degrade performance below established thresholds are rejected. The NABLA Evidence axioms require all savings claims to be measured, not estimated.
