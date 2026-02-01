+++
title = "/chatgpt-consult"
weight = 240
[extra]
category = "Development"
description = "Consult ChatGPT for alternative perspectives and solutions"
syntax = "/chatgpt-consult [options]"
authority = "L2+"
agent = "chatgpt-bridge"
status = "Production"
usage = "low"
+++

## Overview

**/chatgpt-consult** is a production command in the **Development** category of the Prismatic Platform. Consult ChatGPT for alternative perspectives and solutions

This command operates under the **L2+** authority level and is executed by the `chatgpt-bridge` agent. It is part of the platform's 216-command slash command registry, built on the AIAD (Autonomous Intelligence Agent Design) standard.

## Usage

```bash
/chatgpt-consult [options]
```

## Authority & Access

| Property | Value |
|----------|-------|
| **Authority Level** | L2+ |
| **Executing Agent** | `chatgpt-bridge` |
| **Status** | Production |
| **Usage Frequency** | Low |
| **Category** | Development |

## Integration

This command integrates with the following platform components:

| Component | Relationship |
|-----------|-------------|
| Prismatic Agents | Executed by `chatgpt-bridge` agent |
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
