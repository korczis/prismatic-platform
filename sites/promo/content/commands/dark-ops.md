+++
title = "/dark-ops"
weight = 1100
[extra]
category = "Crisis"
description = "NABLA structural crisis detection and dark operations analysis"
syntax = "/dark-ops [options]"
authority = "SUPREME"
agent = "dark-ops-analyst"
status = "Production"
usage = "low"
+++

## Overview

**/dark-ops** is a production command in the **Crisis** category of the Prismatic Platform. NABLA structural crisis detection and dark operations analysis

This command operates under the **SUPREME** authority level and is executed by the `dark-ops-analyst` agent. It is part of the platform's 216-command slash command [registry](@/glossary/registry-otp.md), built on the [AIAD](@/glossary/aiad.md) (Autonomous Intelligence Agent Design) standard.

## Usage

```bash
/dark-ops [options]
```

## Authority & Access

| Property | Value |
|----------|-------|
| **Authority Level** | SUPREME |
| **Executing Agent** | `dark-ops-analyst` |
| **Status** | Production |
| **Usage Frequency** | Low |
| **Category** | Crisis |

## Integration

This command integrates with the following platform components:

| Component | Relationship |
|-----------|-------------|
| [Prismatic Agents](@/glossary/prismatic-agents.md) | Executed by `dark-ops-analyst` agent |
| AIAD Registry | Command specification and discovery |
| [Quality Gates](@/glossary/quality-gates.md) | Pre/post execution quality validation |
| [Telemetry](@/glossary/telemetry.md) | Command execution [metrics](@/glossary/metrics.md) and event tracking |

## Doctrine Compliance

All commands operate under the **[NO MERCY, NO DOUBTS](@/glossary/no-mercy-no-doubts.md)** doctrine:

- **NO MERCY**: Zero tolerance for incomplete execution or quality violations
- **NO DOUBTS**: Full investigation before action, evidence-based results

## Related Commands

- [/emergency](@/commands/emergency.md) - Emergency response and crisis management activation
- [/archer-supreme](@/commands/archer-supreme.md) - Supreme authority activation for platform-wide operations
- [/agents](@/commands/agents.md) - List and manage agent ecosystem with status monitoring
- [/commit](@/commands/commit.md) - Smart commit with quality gates and conventional format
- [/connect](@/commands/connect.md) - MCP server connection management across 14+ servers
