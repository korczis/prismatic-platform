+++
title = "AIAD Compliance"
weight = 7
[extra]
icon = "shield"
color = "purple"
description = "Autonomous Intelligence Agent Design standard compliance and enforcement framework"
+++

## Overview

[AIAD](@/glossary/aiad.md) (Autonomous Intelligence Agent Design) Compliance ensures every agent in the Prismatic Platform ecosystem adheres to the standardized agent specification format. All 422 agents must pass AIAD validation before deployment.

## Standard Components

### Agent Specification

Every AIAD agent requires:

| Component | Requirement | Enforcement |
|-----------|-------------|-------------|
| `agent-spec` header | Version, name, authority level | MANDATORY |
| Doctrine enforcement | [NM/ND](@/glossary/nm-nd.md) compliance block | MANDATORY |
| Capability matrix | Defined capabilities with [metrics](@/glossary/metrics.md) | MANDATORY |
| Integration points | Connection to other agents | REQUIRED |
| [Quality gates](@/glossary/quality-gates.md) | Validation criteria | REQUIRED |

### Compliance Levels

| Level | Description | Requirements |
|-------|-------------|--------------|
| **Full** | Complete AIAD compliance | All components present and validated |
| **Partial** | Core components present | Spec header + doctrine + capabilities |
| **Non-Compliant** | Missing required components | BLOCKED from deployment |

## Enforcement

```yaml
enforcement:
  doctrine: "no-mercy-no-doubts"
  version: "2.0.0"
  compliance: mandatory
```

### Validation Pipeline

```
Agent Definition --> Schema Validation --> Doctrine Check --> Capability Verify --> Deploy
       |                  |                    |                   |
    .agent.md        YAML valid           NM/ND block        Metrics defined
```

## Integration

- [NO MERCY](@/capabilities/no-mercy.md) doctrine enforced on all agents
- [Trinity Gate](@/capabilities/trinity-gate.md) validation required
- [NABLA Axioms](@/capabilities/nabla-axioms.md) compliance for epistemic agents
