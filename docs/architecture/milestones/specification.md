# Milestone specification and issue contract

Source file: `.aiad/milestones/<key>.milestone.yaml` (YAML or JSON). Loaded by
`Prismatic.Milestones.Spec.Loader`, built by `Prismatic.Milestones.Spec.new/1`, compiled by
`Prismatic.Milestones.Validator`. `mix milestone.new <key>` writes a commented skeleton.

Keys may be strings or atoms; unknown enumeration values never become atoms — they are recorded as
structural problems and reported as `INVALID_FIELD` findings.

## Milestone

```yaml
schema_version: 1
key: ares-rate-limiting              # stable slug; correlation key in GitLab
title: "ARES adapter rate limiting"  # GitLab milestone title (exact match on reconcile)
due_date: 2026-10-15                 # optional ISO date
intent:
  problem: ...                       # required
  outcome: ...                       # required — what must become true
scope:
  included: [...]                    # warning when empty
  excluded: [...]                    # rendered as Non-Goals
decisions:                           # Prismatic.AIBridge.Decision
  - id: D-001
    question: ...
    decision: ...
    rationale: ...
    alternatives: [...]              # rejected alternatives — dissent is kept, not averaged away
    evidence: [...]
    status: accepted                 # proposed (default when absent) | accepted | superseded | rejected
    supersedes: D-000                # optional
assumptions: [...]
risks:
  - id: R-001
    description: ...
    mitigation: ...
    severity: medium                 # low | medium | high
acceptance:                          # milestone exit criteria (AIAD.ExecutionPlan.AcceptanceCriteria)
  - priority: must                   # must | should | could
    description: ...
    verification: "mix test ..."     # missing → UNVERIFIABLE_ACCEPTANCE_CRITERION (blocks autonomy)
evidence:
  - kind: test_run                   # test_run | command_output | gitlab_link | document | benchmark | screenshot | review
    description: ...
doctrine:
  universal: [zero, seal, ...]       # optional; default derived from the check.precommit alias
  applicable: [docs, otel]
  not_applicable:
    fllm: "No UI change"             # every waiver needs a rationale
execution:
  autonomy: 1                        # 0..3, see autonomy.md
  max_parallelism: 2
  escalate_on: ["new production dependency"]
issues: [...]                        # see below
metadata:
  source: "path or URL of the synthesis"
  revision: 1                        # bump to regenerate managed regions in GitLab
  authors: [...]
```

## Issue contract

```yaml
- key: token-bucket                  # stable within the spec; used by requires/relates/supersedes
  title: "feat(osint): add a per-host token bucket rate limiter"   # < 100 chars (GITL)
  kind: implementation               # implementation | investigation | documentation | validation | decision | infrastructure
  type: feat                         # GITL type/<type>: feat fix refactor docs test chore perf security doctrine
  scope_label: osint                 # GITL scope/<label> (warning when missing)
  priority: P1                       # P0..P3 → priority/<P>
  objective: ...                     # required — what must become true when closed
  context: ...                       # optional
  current_state: ...                 # optional, with evidence
  desired_state: ...                 # optional
  scope: {included: [...], excluded: [...]}
  requires: [adr]                    # hard dependencies; must be done before this issue is ready
  relates: [...]                     # soft relation (relates_to link only)
  supersedes: [old-key]              # old issue is no longer executable; its dependents follow this one
  discovered_from: other-key         # provenance of L1 replanning
  decisions: [D-001]                 # decision ids this issue depends on; proposed ones block it
  constraints: [...]
  acceptance:                        # required for executable kinds
    - priority: must
      description: "… measurable when PERF applies (a number with a unit)"
      verification: "mix test …"
  validation: ["mix test …"]         # implementation/infrastructure: missing → warning, blocks autonomy
  regression: [...]
  evidence: [...]
  risks: [...]
  doctrine: {applicable: [...], not_applicable: {perf: "…"}}   # overrides the milestone per pillar
  execution:
    capabilities: [implement, modify_repository]   # Execution.known_capabilities/0
    autonomy: 1                      # may only lower the milestone policy
  estimate_minutes: 180
  labels: [...]                      # extra GitLab labels (never removed by the projection)
```

Proportionality: only `key`, `title`, `objective` and acceptance criteria (executable kinds) are
errors when missing. An implementation or infrastructure issue without `validation` commands is
still a valid spec but raises `MISSING_VALIDATION_COMMAND` (warning), which blocks the autonomy
verdict and fails `mix milestone.validate --strict`. Empty optional sections are omitted from the
rendered GitLab body.

## Dependency semantics

| Relation | Effect on readiness | Effect in GitLab |
|---|---|---|
| `requires` | issue is blocked until every required key is `done` | `## Dependencies` line + `relates_to` link |
| `relates` | none | `## Dependencies` line |
| `supersedes` | superseded issue is never ready; `requires` pointing at it are redirected to the superseder (`SUPERSEDED_DEPENDENCY` info) | `## Dependencies` line |
| `decisions` | blocked while any referenced decision is `proposed` | `## Dependencies` line with the decision status |
| `discovered_from` | none (provenance) | `## Dependencies` line |

Graph rules (`Prismatic.Milestones.Graph`): unknown keys → `UNKNOWN_DEPENDENCY`; an issue requiring
itself → `SELF_DEPENDENCY`; cycles → `DAG_CYCLE` with the path (`a -> b -> a`); duplicate keys →
`DUPLICATE_ISSUE_KEY`. Order and levels respect the specification's order among issues whose
requirements are already placed. `critical_path/1` is the longest chain.

```text
ready(issue) = open(issue)
             ∧ ∀ dep ∈ requires(issue): done(dep)
             ∧ ¬ superseded(issue) ∧ ¬ in_cycle(issue) ∧ ¬ missing_dependency(issue)
             ∧ ∀ d ∈ decisions(issue): status(d) ≠ proposed
             ∧ ¬ status/blocked(issue)          # human block in GitLab
```

## Machine-readable output

`mix milestone.validate <key> --format json` emits `Prismatic.Milestones.Validation.to_map/1`:
`valid`, `summary`, `autonomy {verdict, level, reasons}`, `findings [{code, severity, path, message,
data}]`, `graph {order, levels, cycles, critical_path, edges}`, `ready`, `blocked {key: [reasons]}`,
`done`, `doctrine {milestone, issues}`.
