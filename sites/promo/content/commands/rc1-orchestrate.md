+++
title = "/rc1-orchestrate"
weight = 1940
[extra]
category = "Framework"
description = "Complete RC1 delivery pipeline execution with ROC optimization"
syntax = "/rc1-orchestrate [options]"
authority = "SUPREME"
agent = "archer-supreme"
status = "Production"
usage = "low"
+++

## Overview

**/rc1-orchestrate** is a production command in the **Framework** category of the Prismatic Platform. Complete RC1 delivery pipeline execution with ROC optimization

This command operates under the **SUPREME** authority level and is executed by the `archer-supreme` agent. It is part of the platform's 216-command slash command [registry](@/glossary/registry-otp.md), built on the [AIAD](@/glossary/aiad.md) (Autonomous Intelligence Agent Design) standard.

## Usage

```bash
/rc1-orchestrate [options]
```

## Authority & Access

| Property | Value |
|----------|-------|
| **Authority Level** | SUPREME |
| **Executing Agent** | `archer-supreme` |
| **Status** | Production |
| **Usage Frequency** | Low |
| **Category** | Framework |

## Integration

This command integrates with the following platform components:

| Component | Relationship |
|-----------|-------------|
| [Prismatic Agents](@/glossary/prismatic-agents.md) | Executed by `archer-supreme` agent |
| AIAD Registry | Command specification and discovery |
| [Quality Gates](@/glossary/quality-gates.md) | Pre/post execution quality validation |
| [Telemetry](@/glossary/telemetry.md) | Command execution [metrics](@/glossary/metrics.md) and event tracking |

## Doctrine Compliance

All commands operate under the **[NO MERCY, NO DOUBTS](@/glossary/no-mercy-no-doubts.md)** doctrine:

- **NO MERCY**: Zero tolerance for incomplete execution or quality violations
- **NO DOUBTS**: Full investigation before action, evidence-based results

## Related Commands

- [/seadf](@/commands/seadf.md) - Self-Evolving Autonomous Development Framework control and monitoring
- [/inject](@/commands/inject.md) - AIAD injection coordination for pattern and agent deployment
- [/ecosystem](@/commands/ecosystem.md) - Platform ecosystem overview and status monitoring
- [/analyze](@/commands/analyze.md) - System architecture analysis with dependency mapping
- [/migrate](@/commands/migrate.md) - Safe migration planning with rollback strategies
- [/integrate](@/commands/integrate.md) - Cross-system integration design and implementation
