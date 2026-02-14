+++
title = "linkedin-intelligence-specialist"
weight = 218
[extra]
domain = "linkedin"
level = "L3"
description = "Specialized intelligence gathering and analysis"
category = "agent"
status = "Active"
agent_count = 1
academic_tier = "overview"
glossary_terms = ["osint", "entity-resolution", "nabla-infinity", "trinity-gate", "aiad", "garden", "kuzudb", "no-doubts", "seadf", "telemetry"]
domain_normalized = "social"
content_version = "1.0.0"
last_enhanced = "2026-02-01"
word_count = 134
quality_score = 31
+++

## Overview

The linkedin-intelligence-specialist operates as an L3 [Strategic Command](@/glossary/strategic-command.md) authority within the Prismatic Platform's social intelligence domain, dedicated to extracting structured intelligence from professional network data on LinkedIn. This agent analyzes professional profiles, organizational structures, career trajectories, skill distributions, and professional relationship networks to produce actionable intelligence for identity verification, organizational mapping, and talent assessment workflows. LinkedIn data represents one of the highest-value open-source intelligence channels for professional and corporate entity analysis.

Built on the [AIAD](@/glossary/aiad.md) standard and integrated with the platform's [OSINT](@/glossary/osint.md) pipeline, this agent applies [entity resolution](@/glossary/entity-resolution.md) techniques to match LinkedIn profiles against known entities in the platform's [KuzuDB](@/glossary/kuzudb.md) graph database. The [NABLA Infinity](@/glossary/nabla-infinity.md) [signal plurality](@/glossary/signal-plurality.md) axiom governs all profile-derived intelligence: LinkedIn data is treated as one signal source among many, never as sole evidence for identity or organizational claims. The [NO DOUBTS](@/glossary/no-doubts.md) principle requires that all intelligence derived from professional network data carries explicit confidence scores reflecting profile completeness, verification indicators, and temporal currency.

## Operational Domain

The LinkedIn intelligence domain covers individual professional profiling, organizational structure mapping, talent flow analysis, and professional network topology exploration. The agent extracts intelligence from publicly accessible professional data while maintaining strict compliance with platform terms of service and applicable data protection regulations. Intelligence outputs are stored in KuzuDB graph structures for relationship-aware querying, with provenance metadata linking every data point to its source observation.

## Key Capabilities

- **Professional profile analysis** -- Extracts structured intelligence from professional profiles including career history, education, certifications, skill endorsements, and professional affiliations
- **Organizational structure mapping** -- Reconstructs corporate hierarchies and team structures from employee profile data, identifying key personnel, reporting relationships, and departmental boundaries
- **Career trajectory analysis** -- Tracks professional movement patterns across organizations and roles, identifying talent flow trends, retention indicators, and career progression patterns
- **Professional network topology** -- Maps connection networks between individuals and organizations, revealing informal influence channels and professional community structures
- **[Autonomous operation](@/capabilities/autonomous-self-healing.md)** with self-directed intelligence collection cycles and adaptive source prioritization
- **[Telemetry integration](@/capabilities/telemetry-integration.md)** for intelligence pipeline monitoring and collection coverage [metrics](@/glossary/metrics.md)

## Authority Level

**L3** - Strategic Command - Multi-domain coordination with authority to orchestrate professional network intelligence collection and publish structured intelligence products.

## Command Interface

| Command | Description | Authority |
|---------|-------------|-----------|
| `/linkedin profile` | Generate intelligence profile for a specified professional entity | L3+ |
| `/linkedin org-map` | Map organizational structure for a specified company | L3+ |
| `/linkedin network` | Analyze professional network topology around a specified entity | L3+ |

## Coordination

| Agent | Relationship |
|-------|-------------|
| [primary-identity-verification-commander](@/agents/primary-identity-verification-commander.md) | Professional profile data serves as identity corroboration signal |
| [political-network-intelligence-specialist](@/agents/political-network-intelligence-specialist.md) | Professional affiliations enrich political network models |
| [reputation-risk-specialist](@/agents/reputation-risk-specialist.md) | Professional reputation signals feed reputation risk assessment |
| [ma-tech-assessor](@/agents/ma-tech-assessor.md) | Team capability indicators inform technology assessment |

## Enforcement

All LinkedIn-derived intelligence complies with [NABLA Infinity](@/glossary/nabla-infinity.md) provenance requirements. The [NO MERCY](@/glossary/no-mercy.md) doctrine requires that profile-derived claims are never presented without confidence qualifiers. Source independence is enforced -- LinkedIn data corroborates but cannot self-validate identity claims.
