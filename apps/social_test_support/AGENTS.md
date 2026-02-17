# Social Test Support - Agent Deployment Guide

**Version**: 0.1.0
**Last Updated**: 2026-01-26
**Status**: Production
**Domain**: Social

---

## Overview

Agent deployment patterns for **social_test_support**, test utilities.

---

## Primary Agents

| Agent | Authority | Use Case | Command |
|-------|-----------|----------|---------|
| **QA Coordinator** | DOMAIN | Test decisions | `/test` |
| **Test Expert** | TACTICAL | Implementation | `/code` |

---

## Deployment Patterns

```bash
/orchestrate "design test utility"
/code "implement test helper"
/test "test helper functionality"
```

---

**Authority**: QA Coordinator
**Template Version**: 2.0.0

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](../../docs/ghl/README.md)
