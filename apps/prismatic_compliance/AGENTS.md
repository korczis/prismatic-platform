# Prismatic Compliance - Agent Deployment Guide

**Version**: 0.1.0
**Last Updated**: 2026-01-26
**Status**: Production
**Domain**: Compliance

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

Agent deployment patterns for **prismatic_compliance**, compliance framework.

---

## Primary Agents

| Agent | Authority | Use Case | Command |
|-------|-----------|----------|---------|
| **Compliance Coordinator** | DOMAIN | Framework decisions | `/compliance` |
| **Legal Expert** | TACTICAL | Implementation | `/code` |

---

## Supported Frameworks

- NIS2 Directive
- Czech ZKB 264/2025 Sb.
- GDPR
- CER Law 266/2025 Sb.

---

## Deployment Patterns

```bash
/orchestrate "implement compliance framework"
/code "implement NIS2 checks"
/test "test compliance validation"
```

---

**Authority**: Compliance Coordinator
**Template Version**: 2.0.0

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](../../docs/ghl/README.md)
