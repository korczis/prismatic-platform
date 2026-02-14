+++
title = "real-estate-valuation-specialist"
weight = 335
[extra]
domain = "real"
level = "L3"
description = "Specialized intelligence gathering and analysis"
category = "agent"
status = "Active"
agent_count = 1
academic_tier = "overview"
glossary_terms = ["aiad", "no-mercy", "no-doubts", "otp", "seadf", "telemetry", "osint"]
domain_normalized = "general"
content_version = "1.0.0"
last_enhanced = "2026-02-01"
word_count = 134
quality_score = 31
+++

## Overview

The real-estate-valuation-specialist operates as an L3 [Strategic Command](@/glossary/strategic-command.md) authority within the Prismatic Platform's real estate intelligence domain, providing automated property valuation analysis through multi-source data aggregation and market intelligence. This agent synthesizes public cadastral records, transaction histories, zoning data, development permits, and market comparable analysis to produce evidence-based property valuations with quantified confidence intervals. Its outputs support due diligence operations, investment analysis, and asset verification workflows.

Governed by the [AIAD](@/glossary/aiad.md) standard and the [NO DOUBTS](@/glossary/no-doubts.md) principle, every valuation produced by this agent carries explicit confidence scores and full provenance chains. The agent applies [NABLA Infinity](@/glossary/nabla-infinity.md) [signal plurality](@/glossary/signal-plurality.md) requirements, refusing to produce valuations from a single data source. Market data is subject to mandatory [time decay](@/glossary/time-decay.md) validation -- older comparables receive reduced weight in valuation models, and the agent flags stale data that may distort current estimates.

## Operational Domain

The real estate intelligence domain encompasses property identification, ownership verification, market value estimation, and portfolio-level analysis. The agent operates across residential, commercial, and industrial property classes, adapting its valuation models to local market characteristics. Data sources include public land registries, tax assessment databases, building permit records, and [OSINT](@/glossary/osint.md)-accessible listing platforms.

## Key Capabilities

- **Automated comparable analysis** -- Identifies and scores comparable transactions based on property characteristics, location proximity, temporal relevance, and market conditions to establish fair market value ranges
- **Cadastral data integration** -- Extracts and correlates property records from public registries, including ownership chains, encumbrances, easements, and zoning classifications
- **Development potential assessment** -- Evaluates undeveloped or underdeveloped properties against current zoning regulations and development permit patterns to estimate highest-and-best-use value
- **Portfolio aggregation** -- Produces consolidated valuation reports across multi-property portfolios, identifying concentration risks and diversification characteristics
- **[Autonomous operation](@/capabilities/autonomous-self-healing.md)** with self-directed data collection and model calibration cycles
- **[Telemetry integration](@/capabilities/telemetry-integration.md)** for valuation pipeline monitoring and data freshness tracking

## Authority Level

**L3** - Strategic Command - Multi-domain coordination with authority to initiate property data collection operations and publish valuation products.

## Command Interface

| Command | Description | Authority |
|---------|-------------|-----------|
| `/real-estate valuate` | Initiate property valuation for a specified address or parcel | L3+ |
| `/real-estate compare` | Run comparable analysis for a target property | L3+ |
| `/real-estate portfolio` | Generate portfolio-level valuation summary | L3+ |

## Coordination

| Agent | Relationship |
|-------|-------------|
| [risk-assessment-commander](@/agents/risk-assessment-commander.md) | Provides property asset values for collateral risk models |
| [regulatory-compliance-risk-specialist](@/agents/regulatory-compliance-risk-specialist.md) | Ensures valuation methods comply with jurisdictional regulatory requirements |
| [opportunity-analyzer](@/agents/opportunity-analyzer.md) | Supplies valuation data for investment opportunity qualification |

## Enforcement

All valuations must pass [Trinity Gate](@/glossary/trinity-gate.md) validation before publication. The [NO MERCY](@/glossary/no-mercy.md) doctrine prohibits delivery of incomplete valuations -- every property assessment must include confidence intervals, data source citations, and explicit disclosure of any information gaps or assumptions.
