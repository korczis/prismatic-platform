# AI Drift Web - Agent Deployment Guide

**Version**: 1.0.0
**Last Updated**: 2026-02-07
**Status**: Active
**Domain**: AI Drift Monitoring Web Interface

---

## Navigation

| Level | Document | Description |
|-------|----------|-------------|
| **Platform Agents** | [AGENTS.md](../../AGENTS.md) | Complete agent ecosystem overview |
| **Knowledge Index** | [KNOWLEDGE_INDEX.md](../../.claude/KNOWLEDGE_INDEX.md) | Documentation cross-reference |
| **Agent Registry** | [AGENT_REGISTRY.md](../../.claude/AGENT_REGISTRY.md) | All agents with specifications |
| **Commands** | [COMMAND_REGISTRY.md](../../.claude/COMMAND_REGISTRY.md) | Slash commands |
| **Platform** | [CLAUDE.md](../../CLAUDE.md) | Platform documentation |

### App Documentation

| Document | Purpose |
|----------|---------|
| [README.md](./README.md) | User-facing overview |
| [CLAUDE.md](./CLAUDE.md) | Development guide |
| [AGENTS.md](./AGENTS.md) | Agent deployment (this file) |

---

## Overview

This document specifies agent deployment patterns for **ai_drift_web**, the Phoenix LiveView dashboard and REST API for the AI Drift monitoring system providing real-time drift visualization, alert management, and governance UI.

---

## Agent Ecosystem

### Command Hierarchy

```
COSMIC CLEARANCE
       |
   ARCHER SUPREME
       |
 Drift Dashboard Coord.
       |
  +----+----+
  |    |    |
LiveView  API   Auth
Expert  Expert  Guard
```

### Primary Agents

| Agent | Authority | Use Case | Command |
|-------|-----------|----------|---------|
| **ARCHER SUPREME** | COSMIC | Critical dashboard failures | `/archer-supreme` |
| **Drift Dashboard Coordinator** | DOMAIN | Dashboard and API design | `/orchestrate` |
| **LiveView Expert** | TACTICAL | Real-time UI components | `/code` |
| **API Spec Expert** | TACTICAL | OpenAPI endpoint design | `/code` |

---

## Deployment Patterns

### Pattern 1: LiveView Dashboard Development

Use the orchestrator for coordinating LiveView components with the core `ai_drift` business logic, ensuring real-time updates for drift alerts and governance decisions.

### Pattern 2: REST API Extension

When adding new API endpoints, use the code agent to generate controllers with OpenAPI specs, rate limiting, and authentication plugs.

---

## Integration with Platform Agents

| Platform Agent | Integration Point | Purpose |
|---------------|-------------------|---------|
| `orchestrate` | Dashboard coordination | Multi-component LiveView workflows |
| `code` | Controller generation | REST API and LiveView implementation |
| `test` | Endpoint testing | API contract and LiveView tests |
| `review` | Security review | Auth plug and rate limiter validation |

---

## Related Documentation

- [Platform AGENTS.md](../../AGENTS.md) - Complete agent ecosystem
- [CLAUDE.md](./CLAUDE.md) - Architecture details
- [AI Drift](../ai_drift/CLAUDE.md) - Core drift detection logic

---

*AI Drift Web Agent Guide v1.0.0 | Prismatic Platform*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
