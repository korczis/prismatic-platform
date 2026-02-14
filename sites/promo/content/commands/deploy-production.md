+++
title = "/deploy-production"
weight = 930
[extra]
category = "Operations"
description = "Production deployment to Fly.io with safety checks"
syntax = "/deploy-production [options]"
authority = "L4"
agent = "fly-io-deployment-agent"
status = "Production"
usage = "low"
+++

## Overview

**/deploy-production** is a production command in the **Operations** category of the Prismatic Platform. Production deployment to [Fly.io](@/glossary/fly-io.md) with safety checks

This command operates under the **L4** authority level and is executed by the `fly-io-deployment-agent` agent. It is part of the platform's 216-command slash command [registry](@/glossary/registry-otp.md), built on the [AIAD](@/glossary/aiad.md) (Autonomous Intelligence Agent Design) standard.

## Usage

```bash
/deploy-production [options]
```

## Authority & Access

| Property | Value |
|----------|-------|
| **Authority Level** | L4 |
| **Executing Agent** | `fly-io-deployment-agent` |
| **Status** | Production |
| **Usage Frequency** | Low |
| **Category** | Operations |

## Integration

This command integrates with the following platform components:

| Component | Relationship |
|-----------|-------------|
| [Prismatic Agents](@/glossary/prismatic-agents.md) | Executed by `fly-io-deployment-agent` agent |
| AIAD Registry | Command specification and discovery |
| [Quality Gates](@/glossary/quality-gates.md) | Pre/post execution quality validation |
| [Telemetry](@/glossary/telemetry.md) | Command execution [metrics](@/glossary/metrics.md) and event tracking |

## Doctrine Compliance

All commands operate under the **[NO MERCY, NO DOUBTS](@/glossary/no-mercy-no-doubts.md)** doctrine:

- **NO MERCY**: Zero tolerance for incomplete execution or quality violations
- **NO DOUBTS**: Full investigation before action, evidence-based results

## Related Commands

- [/agents](@/commands/agents.md) - List and manage agent ecosystem with status monitoring
- [/commit](@/commands/commit.md) - Smart commit with quality gates and conventional format
- [/connect](@/commands/connect.md) - MCP server connection management across 14+ servers
- [/code](@/commands/code.md) - Core coding implementation and feature development
- [/fix](@/commands/fix.md) - Bug fix implementation with mandatory [regression tests](@/capabilities/regression-tests.md)
- [/refactor](@/commands/refactor.md) - Safe refactoring with zero-regression guarantee
