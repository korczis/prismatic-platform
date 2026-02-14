+++
title = "/evo-stats"
weight = 2080
[extra]
category = "Framework"
description = "Evolution statistics and metrics reporting"
syntax = "/evo-stats [options]"
authority = "L2+"
agent = "evolution-orchestrator"
status = "Production"
usage = "low"
+++

## Overview

**/evo-stats** is a production command in the **Framework** category of the Prismatic Platform. Evolution statistics and [metrics](@/glossary/metrics.md) reporting

This command operates under the **L2+** authority level and is executed by the `evolution-orchestrator` agent. It is part of the platform's 216-command slash command [registry](@/glossary/registry-otp.md), built on the [AIAD](@/glossary/aiad.md) (Autonomous Intelligence Agent Design) standard.

## Usage

```bash
/evo-stats [options]
```

## Authority & Access

| Property | Value |
|----------|-------|
| **Authority Level** | L2+ |
| **Executing Agent** | `evolution-orchestrator` |
| **Status** | Production |
| **Usage Frequency** | Low |
| **Category** | Framework |

## Integration

This command integrates with the following platform components:

| Component | Relationship |
|-----------|-------------|
| [Prismatic Agents](@/glossary/prismatic-agents.md) | Executed by `evolution-orchestrator` agent |
| AIAD Registry | Command specification and discovery |
| [Quality Gates](@/glossary/quality-gates.md) | Pre/post execution quality validation |
| [Telemetry](@/glossary/telemetry.md) | Command execution metrics and event tracking |

## Doctrine Compliance

All commands operate under the **[NO MERCY, NO DOUBTS](@/glossary/no-mercy-no-doubts.md)** doctrine:

- **NO MERCY**: Zero tolerance for incomplete execution or quality violations
- **NO DOUBTS**: Full investigation before action, evidence-based results

## Related Commands

- [/seadf](@/commands/seadf.md) - Self-Evolving Autonomous Development Framework control and monitoring
- [/rc1-orchestrate](@/commands/rc1-orchestrate.md) - Complete RC1 delivery pipeline execution with ROC optimization
- [/inject](@/commands/inject.md) - AIAD injection coordination for pattern and agent deployment
- [/analyze](@/commands/analyze.md) - System architecture analysis with dependency mapping
- [/migrate](@/commands/migrate.md) - Safe migration planning with rollback strategies
- [/integrate](@/commands/integrate.md) - Cross-system integration design and implementation
