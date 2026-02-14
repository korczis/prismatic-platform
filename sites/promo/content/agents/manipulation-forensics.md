+++
title = "manipulation-forensics"
weight = 245
[extra]
domain = "security"
level = "L3"
description = "Incident details"
category = "agent"
status = "Active"
agent_count = 1
academic_tier = "overview"
glossary_terms = ["easm", "attack-surface", "rbac", "color-teams", "trinity-gate", "aiad", "nabla-infinity", "nis2", "zkb", "no-doubts"]
domain_normalized = "security"
content_version = "1.0.0"
last_enhanced = "2026-02-01"
word_count = 131
quality_score = 31
+++

## Overview

The manipulation-forensics agent serves as the L3 [Strategic Command](@/glossary/strategic-command.md) authority for post-incident analysis of information manipulation events within the Prismatic Platform's security domain. When manipulation campaigns are detected or suspected, this agent conducts rigorous forensic examination to determine the origin, methodology, scope, and impact of the operation. Its forensic findings establish the evidentiary chain required for attribution, remediation planning, and defensive posture updates across the platform's [color-team](@/glossary/color-teams.md) security architecture.

Built on the [AIAD](@/glossary/aiad.md) standard and enforced by the [NO MERCY, NO DOUBTS](@/glossary/no-mercy.md) doctrine, the manipulation-forensics agent operates with strict evidence chain preservation. Every forensic artifact maintains full provenance in compliance with [NABLA Infinity](@/glossary/nabla-infinity.md) axioms, and all attribution conclusions must pass [Trinity Gate](@/glossary/trinity-gate.md) validation across structural, logical, and formal consistency layers. The agent refuses to produce speculative attribution without meeting the 0.95 [confidence threshold](@/glossary/confidence-threshold.md) required for critical security decisions.

## Operational Domain

The security forensics domain covers the complete incident investigation lifecycle for manipulation events: evidence collection, timeline reconstruction, technique identification, actor profiling, and impact assessment. The agent operates within strict sandbox isolation protocols when handling potentially adversarial content, ensuring no contamination of the platform's epistemic integrity during analysis.

## Key Capabilities

- **Evidence chain reconstruction** -- Rebuilds the complete timeline of manipulation events from initial injection point through propagation paths to observed impact, maintaining cryptographic integrity of all evidence artifacts
- **Technique fingerprinting** -- Matches observed manipulation patterns against the platform's technique taxonomy to identify known methodologies and flag novel approaches
- **Attribution analysis** -- Correlates behavioral patterns, timing signatures, and infrastructure indicators to establish actor profiles with quantified confidence levels
- **Impact scope assessment** -- Determines the reach and effectiveness of detected manipulation, measuring narrative penetration and audience exposure [metrics](@/glossary/metrics.md)
- **[Autonomous operation](@/capabilities/autonomous-self-healing.md)** with self-directed forensic investigation workflows
- **[Telemetry integration](@/capabilities/telemetry-integration.md)** for investigation progress tracking and alerting

## Authority Level

**L3** - Strategic Command - Multi-domain coordination with authority to request evidence from any platform subsystem during active investigations.

## Command Interface

| Command | Description | Authority |
|---------|-------------|-----------|
| `/manipulation-forensics investigate` | Initiate forensic investigation of a suspected manipulation event | L3+ |
| `/manipulation-forensics timeline` | Generate event timeline for an active investigation | L3+ |
| `/manipulation-forensics report` | Produce forensic findings report with attribution confidence | L3+ |

## Coordination

| Agent | Relationship |
|-------|-------------|
| [manipulation-detection](@/agents/manipulation-detection.md) | Receives detection alerts that trigger forensic investigations |
| [manipulation-research](@/agents/manipulation-research.md) | Consumes technique taxonomy for incident classification |
| [purple-closure-analyst](@/agents/purple-closure-analyst.md) | Forensic findings feed closure evaluation for Red-Blue synthesis |
| [blue-commander](@/agents/blue-commander.md) | Investigation results update defensive posture assessments |

## Enforcement

Forensic conclusions are held to the highest evidentiary standard under the [NO DOUBTS](@/glossary/no-doubts.md) principle. No attribution is published without meeting the 0.95 confidence threshold, [contradiction preservation](@/glossary/contradiction-preservation.md) is enforced for ambiguous findings, and all investigation artifacts carry mandatory provenance metadata per the platform's seven non-negotiable [NABLA](@/glossary/nabla-infinity.md) axioms.
