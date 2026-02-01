+++
title = "/debug-types"
weight = 2140
[extra]
category = "Development"
description = "Troubleshoot Dialyzer type inference issues and detect conflicting typespecs"
syntax = "/debug-types [options]"
authority = "L2+"
agent = "type-inference-debugger"
status = "Production"
usage = "medium"
+++

## Overview

**/debug-types** is a production command in the **Development** category of the Prismatic Platform. Troubleshoot Dialyzer type inference issues and detect conflicting typespecs

This command operates under the **L2+** authority level and is executed by the `type-inference-debugger` agent. It is part of the platform's 216-command slash command registry, built on the AIAD (Autonomous Intelligence Agent Design) standard.

## Usage

```bash
/debug-types [options]
```

## Authority & Access

| Property | Value |
|----------|-------|
| **Authority Level** | L2+ |
| **Executing Agent** | `type-inference-debugger` |
| **Status** | Production |
| **Usage Frequency** | Medium |
| **Category** | Development |

## Integration

This command integrates with the following platform components:

| Component | Relationship |
|-----------|-------------|
| Prismatic Agents | Executed by `type-inference-debugger` agent |
| AIAD Registry | Command specification and discovery |
| Quality Gates | Pre/post execution quality validation |
| Telemetry | Command execution metrics and event tracking |

## Doctrine Compliance

All commands operate under the **NO MERCY, NO DOUBTS** doctrine:

- **NO MERCY**: Zero tolerance for incomplete execution or quality violations
- **NO DOUBTS**: Full investigation before action, evidence-based results

## Related Commands

- [/code](@/commands/code.md) - Core coding implementation and feature development
- [/fix](@/commands/fix.md) - Bug fix implementation with mandatory regression tests
- [/test](@/commands/test.md) - Comprehensive test generation and verification
- [/quality-gates](@/commands/quality-gates.md) - Enforce quality gate checkpoints with zero-warning compilation validation
- [/quality-enforce](@/commands/quality-enforce.md) - Mandatory progressive quality debt elimination with AIAD enforcement
- [/regression-check](@/commands/regression-check.md) - Execute 25 custom Credo regression checks preventing 700+ violations
