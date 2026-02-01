+++
title = "/ir-benchmark"
weight = 1840
[extra]
category = "PVM"
description = "Comprehensive performance benchmarking with Benchee integration for IR workflows"
syntax = "/ir-benchmark [options]"
authority = "L2+"
agent = "ir-pvm-profiler"
status = "Production"
usage = "low"
+++

## Overview

**/ir-benchmark** is a production command in the **PVM** category of the Prismatic Platform. Comprehensive performance benchmarking with Benchee integration for IR workflows

This command operates under the **L2+** authority level and is executed by the `ir-pvm-profiler` agent. It is part of the platform's 216-command slash command registry, built on the AIAD (Autonomous Intelligence Agent Design) standard.

## Usage

```bash
/ir-benchmark [options]
```

## Authority & Access

| Property | Value |
|----------|-------|
| **Authority Level** | L2+ |
| **Executing Agent** | `ir-pvm-profiler` |
| **Status** | Production |
| **Usage Frequency** | Low |
| **Category** | PVM |

## Integration

This command integrates with the following platform components:

| Component | Relationship |
|-----------|-------------|
| Prismatic Agents | Executed by `ir-pvm-profiler` agent |
| AIAD Registry | Command specification and discovery |
| Quality Gates | Pre/post execution quality validation |
| Telemetry | Command execution metrics and event tracking |

## Doctrine Compliance

All commands operate under the **NO MERCY, NO DOUBTS** doctrine:

- **NO MERCY**: Zero tolerance for incomplete execution or quality violations
- **NO DOUBTS**: Full investigation before action, evidence-based results

## Related Commands

- [/pvm-compile](@/commands/pvm-compile.md) - Compile validated IR to optimized PVM bytecode
- [/pvm-execute](@/commands/pvm-execute.md) - Execute compiled PVM programs with fault tolerance and real-time monitoring
- [/pvm-trace](@/commands/pvm-trace.md) - Real-time execution tracing and debugging for PVM programs
- [/fix](@/commands/fix.md) - Bug fix implementation with mandatory regression tests
- [/refactor](@/commands/refactor.md) - Safe refactoring with zero-regression guarantee
- [/doc](@/commands/doc.md) - Technical documentation and API reference generation
