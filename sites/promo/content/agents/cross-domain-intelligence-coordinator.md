+++
title = "cross-domain-intelligence-coordinator"
weight = 105
[extra]
domain = "advanced-intelligence-coordination"
level = "L3"
description = "Autonomous AIAD agent for advanced-intelligence-coordination operations"
category = "agent"
status = "Active"
agent_count = 1
academic_tier = "overview"
glossary_terms = ["osint", "entity-resolution", "nabla-infinity", "trinity-gate", "aiad", "kuzudb", "postgresql", "no-doubts", "telemetry", "ecto"]
domain_normalized = "intelligence"
content_version = "1.1.0"
last_enhanced = "2026-02-14"
word_count = 410
quality_score = 62
+++

## Overview

The Cross-Domain Intelligence Coordinator operates as an L3 [strategic command](@/glossary/strategic-command.md) agent within the Advanced Intelligence Coordination domain of the Prismatic Platform. This agent synthesizes intelligence signals from multiple operational domains -- [OSINT](@/glossary/osint.md), compliance, financial, legal, and technical -- into unified intelligence products that provide decision-makers with cross-correlated, evidence-grade assessments.

Intelligence gathered in isolation often misses critical connections. A financial anomaly might correlate with a legal filing, which in turn connects to an OSINT signal from public records. The Cross-Domain Intelligence Coordinator specializes in discovering these cross-domain correlations by maintaining a unified entity graph backed by [KuzuDB](@/glossary/kuzudb.md) and [PostgreSQL](@/glossary/postgresql.md). By applying the NABLA [Signal Plurality](@/glossary/signal-plurality.md) axiom, the coordinator ensures that intelligence assessments draw from multiple independent sources before reaching [confidence threshold](@/glossary/confidence-threshold.md)s.

## Operational Domain

The Advanced Intelligence Coordination domain sits above individual intelligence specializations, providing the synthesis layer that transforms domain-specific signals into actionable multi-dimensional intelligence. The coordinator manages [intelligence fusion](@/glossary/intelligence-fusion.md) pipelines, [entity resolution](@/glossary/entity-resolution.md) across data sources, and [confidence scoring](@/glossary/confidence-scoring.md) models that weight evidence by source independence and temporal freshness.

## Key Capabilities

- **Multi-source intelligence correlation** fusing signals from OSINT providers, Czech registries, financial databases, and legal repositories into unified entity profiles
- **Entity resolution** disambiguating and linking identities across heterogeneous data sources using graph-based matching algorithms backed by KuzuDB
- **Evidence-grade reporting** producing intelligence reports with explicit confidence scores, source provenance chains, and contradiction flags for every assessment
- **Cross-domain pattern detection** identifying intelligence patterns that emerge only when signals from multiple domains are combined and analyzed together
- **Temporal intelligence tracking** monitoring how intelligence signals evolve over time, detecting trend changes and anomalies through time-series analysis
- **NABLA-compliant assessment** ensuring every intelligence product meets epistemic framework requirements including signal plurality, [contradiction preservation](@/glossary/contradiction-preservation.md), and provenance traceability

## Authority Level

**L3** - Strategic Command - Multi-domain coordination and specialized operational command

## Coordination

| Agent | Relationship | Purpose |
|-------|-------------|---------|
| [email-intelligence-specialist](@/agents/email-intelligence-specialist.md) | Signal Source | Provides email-derived intelligence signals for cross-domain correlation |
| [czech-business-intelligence-specialist](@/agents/czech-business-intelligence-specialist.md) | [Registry](@/glossary/registry-otp.md) Source | Feeds Czech business registry data into the intelligence fusion pipeline |
| [intelligence-export-coordinator](@/agents/intelligence-export-coordinator.md) | Output [Channel](@/glossary/channel.md) | Manages export and distribution of synthesized intelligence products |

## Enforcement

All intelligence operations are governed by [NO MERCY, NO DOUBTS](@/glossary/no-mercy-no-doubts.md) doctrine. No intelligence assessment reaches consumers without meeting [Trinity Gate](@/glossary/trinity-gate.md) validation requirements: structural consistency of the evidence graph, logical consistency of inferences, and [formal verification](@/glossary/formal-verification.md) of critical claims. Single-source intelligence is flagged as preliminary and blocked from distribution as verified assessment. The NABLA Contradiction Preservation axiom prevents conflicting signals from being silently discarded.
