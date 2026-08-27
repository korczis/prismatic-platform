# EPIC 7 — Residual Execution Path Report

Read-only audit of `/Users/korczis/dev/prismatic-platform` (root repo), 2026-08-20.
Canonical graph read from the worktree `/Users/korczis/dev/prismatic-worktrees/claude-epic7-turnaround-20260820-172247`
(`apps/prismatic_dev/README.md`, `apps/prismatic_dev/lib/prismatic_dev/validation/profiles.ex`).

**Headline:** `apps/prismatic_dev` does not exist in the root repo (`ls apps/prismatic_dev` → No such file or directory),
and grepping `dev.validate` across `justfile`, `mix.exs`, `.githooks/pre-commit`, `.githooks/pre-push`, `scripts/ci/*.sh`
returns **zero hits**. Every execution path in the root repo today is therefore residual by definition.

Machine-readable records: `epic7-residual-paths.json` (88 records).

---

## 1. Counts by liveness

| Liveness | Count |
|---|---:|
| live | 67 |
| dead | 17 |
| docs-only | 2 |
| test-fixture | 2 |
| **total** | **88** |

## 2. Counts by proposed action

| Action | Count |
|---|---:|
| migrate → `mix dev.validate` | 49 |
| delete | 24 |
| keep (justified) | 15 |

## 3. Counts by cost band

| Cost | Count |
|---|---:|
| extreme | 15 |
| very_high | 17 |
| high | 19 |
| medium | 12 |
| low | 7 |
| none (dead/no-op) | 18 |

## 4. Counts by operation class × liveness

| Operation class | live | dead | docs-only | test-fixture |
|---|---:|---:|---:|---:|
| `mix compile` (any form) | 14 | 6 | 1 | 0 |
| `mix compile --force` specifically | 8 | 3 | 1 | 0 |
| `mix test` | 12 | 4 | 1 | 0 |
| `mix credo` | 6 | 2 | 1 | 0 |
| `mix format --check-formatted` | 6 | 1 | 1 | 0 |
| `mix check.doctrines` | 5 | 0 | 0 | 0 |
| `mix check.precommit` | 5 | 2 | 0 | 0 |
| `mix check.ci` / `check.strict` | 2 | 0 | 0 | 0 |
| `mix quality.gates*` | 4 | 2 | 1 | 0 |
| `mix deps.get` / `deps.compile` / `deps.audit` | 11 | 6 | 1 | 0 |
| `MIX_BUILD_PATH=` / `MIX_DEPS_PATH=` | 2 | 1 | 0 | 1 |
| `rm -rf _build` / `rm -rf deps` | 4 | 2 | 1 | 0 |
| `git worktree add/remove --force` | 1 | 0 | 0 | 0 |
| wrapper scripts (`quality-*.sh`, `local-gitlab-*`) | 9 | 6 | 0 | 1 |
| pure-grep gates (no build cost) | 3 | 36+ | 0 | 0 |
| `cache-manager.sh` / cache warm | 2 | 0 | 0 | 0 |
| `--no-verify` detection | 1 | 4 | 0 | 0 |

(Records span multiple classes; the table counts a record under each class it exercises.)

---

## 5. ANSWER 1 — Which hooks actually fire on `git commit` and `git push`?

`git config --get core.hooksPath` → `/Users/korczis/dev/prismatic-platform/.githooks`.
Git dispatches by **exact basename only**. `.githooks/` contains 30 executable files, of which
git will ever invoke exactly **four**: `pre-commit`, `commit-msg`, `post-commit`, `pre-push`.
There is **no** `post-checkout` file (only `post-checkout-trinity` and `post-checkout-wt-warn` → both dead).

### `git commit` — execution order

