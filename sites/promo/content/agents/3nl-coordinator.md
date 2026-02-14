+++
title = "3nl-coordinator"
weight = 10
[extra]
domain = "general"
level = "L3"
description = "Strategic intelligence hub for the Three-Layer Neural-Logical-Linguistic reasoning framework"
category = "agent"
status = "Active"
agent_count = 1
academic_tier = "overview"
glossary_terms = ["aiad", "no-mercy", "no-doubts", "otp", "telemetry", "3nl"]
domain_normalized = "general"
content_version = "1.1.0"
last_enhanced = "2026-02-14"
word_count = 400
quality_score = 62
+++

## Overview

The [3NL](@/glossary/three-nl.md) Coordinator operates as an L3 [strategic command](@/glossary/strategic-command.md) agent serving as the central intelligence hub for the Three-Layer Neural-Logical-Linguistic (3NL) reasoning framework within the Prismatic Platform. This agent orchestrates the interplay between three distinct reasoning layers: L1 Logic (symbolic reasoning and formal proof), L2 Neural (pattern recognition and probabilistic [inference](@/glossary/inference.md)), and L3 Linguistic (natural language understanding and semantic analysis). The coordinator ensures that outputs from each layer are properly synthesized into coherent intelligence products.

The 3NL framework represents the Prismatic Platform's approach to multi-paradigm reasoning. Rather than relying on a single inference method, the coordinator routes queries to the appropriate layer based on the problem characteristics, combines results when multiple perspectives are valuable, and resolves contradictions between layers using the [NABLA Infinity](@/glossary/nabla-infinity.md) epistemic framework. This multi-layer approach provides robustness against the weaknesses of any single reasoning method and enables the platform to handle problems ranging from [formal verification](@/glossary/formal-verification.md) to natural language intelligence analysis.

## Operational Domain

The 3NL Coordinator operates across all platform domains, providing reasoning infrastructure that other agents consume. It manages the routing of inference requests to appropriate layers, the aggregation of multi-layer results, and the resolution of inter-layer contradictions. The coordinator also maintains performance [metrics](@/glossary/metrics.md) for each reasoning layer, enabling adaptive routing that favors layers demonstrating higher accuracy for specific problem types.

## Key Capabilities

- **Multi-layer reasoning orchestration** routing inference requests to the appropriate combination of logic, neural, and linguistic layers based on problem characteristics and confidence requirements
- **Cross-layer result synthesis** combining outputs from multiple reasoning layers into unified conclusions with confidence scores that reflect the agreement or disagreement between layers
- **Contradiction resolution** applying NABLA Infinity axioms to handle cases where reasoning layers produce conflicting conclusions, preserving both signals rather than arbitrarily discarding one
- **Adaptive layer routing** using historical performance data to optimize which reasoning layers are engaged for specific problem types, improving response quality and reducing computational overhead
- **Reasoning provenance tracking** maintaining complete [audit trail](@/glossary/audit-trail.md)s of which layers contributed to each conclusion, enabling transparency and debugging of reasoning chains

## Authority Level

**L3** - Strategic Command - Multi-domain coordination and specialized operational command

## Coordination

| Agent | Relationship | Purpose |
|-------|-------------|---------|
| [3nl-l1-logic](@/agents/3nl-l1-logic.md) | L1 Layer Provider | Provides symbolic reasoning and formal proof capabilities |
| [3nl-l3-linguistic](@/agents/3nl-l3-linguistic.md) | L3 Layer Provider | Provides natural language understanding and semantic analysis |
| [bayesian-analyst](@/agents/bayesian-analyst.md) | Probabilistic Partner | Supplies Bayesian inference for uncertainty quantification in reasoning |

## Enforcement

All 3NL reasoning operations are governed by the [NO MERCY, NO DOUBTS](@/glossary/no-mercy-no-doubts.md) doctrine. No reasoning output is accepted without provenance tracking identifying which layers contributed. Contradictions between layers are preserved and documented per the NABLA [Contradiction Preservation](@/glossary/contradiction-preservation.md) axiom. Single-layer conclusions on critical decisions require explicit justification for why additional layers were not consulted. Reasoning chains without traceable provenance are rejected as L2 violations.
