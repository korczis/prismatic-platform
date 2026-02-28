# Prismatic Labs - Agent Deployment Guide

**Version**: 1.0.0
**Last Updated**: 2026-02-07
**Status**: Production Ready
**Domain**: Sandboxed Development Environments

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

This document specifies agent deployment patterns for **prismatic_labs**, the sandboxed development environment platform providing process-isolated session management, resource monitoring, and 4 lab types (playbook, blackboard, lean4, smalltalk) with comprehensive audit trails.

---

## Agent Ecosystem

### Command Hierarchy

```
COSMIC CLEARANCE
       |
   ARCHER SUPREME
       |
  Labs Coordinator
       |
  +----+----+----+
  |    |    |    |
Sandbox Session Resource Executor
Manager Manager Monitor  Engine
```

### Primary Agents

| Agent | Authority | Use Case | Command |
|-------|-----------|----------|---------|
| **ARCHER SUPREME** | COSMIC | Critical sandbox failures | `/archer-supreme` |
| **Labs Coordinator** | DOMAIN | Lab environment design | `/orchestrate` |
| **Elixir Architect** | TACTICAL | OTP supervision and process isolation | `/code` |
| **Security Expert** | TACTICAL | Sandbox security review | `/review` |

---

## Deployment Patterns

### Pattern 1: Lab Session Management

Deploy the labs coordinator for creating sandboxed sessions with process isolation, memory/CPU limits, classification levels, and real-time resource monitoring.

### Pattern 2: New Lab Type Extension

Use the executor engine pattern when adding new lab types: create an executor module, update SandboxManager, register the type, and add comprehensive tests.

---

## Integration with Platform Agents

| Platform Agent | Integration Point | Purpose |
|---------------|-------------------|---------|
| `orchestrate` | Session lifecycle coordination | Multi-session management workflows |
| `code` | Executor implementation | New lab type development |
| `test` | Sandbox testing | Session lifecycle and resource limit tests |
| `review` | Security review | Process isolation and audit trail validation |

---

## Related Documentation

- [Platform AGENTS.md](../../AGENTS.md) - Complete agent ecosystem
- [CLAUDE.md](./CLAUDE.md) - Architecture details
- [Prismatic Web](../prismatic_web/CLAUDE.md) - Web interface integration
- [Prismatic API](../prismatic_api/CLAUDE.md) - Auto-discovered REST endpoints

---

*Prismatic Labs Agent Guide v1.0.0 | Prismatic Platform*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
