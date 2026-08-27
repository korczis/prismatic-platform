---
name: tech-debt
description: Technical debt scanning, scoring and remediation planning — architecture debt, TODO/FIXME density, Process.sleep smells. Load for "what's the debt situation" or before scoping a cleanup sprint.
argument-hint: [scan | status | plan] [--module=X] [--format=json]
allowed-tools: Agent, Bash, Grep, Glob, Read, Edit, Write
version: 2.0.0
category: quality-assurance
---

<command-name>tech-debt</command-name>

# /tech-debt — Technical Debt Analysis & Planning

---

## Mode: SCAN — architecture debt detector

```bash
mix quality.debt                    # quick scan
mix quality.debt --full             # full scan + report
mix quality.debt --module X         # single module
mix quality.debt --format json      # machine-readable
mix quality.debt --trend            # trend vs prior scans
mix quality.debt --check-commit     # scope to staged changes
mix quality.debt --recommendations  # prioritized fix suggestions
```

This is the canonical task (`Mix.Tasks.Quality.Debt`, "Analyze architecture debt across the
codebase"). Use it as the primary source of truth over any ad-hoc grep.

---

## Mode: STATUS — quick counters

```bash
just debt-status
```

Computes a lightweight Quality Debt Points (QDP) score from compiler warning count, `# TODO` /
`# FIXME` counts, and `Process.sleep`/`:timer.sleep` occurrences across `lib/` and `apps/*/lib/`.
Cheap and fast — good for a before/after delta on a single PR, not a substitute for `mix
quality.debt --full`'s structural analysis.

```bash
just debt-scan     # attempts `mix quality.reconnaissance` — verify it exists before relying on
                    # this; the recipe itself no-ops with a warning if the task is unavailable
```

---

## Mode: PLAN — remediation roadmap

1. Run `mix quality.debt --full --recommendations` to get scored, prioritized items.
2. Group by category (architectural / code_quality / security / performance / testing /
   documentation) and by effort — cheap wins first, then the items blocking the most other work.
3. For each item: state the impact (what it blocks or slows), the estimated effort, and the
   concrete fix — not a vague "refactor this".
4. Cross-check `# TODO`/`# FIXME` markers against the NMND doctrine (`quality --strict` /
   `mix check.doctrines --pillar nmnd`) — those markers are themselves doctrine violations in
   `lib/` code, not just debt-tracker line items; see the `nmnd` skill for that enforcement path.

---

## What counts as debt here (repo-specific)

- Compiler warnings (`mix compile --force 2>&1 | grep -c 'warning:'`)
- `# TODO` / `# FIXME` markers in `lib/` — also blocked by NMND doctrine going forward
- `Process.sleep`/`:timer.sleep` in production code — usually a race-condition workaround masking
  a missing synchronization primitive
- Structural/architectural issues surfaced by `mix quality.debt` (god modules, deep coupling,
  duplicated responsibility)

## Rules

- Prefer `mix quality.debt` over ad-hoc greps for anything beyond a quick sanity count — it's the
  maintained, structural analyzer; hand-rolled greps drift out of sync with what actually matters.
- Don't invent dollar-cost or "developer-hours" estimates — report counts and structural findings;
  flag explicitly if a cost estimate was requested but is out of scope for this skill.
- A debt item is not "fixed" until the underlying scan (`mix quality.debt` / `just debt-status`)
  confirms the count went down — don't take a code change's word for it.
