# Milestones

Planning plane for the milestone execution protocol: a milestone is an executable specification
(intent, scope, decisions, risks, acceptance, evidence, doctrine applicability, execution policy)
whose issues form a dependency DAG. GitLab stays the system of record; everything here is a typed
projection layer on top of it.

_Path: `apps/prismatic/lib/prismatic/milestones`_

## Navigation

- **Parent**: [prismatic/](../README.md)
- **Children**:
  - [execution/](./execution/README.md)
  - [spec/](./spec/README.md)
  - [gitlab/](./gitlab/README.md)

## Modules

- `Prismatic.Milestones.Attrs` — key-agnostic, atom-safe accessors for spec input
- `Prismatic.Milestones.Spec` — the milestone specification struct (decisions reuse
  `Prismatic.AIBridge.Decision`, acceptance reuses `AIAD.ExecutionPlan.AcceptanceCriteria`)
- `Prismatic.Milestones.IssueSpec` — the per-issue executable contract
- `Prismatic.Milestones.Doctrine` — doctrine applicability over the live pillar registry
- `Prismatic.Milestones.Graph` — issue dependency DAG (`:digraph`): cycles with paths, topological
  order, levels, ready/blocked computation, critical path
- `Prismatic.Milestones.Finding` — structured validation findings with stable codes
- `Prismatic.Milestones.Validator` — the milestone "compiler": findings, derived graph, ready work,
  autonomy verdict
- `Prismatic.Milestones.Render` — GitLab Markdown for milestone and issue descriptions
- `Prismatic.Milestones.Marker` — correlation marker and managed-region handling for idempotent
  projection and human-edit preservation
- `Prismatic.Milestones.Execution` — execution requirement derivation and executor candidate
  selection over `Prismatic.AIBridge.Provider` modules (seam only, no execution)
- `Prismatic.Milestones.Execution.Specification` — the provider-neutral execution specification
  handed to any executor (see [execution/](./execution/README.md))
- `Prismatic.Milestones.Telemetry` — `[:prismatic, :milestones, ...]` events

## Invariants

- No autonomous execution of an invalid milestone; no `ready` issue with an open `requires`.
- Dependencies are encoded in issue bodies (the project is on the GitLab free plan, which has no
  `blocks` links); `relates_to` links are navigation only.
- Specs are never rewritten by tooling; GitLab identities go to a sibling `<key>.gitlab.json` cache.

Design record: `docs/adrs/ADR-0112-milestone-execution-protocol.md`. Usage:
`docs/architecture/milestones/README.md`.

[Up to prismatic](../../../README.md)
