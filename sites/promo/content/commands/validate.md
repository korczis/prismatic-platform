+++
title = "/validate"
weight = 140
[extra]
category = "Development"
description = "Input validation and data integrity enforcement"
syntax = "/validate [options]"
authority = "L2+"
agent = "validation-specialist"
status = "Production"
usage = "medium"
+++

## Overview

**/validate** is a production command in the **Development** category of the Prismatic Platform. Input validation and data integrity enforcement

This command operates under the **L2+** authority level and is executed by the `validation-specialist` agent. It is part of the platform's 216-command slash command registry, built on the AIAD (Autonomous Intelligence Agent Design) standard.

## Usage

```bash
/validate [options]
```

## Authority & Access

| Property | Value |
|----------|-------|
| **Authority Level** | L2+ |
| **Executing Agent** | `validation-specialist` |
| **Status** | Production |
| **Usage Frequency** | Medium |
| **Category** | Development |

## Integration

This command integrates with the following platform components:

| Component | Relationship |
|-----------|-------------|
| Prismatic Agents | Executed by `validation-specialist` agent |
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
