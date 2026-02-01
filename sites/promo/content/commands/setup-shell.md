+++
title = "/setup-shell"
weight = 1400
[extra]
category = "Infrastructure"
description = "Shell environment setup and configuration for development"
syntax = "/setup-shell [options]"
authority = "L2+"
agent = "shell-setup-specialist"
status = "Production"
usage = "low"
+++

## Overview

**/setup-shell** is a production command in the **Infrastructure** category of the Prismatic Platform. Shell environment setup and configuration for development

This command operates under the **L2+** authority level and is executed by the `shell-setup-specialist` agent. It is part of the platform's 216-command slash command registry, built on the AIAD (Autonomous Intelligence Agent Design) standard.

## Usage

```bash
/setup-shell [options]
```

## Authority & Access

| Property | Value |
|----------|-------|
| **Authority Level** | L2+ |
| **Executing Agent** | `shell-setup-specialist` |
| **Status** | Production |
| **Usage Frequency** | Low |
| **Category** | Infrastructure |

## Integration

This command integrates with the following platform components:

| Component | Relationship |
|-----------|-------------|
| Prismatic Agents | Executed by `shell-setup-specialist` agent |
| AIAD Registry | Command specification and discovery |
| Quality Gates | Pre/post execution quality validation |
| Telemetry | Command execution metrics and event tracking |

## Doctrine Compliance

All commands operate under the **NO MERCY, NO DOUBTS** doctrine:

- **NO MERCY**: Zero tolerance for incomplete execution or quality violations
- **NO DOUBTS**: Full investigation before action, evidence-based results

## Related Commands

- [/ollama](@/commands/ollama.md) - Local AI Ollama model management, installation and optimization
- [/gardener](@/commands/gardener.md) - GARDEN legacy knowledge repository management across 116 repos
- [/garden-explore](@/commands/garden-explore.md) - Explore GARDEN repositories for patterns and knowledge
- [/agents](@/commands/agents.md) - List and manage agent ecosystem with status monitoring
- [/commit](@/commands/commit.md) - Smart commit with quality gates and conventional format
- [/connect](@/commands/connect.md) - MCP server connection management across 14+ servers
