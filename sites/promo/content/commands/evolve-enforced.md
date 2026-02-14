+++
title = "/evolve-enforced"
weight = 510
[extra]
category = "Evolution"
description = "Evolution with mandatory QDP reduction ensuring quality debt decreases"
syntax = "/evolve-enforced [options]"
authority = "P0 ABSOLUTE"
agent = "evolution-orchestrator"
status = "Production"
usage = "medium"
+++

## Overview

**/evolve-enforced** is a production command in the **Evolution** category of the Prismatic Platform. Evolution with mandatory [QDP](@/glossary/qdp.md) reduction ensuring [quality debt](@/glossary/quality-debt.md) decreases

This command operates under the **P0 ABSOLUTE** authority level and is executed by the `evolution-orchestrator` agent. It is part of the platform's 216-command slash command [registry](@/glossary/registry-otp.md), built on the [AIAD](@/glossary/aiad.md) (Autonomous Intelligence Agent Design) standard.

## Usage

```bash
/evolve-enforced [options]
```

## Authority & Access

| Property | Value |
|----------|-------|
| **Authority Level** | P0 ABSOLUTE |
| **Executing Agent** | `evolution-orchestrator` |
| **Status** | Production |
| **Usage Frequency** | Medium |
| **Category** | Evolution |

## Integration

This command integrates with the following platform components:

| Component | Relationship |
|-----------|-------------|
| [Prismatic Agents](@/glossary/prismatic-agents.md) | Executed by `evolution-orchestrator` agent |
| AIAD Registry | Command specification and discovery |
| [Quality Gates](@/glossary/quality-gates.md) | Direct quality gate enforcement |
| [Telemetry](@/glossary/telemetry.md) | Command execution [metrics](@/glossary/metrics.md) and event tracking |

## Doctrine Compliance

All commands operate under the **[NO MERCY, NO DOUBTS](@/glossary/no-mercy-no-doubts.md)** doctrine:

- **NO MERCY**: Zero tolerance for incomplete execution or quality violations
- **NO DOUBTS**: Full investigation before action, evidence-based results

## Related Commands

- [/evolve](@/commands/evolve.md) - Living AIAD ecosystem evolution with 5-phase cycle and GitLab [observability](@/glossary/observability.md)
- [/mycelialize](@/commands/mycelialize.md) - Biological-inspired pattern propagation at 500K patterns/sec with emergence detection
- [/mycelialize-formal](@/commands/mycelialize-formal.md) - [Lean4](@/glossary/lean4.md) + Prolog [formal verification](@/glossary/formal-verification.md) for mathematically proven pattern propagation
- [/quality-gates](@/commands/quality-gates.md) - Enforce quality gate checkpoints with zero-warning compilation validation
- [/quality-enforce](@/commands/quality-enforce.md) - Mandatory progressive quality debt elimination with AIAD enforcement
- [/regression-check](@/commands/regression-check.md) - Execute 25 custom [Credo](@/glossary/credo.md) regression checks preventing 700+ violations
