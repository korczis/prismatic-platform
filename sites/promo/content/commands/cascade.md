+++
title = "/cascade"
weight = 310
[extra]
category = "Quality"
description = "Execute CASCADE pattern fix for systematic anti-pattern removal"
syntax = "/cascade [options]"
authority = "L3"
agent = "cascade-eliminator"
status = "Production"
usage = "medium"
+++

## Overview

**/cascade** is a production command in the **Quality** category of the Prismatic Platform. Execute CASCADE pattern fix for systematic anti-pattern removal

This command operates under the **L3** authority level and is executed by the `cascade-eliminator` agent. It is part of the platform's 216-command slash command registry, built on the AIAD (Autonomous Intelligence Agent Design) standard.

## Usage

```bash
/cascade [options]
```

## Authority & Access

| Property | Value |
|----------|-------|
| **Authority Level** | L3 |
| **Executing Agent** | `cascade-eliminator` |
| **Status** | Production |
| **Usage Frequency** | Medium |
| **Category** | Quality |

## Integration

This command integrates with the following platform components:

| Component | Relationship |
|-----------|-------------|
| Prismatic Agents | Executed by `cascade-eliminator` agent |
| AIAD Registry | Command specification and discovery |
| Quality Gates | Direct quality gate enforcement |
| Telemetry | Command execution metrics and event tracking |

## Doctrine Compliance

All commands operate under the **NO MERCY, NO DOUBTS** doctrine:

- **NO MERCY**: Zero tolerance for incomplete execution or quality violations
- **NO DOUBTS**: Full investigation before action, evidence-based results

## Related Commands

- [/quality-gates](@/commands/quality-gates.md) - Enforce quality gate checkpoints with zero-warning compilation validation
- [/quality-enforce](@/commands/quality-enforce.md) - Mandatory progressive quality debt elimination with AIAD enforcement
- [/regression-check](@/commands/regression-check.md) - Execute 25 custom Credo regression checks preventing 700+ violations
- [/code](@/commands/code.md) - Core coding implementation and feature development
- [/fix](@/commands/fix.md) - Bug fix implementation with mandatory regression tests
- [/refactor](@/commands/refactor.md) - Safe refactoring with zero-regression guarantee
