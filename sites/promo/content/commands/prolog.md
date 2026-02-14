+++
title = "/prolog"
weight = 1710
[extra]
category = "Formal Verification"
description = "Prolog-based logical reasoning and inference operations"
syntax = "/prolog [options]"
authority = "L2+"
agent = "prolog-reasoning-agent"
status = "Production"
usage = "low"
+++

## Overview

**/prolog** is a production command in the **[Formal Verification](@/glossary/formal-verification.md)** category of the Prismatic Platform. Prolog-based logical reasoning and [inference](@/glossary/inference.md) operations

This command operates under the **L2+** authority level and is executed by the `prolog-reasoning-agent` agent. It is part of the platform's 216-command slash command [registry](@/glossary/registry-otp.md), built on the [AIAD](@/glossary/aiad.md) (Autonomous Intelligence Agent Design) standard.

## Usage

```bash
/prolog [options]
```

## Authority & Access

| Property | Value |
|----------|-------|
| **Authority Level** | L2+ |
| **Executing Agent** | `prolog-reasoning-agent` |
| **Status** | Production |
| **Usage Frequency** | Low |
| **Category** | Formal Verification |

## Integration

This command integrates with the following platform components:

| Component | Relationship |
|-----------|-------------|
| [Prismatic Agents](@/glossary/prismatic-agents.md) | Executed by `prolog-reasoning-agent` agent |
| AIAD Registry | Command specification and discovery |
| [Quality Gates](@/glossary/quality-gates.md) | Pre/post execution quality validation |
| [Telemetry](@/glossary/telemetry.md) | Command execution [metrics](@/glossary/metrics.md) and event tracking |

## Doctrine Compliance

All commands operate under the **[NO MERCY, NO DOUBTS](@/glossary/no-mercy-no-doubts.md)** doctrine:

- **NO MERCY**: Zero tolerance for incomplete execution or quality violations
- **NO DOUBTS**: Full investigation before action, evidence-based results

## Related Commands

- [/lean](@/commands/lean.md) - Execute Lean 4 code or prove a theorem with the lean-specialist agent
- [/formal-verify](@/commands/formal-verify.md) - Formal verification of system properties and invariants
- [/monte-carlo](@/commands/monte-carlo.md) - Monte Carlo simulation for probabilistic analysis and risk assessment
- [/quality-gates](@/commands/quality-gates.md) - Enforce quality gate checkpoints with zero-warning compilation validation
- [/quality-enforce](@/commands/quality-enforce.md) - Mandatory progressive [quality debt](@/glossary/quality-debt.md) elimination with AIAD enforcement
- [/regression-check](@/commands/regression-check.md) - Execute 25 custom [Credo](@/glossary/credo.md) regression checks preventing 700+ violations