1. `.githooks/pre-commit` (163 lines) — fires.
   1. `:19-24` — install `pkill` trap for descendant BEAMs.
   2. `:38-42` — skip entirely if `MERGE_HEAD`/`REBASE_HEAD` (worktree-safe via `git rev-parse --git-path`).
   3. `:55-79` — **Layer 1**: inline grep ZERO/SEAL over staged `.ex/.exs`.
   4. `:94` — **Layer 2**: `mix check.precommit` (unless `SKIP_PRECOMMIT_LAYER2=1`, `:90`).
   5. `:107-112` — **Layer 3**: `MIX_ENV=test mix test <5 OSINT files>`, only if staged paths match `osint|tool_detail|tool_registry|toolbox|category_live` (`:105`).
   6. `:142` — `bash .githooks/pre-commit.d/03-ai-review-gate` → `exec scripts/hooks/aiad-commit-gate.sh pre-commit` (`03-ai-review-gate:24,37`).
   7. `:151` — `bash .githooks/pre-commit.d/47-burl-base-url-hygiene`.
   8. `:159` — `bash .githooks/pre-commit.d/48-cdup-component-duplication`.
2. `.githooks/commit-msg` (375 lines) — fires, but **only its `"commit-msg"` case arm** (`:148`). It is a
   basename-dispatched multi-hook (`HOOK_NAME="$(basename "$0")"` at `:7`, `case "$HOOK_NAME"` at `:111`).
   Its `"pre-commit"` arm (`:112-137`: `mix compile --warnings-as-errors --force`, `mix credo --strict`,
   `mix quality.gates.check`) and `"pre-push"` arm (`:161-180`: `mix test`, `mix quality.enforce`) are **unreachable**.
   The live arm only strips ANSI (`:23-31`) and validates conventional-commit format.
3. `.githooks/post-commit` — fires. `:57` backgrounds `mix gitlab.link_commit`; `:63` sources `post-commit-ai-review`.

**Not dispatched on commit:** 36 of the 39 files in `.githooks/pre-commit.d/` — there is no glob loop in
`.githooks/pre-commit`, only the three explicit `[ -x … ] && bash …` blocks above. Both files in
`.githooks/commit-msg.d/` (grep `commit-msg.d` in `.githooks/commit-msg` → no hits).
All ten `.githooks/pre-commit-*` siblings (grep `pre-commit-` in `.githooks/pre-commit` → no hits).
`scripts/ci/install-hooks.sh:64-78` only `chmod +x`'s `pre-commit.d/*`; it does not wire them.

### `git push` — execution order

1. `.githooks/pre-push` (852 lines) — fires (its `"pre-push"` case arm, `:186`).
   1. `:198-203` — capture ref list from stdin once.
   2. `:209-219` — bypass telemetry (records `SKIP_MERGE_RESULT_CHECK` / `SKIP_MERGE_RESULT_TESTS` / `SKIP_PERFORMANCE_CHECK`, does not block).
   3. `:229` — `SKIP_TESTS=… bash scripts/ci/quality-merge-result.sh` (fails **closed** if missing, `:240-264`).
   4. `:378` — `mix compile --warnings-as-errors | tee "$COMPILE_LOG"` (heavy-gate arm, guarded by the Zola deploy lock and `command -v mix`).
   5. `:507` — `timeout --kill-after=10 60 mix performance.check --json` (+ background `pkill -9` watchdog at `:498`).
   6. `:601` — `timeout --kill-after=15 120 mix quality.gates_fast` (+ `pkill -9` watchdog at `:596`).
   7. `:756` — `bash .githooks/pre-push-aiad-gate-marker` (sentinel; contains no `mix compile/test/credo/check`).
   8. `:788` — `bash .githooks/pre-push-ai-review`.
2. `.githooks/commit-msg` does **not** fire on push.

**Not dispatched on push:** `pre-push-quality-gates`, `pre-push-hbfs`, `pre-push-six-sigma`,
`pre-push-security`, `pre-push-validation`, `pre-push-bypass-guard` — grepping each basename inside
`.githooks/pre-push` yields hits only for `pre-push-aiad-gate-marker` (`:756`) and `pre-push-ai-review` (`:788`).

