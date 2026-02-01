+++
title = "/leon"
weight = 1950
[extra]
category = "Maintenance"
description = "Scout, hit, clean, protect and status operations for codebase maintenance"
syntax = "/leon [options]"
authority = "L2+"
agent = "leon-cleaner"
status = "Production"
usage = "medium"
+++

## Overview

**/leon** is a production command in the **Maintenance** category of the Prismatic Platform. Scout, hit, clean, protect and status operations for codebase maintenance

This command operates under the **L2+** authority level and is executed by the `leon-cleaner` agent. It is part of the platform's 216-command slash command registry, built on the AIAD (Autonomous Intelligence Agent Design) standard.

## Usage

```bash
/leon [options]
```

## Authority & Access

| Property | Value |
|----------|-------|
| **Authority Level** | L2+ |
| **Executing Agent** | `leon-cleaner` |
| **Status** | Production |
| **Usage Frequency** | Medium |
| **Category** | Maintenance |

## Integration

This command integrates with the following platform components:

| Component | Relationship |
|-----------|-------------|
| Prismatic Agents | Executed by `leon-cleaner` agent |
| AIAD Registry | Command specification and discovery |
| Quality Gates | Pre/post execution quality validation |
| Telemetry | Command execution metrics and event tracking |

## Doctrine Compliance

All commands operate under the **NO MERCY, NO DOUBTS** doctrine:

- **NO MERCY**: Zero tolerance for incomplete execution or quality violations
- **NO DOUBTS**: Full investigation before action, evidence-based results

## Related Commands

- [/quality-gates](@/commands/quality-gates.md) - Enforce quality gate checkpoints with zero-warning compilation validation
- [/quality-enforce](@/commands/quality-enforce.md) - Mandatory progressive quality debt elimination with AIAD enforcement
- [/regression-check](@/commands/regression-check.md) - Execute 25 custom Credo regression checks preventing 700+ violations
