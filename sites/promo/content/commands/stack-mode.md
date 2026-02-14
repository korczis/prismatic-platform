+++
title = "/stack-mode"
weight = 1060
[extra]
category = "Stack Mode"
description = "Stack-based conversation mode control for frame management and branching"
syntax = "/stack-mode [options]"
authority = "L2+"
agent = "stack-conversation-manager"
status = "Production"
usage = "low"
+++

## Overview

**/stack-mode** is a production command in the **Stack Mode** category of the Prismatic Platform. Stack-based conversation mode control for frame management and branching

This command operates under the **L2+** authority level and is executed by the `stack-conversation-manager` agent. It is part of the platform's 216-command slash command [registry](@/glossary/registry-otp.md), built on the [AIAD](@/glossary/aiad.md) (Autonomous Intelligence Agent Design) standard.

## Usage

```bash
/stack-mode [options]
```

## Authority & Access

| Property | Value |
|----------|-------|
| **Authority Level** | L2+ |
| **Executing Agent** | `stack-conversation-manager` |
| **Status** | Production |
| **Usage Frequency** | Low |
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

- [/stack](@/commands/stack.md) - Display complete conversation stack with all frames
- [/frame](@/commands/frame.md) - Inspect specific conversation frame by ID
- [/pop](@/commands/pop.md) - Remove last N frames from conversation stack (DESTRUCTIVE)
- [/agents](@/commands/agents.md) - List and manage agent ecosystem with status monitoring
- [/commit](@/commands/commit.md) - Smart commit with quality gates and conventional format
- [/connect](@/commands/connect.md) - MCP server connection management across 14+ servers
