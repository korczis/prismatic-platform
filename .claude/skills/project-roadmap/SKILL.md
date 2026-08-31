---
name: project-roadmap
description: Planning hub — turns a rough idea into ranked options (brainstorm) or a scoped backlog item/roadmap into a dependency-ordered sprint plan. Use when asked to plan a feature, break down work into steps, or "brainstorm" an approach before building.
argument-hint: "[brainstorm <topic>]|<estimate-or-feature-description> [--sprints=N]"
allowed-tools: Agent, Read, Bash, Grep, Glob, Edit
---

# /project-roadmap — Planning Hub

Two phases of the same activity: generate and rank options (`brainstorm`), or turn an already-chosen
piece of work into an ordered, dependency-aware plan (`roadmap`, the default).

## Subcommand Routing

| Input | Scope |
|-------|-------|
| `/project-roadmap brainstorm <topic>` | **BRAINSTORM** below (absorbed from the former `brainstorm` skill) |
| `/project-roadmap <feature-or-problem>` | **ROADMAP** below (default) |

---

## BRAINSTORM (absorbed `brainstorm`)

For an open-ended "how should we approach X" question:

1. **Gather context**: grep the codebase for existing related patterns before proposing anything —
   an idea that ignores an existing implementation is not useful. Use `Grep`/`Glob` on the relevant
   `apps/*` directories.
2. **Generate options**: produce 3-5 concrete approaches, each with a one-line tradeoff summary
   (not a wall of prose per option).
3. **Rank**: order by effort vs. value, flag which options reuse existing code vs. require new
   modules.
4. **Ask, don't assume**: if the topic is genuinely ambiguous (multiple valid directions with very
   different scope), present the ranked list and let the user pick before proceeding to a roadmap.

Delegate the codebase sweep to the `Explore` agent when the topic spans many apps; keep the ranking
and tradeoff synthesis in your own response.

---

## ROADMAP (default)

For a scoped feature or backlog item that needs to become an ordered plan:

1. **Decompose** into steps small enough to be independently testable (a step should compile and
   pass its own tests before the next one starts).
2. **Order by dependency**, not by convenience — a step that another step's tests depend on comes
   first.
3. **Attach validation** to each step: which `mix test` target, which doctrine pillar
   (`mix check.doctrines --pillar <name>`), which manual check confirms it's actually done.
4. **Flag risk**: steps touching shared/critical paths (auth, billing, the commit gate itself) get
   called out explicitly, not buried in the list.
5. **Output** a short numbered plan — step, files touched, validation command. Not a multi-page
   ecosystem document; a plan a human can execute step by step.

If the plan is a coherent feature, refactor or program that should be tracked and executed as a
unit, do not create its issues by hand: hand the synthesis (decisions, rejected alternatives, scope,
acceptance criteria) to `/milestone propose <key>`, which compiles it into a validated GitLab
milestone with a dependency-linked issue DAG (`docs/architecture/milestones/README.md`).

If the work is large enough to need repository-wide doctrine coverage (typing, tests, docs across
many modules), hand off to the `/doctrine-mission` skill instead of expanding this plan indefinitely
— that is its explicit purpose, this skill is not a substitute for it.

## Rules

- Do not propose a step whose dependencies are still undecided — resolve ordering before writing
  the plan, don't leave TBDs inside the numbered list.
- Every step needs a concrete validation command, not "test thoroughly."
- Large, exhaustive, repository-wide missions belong to `/doctrine-mission`, not here.
