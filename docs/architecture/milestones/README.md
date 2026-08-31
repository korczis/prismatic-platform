# Milestone Execution Protocol

**Status**: MVP (planning plane + GitLab projection implemented; autonomous execution is a seam)
**Decision record**: [ADR-0112](../../adrs/ADR-0112-milestone-execution-protocol.md)
**Code**: `apps/prismatic/lib/prismatic/milestones/` (`Prismatic.Milestones`) · `mix milestone.*` ·
skill `/milestone`

A milestone is an **executable specification**, not a due date with issues attached. This protocol
turns human intent and multi-model brainstorming into a validated specification whose issues form a
dependency DAG, projects it into GitLab — which remains the **system of record** — and derives what is
ready, what is blocked and why, and whether autonomous execution is allowed.

## Documents

| Concern | Document |
|---|---|
| Lifecycle, planes, invariants, runbook | this file |
| Milestone specification and issue contract (YAML schema, DAG semantics) | [specification.md](specification.md) |
| GitLab projection, reconciliation, idempotency, human-edit policy | [gitlab.md](gitlab.md) |
| Autonomy boundaries, validator findings, execution seam, provenance | [autonomy.md](autonomy.md) |

## Three planes

```text
PLANNING PLANE (Prismatic.Milestones)            CONTROL / RECORD PLANE (GitLab)
  spec (.aiad/milestones/<key>.milestone.yaml)     milestone · issues · labels · relates_to links
  Validator → findings, DAG, ready/blocked,   ⇄    commits / MRs referencing #iid
             autonomy verdict                     (source of truth for work state)
  Render → managed Markdown regions
                     │
                     ▼
EXECUTION PLANE (seam only today)
  Prismatic.Milestones.Execution: requirement per issue → eligible executors
  (modules implementing Prismatic.AIBridge.Provider); Execution.Specification = the
  provider-neutral contract handed over; no executor shipped, none faked
```

What Prismatic keeps besides GitLab, and what each is:

| Artifact | Kind | Written by |
|---|---|---|
| `.aiad/milestones/<key>.milestone.yaml` | **canonical specification** (human-authored, versioned by `metadata.revision`) | humans / agents via `/milestone propose` |
| GitLab milestone + issues | **canonical work state** | `mix milestone.sync --apply`, humans, executors |
| `.aiad/milestones/<key>.gitlab.json` | **projection cache** (identities only; safe to delete) | `mix milestone.sync --apply` |
| readiness, verdicts, drift | **derived**, computed at inspection time, never stored | `mix milestone.validate` / `inspect` |

## Lifecycle

```text
IDEA → BRAINSTORM → (opposition) → SYNTHESIS → PROPOSED (spec written)
     → VALIDATED (mix milestone.validate: errors 0)
     → PLANNED (mix milestone.sync --apply: GitLab milestone + issue DAG exist)
     → EXECUTING (ready issues worked in worktrees; issues closed with evidence)
     → CONVERGING (inspect --remote: remaining ready/blocked, drift, evidence gaps)
     → VALIDATING (milestone acceptance criteria verified; validation issue closed)
     → DONE (GitLab milestone closed by a human after the convergence audit)
```

Issue states are **derived**, not stored: `done` = GitLab issue closed (only a closed issue satisfies
a dependency); `in_progress` / `review` / `verifying` / `completed` = the `status/*` labels
(`completed` = an open issue labelled `status/done`); `blocked` = an open `requires` dependency, an
unresolved decision, a cycle, or a human `blocked` / `status/blocked` label; otherwise `ready`.
Readiness is never written back to GitLab as a label.

## Invariants (enforced by code)

- No projection of an invalid spec (`Projection.plan/3` refuses errors).
- No `ready` issue with an open `requires`, an unresolved decision it depends on, or a cycle.
- No duplicate issue or milestone on a sequential retry: every description carries a correlation
  marker; existing issues and the milestone are found by marker before anything is created. A lock
  file serialises applies from one checkout; concurrent applies from different machines are not
  protected.
- No silent loss of human text: content outside the managed region is preserved; edits inside it at
  the current revision are skipped and reported.
- No doctrine "compliance" without applicability: every wired pillar must be universal, applicable or
  waived with a rationale before autonomy is allowed; pillar names are validated against the live
  registry (`Prismatic.NCLB.Inventory.Pillars`).
- No numeric quality score: the verdict is derived from named findings.

## Runbook

```bash
mix milestone.new <key> --title "…"          # skeleton in .aiad/milestones/
$EDITOR .aiad/milestones/<key>.milestone.yaml
mix milestone.validate <key> [--doctrine] [--format json] [--strict]
mix milestone.sync <key> --bodies            # dry run: operations + rendered bodies, no mutation
mix milestone.sync <key> --apply             # create/update milestone, issues, labels, links; write cache
mix milestone.inspect <key> --remote         # status, DAG, ready/blocked, executors, evidence gaps, drift
# after execution progressed or the spec changed (bump metadata.revision):
mix milestone.sync <key> --apply             # idempotent; refreshes managed regions and derived labels
```

`just milestone-validate <key>`, `just milestone-inspect <key> [--remote]`, `just milestone-sync <key> [--apply]`
wrap the same tasks. GitLab access uses the canonical adapter configuration (`GITLAB_TOKEN`,
`GITLAB_PROJECT_ID`, optional `GITLAB_API_BASE`); a `401` means the token in `.envrc.local` is stale.

## Golden path

The first milestone compiled by this protocol is its own: `.aiad/milestones/milestone-execution-protocol.milestone.yaml`.
The unit-level golden path is `apps/prismatic/test/fixtures/milestones/ares_rate_limiting.milestone.yaml`
(6 issues, diamond dependency, an unresolved decision) exercised end to end — spec → validation →
DAG → GitLab dry-run → apply → reconcile — by `apps/prismatic/test/prismatic/milestones/` against an
in-memory GitLab double and by the adapter tests against `Req.Test` stubs.

## What is implemented, partial, or deferred

| Capability | State |
|---|---|
| Typed spec, issue contract, decisions (AIBridge), acceptance criteria (AIAD) | IMPLEMENTED |
| DAG: cycles with paths, missing/self dependencies, levels, ready/blocked, supersede, critical path | IMPLEMENTED |
| Validator with stable finding codes and autonomy verdict | IMPLEMENTED |
| Doctrine applicability over the live registry | IMPLEMENTED |
| GitLab preview / plan / idempotent apply / reconcile / drift / cache | IMPLEMENTED |
| `mix milestone.{new,validate,inspect,sync}`, `/milestone`, `just milestone-*` | IMPLEMENTED |
| Executor requirement + candidate selection (`Prismatic.AIBridge.Provider`) | INTERFACE READY |
| Provider-neutral execution specification + handoff request (`Execution.Specification`) | IMPLEMENTED, contract-tested against two mock providers; no real executor consumes it yet |
| Multi-model brainstorm → synthesis artifact | PARTIAL (skill procedure + `/project-roadmap brainstorm`; no machine-readable synthesis format yet) |
| Execution attempt record (issue, revision, executor, repo revision, result) | DEFERRED (candidates: `AIBridge.Handoff`/`GateResult`, `Prismatic.Agents.Schema.AgentExecution`) |
| Autonomous issue / milestone execution loop | DEFERRED until a real executor exists |
| GitLab `blocks` links | REJECTED (free plan; dependencies live in issue bodies + `relates_to`) |
