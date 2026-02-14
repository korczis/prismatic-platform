+++
title = "/commit"
weight = 870
[extra]
category = "Operations"
description = "Smart commit with quality gates and conventional format"
syntax = "/commit [options]"
authority = "L2+"
agent = "commit-coordinator"
status = "Production"
usage = "high"
+++

## Overview

**/commit** is a production command in the **Operations** category of the Prismatic Platform. Smart commit with [quality gates](@/glossary/quality-gates.md) and conventional format

This command operates under the **L2+** authority level and is executed by the `commit-coordinator` agent. It is part of the platform's 216-command slash command [registry](@/glossary/registry-otp.md), built on the [AIAD](@/glossary/aiad.md) (Autonomous Intelligence Agent Design) standard.

## Usage

```bash
/commit [options]
```

## Authority & Access

| Property | Value |
|----------|-------|
| **Authority Level** | L2+ |
| **Executing Agent** | `commit-coordinator` |
| **Status** | Production |
| **Usage Frequency** | High |
| **Category** | Operations |

## Integration

This command integrates with the following platform components:

| Component | Relationship |
|-----------|-------------|
| [Prismatic Agents](@/glossary/prismatic-agents.md) | Executed by `commit-coordinator` agent |
| AIAD Registry | Command specification and discovery |
| Quality Gates | Pre/post execution quality validation |
| [Telemetry](@/glossary/telemetry.md) | Command execution [metrics](@/glossary/metrics.md) and event tracking |

## Doctrine Compliance

All commands operate under the **[NO MERCY, NO DOUBTS](@/glossary/no-mercy-no-doubts.md)** doctrine:

- **NO MERCY**: Zero tolerance for incomplete execution or quality violations
- **NO DOUBTS**: Full investigation before action, evidence-based results

## Related Commands

- [/agents](@/commands/agents.md) - List and manage agent ecosystem with status monitoring
- [/connect](@/commands/connect.md) - MCP server connection management across 14+ servers
- [/livebook](@/commands/livebook.md) - Livebook integration for interactive [Elixir](@/glossary/elixir.md) notebooks
- [/code](@/commands/code.md) - Core coding implementation and feature development
- [/fix](@/commands/fix.md) - Bug fix implementation with mandatory [regression tests](@/capabilities/regression-tests.md)
- [/refactor](@/commands/refactor.md) - Safe refactoring with zero-regression guarantee
