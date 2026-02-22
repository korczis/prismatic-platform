# Prismatic Embodiment - Agent Deployment Guide

**Version**: 1.0.0
**Last Updated**: 2026-02-07
**Status**: Active
**Domain**: Community Intelligence and Social Analysis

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

This document specifies agent deployment patterns for **prismatic_embodiment**, the Community Embodiment Layer for analyzing community dynamics, presence patterns, reputation systems, trust networks, language adaptation, and ontology extraction with deliberate safety constraints preventing autonomous social manipulation.

---

## Agent Ecosystem

### Command Hierarchy

```
COSMIC CLEARANCE
       |
   ARCHER SUPREME
       |
Community Coordinator
       |
  +----+----+----+
  |    |    |    |
Commun. Trust  Reput. Language
Analyst Mapper Track  Adapter
```

### Primary Agents

| Agent | Authority | Use Case | Command |
|-------|-----------|----------|---------|
| **ARCHER SUPREME** | COSMIC | Critical analysis failures | `/archer-supreme` |
| **Community Coordinator** | DOMAIN | Community intelligence strategy | `/orchestrate` |
| **OSINT Recon Expert** | TACTICAL | Community OSINT gathering | `/investigate` |
| **Social Intelligence Agent** | TACTICAL | Social dynamics analysis | `/ghost-recon` |

---

## Deployment Patterns

### Pattern 1: Community Analysis

Deploy the community coordinator for comprehensive community intelligence: context loading, presence analysis, reputation tracking, trust network mapping, and ontology extraction. All operations are read-only.

### Pattern 2: Trust Network Mapping

Use the trust mapper pattern for identifying authority figures, building trust networks, and analyzing implicit trust relationships across community platforms.

---

## Integration with Platform Agents

| Platform Agent | Integration Point | Purpose |
|---------------|-------------------|---------|
| `orchestrate` | Multi-domain coordination | Community + influence + narrative analysis |
| `investigate` | Community research | Platform-specific intelligence |
| `code` | Analyzer implementation | New community analysis modules |
| `review` | Ethics review | Safety constraint validation |

---

## Related Documentation

- [Platform AGENTS.md](../../AGENTS.md) - Complete agent ecosystem
- [CLAUDE.md](./CLAUDE.md) - Architecture details
- [Prismatic Influence](../prismatic_influence/CLAUDE.md) - Influence measurement
- [Prismatic Narrative](../prismatic_narrative/CLAUDE.md) - Narrative layer

---

*Prismatic Embodiment Agent Guide v1.0.0 | Prismatic Platform*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
