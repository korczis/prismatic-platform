+++
title = "/checkpoint"
weight = 1030
[extra]
category = "Stack Mode"
description = "Create named restore point in conversation"
syntax = "/checkpoint [options]"
authority = "Persistent"
agent = "stack-conversation-manager"
status = "Production"
usage = "medium"
+++

## Overview

**/checkpoint** is a production command in the **Stack Mode** category of the Prismatic Platform. Create named restore point in conversation

This command operates under the **Persistent** authority level and is executed by the `stack-conversation-manager` agent. It is part of the platform's 216-command slash command registry, built on the AIAD (Autonomous Intelligence Agent Design) standard.

## Usage

```bash
/checkpoint [options]
```

## Authority & Access

| Property | Value |
|----------|-------|
| **Authority Level** | Persistent |
| **Executing Agent** | `stack-conversation-manager` |
| **Status** | Production |
| **Usage Frequency** | Medium |
| **Category** | Stack Mode |

## Integration

This command integrates with the following platform components:

| Component | Relationship |
|-----------|-------------|
| Prismatic Agents | Executed by `stack-conversation-manager` agent |
| AIAD Registry | Command specification and discovery |
| Quality Gates | Pre/post execution quality validation |
| Telemetry | Command execution metrics and event tracking |

## Doctrine Compliance

All commands operate under the **NO MERCY, NO DOUBTS** doctrine:

- **NO MERCY**: Zero tolerance for incomplete execution or quality violations
- **NO DOUBTS**: Full investigation before action, evidence-based results

## Related Commands

- [/stack](@/commands/stack.md) - Display complete conversation stack with all frames
- [/frame](@/commands/frame.md) - Inspect specific conversation frame by ID
- [/pop](@/commands/pop.md) - Remove last N frames from conversation stack (DESTRUCTIVE)
- [/agents](@/commands/agents.md) - List and manage agent ecosystem with status monitoring
- [/commit](@/commands/commit.md) - Smart commit with quality gates and conventional format
- [/connect](@/commands/connect.md) - MCP server connection management across 14+ servers
