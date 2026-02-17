---
name: ma-report
description: Generate M&A deal reports with comprehensive findings and recommendations
argument-hint: [DEAL-ID] [report-type]
model: claude-sonnet-4-20250514
allowed-tools: Task, WebFetch, Read, Write, Edit, Bash, Grep, Glob
---

## Command Execution

Engaging M&A reporting system for comprehensive report generation...

**Deal ID**: $1
**Report Type**: ${2:-executive}
**Format**: PDF (default)
**Data Storage**: ENFORCED to data/presales/ma/deals/$1/06-reporting/
**Generation**: AUTOMATIC

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](../../../docs/ghl/README.md)
