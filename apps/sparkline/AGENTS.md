# Sparkline - Agent Deployment Guide

**Version**: 1.0.0
**Last Updated**: 2026-02-07
**Status**: Production Ready
**Domain**: Content Analysis SaaS Platform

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

This document specifies agent deployment patterns for **sparkline**, the content analysis SaaS platform providing epistemic virality analysis, Monte Carlo confidence intervals, vision analysis pipeline, multi-tenant workspaces, multi-provider billing (Stripe, LemonSqueezy, Dodo), and OpenAPI-driven REST API on port 4002.

---

## Agent Ecosystem

### Command Hierarchy

```
COSMIC CLEARANCE
       |
   ARCHER SUPREME
       |
Sparkline Coordinator
       |
  +----+----+----+
  |    |    |    |
Analy. Billing Vision Perim.
Engine System  Pipe.  Security
```

### Primary Agents

| Agent | Authority | Use Case | Command |
|-------|-----------|----------|---------|
| **ARCHER SUPREME** | COSMIC | Critical platform failures | `/archer-supreme` |
| **Sparkline Coordinator** | DOMAIN | Platform strategy and architecture | `/orchestrate` |
| **Analysis Expert** | TACTICAL | Virality scoring and Monte Carlo | `/code` |
| **Billing Expert** | TACTICAL | Multi-provider billing operations | `/code` |

---

## Deployment Patterns

### Pattern 1: Analysis Pipeline

Deploy the sparkline coordinator for end-to-end content analysis: epistemic framework scoring, Monte Carlo confidence intervals (90/95/99% CI), decision layer, and interpretation generation.

### Pattern 2: Billing Integration

Use the billing expert pattern for multi-provider payment processing, subscription management, credit ledger operations, and webhook signature verification across Stripe, LemonSqueezy, and Dodo.

---

## Integration with Platform Agents

| Platform Agent | Integration Point | Purpose |
|---------------|-------------------|---------|
| `orchestrate` | Full pipeline coordination | Analysis + billing + vision workflows |
| `code` | Component implementation | New analysis modes and billing providers |
| `test` | Contract testing | OpenAPI schema conformance |
| `review` | Security review | Auth, rate limiting, workspace isolation |

---

## Related Documentation

- [Platform AGENTS.md](../../AGENTS.md) - Complete agent ecosystem
- [CLAUDE.md](./CLAUDE.md) - Architecture details
- [Prismatic Perimeter](../prismatic_perimeter/CLAUDE.md) - Risk integration
- [Prismatic Compliance](../prismatic_compliance/CLAUDE.md) - Compliance frameworks

---

*Sparkline Agent Guide v1.0.0 | Prismatic Platform*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
