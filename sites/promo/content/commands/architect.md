+++
title = "/architect"
weight = 810
[extra]
category = "Architecture"
description = "Architecture design and recommendation generation"
syntax = "/architect [options]"
authority = "L3"
agent = "architecture-analyst"
status = "Production"
usage = "medium"
+++

## Overview

**/architect** is a production command in the **Architecture** category of the Prismatic Platform. Architecture design and recommendation generation

This command operates under the **L3** authority level and is executed by the `architecture-analyst` agent. It is part of the platform's 216-command slash command [registry](@/glossary/registry-otp.md), built on the [AIAD](@/glossary/aiad.md) (Autonomous Intelligence Agent Design) standard.

## Usage

```bash
/architect [options]
```

## Authority & Access

| Property | Value |
|----------|-------|
| **Authority Level** | L3 |
| **Executing Agent** | `architecture-analyst` |
| **Status** | Production |
| **Usage Frequency** | Medium |
| **Category** | Architecture |

## Integration

This command integrates with the following platform components:

| Component | Relationship |
|-----------|-------------|
| [Prismatic Agents](@/glossary/prismatic-agents.md) | Executed by `architecture-analyst` agent |
| AIAD Registry | Command specification and discovery |
| [Quality Gates](@/glossary/quality-gates.md) | Pre/post execution quality validation |
| [Telemetry](@/glossary/telemetry.md) | Command execution [metrics](@/glossary/metrics.md) and event tracking |

## Doctrine Compliance

All commands operate under the **[NO MERCY, NO DOUBTS](@/glossary/no-mercy-no-doubts.md)** doctrine:

- **NO MERCY**: Zero tolerance for incomplete execution or quality violations
- **NO DOUBTS**: Full investigation before action, evidence-based results

## Related Commands

- [/analyze](@/commands/analyze.md) - System architecture analysis with dependency mapping
- [/migrate](@/commands/migrate.md) - Safe migration planning with rollback strategies
- [/integrate](@/commands/integrate.md) - Cross-system integration design and implementation
- [/code](@/commands/code.md) - Core coding implementation and feature development
- [/fix](@/commands/fix.md) - Bug fix implementation with mandatory [regression tests](@/capabilities/regression-tests.md)
- [/refactor](@/commands/refactor.md) - Safe refactoring with zero-regression guarantee
