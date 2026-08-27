---
name: check
description: Fast pre-flight sanity check (compile + format, ~30s) before a bigger quality pass. Load when asked "does this still compile" or right before handing work off, not for a full quality gate — use the `quality` skill for that.
argument-hint: [--precommit | --ci]
allowed-tools: Bash, Grep, Read
version: 2.0.0
category: quality-assurance
---

<command-name>check</command-name>

# /check — Fast Pre-Flight Check

The cheapest possible signal that a change didn't break the build. Not a substitute for `quality`
(full compile+credo+test+doctrine) — this is the ~30-second check you run constantly while
iterating, before reaching for the heavier hub.

---

## Default: fast check (~30s)

```bash
just check           # alias: just c — compile + format check, read-only
mix check.fast        # what `just check` wraps: mix compile + mix format --check-formatted
```

Report PASS/FAIL per step. On a format failure, the fix is `mix format` (don't hand-edit
whitespace). On a compile failure, show the first error/warning with file:line.

---

## `--precommit`: what the git hook actually runs

```bash
just precommit         # = mix check.precommit
```

This is the canonical pre-commit command — `.githooks/pre-commit` calls it via `mix
check.precommit` as its Layer 2 (after a fast grep-based ZERO/SEAL scan). It runs, in order:
format check → `compile --warnings-as-errors --force` → `check.doctrines --changed --pillar
zero,seal,perf,hygiene,nmnd,tach,deps,rdme` → promo link/anchor/FOUC validators → a handful of
`scripts/validate-*.sh` ratchets → `truth.validate` (run last because it regenerates quality-dna
JSON, which would otherwise cause false-positive format failures on the next run).

Run this before committing anything non-trivial — it is strictly what will run in the hook, so a
local PASS here means the hook will not surprise you.

---

## `--ci`: full CI-equivalent (~5-10 min)

```bash
just ci                # = mix check.ci
```

Adds the full doctrine sweep (17 pillars via `check.doctrines`), `truth.validate --strict`,
`prismatic.stats.validate`, `check.consistency`, `credo --mute-exit-status` (advisory), and
`health.score --min 60` on top of everything `check.precommit` does, plus the broader test suite.
Run this before opening a merge request, not on every save.

---

## Escalation path

```
just check  (30s, constant loop)
   → just precommit  (before committing)
      → just ci  (before opening an MR)
         → the `quality` skill  (full report/fix/dead-code/deps/specs/types/patterns hub)
```

If `just check` passes but something still feels off (dead code, dependency rot, missing specs,
Dialyzer warnings, pattern-arity drift), that's out of this skill's scope — load `quality` instead.

## Rules

- Never claim "all checks pass" from `/check` alone if the actual gate is `check.precommit` or
  `check.ci` — name which tier you ran.
- `just check` is read-only; it does not fix anything. For fixes, use `quality fix`.
- This skill answers "is it safe to keep going / commit / open an MR right now", not "is the
  codebase healthy" — that broader question belongs to `quality report`.
