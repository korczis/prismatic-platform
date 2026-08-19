# EPIC 0 — Audit: Mix Tasks, Aliases, AI Tooling References

Read-only audit, 2026-08-19. The headline finding was re-verified independently by the
coordinator and is marked VERIFIED. It corrects an earlier claim made during this
session.

## Headline: 175 mix task files can never run — VERIFIED

`mix.exs:9` sets `apps_path: "apps"`. In an umbrella root, Mix **ignores
`elixirc_paths`**, so the root project compiles none of its own source. The
`elixirc_paths` definition at `mix.exs:229-230` and the comment at `mix.exs:228`
— *"Umbrella-level elixirc_paths - compile mix tasks from lib/"* — describe
behaviour that does not occur.

Verified by three controls against `_build`:

| Control | Source | Beam |
|---|---|---|
| Root-lib only | `lib/mix/tasks/quality.verdict.ex` | **absent** |
| Apps only | `apps/prismatic/lib/mix/tasks/quality/gates_fast.ex` | present |
| Collided name | — | only `_build/dev/lib/prismatic/ebin/Elixir.Mix.Tasks.Stats.beam` |

**Consequence:** all 175 files under `lib/mix/tasks/` are dead code, along with the
rest of root `lib/` (including all nine `lib/route_testing_supreme/*.ex` modules). Of
702 task files, **only 527 are real.**

### This corrects an earlier claim in this session

An earlier recon reported that root `lib` *is* compiled and therefore shadows the app
copy. That is backwards. The root copy never loads; the app copy always wins. Anyone
"fixing" a task under `lib/mix/tasks/` edits a file with no effect.

## 16 module-name collisions

Every duplicate `defmodule Mix.Tasks.*` — in each case only the `apps/` copy compiles:

`Aiad.Gates.Explain`, `Aiad.SixSigma` (**3-way**), `Benchmark`, `Evolution.Steroids`,
`Evolve`, `GitTrees`, `Health.Monitor`, `Livebook`, `Nmnd`, `Prismatic.Seed.Mendel`,
`Quality.CredoEnforce`, `Quality.Gates`, `Quality.GatesCi`, `Quality.Monitor`,
`Quantum.Status` (**both inside root lib** — a genuine same-project redefinition),
`Stats`.

`Mix.Tasks.Stats` is the sharpest case: the two copies do **semantically different
jobs** under one name — "Real-time platform statistics" versus "codebase statistics".

## Gates that invoke nonexistent tasks and swallow the failure

| Gate | Invokes | Exists? |
|---|---|---|
| `.githooks/pre-push:168` | `mix quality.gates.check` | **no** |
| `.githooks/pre-push:79` | `mix gitlab.sync` | **no** |
| `.githooks/pre-push:109` | `mix autoheal.baseline` | **no** |
| `.gitlab-ci/evolution.yml:123` | `mix quality.gates.check` | **no** |

All four are guarded by `||`, so the failure is discarded. `evolution.yml:123` sets
`QUALITY_DEGRADED=true` from a task that can never succeed. These gates report green
while running nothing.

Also broken: every `route.testing.supreme.*` alias (`mix.exs:746-757,766`) calls modules
that live only in root `lib/` and are never compiled, so `mix test.routes.comprehensive`,
`mix session.end.verify` and `mix enforce.routes` all raise `UndefinedFunctionError`.

## Seven competing quality-gate implementations — ~5,259 lines

| Implementation | Lines | Live? |
|---|---:|---|
| `apps/prismatic/lib/mix/tasks/quality/gates_fast.ex` | 427 | **yes** — the only one a real gate calls (`.githooks/pre-push:601`) |
| `apps/prismatic/lib/mix/tasks/quality/gates_supreme.ex` | 783 | no |
| `apps/prismatic/lib/mix/tasks/quality.gates_parallel.ex` | 728 | no |
| `apps/prismatic/lib/mix/tasks/quality/gates.ex` | 603 | no |
| `apps/prismatic/lib/mix/tasks/quality/gates_ci.ex` | 433 | no |
| `lib/mix/tasks/quality.gates.ex` | 1678 | **dead** (root lib) |
| `lib/mix/tasks/quality.gates_ci.ex` | 607 | **dead** (root lib) |

