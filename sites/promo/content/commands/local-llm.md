+++
title = "/local-llm"
weight = 1650
[extra]
category = "LLM Operations"
description = "Execute LLM requests using local providers with zero API cost"
syntax = "/local-llm [options]"
authority = "L2+"
agent = "local-llm-coordinator"
status = "Production"
usage = "medium"
+++

## Overview

**/local-llm** is a production command in the **LLM Operations** category of the Prismatic Platform. Execute LLM requests using local providers with zero API cost

This command operates under the **L2+** authority level and is executed by the `local-llm-coordinator` agent. It is part of the platform's 216-command slash command registry, built on the AIAD (Autonomous Intelligence Agent Design) standard.

## Usage

```bash
/local-llm [options]
```

## Authority & Access

| Property | Value |
|----------|-------|
| **Authority Level** | L2+ |
| **Executing Agent** | `local-llm-coordinator` |
| **Status** | Production |
| **Usage Frequency** | Medium |
| **Category** | LLM Operations |

## Integration

This command integrates with the following platform components:

| Component | Relationship |
|-----------|-------------|
| Prismatic Agents | Executed by `local-llm-coordinator` agent |
| AIAD Registry | Command specification and discovery |
| Quality Gates | Pre/post execution quality validation |
| Telemetry | Command execution metrics and event tracking |

## Doctrine Compliance

All commands operate under the **NO MERCY, NO DOUBTS** doctrine:

- **NO MERCY**: Zero tolerance for incomplete execution or quality violations
- **NO DOUBTS**: Full investigation before action, evidence-based results

## Related Commands

- [/llm](@/commands/llm.md) - Primary LLM operation management and orchestration
- [/openrouter](@/commands/openrouter.md) - OpenRouter LLM provider operations and management
- [/chatgpt-bridge](@/commands/chatgpt-bridge.md) - ChatGPT bridge operations for cross-LLM coordination
- [/code](@/commands/code.md) - Core coding implementation and feature development
- [/fix](@/commands/fix.md) - Bug fix implementation with mandatory regression tests
- [/refactor](@/commands/refactor.md) - Safe refactoring with zero-regression guarantee
