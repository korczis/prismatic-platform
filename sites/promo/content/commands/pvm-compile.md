+++
title = "/pvm-compile"
weight = 1800
[extra]
category = "PVM"
description = "Compile validated IR to optimized PVM bytecode"
syntax = "/pvm-compile [options]"
authority = "L2+"
agent = "pvm-compiler"
status = "Production"
usage = "low"
+++

## Overview

**/pvm-compile** is a production command in the **PVM** category of the Prismatic Platform. Compile validated IR to optimized PVM bytecode

This command operates under the **L2+** authority level and is executed by the `pvm-compiler` agent. It is part of the platform's 216-command slash command registry, built on the AIAD (Autonomous Intelligence Agent Design) standard.

## Usage

```bash
/pvm-compile [options]
```

## Authority & Access

| Property | Value |
|----------|-------|
| **Authority Level** | L2+ |
| **Executing Agent** | `pvm-compiler` |
| **Status** | Production |
| **Usage Frequency** | Low |
| **Category** | PVM |

## Integration

This command integrates with the following platform components:

| Component | Relationship |
|-----------|-------------|
| Prismatic Agents | Executed by `pvm-compiler` agent |
| AIAD Registry | Command specification and discovery |
| Quality Gates | Pre/post execution quality validation |
| Telemetry | Command execution metrics and event tracking |

## Doctrine Compliance

All commands operate under the **NO MERCY, NO DOUBTS** doctrine:

- **NO MERCY**: Zero tolerance for incomplete execution or quality violations
- **NO DOUBTS**: Full investigation before action, evidence-based results

## Related Commands

- [/pvm-execute](@/commands/pvm-execute.md) - Execute compiled PVM programs with fault tolerance and real-time monitoring
- [/pvm-trace](@/commands/pvm-trace.md) - Real-time execution tracing and debugging for PVM programs
- [/ir-generate](@/commands/ir-generate.md) - Generate Information Retrieval workflows from natural language descriptions
- [/code](@/commands/code.md) - Core coding implementation and feature development
- [/fix](@/commands/fix.md) - Bug fix implementation with mandatory regression tests
- [/refactor](@/commands/refactor.md) - Safe refactoring with zero-regression guarantee
