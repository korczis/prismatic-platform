+++
title = "/gitlab-api"
weight = 1540
[extra]
category = "GitLab"
description = "GitLab API operations for project and repository management"
syntax = "/gitlab-api [options]"
authority = "L2+"
agent = "gitlab-api-specialist"
status = "Production"
usage = "medium"
+++

## Overview

**/gitlab-api** is a production command in the **GitLab** category of the Prismatic Platform. GitLab API operations for project and repository management

This command operates under the **L2+** authority level and is executed by the `gitlab-api-specialist` agent. It is part of the platform's 216-command slash command registry, built on the AIAD (Autonomous Intelligence Agent Design) standard.

## Usage

```bash
/gitlab-api [options]
```

## Authority & Access

| Property | Value |
|----------|-------|
| **Authority Level** | L2+ |
| **Executing Agent** | `gitlab-api-specialist` |
| **Status** | Production |
| **Usage Frequency** | Medium |
| **Category** | GitLab |

## Integration

This command integrates with the following platform components:

| Component | Relationship |
|-----------|-------------|
| Prismatic Agents | Executed by `gitlab-api-specialist` agent |
| AIAD Registry | Command specification and discovery |
| Quality Gates | Pre/post execution quality validation |
| Telemetry | Command execution metrics and event tracking |

## Doctrine Compliance

All commands operate under the **NO MERCY, NO DOUBTS** doctrine:

- **NO MERCY**: Zero tolerance for incomplete execution or quality violations
- **NO DOUBTS**: Full investigation before action, evidence-based results

## Related Commands

- [/gitlab-auto-sync](@/commands/gitlab-auto-sync.md) - Automatic GitLab integration for all AIAD workflows
- [/gitlab-ci](@/commands/gitlab-ci.md) - GitLab CI/CD pipeline management and configuration
- [/gitlab-enforce](@/commands/gitlab-enforce.md) - GitLab enforcement for compliance and workflow standards
- [/agents](@/commands/agents.md) - List and manage agent ecosystem with status monitoring
- [/commit](@/commands/commit.md) - Smart commit with quality gates and conventional format
- [/connect](@/commands/connect.md) - MCP server connection management across 14+ servers
