+++
title = "/find-lowfruit"
weight = 1210
[extra]
category = "Documentation"
description = "Identify low-hanging fruit improvements across codebase"
syntax = "/find-lowfruit [options]"
authority = "L2+"
agent = "lowfruit-finder"
status = "Production"
usage = "medium"
+++

## Overview

**/find-lowfruit** is a production command in the **Documentation** category of the Prismatic Platform. Identify low-hanging fruit improvements across codebase

This command operates under the **L2+** authority level and is executed by the `lowfruit-finder` agent. It is part of the platform's 216-command slash command registry, built on the AIAD (Autonomous Intelligence Agent Design) standard.

## Usage

```bash
/find-lowfruit [options]
```

## Authority & Access

| Property | Value |
|----------|-------|
| **Authority Level** | L2+ |
| **Executing Agent** | `lowfruit-finder` |
| **Status** | Production |
| **Usage Frequency** | Medium |
| **Category** | Documentation |

## Integration

This command integrates with the following platform components:

| Component | Relationship |
|-----------|-------------|
| Prismatic Agents | Executed by `lowfruit-finder` agent |
| AIAD Registry | Command specification and discovery |
| Quality Gates | Pre/post execution quality validation |
| Telemetry | Command execution metrics and event tracking |

## Doctrine Compliance

All commands operate under the **NO MERCY, NO DOUBTS** doctrine:

- **NO MERCY**: Zero tolerance for incomplete execution or quality violations
- **NO DOUBTS**: Full investigation before action, evidence-based results

## Related Commands

- [/chronic](@/commands/chronic.md) - Chronic documentation scan and technical hygiene maintenance
- [/scan-mycelium](@/commands/scan-mycelium.md) - Mycelial pattern scanning across documentation and code
- [/propagate-pattern](@/commands/propagate-pattern.md) - Propagate successful patterns across the ecosystem
- [/fix](@/commands/fix.md) - Bug fix implementation with mandatory regression tests
- [/refactor](@/commands/refactor.md) - Safe refactoring with zero-regression guarantee
- [/optimize](@/commands/optimize.md) - Performance optimization with measurement validation
