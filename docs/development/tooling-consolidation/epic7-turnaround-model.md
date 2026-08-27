# EPIC 7 — Turnaround Model (E5 / E6)

**Status**: design, read-only audit of `main@4e0f93593c` + worktree `claude-epic7-turnaround-20260820-172247`.
**Machine class** (E6.2): 12 cores, 24 GB, APFS, Elixir 1.19.0 / OTP 28; comparable measurements only at 1-min load ≤ 10 (`baseline-measurements.md:16-19`).

Paths: `WT` = `/Users/korczis/dev/prismatic-worktrees/claude-epic7-turnaround-20260820-172247`, `ROOT` = `/Users/korczis/dev/prismatic-platform`.

## 1. Fingerprint components (vocabulary used below)

| Component | Source of truth | Computed by (AFTER) |
|---|---|---|
| `toolchain` | OS, arch, OTP release, Elixir version (`WT/apps/prismatic_dev/lib/prismatic_dev/validation/evidence.ex:85-91` already records elixir/otp/os) | `Prismatic.Dev.Fingerprint` (P2.2) |
| `deps` | `mix.lock` blob sha (`git rev-parse HEAD:mix.lock` or index blob) | same |
| `compile_config` | `config/config.exs` + `import_config` closure + `<env>.exs` (P2.3 evidence, plan lines 63) | same |
| `project` | root `mix.exs` + every `apps/*/mix.exs` blob sha | same |
| `source_tree` | tree sha: `git write-tree` (index) or `git rev-parse HEAD^{tree}` | same |
| `node_impl` | `Node.impl_version` per node (`executor.ex:31,131,166`) | already in evidence |

A node's key = hash(node id, impl_version, the subset named in `fingerprint_inputs` — `profiles.ex:63,79,93,108,...`). `:tree` maps to `source_tree`; `:lockfile` → `deps`; `:changed_files` → sorted (path, blob sha) list; `:base_sha` → merge base.

## 2. T0–T13 transition table

Cost classes: **O(1)** constant; **O(delta)** proportional to changed files; **O(cone)** proportional to the affected compile cone / affected apps; **O(repo)** whole umbrella.

