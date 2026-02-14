+++
title = "/session-compress"
weight = 1520
[extra]
category = "Session"
description = "Advanced session context compression with multi-session pattern detection"
syntax = "/session-compress [options]"
authority = "P0"
agent = "session-compressor-specialist"
status = "Production"
usage = "medium"
+++

## Overview

**/session-compress** is a production command in the **Session** category of the Prismatic Platform. Advanced session context compression with multi-session pattern detection

This command operates under the **P0** authority level and is executed by the `session-compressor-specialist` agent. It is part of the platform's 216-command slash command [registry](@/glossary/registry-otp.md), built on the [AIAD](@/glossary/aiad.md) (Autonomous Intelligence Agent Design) standard.

## Usage

```bash
/session-compress [options]
```

## Authority & Access

| Property | Value |
|----------|-------|
| **Authority Level** | P0 |
| **Executing Agent** | `session-compressor-specialist` |
| **Status** | Production |
| **Usage Frequency** | Medium |
| **Category** | Session |

## Integration

This command integrates with the following platform components:

| Component | Relationship |
|-----------|-------------|
| [Prismatic Agents](@/glossary/prismatic-agents.md) | Executed by `session-compressor-specialist` agent |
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
- [/session-track](@/commands/session-track.md) - Session tracking actions for GitLab integration and progress monitoring
- [/agents](@/commands/agents.md) - List and manage agent ecosystem with status monitoring
- [/commit](@/commands/commit.md) - Smart commit with quality gates and conventional format
- [/connect](@/commands/connect.md) - MCP server connection management across 14+ servers
