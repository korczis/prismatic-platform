+++
title = "/lean"
weight = 1700
[extra]
category = "Formal Verification"
description = "Execute Lean 4 code or prove a theorem with the lean-specialist agent"
syntax = "/lean [options]"
authority = "L2+"
agent = "lean-specialist"
status = "Production"
usage = "low"
+++

## Overview

**/lean** is a production command in the **Formal Verification** category of the Prismatic Platform. Execute Lean 4 code or prove a theorem with the lean-specialist agent

This command operates under the **L2+** authority level and is executed by the `lean-specialist` agent. It is part of the platform's 216-command slash command registry, built on the AIAD (Autonomous Intelligence Agent Design) standard.

## Usage

```bash
/lean [options]
```

## Authority & Access

| Property | Value |
|----------|-------|
| **Authority Level** | L2+ |
| **Executing Agent** | `lean-specialist` |
| **Status** | Production |
| **Usage Frequency** | Low |
| **Category** | Formal Verification |

## Integration

This command integrates with the following platform components:

| Component | Relationship |
|-----------|-------------|
| Prismatic Agents | Executed by `lean-specialist` agent |
| AIAD Registry | Command specification and discovery |
| Quality Gates | Pre/post execution quality validation |
| Telemetry | Command execution metrics and event tracking |

## Doctrine Compliance

All commands operate under the **NO MERCY, NO DOUBTS** doctrine:

- **NO MERCY**: Zero tolerance for incomplete execution or quality violations
- **NO DOUBTS**: Full investigation before action, evidence-based results

## Related Commands

- [/prolog](@/commands/prolog.md) - Prolog-based logical reasoning and inference operations
- [/formal-verify](@/commands/formal-verify.md) - Formal verification of system properties and invariants
- [/monte-carlo](@/commands/monte-carlo.md) - Monte Carlo simulation for probabilistic analysis and risk assessment
- [/quality-gates](@/commands/quality-gates.md) - Enforce quality gate checkpoints with zero-warning compilation validation
- [/quality-enforce](@/commands/quality-enforce.md) - Mandatory progressive quality debt elimination with AIAD enforcement
- [/regression-check](@/commands/regression-check.md) - Execute 25 custom Credo regression checks preventing 700+ violations
