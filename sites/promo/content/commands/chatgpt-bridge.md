+++
title = "/chatgpt-bridge"
weight = 1670
[extra]
category = "LLM Operations"
description = "ChatGPT bridge operations for cross-LLM coordination"
syntax = "/chatgpt-bridge [options]"
authority = "L2+"
agent = "chatgpt-bridge-commander"
status = "Production"
usage = "low"
+++

## Overview

**/chatgpt-bridge** is a production command in the **LLM Operations** category of the Prismatic Platform. ChatGPT bridge operations for cross-LLM coordination

This command operates under the **L2+** authority level and is executed by the `chatgpt-bridge-commander` agent. It is part of the platform's 216-command slash command [registry](@/glossary/registry-otp.md), built on the [AIAD](@/glossary/aiad.md) (Autonomous Intelligence Agent Design) standard.

## Usage

```bash
/chatgpt-bridge [options]
```

## Authority & Access

| Property | Value |
|----------|-------|
| **Authority Level** | L2+ |
| **Executing Agent** | `chatgpt-bridge-commander` |
| **Status** | Production |
| **Usage Frequency** | Low |
| **Category** | LLM Operations |

## Integration

This command integrates with the following platform components:

| Component | Relationship |
|-----------|-------------|
| [Prismatic Agents](@/glossary/prismatic-agents.md) | Executed by `chatgpt-bridge-commander` agent |
| AIAD Registry | Command specification and discovery |
| [Quality Gates](@/glossary/quality-gates.md) | Pre/post execution quality validation |
| [Telemetry](@/glossary/telemetry.md) | Command execution [metrics](@/glossary/metrics.md) and event tracking |

## Doctrine Compliance

All commands operate under the **[NO MERCY, NO DOUBTS](@/glossary/no-mercy-no-doubts.md)** doctrine:

- **NO MERCY**: Zero tolerance for incomplete execution or quality violations
- **NO DOUBTS**: Full investigation before action, evidence-based results

## Related Commands

- [/llm](@/commands/llm.md) - Primary LLM operation management and orchestration
- [/local-llm](@/commands/local-llm.md) - Execute LLM requests using local providers with zero API cost
- [/openrouter](@/commands/openrouter.md) - OpenRouter LLM provider operations and management
- [/code](@/commands/code.md) - Core coding implementation and feature development
- [/fix](@/commands/fix.md) - Bug fix implementation with mandatory [regression tests](@/capabilities/regression-tests.md)
- [/refactor](@/commands/refactor.md) - Safe refactoring with zero-regression guarantee
