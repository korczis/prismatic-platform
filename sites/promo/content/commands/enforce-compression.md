+++
title = "/enforce-compression"
weight = 1270
[extra]
category = "Documentation"
description = "Mandatory enforcement of automatic context compression across all AI providers"
syntax = "/enforce-compression [options]"
authority = "MANDATORY"
agent = "context-compression-enforcer"
status = "Production"
usage = "medium"
+++

## Overview

**/enforce-compression** is a production command in the **Documentation** category of the Prismatic Platform. Mandatory enforcement of automatic context compression across all AI providers

This command operates under the **MANDATORY** authority level and is executed by the `context-compression-enforcer` agent. It is part of the platform's 216-command slash command registry, built on the AIAD (Autonomous Intelligence Agent Design) standard.

## Usage

```bash
/enforce-compression [options]
```

## Authority & Access

| Property | Value |
|----------|-------|
| **Authority Level** | MANDATORY |
| **Executing Agent** | `context-compression-enforcer` |
| **Status** | Production |
| **Usage Frequency** | Medium |
| **Category** | Documentation |

## Integration

This command integrates with the following platform components:

| Component | Relationship |
|-----------|-------------|
| Prismatic Agents | Executed by `context-compression-enforcer` agent |
| AIAD Registry | Command specification and discovery |
| Quality Gates | Pre/post execution quality validation |
| Telemetry | Command execution metrics and event tracking |

## Doctrine Compliance

All commands operate under the **NO MERCY, NO DOUBTS** doctrine:

- **NO MERCY**: Zero tolerance for incomplete execution or quality violations
- **NO DOUBTS**: Full investigation before action, evidence-based results

## Related Commands

- [/chronic](@/commands/chronic.md) - Chronic documentation scan and technical hygiene maintenance
- [/find-lowfruit](@/commands/find-lowfruit.md) - Identify low-hanging fruit improvements across codebase
- [/scan-mycelium](@/commands/scan-mycelium.md) - Mycelial pattern scanning across documentation and code
- [/fix](@/commands/fix.md) - Bug fix implementation with mandatory regression tests
- [/refactor](@/commands/refactor.md) - Safe refactoring with zero-regression guarantee
- [/optimize](@/commands/optimize.md) - Performance optimization with measurement validation
