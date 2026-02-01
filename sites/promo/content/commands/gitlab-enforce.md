+++
title = "/gitlab-enforce"
weight = 1570
[extra]
category = "GitLab"
description = "GitLab enforcement for compliance and workflow standards"
syntax = "/gitlab-enforce [options]"
authority = "L3"
agent = "brutal-gitlab-enforcer"
status = "Production"
usage = "medium"
+++

## Overview

**/gitlab-enforce** is a production command in the **GitLab** category of the Prismatic Platform. GitLab enforcement for compliance and workflow standards

This command operates under the **L3** authority level and is executed by the `brutal-gitlab-enforcer` agent. It is part of the platform's 216-command slash command registry, built on the AIAD (Autonomous Intelligence Agent Design) standard.

## Usage

```bash
/gitlab-enforce [options]
```

## Authority & Access

| Property | Value |
|----------|-------|
| **Authority Level** | L3 |
| **Executing Agent** | `brutal-gitlab-enforcer` |
| **Status** | Production |
| **Usage Frequency** | Medium |
| **Category** | GitLab |

## Integration

This command integrates with the following platform components:

| Component | Relationship |
|-----------|-------------|
| Prismatic Agents | Executed by `brutal-gitlab-enforcer` agent |
| AIAD Registry | Command specification and discovery |
| Quality Gates | Pre/post execution quality validation |
| Telemetry | Command execution metrics and event tracking |

## Doctrine Compliance

All commands operate under the **NO MERCY, NO DOUBTS** doctrine:

- **NO MERCY**: Zero tolerance for incomplete execution or quality violations
- **NO DOUBTS**: Full investigation before action, evidence-based results

## Related Commands

- [/gitlab-api](@/commands/gitlab-api.md) - GitLab API operations for project and repository management
- [/gitlab-auto-sync](@/commands/gitlab-auto-sync.md) - Automatic GitLab integration for all AIAD workflows
- [/gitlab-ci](@/commands/gitlab-ci.md) - GitLab CI/CD pipeline management and configuration
- [/agents](@/commands/agents.md) - List and manage agent ecosystem with status monitoring
- [/commit](@/commands/commit.md) - Smart commit with quality gates and conventional format
- [/connect](@/commands/connect.md) - MCP server connection management across 14+ servers
