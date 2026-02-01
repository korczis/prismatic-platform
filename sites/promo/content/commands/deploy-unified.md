+++
title = "/deploy-unified"
weight = 950
[extra]
category = "Operations"
description = "Safe validated traceable deployment for all environments"
syntax = "/deploy-unified [options]"
authority = "L3"
agent = "deployment-coordinator"
status = "Production"
usage = "medium"
+++

## Overview

**/deploy-unified** is a production command in the **Operations** category of the Prismatic Platform. Safe validated traceable deployment for all environments

This command operates under the **L3** authority level and is executed by the `deployment-coordinator` agent. It is part of the platform's 216-command slash command registry, built on the AIAD (Autonomous Intelligence Agent Design) standard.

## Usage

```bash
/deploy-unified [options]
```

## Authority & Access

| Property | Value |
|----------|-------|
| **Authority Level** | L3 |
| **Executing Agent** | `deployment-coordinator` |
| **Status** | Production |
| **Usage Frequency** | Medium |
| **Category** | Operations |

## Integration

This command integrates with the following platform components:

| Component | Relationship |
|-----------|-------------|
| Prismatic Agents | Executed by `deployment-coordinator` agent |
| AIAD Registry | Command specification and discovery |
| Quality Gates | Pre/post execution quality validation |
| Telemetry | Command execution metrics and event tracking |

## Doctrine Compliance

All commands operate under the **NO MERCY, NO DOUBTS** doctrine:

- **NO MERCY**: Zero tolerance for incomplete execution or quality violations
- **NO DOUBTS**: Full investigation before action, evidence-based results

## Related Commands

- [/agents](@/commands/agents.md) - List and manage agent ecosystem with status monitoring
- [/commit](@/commands/commit.md) - Smart commit with quality gates and conventional format
- [/connect](@/commands/connect.md) - MCP server connection management across 14+ servers
- [/code](@/commands/code.md) - Core coding implementation and feature development
- [/fix](@/commands/fix.md) - Bug fix implementation with mandatory regression tests
- [/refactor](@/commands/refactor.md) - Safe refactoring with zero-regression guarantee
