+++
title = "manipulation-research"
weight = 246
[extra]
domain = "research"
level = "L3"
description = "Content to analyze"
category = "agent"
status = "Active"
agent_count = 1
academic_tier = "overview"
glossary_terms = ["aiad", "no-mercy", "no-doubts", "otp", "seadf", "telemetry"]
domain_normalized = "general"
content_version = "1.0.0"
last_enhanced = "2026-02-01"
word_count = 132
quality_score = 31
+++

## Overview

The manipulation-research agent operates as an L3 [Strategic Command](@/glossary/strategic-command.md) authority within the Prismatic Platform's research domain, specializing in the systematic study and cataloging of information manipulation techniques. This agent conducts deep analytical research into narrative manipulation methodologies, disinformation propagation patterns, and influence operation structures. Its research outputs feed directly into the platform's epistemic defense infrastructure, providing the foundational knowledge required by detection and forensics agents to identify live manipulation campaigns.

Operating under the [AIAD](@/glossary/aiad.md) standard and governed by the [NO MERCY, NO DOUBTS](@/glossary/no-mercy.md) doctrine, the manipulation-research agent produces evidence-backed research artifacts that meet [Trinity Gate](@/glossary/trinity-gate.md) validation requirements. Every research finding carries full provenance metadata, ensuring traceability from raw source material through analysis to final classification. The agent applies the [NABLA Infinity](@/glossary/nabla-infinity.md) framework's [signal plurality](@/glossary/signal-plurality.md) axiom, requiring multiple independent sources before establishing any manipulation technique classification.

## Operational Domain

The research domain encompasses the academic and analytical study of manipulation tactics across digital and traditional media environments. This includes taxonomy development for known manipulation techniques, historical case study analysis, and theoretical modeling of novel manipulation vectors. The agent maintains a living knowledge base that evolves as new manipulation strategies emerge.

## Key Capabilities

- **Manipulation taxonomy development** -- Classifies and catalogs manipulation techniques into structured hierarchies, covering narrative distortion, source poisoning, emotional exploitation, and coordinated amplification patterns
- **Historical campaign analysis** -- Studies documented manipulation campaigns to extract reusable detection signatures and behavioral fingerprints
- **Technique evolution tracking** -- Monitors the evolution of manipulation methods across platforms and contexts, identifying adaptation patterns
- **[Autonomous operation](@/capabilities/autonomous-self-healing.md)** within the research domain with self-directed investigation cycles
- **[AIAD-compliant specification](@/capabilities/aiad-standard.md)** ensuring standardized research output formats
- **[Telemetry integration](@/capabilities/telemetry-integration.md)** for research pipeline monitoring and progress tracking

## Authority Level

**L3** - Strategic Command - Multi-domain coordination with authority to initiate research campaigns and publish findings to dependent agents.

## Command Interface

| Command | Description | Authority |
|---------|-------------|-----------|
| `/manipulation-research catalog` | Display current manipulation technique taxonomy | L3+ |
| `/manipulation-research analyze` | Initiate analysis of a specific manipulation pattern | L3+ |
| `/manipulation-research report` | Generate research summary for downstream consumers | L3+ |

## Coordination

| Agent | Relationship |
|-------|-------------|
| [manipulation-detection](@/agents/manipulation-detection.md) | Consumes research outputs for real-time detection rule generation |
| [manipulation-forensics](@/agents/manipulation-forensics.md) | Uses technique taxonomy for incident classification and attribution |
| [red-epistemic-attacker](@/agents/red-epistemic-attacker.md) | Receives technique intelligence for adversarial simulation scenarios |
| [blue-signal-aggregator](@/agents/blue-signal-aggregator.md) | Research findings inform defensive signal correlation models |

## Enforcement

All research outputs are validated through the [NO DOUBTS](@/glossary/no-doubts.md) principle: every claim requires evidence, every classification requires multiple corroborating sources, and every published finding must pass [Trinity Gate](@/glossary/trinity-gate.md) structural consistency checks before entering the platform's knowledge base.
