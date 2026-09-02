# Canonical Project Management Boards Catalog

**Version**: 1.0.0  
**Classification**: GITLAB BOARDS SPECIFICATION  
**Doctrine**: GITL v1.4.0 · NMND · ZERO · PERF · SCTX

---

## 1. Board Topology Overview

The Prismatic project management control plane provides **6 high-information boards**, each tailored to answer a distinct operational question without overlapping noise:

```text
┌──────────────────────────┐      ┌──────────────────────────┐
│  01 · Flow (Execution)   │      │ 02 · Priorities (Command)│
│  "What is active now?"   │      │ "What is next?"          │
└────────────┬─────────────┘      └────────────┬─────────────┘
             │                                 │
             ▼                                 ▼
┌──────────────────────────┐      ┌──────────────────────────┐
│03 · Delivery (Waves)     │      │ 04 · Blockers & Risks    │
│"How are waves shipping?" │      │ "What is stuck?"         │
└────────────┬─────────────┘      └────────────┬─────────────┘
             │                                 │
             ▼                                 ▼
┌──────────────────────────┐      ┌──────────────────────────┐
│05 · Review & Integration │      │ 06 · Workstreams (Scope) │
│"What is waiting on PRs?" │      │ "How is load balanced?"  │
└──────────────────────────┘      └──────────────────────────┘
```

---

## 2. Board 01 · Flow (Execution)

- **GitLab URL**: [Board 11571379](https://gitlab.com/korczis/prismatic-platform/-/boards/11571379)
- **Question Answered**: *What are we actually doing right now and where is work queued in the pipeline?*
- **Primary Audience**: Daily pair-programming sessions, autonomous AI agents, core engineers.
- **Lists / Columns**:
  1. `Open` (Backlog buffer)
  2. `status/todo` (Ready for development, WIP target: 15)
  3. `status/in-progress` (Active implementation, WIP target: 5)
  4. `status/review` (Code review & PR stage, WIP target: 5)
  5. `status/ready-for-verification` (Pre-merge test gate, WIP target: 5)
  6. `Closed` (Completed items)
- **Anti-Patterns**:
  - Leaving an issue in `status/in-progress` for > 5 days without updates.
  - Moving issues to `status/done` without linked test evidence.

---

## 3. Board 02 · Priorities (Command)

- **GitLab URL**: [Board 11571380](https://gitlab.com/korczis/prismatic-platform/-/boards/11571380)
- **Question Answered**: *What is the next most critical item to implement or unblock?*
- **Primary Audience**: Release Engineer, Lead Architect, Sprint Commander.
- **Lists / Columns**:
  1. `priority/P0` (Critical - Release Blocker / Catastrophic Defect)
  2. `priority/P1` (High - S1 Milestone Commitment)
  3. `priority/P2` (Medium - Standard Planned Backlog)
  4. `priority/P3` (Low - Nice to have / Opportunistic)
- **Anti-Patterns**:
  - P0 issues sitting untouched in backlog.
  - Elevating trivial tasks to P0 to skip the queue.

---

## 4. Board 03 · Delivery (Release Waves)

- **GitLab URL**: [Board 11571387](https://gitlab.com/korczis/prismatic-platform/-/boards/11571387)
- **Question Answered**: *How is feature and fix delivery progressing through verification?*
- **Primary Audience**: Project Manager, System Architect, Stakeholders.
- **Lists / Columns**:
  1. `type/feat` (New feature capabilities)
  2. `type/fix` (Defect corrections)
  3. `type/test` (Test harness, property tests, frozen fixtures)
  4. `type/security` (SEAL security & compliance)
  5. `type/doctrine` (23-pillar governance rule enforcement)
- **Anti-Patterns**:
  - Accumulating `type/feat` cards without corresponding `type/test` companion cards.

---

## 5. Board 04 · Blockers & Risks

- **GitLab URL**: [Board 11571382](https://gitlab.com/korczis/prismatic-platform/-/boards/11571382)
- **Question Answered**: *What is blocking delivery or at risk of stalling release?*
- **Primary Audience**: Doctrine Auditor, Release Lead, Lead Developer.
- **Lists / Columns**:
  1. `priority/P0` (Critical blockers)
  2. `priority/P1` (High risks)
  3. `status/in-progress` (Active work)
- **Anti-Patterns**:
  - Ignoring unassigned P0/P1 cards.
  - Relying on memory instead of native GitLab issue blocking links.

---

## 6. Board 05 · Review & Integration

- **GitLab URL**: [Board 11571383](https://gitlab.com/korczis/prismatic-platform/-/boards/11571383)
- **Question Answered**: *What work is implemented and waiting on code review, verification, or merge?*
- **Primary Audience**: Code Reviewer, Security Auditor, Test Engineer.
- **Lists / Columns**:
  1. `status/in-progress` (Pre-PR branch work)
  2. `status/review` (Open MR / Review requested)
  3. `status/ready-for-verification` (Approved / Pre-merge validation)
  4. `status/done-evidence-found` (Verified closure)
- **Anti-Patterns**:
  - Merging MRs without passing all CI stages (`mix check.ci`).

---

## 7. Board 06 · Workstreams (Scope)

- **GitLab URL**: [Board 11571384](https://gitlab.com/korczis/prismatic-platform/-/boards/11571384)
- **Question Answered**: *How is workload distributed across architecture subsystems?*
- **Primary Audience**: Subsystem Specialists, Platform Architects.
- **Lists / Columns**:
  1. `scope/core` (Core platform runtime)
  2. `scope/osint` (OSINT adapters & crawlers)
  3. `scope/web` (Phoenix LiveView & API)
  4. `scope/infrastructure` (CI/CD, Fly.io, git hooks)
  5. `scope/security` (Auth, secrets, SEAL boundaries)
  6. `scope/storage` (Ecto, Postgres, DuckDB, Kùzu)
  7. `scope/doctrine` (23-pillar governance compliance)
- **Anti-Patterns**:
  - Monopolizing attention on a single scope while core infrastructure starves.
