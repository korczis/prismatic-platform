# Prismatic DD - Agent Deployment Guide

**Version**: 1.0.0
**Last Updated**: 2026-02-07
**Status**: Active
**Domain**: Due Diligence Investigation Platform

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

This document specifies agent deployment patterns for **prismatic_dd**, the entity-centric due diligence investigation platform with graph-based relationship modeling, case management, and BFS graph traversal for exploring entity connections.

---

## Agent Ecosystem

### Command Hierarchy

```
COSMIC CLEARANCE
       |
   ARCHER SUPREME
       |
Investigation Coordinator
       |
  +----+----+----+
  |    |    |    |
Entity Graph  Case  OSINT
Expert Expert Mgmt  Recon
```

### Primary Agents

| Agent | Authority | Use Case | Command |
|-------|-----------|----------|---------|
| **ARCHER SUPREME** | COSMIC | Critical investigation failures | `/archer-supreme` |
| **Investigation Coordinator** | DOMAIN | Due diligence strategy | `/orchestrate` |
| **OSINT Recon Expert** | TACTICAL | Entity intelligence gathering | `/investigate` |
| **Ghost Recon** | TACTICAL | Deep entity graph exploration | `/ghost-recon` |

---

## Deployment Patterns

### Pattern 1: Entity Investigation

Deploy the investigation coordinator for comprehensive due diligence workflows: entity creation (persons, companies), relationship mapping, case management, and graph traversal at configurable depth.

### Pattern 2: Graph Exploration

Use the ghost recon pattern for deep entity relationship discovery, BFS traversal across multi-hop connections, and hidden relationship identification.

---

## Investigation Commands

| Command | Purpose |
|---------|---------|
| `/investigate` | Launch entity investigation |
| `/ghost-recon` | Deep graph exploration |
| `/email-osint` | Email-based entity discovery |
| `/google-hacking` | Open source intelligence gathering |

---

## Integration with Platform Agents

| Platform Agent | Integration Point | Purpose |
|---------------|-------------------|---------|
| `orchestrate` | Investigation coordination | Multi-entity due diligence workflows |
| `investigate` | Entity research | Background checks and entity profiling |
| `ghost-recon` | Deep exploration | Hidden relationship discovery |
| `code` | Entity model implementation | New entity types and relationship types |

---

## Related Documentation

- [Platform AGENTS.md](../../AGENTS.md) - Complete agent ecosystem
- [CLAUDE.md](./CLAUDE.md) - Architecture details
- [DD Cases LiveView](../prismatic_web/lib/prismatic_web/live/dd/) - Web UI

---

*Prismatic DD Agent Guide v1.0.0 | Prismatic Platform*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
