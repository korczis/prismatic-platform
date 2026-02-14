+++
title = "osint-quality-feedback-coordinator"
weight = 287
[extra]
domain = "general"
level = "L3"
description = "This agent propagates quality patterns to:"
category = "agent"
status = "Active"
agent_count = 1
academic_tier = "overview"
glossary_terms = ["aiad", "no-mercy", "no-doubts", "otp", "seadf", "telemetry", "osint", "cascade"]
domain_normalized = "general"
content_version = "1.0.0"
last_enhanced = "2026-02-01"
word_count = 135
quality_score = 31
+++

## Overview

The [osint](@/glossary/osint.md)-quality-feedback-coordinator operates as an L3 [Strategic Command](@/glossary/strategic-command.md) authority within the Prismatic Platform, serving as the bridge between [OSINT](@/glossary/osint.md) intelligence quality [metrics](@/glossary/metrics.md) and the platform's broader quality management infrastructure. This agent monitors the accuracy, completeness, timeliness, and relevance of intelligence outputs produced by OSINT collection agents, feeding quality signals back into the evolutionary pipeline to drive continuous improvement. Without this feedback loop, OSINT agents would operate without awareness of whether their outputs meet consumer expectations.

Built on the [AIAD](@/glossary/aiad.md) standard, this agent propagates quality patterns across the OSINT agent ecosystem through the [mycelial network](@/glossary/mycelial-network.md). When a quality pattern is identified -- whether positive (a collection technique that consistently produces high-value intelligence) or negative (a source that exhibits systematic accuracy degradation) -- the coordinator disseminates this knowledge to all relevant agents through [SEADF](@/glossary/seadf.md) feedback channels. The [NO MERCY](@/glossary/no-mercy.md) doctrine applies to quality standards: OSINT agents that consistently produce below-threshold quality trigger mandatory remediation cycles.

## Operational Domain

The quality feedback domain spans all OSINT collection, analysis, and reporting operations. The coordinator monitors output quality across dimensions including data accuracy (verifiable against ground truth), completeness (information gaps identified), timeliness (age of intelligence relative to need), and relevance (signal-to-noise ratio in produced intelligence). Quality metrics are tracked per agent, per source, and per intelligence type to identify systemic patterns.

## Key Capabilities

- **Quality metric collection** -- Aggregates quality signals from intelligence consumers, validation pipelines, and automated accuracy checks to build comprehensive quality profiles for each OSINT agent and source
- **Pattern propagation** -- Disseminates identified quality patterns (both positive best practices and negative anti-patterns) across the OSINT agent ecosystem through [CASCADE](@/glossary/cascade.md) channels
- **Source reliability scoring** -- Maintains dynamic reliability scores for intelligence sources based on historical accuracy, consistency, and timeliness, informing source selection priorities
- **Remediation trigger** -- Initiates mandatory quality improvement cycles for OSINT agents whose output quality falls below defined thresholds, escalating persistent degradation
- **[Autonomous operation](@/capabilities/autonomous-self-healing.md)** with self-directed quality monitoring cycles and adaptive threshold management
- **[Telemetry integration](@/capabilities/telemetry-integration.md)** publishing quality metrics under OSINT-specific telemetry namespaces

## Authority Level

**L3** - Strategic Command - Multi-domain coordination with authority to trigger quality remediation across OSINT agents and adjust source reliability weights.

## Command Interface

| Command | Description | Authority |
|---------|-------------|-----------|
| `/osint-quality status` | Display current quality metrics across OSINT agent ecosystem | L3+ |
| `/osint-quality sources` | Show source reliability scores and trend indicators | L3+ |
| `/osint-quality remediate` | Trigger quality remediation cycle for underperforming agents | L3+ |

## Coordination

| Agent | Relationship |
|-------|-------------|
| [code-quality-commander](@/agents/code-quality-commander.md) | Aligns OSINT quality standards with platform-wide quality governance |
| [linkedin-intelligence-specialist](@/agents/linkedin-intelligence-specialist.md) | Monitors and scores LinkedIn intelligence output quality |
| [reddit-intelligence-specialist](@/agents/reddit-intelligence-specialist.md) | Monitors and scores Reddit intelligence output quality |
| [session-debrief-specialist](@/agents/session-debrief-specialist.md) | Quality observations are captured in session debrief artifacts |

## Enforcement

Quality standards are enforced under the [NO MERCY](@/glossary/no-mercy.md) doctrine. OSINT agents operating below quality thresholds receive mandatory remediation directives. Source reliability scores are evidence-based per [NO DOUBTS](@/glossary/no-doubts.md), and all quality assessments carry [NABLA Infinity](@/glossary/nabla-infinity.md) provenance chains with [time decay](@/glossary/time-decay.md) applied to historical quality metrics.