---

## 6. ANSWER 2 — `mix compile` count for one commit + one push of an unchanged tree

### The chain

```
git commit
└─ .githooks/pre-commit
   ├─ Layer 1  :55   grep only                                   → 0 compiles
   ├─ Layer 2  :94   mix check.precommit
   │                 └─ mix.exs:553 check.precommit
   │                    └─ mix.exs:534 check.common
   │                       ├─ :535 format --check-formatted
   │                       └─ :536 compile --warnings-as-errors --force   ◄── COMPILE #1 (FORCED)
   ├─ Layer 3  :107  MIX_ENV=test mix test (OSINT)               → compile of test env only if OSINT paths staged (not counted: conditional)
   ├─ :142  03-ai-review-gate → scripts/hooks/aiad-commit-gate.sh
   │        └─ :457 mix check.precommit — GATED by AIAD_GATE_DOCTRINE=mix (:436), unset → 0 compiles
   ├─ :151  47-burl        grep only                              → 0
   └─ :159  48-cdup        grep only                              → 0
.githooks/commit-msg  → "commit-msg" arm only (ANSI + format)     → 0
.githooks/post-commit :57 mix gitlab.link_commit (backgrounded)   → boots BEAM, no umbrella compile

git push
└─ .githooks/pre-push
   ├─ :229 bash scripts/ci/quality-merge-result.sh
   │   ├─ :337 git worktree add <MERGE_WT> origin/main   (FRESH tree → cold build root)
   │   ├─ :451 mix deps.get                              (full dep fetch in the new worktree)
   │   └─ :489 bash scripts/ci/quality-full.sh
   │       ├─ :91  mix check.doctrines (17 pillars)      → triggers compile of the merge worktree ◄── COMPILE #2 (COLD)
   │       ├─ :99  mix check.precommit
   │       │       └─ mix.exs:536 compile --warnings-as-errors --force ◄── COMPILE #3 (FORCED)
   │       ├─ :107 mix credo --strict
   │       ├─ :118 mix quality.gates
   │       │       └─ apps/prismatic/lib/mix/tasks/quality/gates.ex:158
   │       │          System.cmd("mix", ["compile","--warnings-as-errors","--force"]) ◄── COMPILE #4 (FORCED, NESTED)
   │       │          gates.ex:182 System.cmd mix credo --strict          (3rd credo)
   │       │          gates.ex:393 System.cmd mix performance.check
   │       ├─ :128 mix sobelow --config
   │       ├─ :132 mix deps.audit
   │       └─ :142 mix test --exclude …                  → test-env build in merge worktree ◄── COMPILE #5 (test env)
   ├─ :378 mix compile --warnings-as-errors              → back in the pushing worktree ◄── COMPILE #6 (incremental)
   ├─ :507 timeout 60 mix performance.check --json       → boots BEAM (times out per hook comment :554-561)
   ├─ :601 timeout 120 mix quality.gates_fast            → boots BEAM (ERROR timeout per hook comment :647-654)
   ├─ :756 pre-push-aiad-gate-marker                     → 0
   └─ :788 pre-push-ai-review                            → 0
```

### Counts (unchanged tree, no OSINT paths staged, no bypass vars)