| T | State / transition | Fingerprint inputs | Expected work | Reusable | Invalidated | Artifacts out | Validation out | Cost | TODAY (command, cite) | AFTER EPIC 7 (proposed) |
|---|---|---|---|---|---|---|---|---|---|---|
| T0 | repo `main` state | all six (baseline key) | none; a published baseline artifact for `main@sha` exists or not | main baseline artifact | — | `artifacts/<key>/manifest.json` (P3.1) | last FULL evidence for main | O(1) lookup | nothing (no baseline concept; every worktree cold, `baseline-measurements.md:35-48`) | `mix dev.cache publish --baseline` run once per new main sha by single-flight producer (E68/E69) |
| T1 | worktree create | `source_tree` = base sha tree | `git worktree add` + metadata JSON | all of T0 | nothing | `.claude/worktrees/active/<id>.json` (`ROOT/scripts/wt/lib.sh:256-299`), checkout 1.2 GB | — | O(repo) checkout (12 s measured) | `just wt-new` → `wt_new` (`ROOT/scripts/wt/operations.sh:11-89`) | same + `mix dev.cache restore` + readiness JSON (E29; fastpath doc §4) |
| T2 | env resolution | worktree id (path → registry) | derive `MIX_BUILD_PATH`, ports, DB suffix from identity | — | — | env vars only (`operations.sh:527-583`) | — | O(1) | `source scripts/worktree-env.sh` (`ROOT/scripts/worktree-env.sh`, facade over `wt env`); **not** done by hooks → second cold `_build` (P2.1b) | `mix dev.env --json` cached at `tmp/worktrees/<id>/env.json`; hooks and `wt` read it, never inherit the shell (P2.1b, P2.6) |
| T3 | cache lookup | toolchain + deps + compile_config + project + source_tree | compute key, read manifest | n/a | n/a | none | `HIT/MISS + reason` (E36) | O(1) + O(repo) tree hash via git (already computed, cheap) | none | `mix dev.cache lookup --explain` (P3.7) |
| T4 | baseline materialization | artifact key from T3 | `clonefile` of `_build` + `deps` into private writable paths | whole baseline build | nothing (private copy) | `tmp/worktrees/<id>/_build`, `deps/` (or shared read-only deps, E15) | — | O(1) on APFS CoW (metadata copy), O(repo) bytes on fallback copy | `mix deps.get` (5.75 s) then cold `mix compile` (minutes) — see T5 | `mix dev.cache restore` (P3.4), strategy recorded in manifest |
| T5 | no-op compile readiness | same as T4 + `node_impl` of `:compile_affected` | `mix compile` on restored build must compile **0 modules** | restored `_build` | nothing | none | `compile_affected` evidence PASS (reusable) | O(1) expected; today O(repo) | `mix compile --warnings-as-errors` (`profiles.ex:76`); cold: all 98 apps; `mix dev.validate fast --plan` itself = 4 min 38 s because any root task compiles first | plan/status via child-app invocation (fastpath doc §2); compile node HIT from result cache when key matches (P3.5) |
| T6 | edit | `source_tree` changes (index or worktree) | developer/Claude edit | everything else | only nodes whose inputs include `:tree`/`:changed_files` and whose key moved | — | — | O(1) | editor | editor; `wt status` flips to STALE from `git write-tree` ≠ recorded tree (fastpath doc §5) |
| T7 | affected-scope resolution | changed files (`git diff --cached --name-only` `scope.ex:223`; base mode `sha...HEAD` `scope.ex:227`) | map files → owning apps → dependents via `apps/*/mix.exs` parse | app graph cache | — | plan JSON (`dev.validate.ex:138-162`) | scope WHY lines | O(delta + apps) | `mix dev.validate <p> --plan` (requires umbrella compile today) | same task, invoked without umbrella compile; graph cached by `project` fingerprint |
| T8 | fast validation | per node: `format_check` [:tree,:toolchain], `compile_affected` [:tree,:toolchain,:lockfile], `doctrines_changed` [:changed_files,:toolchain] (`profiles.ex:57-99`) | run nodes whose key missed | nodes whose key hit (result cache P3.5) | compile cone of changed modules (Mix manifest decides) | `_build` incremental | evidence JSON `$PRISMATIC_LOG_DIR/dev-validate/<ts>-fast.json` (`evidence.ex:70-75`) | O(cone) for compile, O(delta) doctrines, O(repo) format (whole-tree check — candidate for E59 changed-file scoping) | `mix dev.validate fast` (worktree) / `mix check.fast` via `just check` (`ROOT/justfile:544-546`) | `just check fast` → child-app `mix dev.validate fast --context developer` |
| T9 | commit hooks | staged tree (`git write-tree`) + toolchain + node_impl; policy inputs: diff identity for AI review | HIT satisfied nodes; run missing; run Git-only policies (AI review, BURL, CDUP, no-bypass) | T8 evidence when `tree_sha` equal | nodes with `:changed_files` when index changed since T8 | evidence `--context precommit`; ledger line | pass/block | O(delta) when T8 fresh; today O(repo) | `.githooks/pre-commit:94` → `mix check.precommit` (`ROOT/mix.exs:553-561`) incl. `compile --warnings-as-errors --force` (`mix.exs:536`, 2035 files recompiled); then `03-ai-review-gate` (`pre-commit:141-143`) → `scripts/hooks/aiad-commit-gate.sh` | `mix dev.validate standard --context precommit --staged` with result-cache HIT; forced compile relocated to FULL (decision D1, `profiles.ex:15-19`) |
| T10 | commit complete | new commit sha; tree unchanged | write ledger entry | all T9 evidence (tree-keyed, not sha-keyed) | nothing | `.aiad/audit/commit-gate-passed.jsonl` (`aiad-commit-gate.sh:121,283-292`) | — | O(1) | git | ledger gains `tree_sha` + `diff_sha` fields (fastpath doc §6) |
| T11 | push hooks | range `remote..HEAD`; merge-result tree (`git merge-tree --write-tree BASE HEAD`, `quality-merge-result.sh:222`) | pre-push policy (bypass audit, gate marker `pre-push:755-781`) + profile delta vs last evidence + remote integrity | per-commit evidence by tree | nodes whose inputs changed across the pushed range | evidence `--context prepush` | pass/block | O(delta) target; today O(repo) ×2 | `.githooks/pre-push:221-263` → `scripts/ci/quality-merge-result.sh` → `quality-full.sh` in a fresh worktree (`quality-merge-result.sh:337,450-489`): docs-only push ran ~50 min | `mix dev.validate merge --context prepush`; `:merge_result` node (`profiles.ex:263-276`) becomes fingerprint-aware (T13) |
| T12 | push complete | remote sha == local HEAD | verify `git ls-remote` | — | — | — | — | O(1) | manual `git ls-remote` check (memory: pre-validate-then-push) | `wt push` prints remote/local sha equality |
| T13 | merge-result validation | merge tree sha (T11) + toolchain + deps + compile_config + project | if merge tree == HEAD tree (fast-forward case, `quality-merge-result.sh` "identical to base" branch) reuse HEAD evidence; else restore main baseline artifact, apply delta, run integration-delta nodes only | main baseline `_build` (T0) + per-node results whose key equals | nodes touching changed files of the merge delta | evidence `--context merge-result`; differential status file (`QUALITY_STATUS_FILE`, `quality-merge-result.sh:485-489`) | pass/block with `.aiad/baselines/quality-full-main-failures.txt` differential | O(cone of merge delta); today O(repo) cold | `bash scripts/ci/quality-merge-result.sh` (worktree add at `origin/main`, `deps.get`, full quality-full) | E33: `git merge-tree --write-tree` → fingerprint → `mix dev.cache restore <main-baseline>` into the temp worktree → `mix dev.validate full --base <main>` with result cache |

