# Prismatic Storage Meilisearch - Agent Deployment Guide

**Version**: 0.1.0
**Last Updated**: 2026-01-26
**Status**: Production
**Domain**: Storage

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

Agent deployment patterns for **prismatic_storage_meilisearch**, search adapter.

---

## Primary Agents

| Agent | Authority | Use Case | Command |
|-------|-----------|----------|---------|
| **Storage Coordinator** | DOMAIN | Storage decisions | `/storage` |
| **Search Expert** | TACTICAL | Implementation | `/code` |

---

## Deployment Patterns

```bash
/orchestrate "design search integration"
/code "implement search adapter"
/test "test search queries"
```

---

**Authority**: Storage Coordinator
**Template Version**: 2.0.0

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](../../docs/ghl/README.md)
