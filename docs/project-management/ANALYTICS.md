# Analytics & Situational Awareness Mapping

**Version**: 1.0.0  
**Classification**: OPERATIONAL ANALYTICS MAPPING  
**Doctrine**: GITL v1.4.0 · NMND · ZERO · PERF · SCTX

---

## 1. Decision Question → Best GitLab View

| Operational Question | Best GitLab View | CLI Command / Direct Link |
|---|---|---|
| *What is actively being coded right now?* | **`01 · Flow (Execution)`** | [Board 11571379](https://gitlab.com/korczis/prismatic-platform/-/boards/11571379) |
| *What should be picked up next?* | **`02 · Priorities (Command)`** | [Board 11571380](https://gitlab.com/korczis/prismatic-platform/-/boards/11571380) |
| *How are release waves progressing?* | **`03 · Delivery (Release Waves)`** | [Board 11571387](https://gitlab.com/korczis/prismatic-platform/-/boards/11571387) |
| *What is blocking delivery or stuck in WIP?* | **`04 · Blockers & Risks`** | [Board 11571382](https://gitlab.com/korczis/prismatic-platform/-/boards/11571382) |
| *What work is waiting on code review or merge?* | **`05 · Review & Integration`** | [Board 11571383](https://gitlab.com/korczis/prismatic-platform/-/boards/11571383) |
| *How is workload distributed across scopes?* | **`06 · Workstreams (Scope)`** | [Board 11571384](https://gitlab.com/korczis/prismatic-platform/-/boards/11571384) |
| *What is the full project situational overview?* | **CLI Situational Dashboard** | `just pm-status` |
| *What are our lead times, cycle times, and throughput?* | **CLI Flow Analytics** | `just pm-metrics` |
| *Is there any configuration drift in GitLab?* | **Drift Detection Engine** | `just pm-drift` |

---

## 2. GitLab Tier Capabilities & Graceful Degradation Matrix

| Feature / Capability | GitLab Free | GitLab Premium | GitLab Ultimate | Prismatic Fallback Mechanism |
|---|:---:|:---:|:---:|---|
| **Multiple Project Boards** | ✅ Available | ✅ Available | ✅ Available | Used natively (6 canonical boards) |
| **Label Lists on Boards** | ✅ Available | ✅ Available | ✅ Available | Used for workflow, priorities, types, scopes |
| **Milestone Lists on Boards** | ❌ Unavailable | ✅ Available | ✅ Available | Replaced with `type/*` delivery stage lists on board 03 |
| **Native Board WIP Limits** | ❌ Unavailable | ✅ Available | ✅ Available | Enforced via `workflow.yml` and `just pm-metrics` CLI |
| **Native Health Status** | ❌ Unavailable | ✅ Available | ✅ Available | Derived from `priority/P0` & `status/in-progress` aging |
| **Value Stream Analytics** | ⚠️ Default only | ✅ Custom stages | ✅ Custom stages | Calculated via `scripts/gitlab_pm_reconciler.py` |
| **DORA Metrics** | ❌ Unavailable | ⚠️ Partial | ✅ Full native | Derived from MRs, commits, releases, and CI API |
| **Group-Level Epics** | ❌ Unavailable | ✅ Available | ✅ Available | Scoped release milestones serve as strategic epics |
