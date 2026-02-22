# Social Agents - Agent Deployment Guide

**Version**: 1.0.0
**Last Updated**: 2026-02-07
**Status**: Active
**Domain**: Social Media Monitoring and Analysis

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

This document specifies agent deployment patterns for **social_agents**, the social media monitoring platform providing specialized agents per social network (Twitter/X, LinkedIn, Facebook, Instagram, Reddit, TikTok) for content analysis, sentiment tracking, and influencer monitoring.

---

## Agent Ecosystem

### Command Hierarchy

```
COSMIC CLEARANCE
       |
   ARCHER SUPREME
       |
 Social Intelligence Coord.
       |
  +----+----+----+
  |    |    |    |
Twitter LinkedIn Faceb. Senti-
Agent   Agent    Agent  ment
```

### Primary Agents

| Agent | Authority | Use Case | Command |
|-------|-----------|----------|---------|
| **ARCHER SUPREME** | COSMIC | Critical social monitoring failures | `/archer-supreme` |
| **Social Intelligence Coordinator** | DOMAIN | Multi-platform strategy | `/orchestrate` |
| **OSINT Analyst** | TACTICAL | Social profile investigation | `/investigate` |
| **Ghost Recon** | TACTICAL | Deep social network analysis | `/ghost-recon` |

---

## Deployment Patterns

### Pattern 1: Multi-Platform Monitoring

Deploy the social intelligence coordinator for simultaneous monitoring across 6 platforms with keyword tracking, sentiment analysis, and influencer identification.

### Pattern 2: Profile Analysis

Use the OSINT analyst pattern for deep profile analysis on specific platforms, combining content analysis with engagement metrics and influence scoring.

---

## Integration with Platform Agents

| Platform Agent | Integration Point | Purpose |
|---------------|-------------------|---------|
| `orchestrate` | Multi-platform coordination | Cross-platform social intelligence |
| `investigate` | Profile research | Social account investigation |
| `ghost-recon` | Network analysis | Social graph exploration |
| `code` | Agent implementation | New platform agent development |

---

## Related Documentation

- [Platform AGENTS.md](../../AGENTS.md) - Complete agent ecosystem
- [CLAUDE.md](./CLAUDE.md) - Architecture details
- [Prismatic Embodiment](../prismatic_embodiment/CLAUDE.md) - Community intelligence
- [Prismatic Influence](../prismatic_influence/CLAUDE.md) - Influence measurement

---

*Social Agents Agent Guide v1.0.0 | Prismatic Platform*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
