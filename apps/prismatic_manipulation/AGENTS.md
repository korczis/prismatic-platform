# Prismatic Manipulation - Agent Deployment Guide

**Version**: 1.0.0
**Last Updated**: 2026-01-26
**Status**: Alpha
**Domain**: Intelligence

---

## Navigation

| Level | Document | Description |
|-------|----------|-------------|
| **Platform Agents** | [AGENTS.md](../../AGENTS.md) | Complete agent ecosystem |
| **Knowledge Index** | [KNOWLEDGE_INDEX.md](../../.claude/KNOWLEDGE_INDEX.md) | Documentation cross-reference |
| **Platform** | [CLAUDE.md](../../CLAUDE.md) | Platform documentation |

### App Documentation

| Document | Purpose |
|----------|---------|
| [README.md](./README.md) | User-facing overview |
| [CLAUDE.md](./CLAUDE.md) | Development guide |
| [AGENTS.md](./AGENTS.md) | Agent deployment (this file) |

---

## Overview

Agent deployment patterns for **prismatic_manipulation**, manipulation detection framework.

---

## Primary Agents

| Agent | Authority | Use Case | Command |
|-------|-----------|----------|---------|
| **Safety Coordinator** | DOMAIN | Detection decisions | `/detect` |
| **Pattern Expert** | TACTICAL | Implementation | `/code` |

---

## Ethical Variants

| Variant | Purpose | Authorization |
|---------|---------|---------------|
| WHITE | Detection, alerting | Default |
| GRAY | Research, simulation | IRB approval |
| BLACK | Forensics, hunting | Security clearance |

---

## Safety Gates

1. Authorization verification
2. Weaponization check
3. Trinity Gate
4. Rate limiting
5. Audit trail
6. Circuit breaker

---

## Deployment Patterns

```bash
/orchestrate "design detection pattern"
/code "implement pattern detector"
/test "test detection accuracy"
```

---

**Authority**: Safety Coordinator
**Template Version**: 2.0.0

**NO MERCY, NO DOUBTS** - Detection only. Never creation.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
