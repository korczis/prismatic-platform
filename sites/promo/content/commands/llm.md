+++
title = "/llm"
weight = 1640
[extra]
category = "LLM Operations"
description = "Primary LLM operation management and orchestration"
syntax = "/llm [options]"
authority = "L2+"
agent = "llm-unified-orchestrator"
status = "Production"
usage = "medium"
+++

## Overview

**/llm** is a production command in the **LLM Operations** category of the Prismatic Platform. Primary LLM operation management and orchestration

This command operates under the **L2+** authority level and is executed by the `llm-unified-orchestrator` agent. It is part of the platform's 216-command slash command registry, built on the AIAD (Autonomous Intelligence Agent Design) standard.

## Usage

```bash
/llm [options]
```

## Authority & Access

| Property | Value |
|----------|-------|
| **Authority Level** | L2+ |
| **Executing Agent** | `llm-unified-orchestrator` |
| **Status** | Production |
| **Usage Frequency** | Medium |
| **Category** | LLM Operations |

## Integration

This command integrates with the following platform components:

| Component | Relationship |
|-----------|-------------|
| Prismatic Agents | Executed by `llm-unified-orchestrator` agent |
| AIAD Registry | Command specification and discovery |
| Quality Gates | Pre/post execution quality validation |
| Telemetry | Command execution metrics and event tracking |

## Doctrine Compliance

All commands operate under the **NO MERCY, NO DOUBTS** doctrine:

- **NO MERCY**: Zero tolerance for incomplete execution or quality violations
- **NO DOUBTS**: Full investigation before action, evidence-based results

## Related Commands

- [/local-llm](@/commands/local-llm.md) - Execute LLM requests using local providers with zero API cost
- [/openrouter](@/commands/openrouter.md) - OpenRouter LLM provider operations and management
- [/chatgpt-bridge](@/commands/chatgpt-bridge.md) - ChatGPT bridge operations for cross-LLM coordination
- [/code](@/commands/code.md) - Core coding implementation and feature development
- [/fix](@/commands/fix.md) - Bug fix implementation with mandatory regression tests
- [/refactor](@/commands/refactor.md) - Safe refactoring with zero-regression guarantee
