+++
title = "/archer-supreme"
weight = 1090
[extra]
category = "Crisis"
description = "Supreme authority activation for platform-wide operations"
syntax = "/archer-supreme [options]"
authority = "SUPREME"
agent = "archer-supreme"
status = "Production"
usage = "medium"
+++

## Overview

**/archer-supreme** is a production command in the **Crisis** category of the Prismatic Platform. Supreme authority activation for platform-wide operations

This command operates under the **SUPREME** authority level and is executed by the `archer-supreme` agent. It is part of the platform's 216-command slash command [registry](@/glossary/registry-otp.md), built on the [AIAD](@/glossary/aiad.md) (Autonomous Intelligence Agent Design) standard.

## Usage

```bash
/archer-supreme [options]
```

## Authority & Access

| Property | Value |
|----------|-------|
| **Authority Level** | SUPREME |
| **Executing Agent** | `archer-supreme` |
| **Status** | Production |
| **Usage Frequency** | Medium |
| **Category** | Crisis |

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

- [/emergency](@/commands/emergency.md) - Emergency response and crisis management activation
- [/dark-ops](@/commands/dark-ops.md) - NABLA structural crisis detection and dark operations analysis
- [/agents](@/commands/agents.md) - List and manage agent ecosystem with status monitoring
- [/commit](@/commands/commit.md) - Smart commit with quality gates and conventional format
- [/connect](@/commands/connect.md) - MCP server connection management across 14+ servers
