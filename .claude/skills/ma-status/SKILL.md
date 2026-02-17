---
name: ma-status
description: Check M&A deal status with progress, milestones, and risk summary
argument-hint: [DEAL-ID]
model: claude-sonnet-4-20250514
allowed-tools: Task, WebFetch, Read, Write, Edit, Bash, Grep, Glob
---

## Command Execution

Retrieving M&A deal status...

**Deal ID**: ${1:-all-active-deals}
**Detail Level**: Summary (use --detailed or --full for more)
**Real-Time Data**: ENABLED
**Export**: Optional (use --export)

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](../../../docs/ghl/README.md)
