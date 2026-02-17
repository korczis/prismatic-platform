---
name: ma-dashboard
description: Launch interactive M&A deal dashboard with real-time progress tracking
argument-hint: [DEAL-ID]
model: claude-sonnet-4-20250514
allowed-tools: Task, WebFetch, Read, Write, Edit, Bash, Grep, Glob
---

## Command Execution

Launching real-time M&A dashboard with Phoenix LiveView...

**Deal ID**: ${1:-all-active-deals}
**Dashboard URL**: http://localhost:4000/ma/dashboard/${1:-}
**Real-Time Updates**: ENABLED (15-second refresh)
**Access**: Browser-based with authentication

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](../../../docs/ghl/README.md)
