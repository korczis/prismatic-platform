+++
title = "/guardrails"
weight = 1790
[extra]
category = "DevOps"
description = "CI/CD guardrails enforcement for deployment safety"
syntax = "/guardrails [options]"
authority = "L3"
agent = "cicd-guardrails-enforcer"
status = "Production"
usage = "medium"
+++

## Overview

**/guardrails** is a production command in the **DevOps** category of the Prismatic Platform. CI/CD guardrails enforcement for deployment safety

This command operates under the **L3** authority level and is executed by the `cicd-guardrails-enforcer` agent. It is part of the platform's 216-command slash command [registry](@/glossary/registry-otp.md), built on the [AIAD](@/glossary/aiad.md) (Autonomous Intelligence Agent Design) standard.

## Usage

```bash
/guardrails [options]
```

## Authority & Access

| Property | Value |
|----------|-------|
| **Authority Level** | L3 |
| **Executing Agent** | `cicd-guardrails-enforcer` |
| **Status** | Production |
| **Usage Frequency** | Medium |
| **Category** | DevOps |

## Integration

This command integrates with the following platform components:

| Component | Relationship |
|-----------|-------------|
| [Prismatic Agents](@/glossary/prismatic-agents.md) | Executed by `cicd-guardrails-enforcer` agent |
| AIAD Registry | Command specification and discovery |
| [Quality Gates](@/glossary/quality-gates.md) | Pre/post execution quality validation |
| [Telemetry](@/glossary/telemetry.md) | Command execution [metrics](@/glossary/metrics.md) and event tracking |

## Doctrine Compliance

All commands operate under the **[NO MERCY, NO DOUBTS](@/glossary/no-mercy-no-doubts.md)** doctrine:

- **NO MERCY**: Zero tolerance for incomplete execution or quality violations
- **NO DOUBTS**: Full investigation before action, evidence-based results

## Related Commands

- [/cicd-unified](@/commands/cicd-unified.md) - Unified CI/CD workflow actions for pipeline management
- [/agents](@/commands/agents.md) - List and manage agent ecosystem with status monitoring
- [/commit](@/commands/commit.md) - Smart commit with quality gates and conventional format
- [/connect](@/commands/connect.md) - MCP server connection management across 14+ servers
