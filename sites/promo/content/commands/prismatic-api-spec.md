+++
title = "/prismatic-api-spec"
weight = 1490
[extra]
category = "API"
description = "Generate and view OpenAPI 3.0 specification"
syntax = "/prismatic-api-spec [options]"
authority = "L2+"
agent = "elixir-core-specialist"
status = "Production"
usage = "low"
+++

## Overview

**/prismatic-api-spec** is a production command in the **API** category of the Prismatic Platform. Generate and view OpenAPI 3.0 specification

This command operates under the **L2+** authority level and is executed by the `elixir-core-specialist` agent. It is part of the platform's 216-command slash command registry, built on the AIAD (Autonomous Intelligence Agent Design) standard.

## Usage

```bash
/prismatic-api-spec [options]
```

## Authority & Access

| Property | Value |
|----------|-------|
| **Authority Level** | L2+ |
| **Executing Agent** | `elixir-core-specialist` |
| **Status** | Production |
| **Usage Frequency** | Low |
| **Category** | API |

## Integration

This command integrates with the following platform components:

| Component | Relationship |
|-----------|-------------|
| Prismatic Agents | Executed by `elixir-core-specialist` agent |
| AIAD Registry | Command specification and discovery |
| Quality Gates | Pre/post execution quality validation |
| Telemetry | Command execution metrics and event tracking |

## Doctrine Compliance

All commands operate under the **NO MERCY, NO DOUBTS** doctrine:

- **NO MERCY**: Zero tolerance for incomplete execution or quality violations
- **NO DOUBTS**: Full investigation before action, evidence-based results

## Related Commands

- [/prismatic-api-status](@/commands/prismatic-api-status.md) - Prismatic API auto-introspecting REST gateway status
- [/prismatic-api-endpoints](@/commands/prismatic-api-endpoints.md) - List all auto-discovered API endpoints from facade modules
- [/prismatic-api-rescan](@/commands/prismatic-api-rescan.md) - Trigger endpoint re-scan of all Prismatic facade modules
- [/agents](@/commands/agents.md) - List and manage agent ecosystem with status monitoring
- [/commit](@/commands/commit.md) - Smart commit with quality gates and conventional format
- [/connect](@/commands/connect.md) - MCP server connection management across 14+ servers
