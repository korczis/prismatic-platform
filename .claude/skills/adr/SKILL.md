---
name: adr
description: Architecture Decision Record lifecycle — create, validate, list, and track impact of ADRs under docs/adr/, and run the strategic design discussion that produces one. Use for any decision worth a written record (new dependency, storage backend, multi-tenancy model, cross-app contract change).
argument-hint: [create|list|validate|status|impact|report] [args]
---

# /adr — Architecture Decision Records

Thin wrapper over real, working mix tasks in `apps/prismatic/lib/mix/tasks/adr/`. 29 ADRs already
live under `docs/adr/`, and the template is at `docs/shared/templates/adr-template.md`. This skill
does not reimplement any of that — it decides *when* an ADR is warranted and drives the tasks.

## When an ADR is warranted

Write one for: new dependency with real blast radius (new datastore, new external service), a
storage/schema strategy affecting multiple apps, a cross-cutting contract change, or reversing an
earlier ADR. Skip it for: a single-module refactor, a bug fix, or a decision confined to one app
with no external contract.

## Commands (all real, all callable directly)

```bash
mix adr.create                                            # interactive wizard
mix adr.create --title "..." --category security --impact critical --non-interactive
mix adr.list                                               # all ADRs
mix adr.list --status accepted --category architecture
mix adr.list --search "authentication"
mix adr.list --format json

mix adr.validate                                           # validate all
mix adr.validate 32                                         # validate one, by number
mix adr.validate --strict                                   # fail on warnings, not just errors
mix adr.validate --fix                                      # auto-fix what's mechanical

mix adr.status 32 accepted
mix adr.status 32 superseded --superseded-by 33

mix adr.impact 32                                            # current impact on codebase
mix adr.impact 32 --baseline                                  # snapshot now, compare later
mix adr.impact 32 --compare

mix adr.report                                                # dashboard
mix adr.report --format html --output report.html
```

Categories: `security`, `performance`, `architecture`, `infrastructure`, `quality`,
`observability`, `deployment`, `development`, `ai_ml`, `integration`, `other`.
Statuses: `proposed`, `accepted`, `deprecated`, `superseded`, `rejected`, `draft`.

## Getting to a decision (the part before `mix adr.create`)

For a non-trivial decision, do the analysis before writing the record — the ADR documents a
decision already reasoned through, it doesn't replace the reasoning:

1. **State the problem** precisely: what forces the decision, what constraints are real
   (performance targets, existing schema, an app boundary that can't move).
2. **Generate 2–3 real options**, not a strawman and a winner. Ground each in this codebase —
   cite the module/app it would touch.
3. **Compare on the criteria that matter here**: correctness, operational cost, migration risk,
   how it interacts with the umbrella's existing `apps/*` boundaries. Skip generic scorecards that
   don't reflect an actual constraint.
4. For anything touching Elixir/OTP structure, storage, or LiveView, pull in the matching native
   subagent (`elixir-architect`, `ecto-storage-engineer`, `liveview-ui-engineer` — see
   `.claude/agents/`) rather than inventing a "council" of unnamed specialists.
5. Write the ADR with `mix adr.create`, fill in context/decision/consequences/alternatives, then
   `mix adr.validate --strict` before treating it as done.

## Cross-references an ADR should carry

- Affected modules: cite real paths (`apps/prismatic/lib/...`), not aspirational ones.
- Related commands/skills: link by name (`/doc`, `/session`), not by a registry entry that doesn't
  exist.
- If the decision reverses or narrows an earlier ADR, set `--superseded-by` and update the old
  one's status — don't leave two ADRs claiming the same ground.

## Rules

- No `Task` tool references — the current tool is `Agent`.
- No invented CI/pre-commit gate for ADR validation unless one is actually wired up — check
  `.githooks/pre-commit` before claiming `mix adr.validate` blocks anything.
- Every path or link in a generated ADR must exist or be explicitly marked as future work.
