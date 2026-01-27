# Prismatic Bifurcation - Agent Deployment Guide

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

Agent deployment patterns for **prismatic_bifurcation**, DIL integration.

---

## Primary Agents

| Agent | Authority | Use Case | Command |
|-------|-----------|----------|---------|
| **Intelligence Coordinator** | DOMAIN | DIL decisions | `/dil` |
| **Envelope Expert** | TACTICAL | Implementation | `/code` |

---

## DIL System

- Decision envelope creation
- Evidence chain tracking
- Verification protocols
- Provenance management

---

## Deployment Patterns

```bash
/orchestrate "design DIL envelope"
/code "implement envelope handler"
/test "test envelope verification"
```

---

**Authority**: Intelligence Coordinator
**Template Version**: 2.0.0
