# Prismatic GitLab Project Management Control Plane

**Version**: 1.0.0  
**Classification**: CANONICAL GOVERNANCE & DELIVERY OPERATING SYSTEM  
**Doctrine**: GITL v1.4.0 · NMND · ZERO · PERF · TACH · SEAL · SCTX  
**GitLab Project**: [`korczis/prismatic-platform`](https://gitlab.com/korczis/prismatic-platform) (ID: `74495585`)

---

## 1. Executive Summary

The **Prismatic GitLab Project Management Control Plane** is a deterministic, high-information delivery operating system built on native GitLab capabilities and repository-backed declarative configuration.

It replaces fragmented spreadsheets, manual status tracking, and chaotic board sprawl with a **single source of truth** that provides immediate situational awareness across engineering, due diligence, and OSINT capabilities.

```text
                    DOCUMENTATION (CLAUDE.md / AGENTS.md)
                                     │
                                     ▼
                       REQUIREMENTS / ADRs / SPECS
                                     │
                                     ▼
                      ACTIVE RELEASE MILESTONES
                                     │
                                     ▼
                      RFC-GRADE ISSUES (GITL v1.4.0)
                                     │
                 ┌───────────────────┼───────────────────┐
                 ▼                   ▼                   ▼
           SCOPED LABELS       RELATIONSHIPS          WEIGHTS
                 │                   │                   │
                 └───────────────────┼───────────────────┘
                                     ▼
                            CANONICAL WORKFLOW
                                     │
                 ┌───────────────────┼───────────────────┐
                 ▼                   ▼                   ▼
           6 FOCUSED BOARDS      METRICS & FLOW       DRIFT GATES
                 │                   │                   │
                 └───────────────────┼───────────────────┘
                                     ▼
                          MANAGEMENT DECISIONS
```

---

## 2. Fast Situational Awareness & Primary Commands

All project management operations are executable via the root `justfile` and python reconciler:

```bash
just pm-status   # Real-time PM situational awareness dashboard
just pm-metrics  # Deep flow metrics, lead time, throughput, WIP
just pm-plan     # Reconcile & preview remote board/label mutations (dry-run)
just pm-apply    # Idempotently apply declarative project management spec
just pm-drift    # Automated drift detection gate (exits 1 on drift)
just pm-test     # Execute unit and integration tests (0.002s)
```

---

## 3. Canonical Board Topology (6 High-Information Views)

| # | Board Name | Question Answered | Target Audience | Key Dimension |
|---|---|---|---|---|
| **01** | [**`01 · Flow (Execution)`**](https://gitlab.com/korczis/prismatic-platform/-/boards/11571379) | *What is currently being worked on and where is work queued?* | Engineering, Autonomous Agents | Workflow (`status/*`) |
| **02** | [**`02 · Priorities (Command)`**](https://gitlab.com/korczis/prismatic-platform/-/boards/11571380) | *What is the next most critical item to implement or unblock?* | Release Engineer, Architect | Urgency (`priority/*`) |
| **03** | [**`03 · Delivery (Release Waves)`**](https://gitlab.com/korczis/prismatic-platform/-/boards/11571387) | *How is feature and fix delivery progressing through verification?* | Project Manager, Stakeholders | Conventional Type (`type/*`) |
| **04** | [**`04 · Blockers & Risks`**](https://gitlab.com/korczis/prismatic-platform/-/boards/11571382) | *What is blocking delivery or at risk of stalling release?* | Doctrine Auditor, Release Lead | Blockers (`P0`/`P1`/WIP) |
| **05** | [**`05 · Review & Integration`**](https://gitlab.com/korczis/prismatic-platform/-/boards/11571383) | *What work is implemented and waiting on review or merge?* | Reviewers, Security Auditor | Pre-merge (`review`/`verification`) |
| **06** | [**`06 · Workstreams (Scope)`**](https://gitlab.com/korczis/prismatic-platform/-/boards/11571384) | *How is workload distributed across architecture subsystems?* | Domain Specialists, Architects | Subsystems (`scope/*`) |

---

## 4. Documentation Index

- [`OPERATING_MODEL.md`](OPERATING_MODEL.md) — 12-dimensional canonical data model, ownership, and planning rules.
- [`WORKFLOW.md`](WORKFLOW.md) — State transitions, Definition of Ready, Definition of Done, and WIP policy.
- [`BOARDS.md`](BOARDS.md) — Detailed board specifications, entry/exit criteria, and anti-patterns.
- [`METRICS.md`](METRICS.md) — Formulas, target SLOs, action triggers, and DORA capability gating.
- [`ANALYTICS.md`](ANALYTICS.md) — Question-to-view mapping, lead time analysis, and GitLab tier matrices.
- [`RUNBOOK.md`](RUNBOOK.md) — Daily execution, weekly sprint planning, and operator recovery.
- [`PORTABILITY.md`](PORTABILITY.md) — Multi-environment deployment, self-managed GitLab, and fresh project bootstrapping.

---

## 5. Declarative Repository Configuration Source

All configurations are stored declaratively in `config/gitlab/project-management/`:

```text
config/gitlab/project-management/
├── boards.yml     # Canonical board definitions & list configurations
├── boards.json    # Machine-readable companion
├── labels.yml     # Standardized GITL label taxonomy & colors
├── labels.json    # Machine-readable companion
├── workflow.yml   # Workflow transitions, DoR, DoD, and WIP limits
├── workflow.json  # Machine-readable companion
├── metrics.yml    # Metrics catalog, formulas, and dashboards
└── metrics.json   # Machine-readable companion
```
