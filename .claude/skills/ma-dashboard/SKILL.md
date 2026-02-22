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

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
