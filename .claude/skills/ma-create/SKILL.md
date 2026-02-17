---
name: ma-create
description: Create new M&A deal with complete initialization and workflow setup
argument-hint: [TARGET-COMPANY] [deal-value] [strategic-rationale]
model: claude-sonnet-4-20250514
allowed-tools: Task, WebFetch, Read, Write, Edit, Bash, Grep, Glob
---

## Command Execution

Engaging M&A Deal Manager for deal creation and workflow initialization...

**Target**: $1
**Deal Value**: ${2:-TBD}
**Strategic Rationale**: ${3:-To be defined}
**Timeline**: 90 days (default)
**Data Storage**: ENFORCED to data/presales/ma/deals/
**Workflow**: AUTOMATIC ACTIVATION

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](../../../docs/ghl/README.md)
