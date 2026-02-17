# Prismatic OSINT Sources - Agent Deployment Guide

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

Agent deployment patterns for **prismatic_osint_sources**, 120+ OSINT source adapters.

---

## Primary Agents

| Agent | Authority | Use Case | Command |
|-------|-----------|----------|---------|
| **OSINT Coordinator** | DOMAIN | Source decisions | `/osint` |
| **Adapter Expert** | TACTICAL | Implementation | `/code` |

---

## Source Categories

- Czech registries (ARES, ISIR, etc.)
- Network intelligence (Shodan, VirusTotal)
- Social media
- Business intelligence
- Threat intelligence

---

## Deployment Patterns

```bash
/orchestrate "design new source adapter"
/code "implement OSINT adapter"
/test "test adapter reliability"
```

---

**Authority**: OSINT Coordinator
**Template Version**: 2.0.0

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](../../docs/ghl/README.md)