| | forced full recompiles (`--force`) | other compiles | total `mix compile` invocations |
|---|---:|---:|---:|
| `git commit` | 1 | 0 | **1** |
| `git push` | 2 (#3, #4) | 3 (#2 cold doctrine build, #5 test env, #6 incremental) | **5** |
| **end-to-end** | **3** | **3** | **6** |

**6 `mix compile` invocations for one commit + one push of an unchanged tree, of which 3 are `--force`
full-umbrella recompiles.** The measured `--force` floor is ≈231 s each (Profiles.ex decision D1), so the
forced portion alone is ≈11.5 minutes of pure recompilation on a tree where nothing changed.

Two of these are structurally invisible to the caller:
- **#4** is a nested `System.cmd` inside the `mix quality.gates` task (`gates.ex:158`) — it appears in no
  step list, no log header, and no parity check.
- **#2** is a cold build in a brand-new `git worktree` whose build root is whatever `MIX_BUILD_PATH` the
  pushing shell exported (`quality-merge-result.sh` never pins it — see Answer 3).

For comparison, the canonical graph runs **1** compile per commit (`:compile_affected`, incremental, no
`--force`) and **1** per merge validation (`:compile_forced`, which `supersedes: [:compile_affected]`).

Also note: `mix credo --strict` runs **3 times** in this same push (`quality-full.sh:107`, `gates.ex:182`,
plus `local-gitlab-quality.sh:80` if that path is used), and `mix check.precommit` runs **twice**
(pre-commit `:94` and again inside `quality-full.sh:99`).

---

## 7. ANSWER 3 — How many distinct `MIX_BUILD_PATH` values can one worktree end up with?

**Four distinct values, plus one unset default.**

| # | Value | Set at | Reached via |
|---|---|---|---|
| 0 | *(unset)* → Mix default `<app>/_build` per `mix.exs` config | — | plain `mix …` in a fresh shell |
| 1 | `$(wt_repo_root)/tmp/worktrees/<id>/_build` | `scripts/wt/operations.sh:573` | `wt env --export` / `source scripts/worktree-env.sh` (`scripts/worktree-env.sh:15,84,89`), documented as mandatory in `CLAUDE.md:53`. `wt_repo_root` (`scripts/wt/lib.sh:98-114`) returns the **MAIN** tree, so this path is *outside* the worktree. |
| 2 | `.local-ci/cache/_build` (relative → resolves against invocation cwd) | `scripts/ci/local-gitlab-ci.sh:60` (`${MIX_BUILD_PATH:-…}`) | `just ci-local-gitlab-job` (`justfile:4686`) / `just ci-local-gitlab-quality` (`justfile:4698`). Paired with `MIX_DEPS_PATH=.local-ci/cache/deps` (`:61`) — the **only** place `MIX_DEPS_PATH` is ever set. |
| 3 | **inherited, unpinned** — whatever value the pushing shell holds, applied inside `tmp/ci-local/merge-result-<ts>` | `scripts/ci/quality-merge-result.sh:337` creates the worktree; nothing in the script sets or clears `MIX_BUILD_PATH` | every `git push` via `.githooks/pre-push:229`. If the developer sourced `wt env`, the merge worktree's `mix deps.get` (`:451`) and full `quality-full.sh` run write into value **1** — i.e. the *main tree's* build directory. |
| 4 | *(hook path)* unset — `.githooks/pre-push:378` and `.githooks/pre-commit:94` inherit whatever the git client's shell had; a GUI git client with no shell profile yields value **0** while a terminal push after `wt env` yields value **1** | — | same commit/push, different launcher → different build root |

So a single worktree, over the course of a normal day (terminal work → `wt env` → local CI job → `git push`
→ a GUI-client push), lands on up to **4 distinct build roots** and can be forced through a cold rebuild at
each transition. Compounding defects, each with a citation:

- `MIX_BUILD_PATH` is terminal, not a root — `dev` and `test` artifacts collapse into one directory
  (`docs/development/tooling-consolidation/audit-env-worktree-cache.md` §3).
- Value 1 puts build artifacts under the **main** tree while `deps_path` resolves to `../../deps` in the
  **worktree** (same doc, §3) — cross-tree artifact/source mismatch.
- Value 3 is the unregistered second worktree lifecycle (same doc, §5): invisible to `wt list`/`wt doctor`.
- `scripts/test/wt/test_integration.sh:146` asserts `MIX_BUILD_PATH=` in `wt env` output, pinning the
  current defective contract.
- Three further build roots exist behind `MIX_BUILD_ROOT` in dead scripts
  (`scripts/smart-incremental-build.sh:412`, `scripts/emergency-build-workarounds.sh:51,153`); they are
  unreachable today, but `smart-incremental-build.sh:428-430` copies artifacts **back** into shared
  `_build/dev/lib/` keyed on per-file SHA only — an artifact-poisoning path that must be deleted, not left dormant.

---

## 8. Top 15 live, non-canonical paths ranked by cost

Ranked by (cost band) × (invocation frequency on the commit/push critical path).

| # | Path | file:line | Cost | Fires on | Why it is residual |
|---:|---|---|---|---|---|
| 1 | `mix quality.gates` → nested `System.cmd mix compile --warnings-as-errors --force` | `apps/prismatic/lib/mix/tasks/quality/gates.ex:158` | extreme | every push (via `quality-full.sh:118`) | Hidden 3rd forced recompile; **no node exists in `Profiles.ex` for `quality.gates` at all**. Also re-runs credo (`:182`) and performance.check (`:393`). |
| 2 | `mix check.precommit` inside `quality-full.sh` | `scripts/ci/quality-full.sh:99` | very_high | every push | 2nd forced full recompile of the push, after step 1 already ran the 17-pillar doctrine scan. The graph's `supersedes` would eliminate it entirely. |
| 3 | `mix check.precommit` from the pre-commit hook | `.githooks/pre-commit:94` | very_high | every commit | Pulls in `mix.exs:536 compile --force` (≈231 s floor). Canonical FAST is incremental (decision D1). |
| 4 | `bash scripts/ci/quality-full.sh` on the merged result | `scripts/ci/quality-merge-result.sh:489` | extreme | every push | Runs 7 legacy steps that the graph models as deduplicated FULL nodes. |
| 5 | `mix test --exclude …` inside quality-full | `scripts/ci/quality-full.sh:142` | extreme | every push (unless `SKIP_MERGE_RESULT_TESTS=1`) | Duplicates `:test_full`; runs in a cold merge worktree. |
| 6 | `mix check.doctrines` (17 pillars, full scan) | `scripts/ci/quality-full.sh:91` | very_high | every push | Duplicates `:doctrines_all`; then `:99` re-runs `--changed` on top. |
| 7 | `mix compile --warnings-as-errors` in the pushing worktree | `.githooks/pre-push:378` | high | every push | 4th compile of the push; may be cold because merge-result used a different build root. |
| 8 | `timeout 60 mix performance.check --json` | `.githooks/pre-push:507` | high | every push | The hook's own comments (`:554-561`) record it needs 4-6 min against a 60 s budget → times out **every** push, verdict UNKNOWN. Plus a `pkill -9` watchdog (`:498`) that has killed runs in other worktrees (`:479-482`). |
| 9 | `timeout 120 mix quality.gates_fast` | `.githooks/pre-push:601` | medium | every push | Hook comments (`:647-654`): exits `ERROR (timeout)` after exactly 15004 ms, every time. A gate that never yields a verdict. |
| 10 | `mix deps.get` in the fresh merge worktree | `scripts/ci/quality-merge-result.sh:451` | high | every push | Full dep fetch per push, into an unpinned build root. |
| 11 | 8 ratchet scripts via `mix do --app prismatic cmd bash -c …` | `mix.exs:539-551` | high | every commit **and** every push | Canonically these are STANDARD nodes, two of them content-scoped by decision D2; the `check.common` alias runs all 8 unconditionally on every commit. |
| 12 | `bash scripts/ci/local-gitlab-quality.sh` (10 sequential gates incl. 2 more forced compiles) | `justfile:4698` → `scripts/ci/local-gitlab-quality.sh:72-93` | extreme | on demand | An 11th independent definition of FULL: format, compile, doctrines, check.precommit, credo, truth, quality.gates, sobelow, deps.audit, parity. |
| 13 | `.gitlab-ci/scripts/quality-unified.sh {precommit,ci,full}` | `.gitlab-ci/ultra-quality.yml:52,91,120,152` (live via `.gitlab-ci.yml:30`) | extreme | every CI pipeline | A 4th profile ladder (`quality-unified.sh:107-180`) whose `precommit` profile disagrees with `mix check.precommit` (no doctrines, no ratchets, no truth.validate). |
| 14 | `mix check.ci` | `justfile:579` → `mix.exs:568-577` | extreme | on demand (`just ci`) | Every step has a canonical FULL node — `Profiles.ex` cites `mix.exs check.ci` in `absorbed_from` nine times. |
| 15 | `mix compile --warnings-as-errors --force` in `just compile` (preceded by a probing `mix compile --return-errors`) | `justfile:2315` (probe at `:2308`) | very_high | on demand, very frequent | Two compiles per invocation, the second forced, for what developers reach for as "just compile". |

**Runner-up worth flagging separately:** `just check-osint` (`justfile:565-571`) runs **six** OSINT test files
while `.githooks/pre-commit:107-112` and canonical node `:osint_pipeline_tests` both run **five** — the
justfile adds `tool_run_store_test.exs`, which the hook explicitly excludes at `:113` as requiring a DB table.
Two definitions of one gate that disagree, and `.githooks/pre-commit:117` tells the developer to run the
divergent one as the remedy.

---

## 9. Dead paths worth deleting (no migration needed)

| Path | Evidence of deadness |
|---|---|
| 36 of 39 `.githooks/pre-commit.d/*` gates | `.githooks/pre-commit` dispatches only `03-ai-review-gate` (`:142`), `47-burl` (`:151`), `48-cdup` (`:159`). No glob loop exists. |
| `.githooks/commit-msg:112-137` (`compile --force`, `credo --strict`, `quality.gates.check`) | Basename dispatch (`:7`, `:111`); git only invokes this file as `commit-msg`. |
| `.githooks/commit-msg:161-180` (`mix test`, `mix quality.enforce`) | Same. |
| `.githooks/commit-msg.d/*` (2 files) | `grep commit-msg.d .githooks/commit-msg` → no hits. |
| 10 × `.githooks/pre-commit-*` siblings | `grep 'pre-commit-' .githooks/pre-commit` → no hits. |
| 6 × `.githooks/pre-push-*` siblings (quality-gates, hbfs, six-sigma, security, validation, bypass-guard) | `.githooks/pre-push` sources only `pre-push-aiad-gate-marker` (`:756`) and `pre-push-ai-review` (`:788`). |
| `.githooks/post-checkout-trinity`, `post-checkout-wt-warn` | No file named `post-checkout` exists in `.githooks/` (verified by `ls`). |
| `.githooks/post-commit-quality-dna-sync`, `post-commit-dx-brutalist` | `.githooks/post-commit:63` sources only `post-commit-ai-review`. |
| `.gitlab-ci/six-sigma.yml`, `quality-gates.yml`, `release.yml`, `navigation.yml` | None appear in the root `include:` block (`.gitlab-ci.yml:20-95`); `.gitlab-ci.yml:30` states ultra-quality.yml "Replaces quality.yml + quality-gates.yml + six-sigma.yml". `release.yml:36-37` also pins Elixir 1.17/OTP 26 against the root's 1.19/OTP 28 (`.gitlab-ci.yml:176`). |
| `scripts/quality-full.sh`, `quality-quick.sh`, `quality-v2.sh`, `quality.sh`, `smart-incremental-build.sh`, `emergency-build-workarounds.sh` | Grepping each basename across `justfile`, `Makefile`, `.githooks/**`, `.gitlab-ci*/**`, `scripts/**` yields only self-references. (`scripts/ci/quality-full.sh` is a *different*, live file.) |
| `scripts/pre-commit-qdp.sh`, `pre-commit-no-mercy.sh`, `pre_commit_quality_gates.sh` | Unreachable — but their installers are live landmines: `scripts/install-no-mercy-hooks.sh:29` does `cp scripts/pre-commit-no-mercy.sh .githooks/pre-commit`, silently clobbering the canonical hook. |
| `.claude/hooks/session-context-absolute-enforcement:139,144` (`mix compile`, unfiltered `mix test`) | `.claude/settings.local.json` has no `hooks` block; no `.claude/settings.json` exists. |
| `Makefile` (`:106` deps.get, `:110` test, `:119` `rm -rf _build deps`) | No hook, CI job, or justfile recipe invokes `make`. |
| `scripts/hooks/aiad-commit-gate.sh:457` (`mix check.precommit`) | Guarded by `AIAD_GATE_DOCTRINE != "mix"` (`:436`); nothing in the repo exports it. Latent 2nd forced compile per commit. |

---

## 10. Surfaces scanned, with what was found

| Surface | Result |
|---|---|
| `justfile` (187 KB) | 20+ live residual recipes; canonical-equivalence comment at `:537-538` declares three parallel definitions of the same contract |
| `scripts/**` | 388 raw matches for the expensive-op pattern set across ~500 shell scripts; live subset traced to `scripts/ci/*` and `scripts/wt/*` |
| `.githooks/**` | 4 live hook files, 30 executable files; 55+ dead gate files |
| `.gitlab-ci.yml` + `.gitlab-ci/**` | 11 live includes (`:20-95`); 4 orphaned YAML files with full mix ladders |
| `.claude/hooks/**` | 7 files, **all dead** (no `hooks` block in settings) |
| `.claude/skills/**/*.md` | 236 skills; 86 fenced expensive commands across 26 `SKILL.md` files → docs-only, but agent-executable |
| `.aiad/commands/**` | 5 files with fenced expensive commands → docs-only |
| `mix.exs` aliases | `check.common:534`, `check.precommit:553`, `check.ci:568`, `check.strict:586`, `check.fast:518`, `deps.audit:654`, `release.check:662` |
| `apps/*/lib/mix/tasks/**` | 30 task files call `System.cmd("mix", …)`; the load-bearing one is `quality/gates.ex:158,182,393` |
| `Makefile` | dead |
| `package.json` | live but build-irrelevant (semantic-release only) |
| `Dockerfile*` / `docker-compose*` | live, legitimately outside the graph |
| `fly.toml` | `:22` selects `Dockerfile`; `:33` `release_command = '/app/bin/migrate'` — no mix build |

---

## 11. Recommended sequence

1. **Delete the 17 dead records first** — zero behavioural risk, removes ~55 files and four orphaned CI YAMLs,
   and defuses `scripts/install-no-mercy-hooks.sh:29` before it overwrites the canonical hook.
2. **Delete `gates.ex:158` and `gates.ex:182`** (R051, R052) — removes one forced full recompile and one
   `credo --strict` from every push with no loss of coverage, since `quality-full.sh:99/:107` already run both.
3. **Delete the two provably-never-verdicting gates** (`pre-push:507`, `pre-push:601` — R025, R026) — the hook's
   own comments are the evidence.
4. **Point `.githooks/pre-commit:94` at `mix dev.validate fast`** — this alone removes the ≈231 s forced
   recompile from every commit (decision D1).
5. **Point `.githooks/pre-push:229` at `mix dev.validate merge`** — the graph then invokes
   `quality-merge-result.sh` as the `:merge_result` node implementation, preserving #1929/#1930 semantics
   while gaining `supersedes` dedup for the compile/doctrine/credo/test steps.
6. **Pin a single build root** in the graph and delete `MIX_BUILD_PATH` exports at
   `scripts/wt/operations.sh:573` and `scripts/ci/local-gitlab-ci.sh:60`, updating
   `scripts/test/wt/test_integration.sh:146` in the same change.
