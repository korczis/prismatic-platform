+++
title = "/stack"
weight = 990
[extra]
category = "Stack Mode"
description = "Display complete conversation stack with all frames"
syntax = "/stack [options]"
authority = "Universal"
agent = "stack-conversation-manager"
status = "Production"
usage = "medium"
+++

## Overview

**/stack** is a production command in the **Stack Mode** category of the Prismatic Platform. Display complete conversation stack with all frames

This command operates under the **Universal** authority level and is executed by the `stack-conversation-manager` agent. It is part of the platform's 216-command slash command [registry](@/glossary/registry-otp.md), built on the [AIAD](@/glossary/aiad.md) (Autonomous Intelligence Agent Design) standard.

## Usage

```bash
/stack [options]
```

## Authority & Access

| Property | Value |
|----------|-------|
| **Authority Level** | Universal |
| **Executing Agent** | `stack-conversation-manager` |
| **Status** | Production |
| **Usage Frequency** | Medium |
| **Category** | Stack Mode |

## Integration

This command integrates with the following platform components:

| Component | Relationship |
|-----------|-------------|
| [Prismatic Agents](@/glossary/prismatic-agents.md) | Executed by `stack-conversation-manager` agent |
| AIAD Registry | Command specification and discovery |
| [Quality Gates](@/glossary/quality-gates.md) | Pre/post execution quality validation |
| [Telemetry](@/glossary/telemetry.md) | Command execution [metrics](@/glossary/metrics.md) and event tracking |

## Doctrine Compliance

All commands operate under the **[NO MERCY, NO DOUBTS](@/glossary/no-mercy-no-doubts.md)** doctrine:

- **NO MERCY**: Zero tolerance for incomplete execution or quality violations
- **NO DOUBTS**: Full investigation before action, evidence-based results

## Related Commands

- [/frame](@/commands/frame.md) - Inspect specific conversation frame by ID
- [/pop](@/commands/pop.md) - Remove last N frames from conversation stack (DESTRUCTIVE)
- [/fork](@/commands/fork.md) - Branch conversation from specific frame (DESTRUCTIVE)
- [/agents](@/commands/agents.md) - List and manage agent ecosystem with status monitoring
- [/commit](@/commands/commit.md) - Smart commit with quality gates and conventional format
- [/connect](@/commands/connect.md) - MCP server connection management across 14+ servers