The wider `quality.*` namespace holds 68 files, including six `quality.credo.*` tasks
that are each thin `mix credo` wrappers.

An agent asked to "fix the quality gate" has a one-in-seven chance of picking the live
one — and for the 16 collided names, a 50/50 chance of editing an uncompiled copy.

## AI tooling references: 454 dangling mix tasks

Files whose command catalogue is essentially fictional:

| File | Dangling / total |
|---|---|
| `.claude/skills/deployment-operations.md` | **55 / 55** |
| `.claude/skills/emergency-operations.md` | **53 / 53** |
| `.claude/commands/README.md` | **18 / 18** |
| `.claude/skills/performance-optimization.md` | 65 / 67 |
| `.claude/skills/intelligence-infrastructure.md` | 44 / 46 |
| `.claude/skills/gitlab-operations.md` | 32 / 35 |

These are precisely the files an agent loads when asked to deploy or handle an
incident, and every command in them fails. `.claude/skills/cascade/SKILL.md:48`
compounds it by marking a nonexistent hook "**Available**".

Dangling hooks presented as runnable include `.githooks/install-cascade-hooks.sh`,
`.githooks/pre-commit-cascade`, `.githooks/post-checkout` and
`.githooks/prepare-commit-msg` — the last two shown inside "✅" success output.

**The correct pattern exists too**, and is worth preserving as the model:
`.claude/skills/doctrine-mission/SKILL.md:245` states plainly *"There is no
`mix doctrine.mission` or `just doctrine-mission` CLI, and none is planned."*

## Alias defects

- **`setup` ⇄ `dev.setup` fork loop.** `mix.exs:606` maps `setup` → `dev.setup`; `mix.exs:486` has `dev.setup` run `cmd mix setup`. Each iteration spawns a subprocess.
- **`docs: ["docs"]`** (`mix.exs:640`) — an alias shadowing the task with itself.
- **`check.precommit` and `check.ci` duplicate nine steps verbatim** (`:530-553` vs `:561-580`), including seven `validate-*.sh` shell-outs with the `cd ../..` hack repeated 14 times. Fixing one validator needs two edits — and the two have already diverged: `check.precommit` runs 8 doctrine pillars, `check.ci` runs 17, under the same nominal operation.
- `release.check` (`:669`) runs the full test suite twice, via `check.strict` and `test.all`.

## Duplicate-operation clusters

- **~11 statistics producers** across `stats`, `prismatic.stats.validate`, `stats.update_docs`, `docs/stats`, `evo_stats`, `darwin.stats`, `blog.stats`, `geonames.stats`, `osint_enrich.stats`.
- **16 docs generation/sync tasks** with no canonical, including three separate link-fixers.
- **`git_trees` has three implementations**: a 233-line bash script, a 1,176-line app task, and a 495-line dead root task — with ten `justfile` recipes wrapping it.
- `.gitlab-ci/integration.yml:129-326` runs `mix test` on **one file** across **ten jobs**, differing only by `--only` tag.

## Well-factored counter-example

`apps/prismatic/lib/mix/tasks/check/doctrines.ex` plus its 24 pillar modules is a single
source of truth, called consistently from `mix.exs:533`, `mix.exs:567` and four CI jobs.
This is the shape the rest should converge on.

## Open questions (stated, not guessed)

- UNKNOWN: the per-app `aliases()` bodies for the ~60 apps declaring them; possible
  additional shadowing of root aliases.
- UNKNOWN: whether `tmp/ci-local/merge-result-*/` (a full repo copy, 342 duplicate task
  files under `apps/prismatic` alone) is gitignored or ever compiled.
- The 147 single-word dangling references (`mix deploy`, `mix evolve`, …) were excluded
  as prose-ambiguous; 454 is the conservative dotted-only floor.
