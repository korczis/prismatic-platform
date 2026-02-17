# Prismatic OSINT Czech Legal - Agent Deployment Guide

**Version**: 0.1.0
**Last Updated**: 2026-01-26
**Status**: Production
**Domain**: OSINT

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

Agent deployment patterns for **prismatic_osint_czech_legal**, Czech legal intelligence.

---

## Primary Agents

| Agent | Authority | Use Case | Command |
|-------|-----------|----------|---------|
| **OSINT Coordinator** | DOMAIN | Legal intel | `/osint` |
| **Czech Legal Expert** | TACTICAL | Implementation | `/code` |

---

## Data Sources

- ARES, ISIR, Commercial Register
- InfoSoud, Czech Courts
- Land Registry, Executors

---

## Deployment Patterns

```bash
/orchestrate "design legal data extraction"
/code "implement registry adapter"
/test "test legal data accuracy"
```

---

**Authority**: OSINT Coordinator
**Template Version**: 2.0.0

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](../../docs/ghl/README.md)
