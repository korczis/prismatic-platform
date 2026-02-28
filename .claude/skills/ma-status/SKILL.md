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

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
