+++
title = "/session-track"
weight = 1530
[extra]
category = "Session"
description = "Session tracking actions for GitLab integration and progress monitoring"
syntax = "/session-track [options]"
authority = "MANDATORY"
agent = "session-gitlab-enforcer"
status = "Production"
usage = "high"
+++

## Overview

**/session-track** is a production command in the **Session** category of the Prismatic Platform. Session tracking actions for GitLab integration and progress monitoring

This command operates under the **MANDATORY** authority level and is executed by the `session-gitlab-enforcer` agent. It is part of the platform's 216-command slash command [registry](@/glossary/registry-otp.md), built on the [AIAD](@/glossary/aiad.md) (Autonomous Intelligence Agent Design) standard.

## Usage

```bash
/session-track [options]
```

## Authority & Access

| Property | Value |
|----------|-------|
| **Authority Level** | MANDATORY |
| **Executing Agent** | `session-gitlab-enforcer` |
| **Status** | Production |
| **Usage Frequency** | High |
| **Category** | Session |

## Integration

This command integrates with the following platform components:

| Component | Relationship |
|-----------|-------------|
| [Prismatic Agents](@/glossary/prismatic-agents.md) | Executed by `session-gitlab-enforcer` agent |
| AIAD Registry | Command specification and discovery |
| [Quality Gates](@/glossary/quality-gates.md) | Pre/post execution quality validation |
| [Telemetry](@/glossary/telemetry.md) | Command execution [metrics](@/glossary/metrics.md) and event tracking |

## Doctrine Compliance

All commands operate under the **[NO MERCY, NO DOUBTS](@/glossary/no-mercy-no-doubts.md)** doctrine:

- **NO MERCY**: Zero tolerance for incomplete execution or quality violations
- **NO DOUBTS**: Full investigation before action, evidence-based results

## Related Commands

- [/debrief](@/commands/debrief.md) - Comprehensive session debrief with platform state analysis and changelog detection
- [/rebrief](@/commands/rebrief.md) - Retrospective analysis of development activity across multiple sessions
- [/session-compress](@/commands/session-compress.md) - Advanced session context compression with multi-session pattern detection
- [/agents](@/commands/agents.md) - List and manage agent ecosystem with status monitoring
- [/commit](@/commands/commit.md) - Smart commit with quality gates and conventional format
- [/connect](@/commands/connect.md) - MCP server connection management across 14+ servers
