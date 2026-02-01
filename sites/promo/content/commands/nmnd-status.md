+++
title = "/nmnd-status"
weight = 1250
[extra]
category = "Documentation"
description = "NO MERCY NO DOUBTS doctrine compliance verification"
syntax = "/nmnd-status [options]"
authority = "L2+"
agent = "nmnd-status-checker"
status = "Production"
usage = "low"
+++

## Overview

**/nmnd-status** is a production command in the **Documentation** category of the Prismatic Platform. NO MERCY NO DOUBTS doctrine compliance verification

This command operates under the **L2+** authority level and is executed by the `nmnd-status-checker` agent. It is part of the platform's 216-command slash command registry, built on the AIAD (Autonomous Intelligence Agent Design) standard.

## Usage

```bash
/nmnd-status [options]
```

## Authority & Access

| Property | Value |
|----------|-------|
| **Authority Level** | L2+ |
| **Executing Agent** | `nmnd-status-checker` |
| **Status** | Production |
| **Usage Frequency** | Low |
| **Category** | Documentation |

## Integration

This command integrates with the following platform components:

| Component | Relationship |
|-----------|-------------|
| Prismatic Agents | Executed by `nmnd-status-checker` agent |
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
