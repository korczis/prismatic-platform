+++
title = "Intelligence Synthesis"
weight = 9
[extra]
icon = "shield"
color = "blue"
description = "Multi-source intelligence aggregation and synthesis across OSINT, security, and business domains"
+++

## Overview

Intelligence Synthesis is the platform capability for aggregating, correlating, and synthesizing intelligence from multiple sources across OSINT, security, and business domains. It transforms raw data into actionable intelligence through the NABLA epistemic framework.

## Synthesis Pipeline

### Data Flow

```
Sources --> Collection --> Normalization --> Correlation --> Synthesis --> Reports
  |            |              |                |              |
 121+       Adapters       Schema          Pattern       Confidence
 OSINT      Extract       Mapping         Matching       Scoring
```

### Source Categories

| Category | Sources | Coverage |
|----------|---------|----------|
| **Czech Registries** | 15+ | Business, legal, financial |
| **EU Databases** | 10+ | Sanctions, compliance, corporate |
| **Global OSINT** | 50+ | Technical, social, financial |
| **Security Intel** | 30+ | Threat, vulnerability, exposure |
| **Financial** | 16+ | AML, crypto, sanctions |

## Confidence Framework

Intelligence synthesis follows NABLA axioms:

| Axiom | Application |
|-------|-------------|
| Signal Plurality | Minimum 2 independent sources per finding |
| Contradiction Evidence | Conflicting signals preserved and flagged |
| Provenance Mandatory | Every finding traceable to source |
| Time Decay | Recency weighting on all intelligence |

## Integration

- Powered by 62+ [OSINT agents](@/agents/_index.md)
- Validated through [Trinity Gate](@/capabilities/trinity-gate.md)
- Governed by [NABLA Axioms](@/capabilities/nabla-axioms.md)
- Enforces [NO DOUBTS](@/capabilities/no-doubts.md) evidence standards
