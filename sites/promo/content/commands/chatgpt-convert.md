+++
title = "/chatgpt-convert"
weight = 1690
[extra]
category = "LLM Operations"
description = "Convert content between LLM-specific formats and prompts"
syntax = "/chatgpt-convert [options]"
authority = "L2+"
agent = "chatgpt-prompt-engineer"
status = "Production"
usage = "low"
+++

## Overview

**/chatgpt-convert** is a production command in the **LLM Operations** category of the Prismatic Platform. Convert content between LLM-specific formats and prompts

This command operates under the **L2+** authority level and is executed by the `chatgpt-prompt-engineer` agent. It is part of the platform's 216-command slash command registry, built on the AIAD (Autonomous Intelligence Agent Design) standard.

## Usage

```bash
/chatgpt-convert [options]
```

## Authority & Access

| Property | Value |
|----------|-------|
| **Authority Level** | L2+ |
| **Executing Agent** | `chatgpt-prompt-engineer` |
| **Status** | Production |
| **Usage Frequency** | Low |
| **Category** | LLM Operations |

## Integration

This command integrates with the following platform components:

| Component | Relationship |
|-----------|-------------|
| Prismatic Agents | Executed by `chatgpt-prompt-engineer` agent |
| AIAD Registry | Command specification and discovery |
| Quality Gates | Pre/post execution quality validation |
| Telemetry | Command execution metrics and event tracking |

## Doctrine Compliance

All commands operate under the **NO MERCY, NO DOUBTS** doctrine:

- **NO MERCY**: Zero tolerance for incomplete execution or quality violations
- **NO DOUBTS**: Full investigation before action, evidence-based results

## Related Commands

- [/llm](@/commands/llm.md) - Primary LLM operation management and orchestration
- [/local-llm](@/commands/local-llm.md) - Execute LLM requests using local providers with zero API cost
- [/openrouter](@/commands/openrouter.md) - OpenRouter LLM provider operations and management
- [/code](@/commands/code.md) - Core coding implementation and feature development
- [/fix](@/commands/fix.md) - Bug fix implementation with mandatory regression tests
- [/refactor](@/commands/refactor.md) - Safe refactoring with zero-regression guarantee
