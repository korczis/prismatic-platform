+++
title = "/monte-carlo"
weight = 1730
[extra]
category = "Formal Verification"
description = "Monte Carlo simulation for probabilistic analysis and risk assessment"
syntax = "/monte-carlo [options]"
authority = "L2+"
agent = "monte-carlo-specialist"
status = "Production"
usage = "low"
+++

## Overview

**/monte-carlo** is a production command in the **Formal Verification** category of the Prismatic Platform. Monte Carlo simulation for probabilistic analysis and risk assessment

This command operates under the **L2+** authority level and is executed by the `monte-carlo-specialist` agent. It is part of the platform's 216-command slash command registry, built on the AIAD (Autonomous Intelligence Agent Design) standard.

## Usage

```bash
/monte-carlo [options]
```

## Authority & Access

| Property | Value |
|----------|-------|
| **Authority Level** | L2+ |
| **Executing Agent** | `monte-carlo-specialist` |
| **Status** | Production |
| **Usage Frequency** | Low |
| **Category** | Formal Verification |

## Integration

This command integrates with the following platform components:

| Component | Relationship |
|-----------|-------------|
| Prismatic Agents | Executed by `monte-carlo-specialist` agent |
| AIAD Registry | Command specification and discovery |
| Quality Gates | Pre/post execution quality validation |
| Telemetry | Command execution metrics and event tracking |

## Doctrine Compliance

All commands operate under the **NO MERCY, NO DOUBTS** doctrine:

- **NO MERCY**: Zero tolerance for incomplete execution or quality violations
- **NO DOUBTS**: Full investigation before action, evidence-based results

## Related Commands

- [/lean](@/commands/lean.md) - Execute Lean 4 code or prove a theorem with the lean-specialist agent
- [/prolog](@/commands/prolog.md) - Prolog-based logical reasoning and inference operations
- [/formal-verify](@/commands/formal-verify.md) - Formal verification of system properties and invariants
- [/quality-gates](@/commands/quality-gates.md) - Enforce quality gate checkpoints with zero-warning compilation validation
- [/quality-enforce](@/commands/quality-enforce.md) - Mandatory progressive quality debt elimination with AIAD enforcement
- [/regression-check](@/commands/regression-check.md) - Execute 25 custom Credo regression checks preventing 700+ violations
