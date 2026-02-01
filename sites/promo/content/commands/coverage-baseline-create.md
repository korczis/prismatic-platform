+++
title = "/coverage-baseline-create"
weight = 2150
[extra]
category = "Quality"
description = "Create coverage baseline for regression tracking and enforcement"
syntax = "/coverage-baseline-create [options]"
authority = "L2+"
agent = "quality-unified-supreme"
status = "Production"
usage = "low"
+++

## Overview

**/coverage-baseline-create** is a production command in the **Quality** category of the Prismatic Platform. Create coverage baseline for regression tracking and enforcement

This command operates under the **L2+** authority level and is executed by the `quality-unified-supreme` agent. It is part of the platform's 216-command slash command registry, built on the AIAD (Autonomous Intelligence Agent Design) standard.

## Usage

```bash
/coverage-baseline-create [options]
```

## Authority & Access

| Property | Value |
|----------|-------|
| **Authority Level** | L2+ |
| **Executing Agent** | `quality-unified-supreme` |
| **Status** | Production |
| **Usage Frequency** | Low |
| **Category** | Quality |

## Integration

This command integrates with the following platform components:

| Component | Relationship |
|-----------|-------------|
| Prismatic Agents | Executed by `quality-unified-supreme` agent |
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
