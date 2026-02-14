+++
title = "/ollama"
weight = 1290
[extra]
category = "Infrastructure"
description = "Local AI Ollama model management, installation and optimization"
syntax = "/ollama [options]"
authority = "L2+"
agent = "ollama-coordinator"
status = "Production"
usage = "medium"
+++

## Overview

**/ollama** is a production command in the **Infrastructure** category of the Prismatic Platform. Local AI Ollama model management, installation and optimization

This command operates under the **L2+** authority level and is executed by the `ollama-coordinator` agent. It is part of the platform's 216-command slash command [registry](@/glossary/registry-otp.md), built on the [AIAD](@/glossary/aiad.md) (Autonomous Intelligence Agent Design) standard.

## Usage

```bash
/ollama [options]
```

## Authority & Access

| Property | Value |
|----------|-------|
| **Authority Level** | L2+ |
| **Executing Agent** | `ollama-coordinator` |
| **Status** | Production |
| **Usage Frequency** | Medium |
| **Category** | Infrastructure |

## Integration

This command integrates with the following platform components:

| Component | Relationship |
|-----------|-------------|
| [Prismatic Agents](@/glossary/prismatic-agents.md) | Executed by `ollama-coordinator` agent |
| AIAD Registry | Command specification and discovery |
| [Quality Gates](@/glossary/quality-gates.md) | Pre/post execution quality validation |
| [Telemetry](@/glossary/telemetry.md) | Command execution [metrics](@/glossary/metrics.md) and event tracking |

## Doctrine Compliance

All commands operate under the **[NO MERCY, NO DOUBTS](@/glossary/no-mercy-no-doubts.md)** doctrine:

- **NO MERCY**: Zero tolerance for incomplete execution or quality violations
- **NO DOUBTS**: Full investigation before action, evidence-based results

## Related Commands

- [/gardener](@/commands/gardener.md) - [GARDEN](@/glossary/garden.md) legacy knowledge repository management across 116 repos
- [/garden-explore](@/commands/garden-explore.md) - Explore GARDEN repositories for patterns and knowledge
- [/garden-extract](@/commands/garden-extract.md) - Extract and integrate patterns from GARDEN repositories
- [/agents](@/commands/agents.md) - List and manage agent ecosystem with status monitoring
- [/commit](@/commands/commit.md) - Smart commit with quality gates and conventional format
- [/connect](@/commands/connect.md) - MCP server connection management across 14+ servers
