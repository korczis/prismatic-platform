+++
title = "/review"
weight = 850
[extra]
category = "Architecture"
description = "Code review and architectural review execution"
syntax = "/review [options]"
authority = "L3"
agent = "review-specialist"
status = "Production"
usage = "medium"
+++

## Overview

**/review** is a production command in the **Architecture** category of the Prismatic Platform. Code review and architectural review execution

This command operates under the **L3** authority level and is executed by the `review-specialist` agent. It is part of the platform's 216-command slash command registry, built on the AIAD (Autonomous Intelligence Agent Design) standard.

## Usage

```bash
/review [options]
```

## Authority & Access

| Property | Value |
|----------|-------|
| **Authority Level** | L3 |
| **Executing Agent** | `review-specialist` |
| **Status** | Production |
| **Usage Frequency** | Medium |
| **Category** | Architecture |

## Integration

This command integrates with the following platform components:

| Component | Relationship |
|-----------|-------------|
| Prismatic Agents | Executed by `review-specialist` agent |
| AIAD Registry | Command specification and discovery |
| Quality Gates | Pre/post execution quality validation |
| Telemetry | Command execution metrics and event tracking |

## Doctrine Compliance

All commands operate under the **NO MERCY, NO DOUBTS** doctrine:

- **NO MERCY**: Zero tolerance for incomplete execution or quality violations
- **NO DOUBTS**: Full investigation before action, evidence-based results

## Related Commands

- [/analyze](@/commands/analyze.md) - System architecture analysis with dependency mapping
- [/architect](@/commands/architect.md) - Architecture design and recommendation generation
- [/migrate](@/commands/migrate.md) - Safe migration planning with rollback strategies
- [/code](@/commands/code.md) - Core coding implementation and feature development
- [/fix](@/commands/fix.md) - Bug fix implementation with mandatory regression tests
- [/refactor](@/commands/refactor.md) - Safe refactoring with zero-regression guarantee
