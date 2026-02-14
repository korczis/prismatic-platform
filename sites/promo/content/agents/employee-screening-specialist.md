+++
title = "employee-screening-specialist"
weight = 151
[extra]
domain = "compliance"
level = "L3"
description = "5 Core Lean4 theorems guaranteeing safe evolution"
category = "agent"
status = "Active"
agent_count = 1
academic_tier = "overview"
glossary_terms = ["nis2", "zkb", "no-mercy", "no-doubts", "trinity-gate", "aiad", "attack-surface", "telemetry", "ecto", "lean4"]
domain_normalized = "compliance"
content_version = "1.1.0"
last_enhanced = "2026-02-14"
word_count = 410
quality_score = 62
+++

## Overview

The Employee Screening Specialist operates as an L3 [strategic command](@/glossary/strategic-command.md) agent within the Compliance domain of the Prismatic Platform. This agent performs systematic background verification of personnel against Czech public registries, sanction lists, and regulatory databases to support Critical Entity Resilience (CER) compliance requirements. Employee screening is a mandatory obligation under both the EU [NIS2](@/glossary/nis2.md) Directive and Czech [ZKB](@/glossary/zkb.md) legislation for organizations operating critical infrastructure.

Screening operations require careful balance between thoroughness and privacy compliance. The Employee Screening Specialist queries Czech business registries, insolvency registers, and criminal record abstracts through authorized channels while maintaining strict [GDPR](@/glossary/gdpr.md) compliance throughout the process. Each screening result is produced with explicit confidence scores, source attribution, and temporal validity markers, ensuring that screening decisions are evidence-based and auditable.

## Operational Domain

The Compliance domain requires continuous verification of personnel trustworthiness for organizations subject to CER obligations. The Employee Screening Specialist handles individual screening requests, batch processing for organizational onboarding, and periodic re-screening campaigns to detect changes in personnel risk profiles over time. All screening operations produce structured results compatible with audit reporting requirements.

## Key Capabilities

- **Multi-[registry](@/glossary/registry-otp.md) screening** querying Czech business registries, insolvency databases, and sanction lists to build comprehensive personnel risk profiles
- **Risk scoring** computing configurable [risk score](@/glossary/risk-score.md)s based on screening findings, combining multiple risk factors with weighted scoring models
- **GDPR-compliant processing** ensuring all personal data processing adheres to data minimization, purpose limitation, and retention policies required by European privacy regulations
- **Batch screening operations** processing large sets of personnel records efficiently during organizational onboarding or periodic re-screening campaigns
- **Temporal validity tracking** recording when each screening was performed and flagging results that have exceeded their validity period for re-screening
- **Evidence-grade reporting** producing audit-ready screening reports with full provenance chains linking every finding to its source registry and query timestamp

## Authority Level

**L3** - Strategic Command - Multi-domain coordination and specialized operational command

## Coordination

| Agent | Relationship | Purpose |
|-------|-------------|---------|
| [cer-compliance-commander](@/agents/cer-compliance-commander.md) | Command Authority | Receives screening directives and reports results for CER compliance assessment |
| [supplier-vetting-specialist](@/agents/supplier-vetting-specialist.md) | Screening Partner | Coordinates screening methodology shared between employee and supplier verification |
| [czech-registry-person-investigator](@/agents/czech-registry-person-investigator.md) | Registry Access | Provides Czech registry query capabilities for person-level investigations |

## Enforcement

Employee screening operates under [NO MERCY, NO DOUBTS](@/glossary/no-mercy-no-doubts.md) doctrine. No screening report is issued without verified source data from at least two independent registries, per NABLA [Signal Plurality](@/glossary/signal-plurality.md). Screening results without explicit confidence scores and provenance chains are rejected as incomplete. GDPR violations in screening operations trigger immediate L3 escalation and process halt.
