---
name: modernize
description: Platform-evolution planning hub — technology upgrades, duplication/consolidation analysis, legacy-component integration, and migration execution plans. Use when asked to upgrade a dependency/stack, deduplicate overlapping code, integrate an external/legacy system, or plan a zero-downtime migration.
argument-hint: "[consolidate|integrate|migrate] <target> [options]"
allowed-tools: Agent, Read, Write, Edit, Grep, Glob, Bash
---

# /modernize — Platform Evolution Hub

Four related planning activities for changing something that already works without breaking it.
All four produce a written plan first; none of them touches code without the user reviewing that
plan.

## Subcommand Routing

| Input | Scope |
|-------|-------|
| `/modernize <component> [--target=<stack>]` | **MODERNIZE** below (default) — upgrade guidance |
| `/modernize consolidate <target>` | **CONSOLIDATE** below (absorbed from the former `consolidate` skill) |
| `/modernize integrate <component>` | **INTEGRATE** below (absorbed from the former `integrate` skill) |
| `/modernize migrate <source> <target>` | **MIGRATE** below (absorbed from the former `migrate` skill) |

---

## MODERNIZE (default)

Technology/dependency upgrade guidance for a component that's still in active use but running an
old version or pattern:

1. Check the current version: `mix deps.get`, `mix hex.outdated`, or read the relevant `mix.exs`.
2. Read the target's changelog for breaking changes between current and proposed version.
3. Grep for every call site that would be affected (`grep -rn` on the module/function being
   changed) — an upgrade plan without a call-site count is a guess, not a plan.
4. Produce a step-by-step upgrade plan with a compile+test checkpoint after each step.

---

## CONSOLIDATE (absorbed `consolidate`)

For "these look like duplicates, can we merge them" work:

1. Confirm duplication with evidence, not vibes: `grep -rn "def <function_name>"` across the
   candidate modules, diff the implementations.
2. Identify the canonical implementation (usually the one with tests, or the one CDUP already
   protects — check `.githooks/pre-commit.d/48-cdup-component-duplication` for reserved names
   like `status_badge_class/1` before proposing a new canonical name).
3. Plan the merge: which callers need updating, which module gets deleted, what test coverage
   proves behavior didn't change.
4. This is planning only — the actual dedup follows the normal edit → test → `/commit` flow.

---

## INTEGRATE (absorbed `integrate`)

For bringing an external/legacy component into this platform without letting its patterns leak in:

1. Map the legacy component's public surface (its API, data shapes, side effects).
2. Decide the boundary pattern: a thin adapter module that translates the legacy shape into this
   platform's conventions (structs, `{:ok, _} | {:error, _}` returns) is almost always the right
   default — avoid spreading legacy data shapes past that one adapter.
3. Identify what the legacy component depends on that this platform doesn't have (database, env
   vars, external services) and flag those as prerequisites, not afterthoughts.
4. Output the adapter module skeleton + the list of call sites that will use it.

---

## MIGRATE (absorbed `migrate`)

For moving from one implementation/system to another (old table schema to new, old storage adapter
to new, etc.) where downtime or data loss is the risk:

1. State the rollback path FIRST — if step 3 of 6 fails, what un-does it. If there is no rollback
   path, say so explicitly and get it flagged before proceeding.
2. Plan the cutover as read-both/write-both → verify parity → write-new-only → remove-old, not a
   single atomic swap, unless the change is genuinely small enough for one commit.
3. Every step needs a validation command (`mix test`, a specific query, a health check) that proves
   it's safe to proceed to the next step.
4. Reference `docs/architecture/` for any existing migration policy documents before inventing a
   new pattern — search first: `grep -rl "migration" docs/architecture/`.

## Rules

- Every plan here is a plan, not an execution — implementation follows through the normal
  edit/test/`/commit` cycle once the user has reviewed it.
- Never claim a duplication, dependency, or call-site count without having grepped for it in this
  session.
- A migration plan without a stated rollback path is incomplete — say so rather than omitting it.
