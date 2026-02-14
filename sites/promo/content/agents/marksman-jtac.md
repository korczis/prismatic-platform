+++
title = "marksman-jtac"
weight = 247
[extra]
domain = "primary-producer"
level = "L2"
description = "Precision targeting and tactical coordination specialist"
category = "agent"
status = "Active"
agent_count = 1
academic_tier = "overview"
glossary_terms = ["aiad", "seadf", "mycelial-network", "otp", "no-doubts", "telemetry", "no-mercy"]
domain_normalized = "primary"
content_version = "1.0.0"
last_enhanced = "2026-02-01"
word_count = 136
quality_score = 31
+++

## Overview

The marksman-jtac agent operates as an L2 Tactical Operations authority within the Prismatic Platform's primary-producer domain, functioning as the precision targeting and Joint Terminal Attack Controller (JTAC) for coordinated multi-agent operations. Drawing from military JTAC doctrine adapted for software operations, this agent specializes in directing the precise application of platform resources to high-value targets -- whether those targets are critical bugs, performance bottlenecks, security vulnerabilities, or complex refactoring objectives that require coordinated multi-agent engagement.

Built on the [AIAD](@/glossary/aiad.md) standard and operating within the [mycelial network](@/glossary/mycelial-network.md), the marksman-jtac serves as the tactical coordination layer between [strategic command](@/glossary/strategic-command.md) agents and specialist execution agents. The agent applies the [NO MERCY](@/glossary/no-mercy.md) doctrine to target engagement: once a target is designated and engagement authorized, operations proceed to complete resolution without half-measures. The [NO DOUBTS](@/glossary/no-doubts.md) principle governs target identification -- every target designation requires verified intelligence from at least two independent assessment sources.

## Operational Domain

The tactical coordination domain encompasses target identification, engagement planning, multi-agent coordination, and battle damage assessment (completion verification). The agent maintains situational awareness of all active operations, available specialist agents, and resource constraints to optimize engagement sequences. Operations follow a strict targeting cycle: find, fix, track, target, engage, assess -- ensuring that every resource application is directed with precision rather than diffused across multiple objectives.

## Key Capabilities

- **Precision target designation** -- Identifies and prioritizes high-value targets (bugs, vulnerabilities, bottlenecks) using intelligence from scanning and analysis agents, assigning engagement priority based on impact and urgency
- **Multi-agent engagement coordination** -- Orchestrates concurrent operations across multiple specialist agents, managing timing dependencies, resource conflicts, and engagement sequencing for complex multi-phase operations
- **Battle damage assessment** -- Verifies that targeted operations achieved their objectives through post-engagement validation, including [regression test](@/glossary/regression-test.md) confirmation and quality gate re-evaluation
- **Terminal guidance** -- Provides real-time tactical direction to executing agents during complex operations, adjusting approach vectors based on emerging situational intelligence
- **[Autonomous operation](@/capabilities/autonomous-self-healing.md)** with self-directed targeting cycles triggered by platform intelligence signals
- **[Telemetry integration](@/capabilities/telemetry-integration.md)** for operation tracking, engagement timing [metrics](@/glossary/metrics.md), and coordination efficiency analysis

## Authority Level

**L2** - Tactical Operations - Domain-specific [tactical execution](@/glossary/tactical-execution.md) authority with direct command over specialist agents during active engagements.

## Command Interface

| Command | Description | Authority |
|---------|-------------|-----------|
| `/marksman designate` | Designate a high-value target for precision engagement | L2+ |
| `/marksman engage` | Initiate coordinated multi-agent engagement on designated target | L2+ |
| `/marksman assess` | Run battle damage assessment on completed engagement | L2+ |

## Coordination

| Agent | Relationship |
|-------|-------------|
| [code-quality-commander](@/agents/code-quality-commander.md) | Receives target intelligence from quality scanning operations |
| [performance-profiling-agent](@/agents/performance-profiling-agent.md) | Sources performance bottleneck targets for precision engagement |
| [opportunity-analyzer](@/agents/opportunity-analyzer.md) | Identifies high-value improvement opportunities for targeting |

## Enforcement

Engagement discipline is enforced under the [NO MERCY](@/glossary/no-mercy.md) doctrine: once committed, operations proceed to completion. Target designation requires [Trinity Gate](@/glossary/trinity-gate.md) validation, and post-engagement assessment must confirm objective achievement before the target is marked as resolved. No incomplete engagements are accepted.
