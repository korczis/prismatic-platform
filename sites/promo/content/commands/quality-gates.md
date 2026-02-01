+++
title = "/quality-gates"
weight = 270
[extra]
category = "Quality"
description = "Enforce quality gate checkpoints with zero-warning compilation validation"
syntax = "/quality-gates [options]"
authority = "BLOCKING"
agent = "quality-gate-enforcer"
status = "Production"
usage = "high"
+++

## Overview

**/quality-gates** is a production command in the **Quality** category of the Prismatic Platform. Enforce quality gate checkpoints with zero-warning compilation validation

This command operates under the **BLOCKING** authority level and is executed by the `quality-gate-enforcer` agent. It is part of the platform's 216-command slash command registry, built on the AIAD (Autonomous Intelligence Agent Design) standard.

## Usage

```bash
/quality-gates [options]
```

## Authority & Access

| Property | Value |
|----------|-------|
| **Authority Level** | BLOCKING |
| **Executing Agent** | `quality-gate-enforcer` |
| **Status** | Production |
| **Usage Frequency** | High |
| **Category** | Quality |

## Integration

This command integrates with the following platform components:

| Component | Relationship |
|-----------|-------------|
| Prismatic Agents | Executed by `quality-gate-enforcer` agent |
| AIAD Registry | Command specification and discovery |
| Quality Gates | Direct quality gate enforcement |
| Telemetry | Command execution metrics and event tracking |

## Doctrine Compliance

All commands operate under the **NO MERCY, NO DOUBTS** doctrine:

- **NO MERCY**: Zero tolerance for incomplete execution or quality violations
- **NO DOUBTS**: Full investigation before action, evidence-based results

## Related Commands

- [/quality-enforce](@/commands/quality-enforce.md) - Mandatory progressive quality debt elimination with AIAD enforcement
- [/regression-check](@/commands/regression-check.md) - Execute 25 custom Credo regression checks preventing 700+ violations
- [/benchmark](@/commands/benchmark.md) - Comprehensive performance benchmarking with P95/P99 analysis
- [/code](@/commands/code.md) - Core coding implementation and feature development
- [/fix](@/commands/fix.md) - Bug fix implementation with mandatory regression tests
- [/refactor](@/commands/refactor.md) - Safe refactoring with zero-regression guarantee
