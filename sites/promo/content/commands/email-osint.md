+++
title = "/email-osint"
weight = 600
[extra]
category = "Intelligence"
description = "Email-based OSINT gathering with breach correlation and social profiling"
syntax = "/email-osint [options]"
authority = "L2+"
agent = "email-intelligence-specialist"
status = "Production"
usage = "medium"
+++

## Overview

**/email-[osint](@/glossary/osint.md)** is a production command in the **Intelligence** category of the Prismatic Platform. Email-based OSINT gathering with breach correlation and social profiling

This command operates under the **L2+** authority level and is executed by the `email-intelligence-specialist` agent. It is part of the platform's 216-command slash command [registry](@/glossary/registry-otp.md), built on the [AIAD](@/glossary/aiad.md) (Autonomous Intelligence Agent Design) standard.

## Usage

```bash
/email-osint [options]
```

## Authority & Access

| Property | Value |
|----------|-------|
| **Authority Level** | L2+ |
| **Executing Agent** | `email-intelligence-specialist` |
| **Status** | Production |
| **Usage Frequency** | Medium |
| **Category** | Intelligence |

## Integration

This command integrates with the following platform components:

| Component | Relationship |
|-----------|-------------|
| [Prismatic Agents](@/glossary/prismatic-agents.md) | Executed by `email-intelligence-specialist` agent |
| AIAD Registry | Command specification and discovery |
| [Quality Gates](@/glossary/quality-gates.md) | Pre/post execution quality validation |
| [Telemetry](@/glossary/telemetry.md) | Command execution [metrics](@/glossary/metrics.md) and event tracking |

## Doctrine Compliance

All commands operate under the **[NO MERCY, NO DOUBTS](@/glossary/no-mercy-no-doubts.md)** doctrine:

- **NO MERCY**: Zero tolerance for incomplete execution or quality violations
- **NO DOUBTS**: Full investigation before action, evidence-based results

## Related Commands

- [/investigate](@/commands/investigate.md) - Launch comprehensive OSINT investigation across 121+ sources
- [/google-hacking](@/commands/google-hacking.md) - Google dorking and advanced search intelligence extraction
- [/osint-engines](@/commands/osint-engines.md) - Multi-engine OSINT source coordination and parallel querying
- [/agents](@/commands/agents.md) - List and manage agent ecosystem with status monitoring
- [/commit](@/commands/commit.md) - Smart commit with quality gates and conventional format
- [/connect](@/commands/connect.md) - MCP server connection management across 14+ servers
