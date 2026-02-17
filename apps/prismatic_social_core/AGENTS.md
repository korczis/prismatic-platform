# Social Core - Agent Deployment Guide

**Version**: 0.1.0
**Last Updated**: 2026-01-26
**Status**: Production
**Domain**: Social

---

## Overview

Agent deployment patterns for **social_core**, social network core functionality.

---

## Primary Agents

| Agent | Authority | Use Case | Command |
|-------|-----------|----------|---------|
| **Social Coordinator** | DOMAIN | Social decisions | `/social` |
| **Core Expert** | TACTICAL | Implementation | `/code` |

---

## Deployment Patterns

```bash
/orchestrate "design social feature"
/code "implement core functionality"
/test "test social operations"
```

---

**Authority**: Social Coordinator
**Template Version**: 2.0.0

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](../../docs/ghl/README.md)