### Notes on the table

- T5 is the hinge: today the first root `mix` invocation in a worktree compiles 98 apps (4 min 38 s for a **plan**). Every transition T7–T9 pays it again unless the build exists. AFTER, T3+T4 make T5 an O(1) clonefile plus a 0-module `mix compile`.
- T9's dominant cost today is the `--force` recompile (`mix.exs:536`), not validation semantics; the canonical graph already removes it (D1). The second-largest cost is AI review (15–25 min anecdotal, `baseline-measurements.md:99`), which E57 keys by diff identity.
- T11/T13: `quality-merge-result.sh` creates the merge worktree at `origin/main` and runs `mix deps.get` + full build (`:337`, `:451`) — this is exactly the T0 baseline artifact, rebuilt per push.
- T7 caveat: base mode uses `sha...HEAD` with `--diff-filter=ACMR` (`scope.ex:227`) so deletions never widen scope. Acceptable for validation selection only because `:tree` fingerprints catch deletions for cached results; record as a known limitation in E35.

## 3. SLO table (E6)

**ASSUMPTION**: the plan says "record the target bands verbatim" (plan line 142) but the epic's §5 band text is not in the repository (grepped `docs/`, `.claude/session-context`, `.aiad`). The "target" column below is a proposal consistent with M5M (≤ 5 min for everything a developer waits on) and must be replaced by the verbatim bands when the §5 source is supplied.

| # | SLO (transition) | Today (measured or unknown) | Target (proposed) | Measured by (bench scenario) |
|---|---|---|---|---|
| S1 | Worktree create (T1) | 12 s checkout (`baseline-measurements.md:41`) | ≤ 15 s | B |
| S2 | Time-to-ready: create → 0-module compile (T1–T5) | 12 s + 5.75 s `deps.get` + cold compile (≥ 4 min 38 s observed on the plan request; full cold compile **unknown**, not measured in isolation) | ≤ 60 s warm (CoW restore), cold bootstrap of a brand-new main sha ≤ 15 min and done once | A, B |
| S3 | Plan / status without compile (T7, `wt status`) | 4 min 38 s (`--plan` in fresh worktree) | ≤ 2 s plan, ≤ 1 s status | B, K |
| S4 | FAST validation, leaf change (T8) | unknown (not measured; `baseline-measurements.md:93-94`) | ≤ 30 s | C |
| S5 | FAST validation, core change (T8) | unknown | ≤ 5 min (M5M) | D |
| S6 | No-op FAST re-run (T8 twice) | unknown | ≤ 5 s, 0 modules compiled, 0 expensive nodes executed | E34 gate, K |
| S7 | Pre-commit wall (T9), FAST fresh | `--force` recompile of 2035 files + AI review; 15–25 min anecdotal | ≤ 2 min excluding AI review; AI review reused on identical diff (E57) | K |
| S8 | Pre-push wall (T11), no merge delta | ~50 min for a docs-only push (merge-result full gate) | ≤ 1 min when merge tree == validated tree; ≤ 10 min otherwise | L |
| S9 | Merge-result validation (T13) | ~50 min (cold worktree + deps.get + quality-full) | ≤ 15 min, baseline restored not rebuilt | L |
| S10 | Two concurrent worktrees (isolation) | each cold; 85 GB across 41 worktrees (`baseline-measurements.md:54-55`) | both READY ≤ 60 s, zero shared writable `_build` | M |
| S11 | FULL validation | unknown; out of M5M scope (plan E6.3) | report only | — |
| S12 | Disk per worktree | `_build` 0.8–1.1 GB + `deps` 760 MB private | CoW clone: < 50 MB unique blocks at T5 (ASSUMPTION: APFS clone accounting via `du` vs `df` delta) | B (bytes field) |

Load ceiling for every row: record `uptime` 1-min load; discard when > 10 (E6.2).
