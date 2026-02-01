+++
title = "/reasoning"
weight = 1770
[extra]
category = "Formal Verification"
description = "Multi-paradigm reasoning combining Bayesian, logical and abductive inference"
syntax = "/reasoning [options]"
authority = "L2+"
agent = "reasoning-coordinator"
status = "Production"
usage = "medium"
+++

## Overview

**/reasoning** is a production command in the **Formal Verification** category of the Prismatic Platform. Multi-paradigm reasoning combining Bayesian, logical and abductive inference

This command operates under the **L2+** authority level and is executed by the `reasoning-coordinator` agent. It is part of the platform's 216-command slash command registry, built on the AIAD (Autonomous Intelligence Agent Design) standard.

## Usage

```bash
/reasoning [options]
```

## Authority & Access

| Property | Value |
|----------|-------|
| **Authority Level** | L2+ |
| **Executing Agent** | `reasoning-coordinator` |
| **Status** | Production |
| **Usage Frequency** | Medium |
| **Category** | Formal Verification |

## Integration

This command integrates with the following platform components:

| Component | Relationship |
|-----------|-------------|
| Prismatic Agents | Executed by `reasoning-coordinator` agent |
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
