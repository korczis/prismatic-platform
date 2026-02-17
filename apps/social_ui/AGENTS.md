# Social UI - Agent Deployment Guide

**Version**: 0.1.0
**Last Updated**: 2026-01-26
**Status**: Production
**Domain**: Social

---

## Overview

Agent deployment patterns for **social_ui**, social network UI.

---

## Primary Agents

| Agent | Authority | Use Case | Command |
|-------|-----------|----------|---------|
| **Web Architect** | DOMAIN | UI decisions | `/web` |
| **LiveView Expert** | TACTICAL | Implementation | `/code` |

---

## Deployment Patterns

```bash
/orchestrate "design social UI"
/code "implement LiveView component"
/test "test UI component"
```

---

**Authority**: Web Architect
**Template Version**: 2.0.0

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](../../docs/ghl/README.md)
