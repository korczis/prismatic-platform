+++
title = "/investigate"
weight = 590
[extra]
category = "Intelligence"
description = "Launch comprehensive OSINT investigation across 121+ sources"
syntax = "/investigate [options]"
authority = "L3+"
agent = "sig-osint-commander"
status = "Production"
usage = "high"
+++

## Overview

**/investigate** is a production command in the **Intelligence** category of the Prismatic Platform. Launch comprehensive [OSINT](@/glossary/osint.md) investigation across 121+ sources

This command operates under the **L3+** authority level and is executed by the `sig-osint-commander` agent. It is part of the platform's 216-command slash command [registry](@/glossary/registry-otp.md), built on the [AIAD](@/glossary/aiad.md) (Autonomous Intelligence Agent Design) standard.

## Usage

```bash
/investigate [options]
```

## Authority & Access

| Property | Value |
|----------|-------|
| **Authority Level** | L3+ |
| **Executing Agent** | `sig-osint-commander` |
| **Status** | Production |
| **Usage Frequency** | High |
| **Category** | Intelligence |

## Integration

This command integrates with the following platform components:

| Component | Relationship |
|-----------|-------------|
| [Prismatic Agents](@/glossary/prismatic-agents.md) | Executed by `sig-osint-commander` agent |
| AIAD Registry | Command specification and discovery |
| [Quality Gates](@/glossary/quality-gates.md) | Pre/post execution quality validation |
| [Telemetry](@/glossary/telemetry.md) | Command execution [metrics](@/glossary/metrics.md) and event tracking |

## Doctrine Compliance

All commands operate under the **[NO MERCY, NO DOUBTS](@/glossary/no-mercy-no-doubts.md)** doctrine:

- **NO MERCY**: Zero tolerance for incomplete execution or quality violations
- **NO DOUBTS**: Full investigation before action, evidence-based results

## Related Commands

- [/email-osint](@/commands/email-osint.md) - Email-based OSINT gathering with breach correlation and social profiling
- [/google-hacking](@/commands/google-hacking.md) - Google dorking and advanced search intelligence extraction
- [/osint-engines](@/commands/osint-engines.md) - Multi-engine OSINT source coordination and parallel querying
- [/agents](@/commands/agents.md) - List and manage agent ecosystem with status monitoring
- [/commit](@/commands/commit.md) - Smart commit with quality gates and conventional format
- [/connect](@/commands/connect.md) - MCP server connection management across 14+ servers
