+++
title = "/chronic"
weight = 1200
[extra]
category = "Documentation"
description = "Chronic documentation scan and technical hygiene maintenance"
syntax = "/chronic [options]"
authority = "L2+"
agent = "chronic-scanner"
status = "Production"
usage = "medium"
+++

## Overview

**/chronic** is a production command in the **Documentation** category of the Prismatic Platform. Chronic documentation scan and technical hygiene maintenance

This command operates under the **L2+** authority level and is executed by the `chronic-scanner` agent. It is part of the platform's 216-command slash command registry, built on the AIAD (Autonomous Intelligence Agent Design) standard.

## Usage

```bash
/chronic [options]
```

## Authority & Access

| Property | Value |
|----------|-------|
| **Authority Level** | L2+ |
| **Executing Agent** | `chronic-scanner` |
| **Status** | Production |
| **Usage Frequency** | Medium |
| **Category** | Documentation |

## Integration

This command integrates with the following platform components:

| Component | Relationship |
|-----------|-------------|
| Prismatic Agents | Executed by `chronic-scanner` agent |
| AIAD Registry | Command specification and discovery |
| Quality Gates | Pre/post execution quality validation |
| Telemetry | Command execution metrics and event tracking |

## Doctrine Compliance

All commands operate under the **NO MERCY, NO DOUBTS** doctrine:

- **NO MERCY**: Zero tolerance for incomplete execution or quality violations
- **NO DOUBTS**: Full investigation before action, evidence-based results

## Related Commands

- [/find-lowfruit](@/commands/find-lowfruit.md) - Identify low-hanging fruit improvements across codebase
- [/scan-mycelium](@/commands/scan-mycelium.md) - Mycelial pattern scanning across documentation and code
- [/propagate-pattern](@/commands/propagate-pattern.md) - Propagate successful patterns across the ecosystem
- [/fix](@/commands/fix.md) - Bug fix implementation with mandatory regression tests
- [/refactor](@/commands/refactor.md) - Safe refactoring with zero-regression guarantee
- [/optimize](@/commands/optimize.md) - Performance optimization with measurement validation
