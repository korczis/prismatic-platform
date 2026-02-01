+++
title = "/regression-check"
weight = 290
[extra]
category = "Quality"
description = "Execute 25 custom Credo regression checks preventing 700+ violations"
syntax = "/regression-check [options]"
authority = "REGRESSION PREVENTION"
agent = "regression-guard"
status = "Production"
usage = "high"
+++

## Overview

**/regression-check** is a production command in the **Quality** category of the Prismatic Platform. Execute 25 custom Credo regression checks preventing 700+ violations

This command operates under the **REGRESSION PREVENTION** authority level and is executed by the `regression-guard` agent. It is part of the platform's 216-command slash command registry, built on the AIAD (Autonomous Intelligence Agent Design) standard.

## Usage

```bash
/regression-check [options]
```

## Authority & Access

| Property | Value |
|----------|-------|
| **Authority Level** | REGRESSION PREVENTION |
| **Executing Agent** | `regression-guard` |
| **Status** | Production |
| **Usage Frequency** | High |
| **Category** | Quality |

## Integration

This command integrates with the following platform components:

| Component | Relationship |
|-----------|-------------|
| Prismatic Agents | Executed by `regression-guard` agent |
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
- [/benchmark](@/commands/benchmark.md) - Comprehensive performance benchmarking with P95/P99 analysis
- [/code](@/commands/code.md) - Core coding implementation and feature development
- [/fix](@/commands/fix.md) - Bug fix implementation with mandatory regression tests
- [/refactor](@/commands/refactor.md) - Safe refactoring with zero-regression guarantee
