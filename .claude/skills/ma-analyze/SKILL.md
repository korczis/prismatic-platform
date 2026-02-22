---
name: ma-analyze
description: Execute comprehensive M&A due diligence analysis across all domains
argument-hint: [DEAL-ID] [scope]
model: claude-sonnet-4-20250514
allowed-tools: Task, WebFetch, Read, Write, Edit, Bash, Grep, Glob
---

## Command Execution

Engaging M&A multi-domain specialist team for comprehensive due diligence...

**Deal ID**: $1
**Analysis Scope**: ${2:-full}
**Coordination Mode**: PARALLEL EXECUTION
**Expected Duration**: 3-4 weeks (full scope)
**Data Storage**: ENFORCED to data/presales/ma/deals/$1/02-due-diligence/
**Report Generation**: AUTOMATIC

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
