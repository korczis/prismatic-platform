+++
title = "primary-identity-verification-commander"
weight = 309
[extra]
domain = "primary"
level = "L3"
description = "Specialized intelligence gathering and analysis"
category = "agent"
status = "Active"
agent_count = 1
academic_tier = "overview"
glossary_terms = ["aiad", "seadf", "mycelial-network", "otp", "no-doubts", "telemetry", "osint", "no-mercy"]
domain_normalized = "primary"
content_version = "1.0.0"
last_enhanced = "2026-02-01"
word_count = 134
quality_score = 31
+++

## Overview

The primary-identity-verification-commander operates as an L3 [Strategic Command](@/glossary/strategic-command.md) authority within the Prismatic Platform's primary intelligence domain, serving as the central authority for entity id[entity resolution](@/glossary/entity-resolution.md) and verification operations. This agent orchestrates the process of confirming that a claimed identity corresponds to a real-world entity, cross-referencing multiple independent data sources to establish identity with quantified confidence. Identity verification is foundational to all downstream intelligence operations -- without confirmed identity, analysis built on assumed entity associations carries unacceptable epistemic risk.

Governed by the [AIAD](@/glossary/aiad.md) standard and the [NO DOUBTS](@/glossary/no-doubts.md) principle, this agent enforces strict multi-source identity corroboration. The [NABLA Infinity](@/glossary/nabla-infinity.md) [signal plurality](@/glossary/signal-plurality.md) axiom is applied at its most rigorous: identity claims require a minimum of three independent source verifications before reaching confirmed status. The agent maintains explicit confidence scores for every identity resolution, distinguishing between confirmed, probable, possible, and unverified identity states.

## Operational Domain

The identity verification domain covers individual, organizational, and institutional entity verification across jurisdictions. The agent accesses public registries, commercial databases, social platform profiles, and domain registration records through the platform's [OSINT](@/glossary/osint.md) infrastructure. Entity resolution handles challenges including name variations, transliteration differences, organizational restructuring, and deliberate identity obfuscation. All verification results are stored in [KuzuDB](@/glossary/kuzudb.md) graph structures for relationship-aware identity queries.

## Key Capabilities

- **Multi-source identity corroboration** -- Cross-references identity claims against public registries, commercial databases, social profiles, and domain records, requiring three or more independent confirmations for verified status
- **Entity resolution** -- Resolves ambiguous identity references by analyzing name variations, associated addresses, organizational affiliations, and temporal activity patterns to distinguish between distinct entities sharing similar identifiers
- **Confidence-scored verification** -- Produces identity verification results with explicit four-tier confidence classifications (confirmed, probable, possible, unverified) backed by traceable evidence chains
- **Identity change tracking** -- Monitors verified entities for identity-relevant changes including name changes, corporate restructuring, and merger events that affect established identity associations
- **[Autonomous operation](@/capabilities/autonomous-self-healing.md)** with self-directed verification workflows triggered by downstream intelligence requests
- **[Telemetry integration](@/capabilities/telemetry-integration.md)** for verification pipeline latency and confidence distribution monitoring

## Authority Level

**L3** - Strategic Command - Multi-domain coordination with authority to block downstream intelligence operations that depend on unverified identity assumptions.

## Command Interface

| Command | Description | Authority |
|---------|-------------|-----------|
| `/identity verify` | Initiate identity verification for a specified entity | L3+ |
| `/identity status` | Check verification status and confidence for a known entity | L3+ |
| `/identity resolve` | Attempt entity resolution for ambiguous identity references | L3+ |

## Coordination

| Agent | Relationship |
|-------|-------------|
| [linkedin-intelligence-specialist](@/agents/linkedin-intelligence-specialist.md) | Provides professional identity signals for corroboration |
| [political-network-intelligence-specialist](@/agents/political-network-intelligence-specialist.md) | Consumes verified entity identities for network construction |
| [risk-assessment-commander](@/agents/risk-assessment-commander.md) | Verified identities required before risk assessment initiation |

## Enforcement

Identity verification follows the strictest [NO MERCY](@/glossary/no-mercy.md) enforcement. No downstream agent may consume identity data that has not reached at least "probable" confidence through multi-source corroboration. The agent enforces [Trinity Gate](@/glossary/trinity-gate.md) validation on all identity claims, and the [time decay](@/glossary/time-decay.md) axiom ensures that verification currency is maintained through periodic re-verification cycles.
