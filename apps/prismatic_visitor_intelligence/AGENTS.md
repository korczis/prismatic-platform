# Prismatic Visitor Intelligence - Agent Deployment Guide

**Version**: 0.1.0
**Last Updated**: 2026-01-26
**Status**: Production
**Domain**: Intelligence

---

## Navigation

| Level | Document | Description |
|-------|----------|-------------|
| **Platform Agents** | [AGENTS.md](../../AGENTS.md) | Complete agent ecosystem |
| **Platform** | [CLAUDE.md](../../CLAUDE.md) | Platform documentation |

### App Documentation

| Document | Purpose |
|----------|---------|
| [README.md](./README.md) | User-facing overview |
| [CLAUDE.md](./CLAUDE.md) | Development guide |
| [AGENTS.md](./AGENTS.md) | Agent deployment (this file) |

---

## Overview

Agent deployment patterns for **prismatic_visitor_intelligence**, HAWKEYE processing.

---

## Primary Agents

| Agent | Authority | Use Case | Command |
|-------|-----------|----------|---------|
| **Visitor Intel Coordinator** | DOMAIN | Intelligence decisions | `/hawkeye` |
| **Broadway Expert** | TACTICAL | Implementation | `/code` |

---

## HAWKEYE System

- Broadway-based event ingestion
- GenStage enrichment coordination
- Flow-based parallel analytics
- Epistemic confidence scoring
- GDPR-compliant PII handling

---

## Deployment Patterns

```bash
/orchestrate "design ingestion pipeline"
/code "implement Broadway producer"
/test "test event processing"
```

---

**Authority**: Visitor Intel Coordinator
**Template Version**: 2.0.0

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
