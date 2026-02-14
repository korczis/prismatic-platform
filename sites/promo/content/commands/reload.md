+++
title = "/reload"
weight = 1390
[extra]
category = "Infrastructure"
description = "Hot-reload MCP servers, AIAD registry and platform configuration without restart"
syntax = "/reload [options]"
authority = "L2+"
agent = "aiad-hot-reload-coordinator"
status = "Production"
usage = "medium"
+++

## Overview

**/reload** is a production command in the **Infrastructure** category of the Prismatic Platform. Hot-reload MCP servers, [AIAD](@/glossary/aiad.md) [registry](@/glossary/registry-otp.md) and platform configuration without restart

This command operates under the **L2+** authority level and is executed by the `aiad-hot-reload-coordinator` agent. It is part of the platform's 216-command slash command registry, built on the AIAD (Autonomous Intelligence Agent Design) standard.

## Usage

```bash
/reload [options]
```

## Authority & Access

| Property | Value |
|----------|-------|
| **Authority Level** | L2+ |
| **Executing Agent** | `aiad-hot-reload-coordinator` |
| **Status** | Production |
| **Usage Frequency** | Medium |
| **Category** | Infrastructure |

## Integration

This command integrates with the following platform components:

| Component | Relationship |
|-----------|-------------|
| [Prismatic Agents](@/glossary/prismatic-agents.md) | Executed by `aiad-hot-reload-coordinator` agent |
| AIAD Registry | Command specification and discovery |
| [Quality Gates](@/glossary/quality-gates.md) | Pre/post execution quality validation |
| [Telemetry](@/glossary/telemetry.md) | Command execution [metrics](@/glossary/metrics.md) and event tracking |

## Doctrine Compliance

All commands operate under the **[NO MERCY, NO DOUBTS](@/glossary/no-mercy-no-doubts.md)** doctrine:

- **NO MERCY**: Zero tolerance for incomplete execution or quality violations
- **NO DOUBTS**: Full investigation before action, evidence-based results

## Related Commands

- [/ollama](@/commands/ollama.md) - Local AI Ollama model management, installation and optimization
- [/gardener](@/commands/gardener.md) - [GARDEN](@/glossary/garden.md) legacy knowledge repository management across 116 repos
- [/garden-explore](@/commands/garden-explore.md) - Explore GARDEN repositories for patterns and knowledge
- [/agents](@/commands/agents.md) - List and manage agent ecosystem with status monitoring
- [/commit](@/commands/commit.md) - Smart commit with quality gates and conventional format
- [/connect](@/commands/connect.md) - MCP server connection management across 14+ servers
