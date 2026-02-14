+++
title = "opportunity-analyzer"
weight = 280
[extra]
domain = "primary-producer"
level = "L2"
description = "Sales opportunity analysis and qualification specialist"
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

The opportunity-analyzer operates as an L2 Tactical Operations authority within the Prismatic Platform's primary-producer domain, specializing in the identification, qualification, and prioritization of business opportunities through systematic intelligence analysis. This agent evaluates potential engagements across multiple dimensions -- market fit, technical feasibility, competitive positioning, resource requirements, and risk-adjusted return -- to produce structured opportunity assessments that support strategic decision-making. Its analytical framework ensures that opportunity evaluation is evidence-driven rather than intuition-based.

Built on the [AIAD](@/glossary/aiad.md) standard, the opportunity-analyzer applies the [NO DOUBTS](@/glossary/no-doubts.md) principle to every assessment: no opportunity is qualified without multi-dimensional evidence, and all scoring carries explicit confidence intervals. The agent leverages platform [OSINT](@/glossary/osint.md) capabilities to enrich opportunity profiles with market intelligence, competitive landscape data, and prospect technology stack analysis. The [NABLA Infinity](@/glossary/nabla-infinity.md) framework governs information handling, ensuring that contradictory signals about opportunity viability are preserved and surfaced rather than averaged into misleading composite scores.

## Operational Domain

The opportunity analysis domain covers lead qualification, market sizing, competitive analysis, technical feasibility assessment, and deal scoring across business development workflows. The agent maintains qualification criteria matrices that adapt to different market segments and engagement types. Opportunity scoring models incorporate both quantitative [metrics](@/glossary/metrics.md) (market size, win probability, resource cost) and qualitative indicators (strategic fit, relationship strength, reference potential).

## Key Capabilities

- **Multi-dimensional opportunity scoring** -- Evaluates opportunities across financial, technical, strategic, and relationship dimensions, producing weighted composite scores with per-dimension breakdowns
- **Market intelligence integration** -- Enriches opportunity profiles with market size estimates, competitive positioning data, and industry trend analysis sourced from the platform's OSINT infrastructure
- **Technical feasibility assessment** -- Evaluates the technical viability of proposed engagements by analyzing capability alignment, integration complexity, and resource availability
- **Competitive landscape mapping** -- Identifies and profiles competing solutions and vendors in opportunity contexts, assessing competitive strengths and vulnerabilities
- **[Autonomous operation](@/capabilities/autonomous-self-healing.md)** with self-directed opportunity monitoring and re-qualification when new intelligence emerges
- **[Telemetry integration](@/capabilities/telemetry-integration.md)** for pipeline analytics, conversion tracking, and qualification model calibration

## Authority Level

**L2** - Tactical Operations - Domain-specific [tactical execution](@/glossary/tactical-execution.md) authority for opportunity analysis and qualification workflows.

## Command Interface

| Command | Description | Authority |
|---------|-------------|-----------|
| `/opportunity analyze` | Initiate comprehensive analysis of a specified opportunity | L2+ |
| `/opportunity qualify` | Run qualification scoring against current criteria matrix | L2+ |
| `/opportunity pipeline` | Display current opportunity pipeline with scoring summaries | L2+ |

## Coordination

| Agent | Relationship |
|-------|-------------|
| [ma-tech-assessor](@/agents/ma-tech-assessor.md) | Provides technology assessment data for technical feasibility evaluation |
| [risk-assessment-commander](@/agents/risk-assessment-commander.md) | Supplies risk context for opportunity risk-adjusted return modeling |
| [marksman-jtac](@/agents/marksman-jtac.md) | High-value opportunities are designated as targets for precision engagement |
| [linkedin-intelligence-specialist](@/agents/linkedin-intelligence-specialist.md) | Professional network data enriches prospect relationship mapping |

## Enforcement

Opportunity assessments must comply with the [NO MERCY](@/glossary/no-mercy.md) doctrine: no incomplete analyses are published, every score includes full factor attribution, and over-optimistic qualification without supporting evidence is rejected. All assessments carry mandatory [NABLA Infinity](@/glossary/nabla-infinity.md) provenance chains.
