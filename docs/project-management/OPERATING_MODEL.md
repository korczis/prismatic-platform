# Project Management Operating Model

**Version**: 1.0.0  
**Classification**: CANONICAL DELIVERY MODEL  
**Doctrine**: GITL v1.4.0 · NMND · ZERO · PERF · TACH · SEAL

---

## 1. The 12 Canonical Dimensions

Every piece of work in Prismatic Platform has exactly **one canonical representation**. Duplicate representations (e.g. status in a label AND in an issue description comment AND in a spreadsheet) are strictly forbidden.

| Dimension | Canonical Representation | Governance Standard |
|---|---|---|
| **WHAT** | GitLab Issue (Title < 100 chars + RFC Brief) | `scripts/gitl-create-issue.sh` (GITL v1.4.0) |
| **WHY** | `## Summary` & `## Problem Statement` | 22-section RFC-grade Brief |
| **WHEN** | GitLab Release Milestone | Pinned active release waves (`[REL-04]`..`[REL-08]`) |
| **STATE** | Scoped Workflow Label (`status/*`) | `workflow.yml` (Todo → In Progress → Review → Verification → Done) |
| **PRIORITY** | Scoped Priority Label (`priority/P0`..`P3`) | Critical P0 to Low P3 triage |
| **TYPE** | Scoped Type Label (`type/*`) | Conventional commit prefixes (`feat`, `fix`, `test`, etc.) |
| **SCOPE** | Scoped Subsystem Label (`scope/*`) | Architectural boundary (`core`, `osint`, `web`, `security`, etc.) |
| **OWNER** | GitLab Assignee (`@username`) | Work ownership and WIP accountability |
| **EFFORT** | GitLab Native Issue Weight | Fibonacci scale (1, 2, 3, 5, 8, 13) |
| **RISK** | `## Risk Assessment` & `priority/P0` | Impact analysis & rollback planning |
| **DEPENDENCY**| Native Issue Links (`blocks` / `is blocked by`) | DAG cycle prevention & blocker resolution |
| **EVIDENCE** | Git commit SHA, MR linkage, ExUnit test runs | NMND & TACH proof before closure |

---

## 2. Planning & Milestone Cadence

The platform operates on structured release milestones:

1. **`[REL-04] v1.0.0-rc1: Core Platform Hardening & 23-Pillar Doctrines`** (Due: 2026-09-30)
   - Zero stubs in `lib/`, compiler warning immunity, pre-commit hook validation.
2. **`[REL-05] v1.0.0-rc2: OSINT Intelligence Mesh & Czech Registries v1.0`** (Due: 2026-10-31)
   - Automated Czech crawlers (ARES, Justice, ISIR, ČÚZK), rate limiting, frozen fixtures.
3. **`[EPIST-01] NABLA & Logic Core: 3NL Prolog Formal Reasoning Engine`** (Due: 2026-11-15)
   - 3NL Prolog inference engine, Bayesian belief graphs, truth convergence.
4. **`[REL-06] v1.0.0-rc3: API Gateway, MCP Tooling & Agent Coordination`** (Due: 2026-11-30)
   - Dynamic OpenAPI 3.1 endpoints, Model Context Protocol stdio/HTTP server, devtools.
5. **`[REL-07] v1.0.0-ga: Production General Availability & Enterprise Perimeter`** (Due: 2026-12-31)
   - Full enterprise perimeter EASM, NIS2/ZKB compliance reporting, LiveView dashboards.
6. **`[REL-08] v1.1.0-backlog: Future Platform Evolution & Long-Term R&D`** (Due: 2027-06-30)
   - Forward-looking capabilities and architectural evolution.

---

## 3. Work Breakdown Hierarchy

```text
STRATEGIC RELEASE WAVE (Milestone)
            │
            ▼
    RFC-GRADE ISSUE (gitl-create-issue.sh, Score ≥ 90)
            │
            ▼
    ISOLATED WORKTREE (just wt-new <agent> <slug>)
            │
            ▼
    ATOMIC COMMITS (Refs: #NNN) + REGRESSION TESTS
            │
            ▼
    MERGE REQUEST (Closes #NNN) + CI VALIDATION
            │
            ▼
    VERIFIED DELIVERY (status/done-evidence-found)
```

---

## 4. Multi-Agent Coordination & Ownership

- **No Shared Working Directory**: Every non-trivial engineering task operates in an isolated Git worktree (`just wt-new`).
- **Claimed Paths**: Agents register path claims via `just wt-claim <paths>` to prevent parallel session collisions.
- **Evidence-Backed Closure**: Issues are never marked `Done` without linked verifiable test results and commit SHAs.
