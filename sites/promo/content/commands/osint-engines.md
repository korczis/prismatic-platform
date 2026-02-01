+++
title = "/osint-engines"
weight = 620
[extra]
category = "Intelligence"
description = "Multi-engine OSINT source coordination and parallel querying"
syntax = "/osint-engines [options]"
authority = "L3"
agent = "osint-engine-coordinator"
status = "Production"
usage = "medium"
+++

## Overview

**/osint-engines** is a production command in the **Intelligence** category of the Prismatic Platform. Multi-engine OSINT source coordination and parallel querying

This command operates under the **L3** authority level and is executed by the `osint-engine-coordinator` agent. It is part of the platform's 216-command slash command registry, built on the AIAD (Autonomous Intelligence Agent Design) standard.

## Usage

```bash
/osint-engines [options]
```

## Authority & Access

| Property | Value |
|----------|-------|
| **Authority Level** | L3 |
| **Executing Agent** | `osint-engine-coordinator` |
| **Status** | Production |
| **Usage Frequency** | Medium |
| **Category** | Intelligence |

## Integration

This command integrates with the following platform components:

| Component | Relationship |
|-----------|-------------|
| Prismatic Agents | Executed by `osint-engine-coordinator` agent |
| AIAD Registry | Command specification and discovery |
| Quality Gates | Pre/post execution quality validation |
| Telemetry | Command execution metrics and event tracking |

## Doctrine Compliance

All commands operate under the **NO MERCY, NO DOUBTS** doctrine:

- **NO MERCY**: Zero tolerance for incomplete execution or quality violations
- **NO DOUBTS**: Full investigation before action, evidence-based results

## Related Commands

- [/investigate](@/commands/investigate.md) - Launch comprehensive OSINT investigation across 121+ sources
- [/email-osint](@/commands/email-osint.md) - Email-based OSINT gathering with breach correlation and social profiling
- [/google-hacking](@/commands/google-hacking.md) - Google dorking and advanced search intelligence extraction
- [/agents](@/commands/agents.md) - List and manage agent ecosystem with status monitoring
- [/commit](@/commands/commit.md) - Smart commit with quality gates and conventional format
- [/connect](@/commands/connect.md) - MCP server connection management across 14+ servers
