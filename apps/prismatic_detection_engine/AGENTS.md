# Prismatic Detection Engine - Agent Deployment Guide

**Version**: 0.1.0
**Last Updated**: 2026-01-26
**Status**: Production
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

Agent deployment patterns for **prismatic_detection_engine**, pattern detection.

---

## Primary Agents

| Agent | Authority | Use Case | Command |
|-------|-----------|----------|---------|
| **Intelligence Coordinator** | DOMAIN | Detection decisions | `/detect` |
| **Pattern Expert** | TACTICAL | Implementation | `/code` |

---

## Deployment Patterns

```bash
/orchestrate "design detection pattern"
/code "implement pattern matcher"
/test "test detection accuracy"
```

---

**Authority**: Intelligence Coordinator
**Template Version**: 2.0.0

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](../../docs/ghl/README.md)
