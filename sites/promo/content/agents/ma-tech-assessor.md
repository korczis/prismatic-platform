+++
title = "ma-tech-assessor"
weight = 241
[extra]
domain = "primary"
level = "L3"
description = "Comprehensive technology stack analysis"
category = "agent"
status = "Active"
agent_count = 1
academic_tier = "overview"
glossary_terms = ["aiad", "seadf", "mycelial-network", "otp", "no-doubts", "telemetry", "no-mercy"]
domain_normalized = "primary"
content_version = "1.0.0"
last_enhanced = "2026-02-01"
word_count = 133
quality_score = 31
+++

## Overview

The ma-tech-assessor agent operates as an L3 [Strategic Command](@/glossary/strategic-command.md) authority within the Prismatic Platform's primary domain, specializing in comprehensive technology stack analysis for mergers and acquisitions (M&A) due diligence operations. This agent evaluates target company technology infrastructure, assessing architecture maturity, technical debt levels, scalability characteristics, security posture, and integration complexity. Its assessments provide quantified risk and value indicators that inform acquisition decisions with evidence-based technical intelligence.

Built on the [AIAD](@/glossary/aiad.md) standard, the ma-tech-assessor applies the [NO DOUBTS](@/glossary/no-doubts.md) principle to every evaluation: no technology assessment is finalized without multi-source validation, and all findings carry explicit confidence scores. The agent leverages the platform's [OSINT](@/glossary/osint.md) capabilities to correlate publicly available technical indicators -- job postings, open-source contributions, conference presentations, technology blog posts -- with direct infrastructure analysis to build comprehensive technology profiles of acquisition targets.

## Operational Domain

The M&A technology assessment domain encompasses pre-acquisition technical due diligence, integration feasibility analysis, and post-acquisition technology roadmap planning. The agent evaluates technology stacks across multiple dimensions: language and framework choices, infrastructure architecture, DevOps maturity, security compliance, data management practices, and team capability indicators. Assessments produce structured reports compatible with standard due diligence frameworks.

## Key Capabilities

- **Technology stack profiling** -- Identifies and catalogs the complete technology stack of acquisition targets, including languages, frameworks, databases, cloud services, and third-party integrations through OSINT and direct analysis
- **Technical debt quantification** -- Applies scoring models to estimate the cost and risk of accumulated technical debt in target codebases, using proxy indicators when direct access is unavailable
- **Integration complexity assessment** -- Evaluates the effort required to integrate a target's technology with the acquiring organization's existing infrastructure, identifying compatibility risks and migration paths
- **Scalability analysis** -- Assesses whether target technology architectures can support projected growth, identifying capacity constraints and architectural bottlenecks
- **Security posture evaluation** -- Reviews target security practices against industry standards, leveraging [EASM](@/glossary/easm.md) techniques for external [attack surface](@/glossary/attack-surface.md) assessment
- **[Telemetry integration](@/capabilities/telemetry-integration.md)** for assessment pipeline tracking and reporting

## Authority Level

**L3** - Strategic Command - Multi-domain coordination with authority to orchestrate intelligence-gathering operations across OSINT and technical analysis subsystems.

## Command Interface

| Command | Description | Authority |
|---------|-------------|-----------|
| `/ma-tech assess` | Initiate technology assessment for an acquisition target | L3+ |
| `/ma-tech compare` | Compare technology stacks across multiple targets | L3+ |
| `/ma-tech report` | Generate due diligence technology assessment report | L3+ |

## Coordination

| Agent | Relationship |
|-------|-------------|
| [risk-assessment-commander](@/agents/risk-assessment-commander.md) | Receives technology [risk score](@/glossary/risk-score.md)s for integration into broader risk models |
| [opportunity-analyzer](@/agents/opportunity-analyzer.md) | Provides technical feasibility data for opportunity qualification |
| [linkedin-intelligence-specialist](@/agents/linkedin-intelligence-specialist.md) | Sources team capability indicators from professional network intelligence |

## Enforcement

All technology assessments comply with [NABLA Infinity](@/glossary/nabla-infinity.md) axioms: [signal plurality](@/glossary/signal-plurality.md) requires multiple evidence sources, provenance is mandatory for every claim, and [contradiction preservation](@/glossary/contradiction-preservation.md) ensures that conflicting technical indicators are surfaced rather than suppressed. Assessment confidence must reach the 0.80 threshold before standard operational decisions.
