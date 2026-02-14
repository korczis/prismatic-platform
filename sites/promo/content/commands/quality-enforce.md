+++
title = "/quality-enforce"
weight = 280
[extra]
category = "Quality"
description = "Mandatory progressive quality debt elimination with AIAD enforcement"
syntax = "/quality-enforce [options]"
authority = "P0 ABSOLUTE"
agent = "quality-enforcement-commander"
status = "Production"
usage = "high"
+++

## Overview

**/quality-enforce** is a production command in the **Quality** category of the Prismatic Platform. Mandatory progressive [quality debt](@/glossary/quality-debt.md) elimination with [AIAD](@/glossary/aiad.md) enforcement

This command operates under the **P0 ABSOLUTE** authority level and is executed by the `quality-enforcement-commander` agent. It is part of the platform's 216-command slash command [registry](@/glossary/registry-otp.md), built on the AIAD (Autonomous Intelligence Agent Design) standard.

## Usage

```bash
/quality-enforce [options]
```

## Authority & Access

| Property | Value |
|----------|-------|
| **Authority Level** | P0 ABSOLUTE |
| **Executing Agent** | `quality-enforcement-commander` |
| **Status** | Production |
| **Usage Frequency** | High |
| **Category** | Quality |

## Integration

This command integrates with the following platform components:

| Component | Relationship |
|-----------|-------------|
| [Prismatic Agents](@/glossary/prismatic-agents.md) | Executed by `quality-enforcement-commander` agent |
| AIAD Registry | Command specification and discovery |
| [Quality Gates](@/glossary/quality-gates.md) | Direct quality gate enforcement |
| [Telemetry](@/glossary/telemetry.md) | Command execution [metrics](@/glossary/metrics.md) and event tracking |

## Doctrine Compliance

All commands operate under the **[NO MERCY, NO DOUBTS](@/glossary/no-mercy-no-doubts.md)** doctrine:

- **NO MERCY**: Zero tolerance for incomplete execution or quality violations
- **NO DOUBTS**: Full investigation before action, evidence-based results

## Related Commands

- [/quality-gates](@/commands/quality-gates.md) - Enforce quality gate checkpoints with zero-warning compilation validation
- [/regression-check](@/commands/regression-check.md) - Execute 25 custom [Credo](@/glossary/credo.md) regression checks preventing 700+ violations
- [/benchmark](@/commands/benchmark.md) - Comprehensive performance benchmarking with P95/P99 analysis
- [/code](@/commands/code.md) - Core coding implementation and feature development
- [/fix](@/commands/fix.md) - Bug fix implementation with mandatory [regression tests](@/capabilities/regression-tests.md)
- [/refactor](@/commands/refactor.md) - Safe refactoring with zero-regression guarantee
