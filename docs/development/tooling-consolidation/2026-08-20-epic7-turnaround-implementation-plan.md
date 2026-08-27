# EPIC 7 — Turnaround Hardening: Implementation Plan

**Created**: 2026-08-20 · **Base**: `main@4e0f93593c` · **Status**: LIVE (refined after every step)
**Program**: developer-tooling consolidation, EPIC 0–6 → EPIC 7
**Umbrella issue**: #1955

This file is the working todo list for EPIC 7. It is refined after each step: a step's
subtasks are rewritten with what was actually found, and the next step is re-scoped
before it starts. Every status transition is committed and pushed.

## Legend

| Mark | Meaning |
|---|---|
| `[ ]` | not started |
| `[~]` | in progress |
| `[x]` | VERIFIED — evidence recorded in the step's "Evidence" line |
| `[!]` | BLOCKED — blocker named |
| `[-]` | dropped — reason named |

Completion semantics per step: `VERIFIED` / `PARTIALLY VERIFIED` / `BLOCKED`. A step is
never marked done because a command exited 0; it is marked done when the claim it makes
was checked from a second path (see `2026-08-15-negative-results-need-second-path`).

## Ground truth recovered at plan time (2026-08-20)

| EPIC | Expected deliverable | Reality on `main@4e0f93593c` |
|---|---|---|
| 0 | canonicalization matrix + baseline | **LANDED** `9db5b1617d` — `docs/development/tooling-consolidation/` |
| 1 | canonical validation graph `apps/prismatic_dev`, `mix dev.validate` | **NOT ON MAIN** — dangling commit `62589bd2e8` (30 files), no ref contains it |
| 2 | env resolution + worktree identity + fingerprint | **MISSING** |
| 3 | content-addressed build cache + artifact store | **MISSING** — prior staging in a foreign scratchpad no longer exists |
| 4 | WOS on the substrate | **MISSING** (WOS itself exists: `scripts/wt/`, `scripts/worktree-env.sh`, hooks 53/54) |
| 5 | local/remote CI inversion | **MISSING** |
| 6 | deletion of sediment | **MISSING** |

Consequence: EPIC 7 cannot start on its own precondition. Phase P below lands the
prerequisites in program order before the 82 EPIC 7 steps. Phase P steps are scoped to
"what EPIC 7 needs", not the full original epics; anything broader is deferred and named.

Rules in force for every step: no `--no-verify`; no shared writable `_build`; no new
cache / validation / env / WOS implementation beside the canonical one; work happens in a
dedicated worktree (`just wt-new claude epic7-turnaround`), not in root `main`; commits
run in the background (`nohup` + `git commit -F`), max 1–2 concurrent gates on this
machine; every push verified by `git ls-remote` SHA == local HEAD.

---

## Phase P — Prerequisites (EPIC 1–6 minimum viable landing)

### P1. Land EPIC 1 — canonical validation graph
- [x] P1.1 Recovered via `git cherry-pick --no-commit 62589bd2e8` in worktree `claude-epic7-turnaround-20260820-172247`; 4 conflicts (`quality-full.sh`, `quality-merge-result.sh`, report, matrix). All 30 app files present.
- [x] P1.2 `mix compile --warnings-as-errors` clean (13.5 s, app only); `mix test` → 20 doctests + 69 tests, 0 failures.
- [x] P1.3 D1–D6 unchanged; re-entrancy guard re-applied on top of main's differential gate.
- [~] P1.4 **Refined**: `quality-fast.sh` and `wt test` delegate. `quality-full.sh` does NOT yet — main's version is the live differential merge-result gate (`QUALITY_STATUS_FILE` + `.aiad/baselines/quality-full-main-failures.txt` + `lib-differential.sh`, #1930) whose `fail()` literals are a contract with the baseline. Delegation requires `mix dev.validate full` to emit a baseline-compatible status file → moved to **E33** (merge-result fast path). Wrapper test section 2 self-arms once `quality-full.sh` starts with `exec mix dev.validate`. Wrapper suite: 8 passed, 0 failed, section 2 SKIPPED with reason.
- [x] P1.5 All Czech prose in the recovered files translated to English (README ×5, wrapper headers, `validation.md`, `operations.sh`).
- [~] P1.6 Committed `590c6bcf7b` on `wt/claude/epic7-turnaround/20260820-172247` (3 gate rounds: AI review P1s, PERF `<>`, then PASS; 35 files, 30 under `apps/prismatic_dev` verified from the ref). Push pending behind the main push gate.
- Evidence: `deps.get` in fresh worktree 5.75 s (216 deps, hex cache warm). **`mix dev.validate fast --plan` from a fresh worktree = 4 min 38 s** — a plan request forced a full umbrella compile because the task lives inside the umbrella and Mix compiles all 98 apps before running any root task. This is the Scenario A cold-bootstrap baseline and an E7/E29 design input: planning and status must not require compiling the umbrella.

### P2. EPIC 2 — environment resolution, worktree identity, fingerprint substrate
- [x] P2.1 Inventory done: `wt env` (`scripts/wt/operations.sh:527`) is the single producer (id, paths, `MIX_BUILD_PATH=tmp/worktrees/<id>/_build`, hashed PHX/LR ports, DB suffix); `scripts/worktree-env.sh` is a facade over it; `scripts/ci/local-ci-env.sh` exports 23 CI-only vars (separate concern). Status: CANONICAL-in-bash. P2 moves the computation into `Prismatic.Dev.Env` and keeps `wt env` as the facade.
- [x] P2.1b (implemented by `Env.resolve/1`; hook wiring in P4) **Env must be derivable, not inherited**: a `git commit` launched from a shell that had not sourced `worktree-env.sh` made the pre-commit hook build into `<worktree>/_build` (253 MB) beside the session build in `tmp/worktrees/<id>/_build` (529 MB) — two cold builds for one worktree. Hooks and `wt` must resolve env from worktree identity (`git rev-parse --git-common-dir` + registry) themselves. Test: commit from `env -i`-style shell uses the registered build path.
- [x] P2.2 `Prismatic.Dev.Fingerprint` (algorithm v1): toolchain (os, arch, OTP, ERTS, Elixir, cc, rustc), `mix.lock`, compile-config closure, root+app `mix.exs`, source tree (+dirty diff hash); `build_seed_key/1` excludes source tree; `diff/2` for explain. 3 StreamData properties.
- [x] P2.3 Evidence: 48 modules use `Application.compile_env`; 0 module-attribute `get_env` reads. Compile-time config set = `config/config.exs` + its `import_config` closure (`hardcoded_extraction/mycelial_config_simple.exs`, `oban.exs`, `hawkeye_circuit_breakers.exs`, `performance_optimizations.exs`, `api_transcendence.exs`, `reference_data.exs`, `ops.exs`, `phases.exs`) + `<env>.exs` (+ `test.auto_start.exs` under test). `config/runtime.exs` is runtime-only. The fingerprint hashes the closure conservatively (Mix itself tracks `compile_env` per module and is the final authority on recompilation — §10 division). Remaining ~20 `config/*.exs` files are not imported from `config.exs` and are outside the compile set unless a caller imports them (verify per caller in P2.2).
- [x] P2.4 `Prismatic.Dev.Env.resolve/1` reads the existing registry (path matched via `pwd -P`), falls back to dir basename when unregistered; no second registry. Fingerprint fields in the registry deferred to P4 (WOS writes it).
- [x] P2.5 Done; port hash verified against bash (`some-id` → 4701/5701, FNV offset 2166136261).
- [x] P2.6 `mix dev.env`, `mix dev.fingerprint --explain`: **1.07 s from `apps/prismatic_dev`, no umbrella compile** — this is the fast-path invocation model (E29). Bash facades switch in P4.
- [~] P2.7 Commit gate running; push pending.
- Evidence: —

### P3. EPIC 3 — content-addressed build cache + artifact store
- [x] P3.1 Store layout under one root (`$PRISMATIC_CACHE_ROOT`, default `~/.cache/prismatic/dev`): `artifacts/<key>/{manifest.json,payload}`, `tmp/`, `locks/`, `results/`.
- [x] P3.2 `Cache.Store`: atomic publish (tmp → rename), checksum on the installed copy (prior finding: hashing a live source dir raced with the compiler), immutable after publish.
- [x] P3.3 `Cache.Lock`: key-scoped lock files with PID + host + owner metadata; no global lock.
- [x] P3.4 `Cache.Materialize`: APFS `clonefile` → reflink → copy fallback; strategy recorded, never affects correctness.
- [x] P3.5 `Cache.ResultCache`: validation node results keyed by node id + node impl version + input fingerprint; PASS reusable, FAIL diagnostic only.
- [x] P3.6 `Cache.GC`: usage-aware plan/dry-run/execute; protects current main baseline, active-worktree refs, in-progress, pinned.
- [x] P3.7 `mix dev.cache {lookup,publish,restore,gc,doctor,explain}`; `scripts/dev/seed-worktree.sh` facade.
- [x] P3.8 (68 cache tests + 2 properties; whole app 33 doctests, 5 properties, 174 tests) Tests from the EPIC 3 list (deterministic key, hit, miss, wrong OTP/Elixir, lockfile, compile config, corrupt, concurrent publish, interrupted publish, fallback copy, CoW, GC safety, pinned, result reuse, stale invalidation).
- [x] P3.10 **Relocation (from E13 audit)**: `compile.elixir` manifest element 5 `cache_key = {opts, srcs, File.cwd!(), ...}` stores the absolute app dir in all 274 manifests; a mismatch sets `force: true` (`mix/compilers/elixir.ex:103`). A seed restored under a different worktree path therefore recompiles everything. Materialize must rewrite: the cwd in every `compile.elixir` cache_key (re-encode `term_to_binary(..., [:compressed])`), absolute `@external_resource` entries, 10 `compile.erlang` beam output paths, 76 relative symlinks (`..` depth differs between default and `MIX_BUILD_PATH` layouts), and require `deps/exla/cache` (665 MB, symlinked from `priv/libexla.so`) to exist beside the build. Relocation regression test: publish at path A, restore at B, `mix compile` must report nothing to compile.
- [x] P3.9 Landed as `9d518bf652` after 6 gate rounds (AI review: process-group kill, parse swallow, containment-by-prefix bug I introduced, restore integrity, cross-host locks, rename-onto-empty-dir immutability hole from the security review, GC over-budget signal). 200 cache-era tests. Materialization measured `:clone` (APFS). Note: `mix dev.cache` still takes explicit `--key`; fingerprint wiring (seed publish/restore of `_build`) is E22/E29 work and depends on P3.10 relocation rewrite.
- Evidence: —

### P4. EPIC 4 — WOS consolidated onto the substrate
- [x] P4.1 Map lifecycle in `scripts/wt/operations.sh` (create/init/env/claim/doctor/test/sync/merge/remove/prune) and hooks 53/54.
- [x] P4.2 (`ffb2f0f888`, seed restore landed this round) `wt env` delegates to `dev.env` with no bash fallback; `wt status` gives READY/STALE/PARTIALLY_VALIDATED/NEEDS_FULL_VALIDATION/CACHE_CORRUPT_RECOVERABLE in <2 s; `wt doctor` checks launcher/substrate/build path/stray `_build`. `wt new` now computes `build_seed_key` (`Fingerprint.build_seed_key/1` excludes `source_tree`, so it's computable in the fresh checkout before `deps/`/`_build/` exist) and calls `mix dev.cache restore` — on a published match, `readiness.json` reports `cache.status="hit"`, the real materialization strategy, and `build.ready=true`; on no match or substrate failure it degrades to `"miss"` with a specific reason (never fails `wt new` itself). Added `build_seed_key` to `dev.fingerprint --format json` output (a pre-existing test already asserted it — was failing before this). Two bugs found writing the E2E test: (1) the launcher resolves `apps/prismatic_dev`/`MIX_BUILD_PATH` from the repo it's invoked FROM, not from `dev.fingerprint --cwd` — calls must `cd "$path"` before `_wt_substrate`, matching the existing pattern at `wt_status`, not pass `--cwd` from the main worktree; (2) `date +%s%3N` is GNU-only, BSD/macOS `date` emits a literal `N` suffix that breaks bash arithmetic — switched to second resolution. `worktree-env.sh` calls `mix dev.env` (or its cached JSON) — WOS stops owning env/cache/validation semantics. 87/87 env-delegation tests (8 new: seed publish → wt new → cache hit → materialized payload on disk), stable across 3 repeat runs.
- [x] P4.3 `wt-test` → `mix dev.validate <profile>`; `wt-doctor` → `mix dev.cache doctor quick` + identity check.
- [x] P4.4 `PRISMATIC_TEST_DB_SUFFIX` had no reader anywhere (`config/test.exs` builds every app's test DB name from `MIX_TEST_PARTITION`, never from `PRISMATIC_TEST_DB_SUFFIX`) — confirmed with a repo-wide grep before choosing "wire it up" over "drop the promise": dropping it would leave two concurrent worktrees colliding on the same Postgres test database (real correctness bug for EPIC 4 §7 concurrency, not just an unfulfilled doc comment). `Prismatic.Dev.Env.to_exports/1` now also emits `MIX_TEST_PARTITION=<test_db_suffix>` (same value, the variable actually read); `wt env` inherits it for free (P4.2's no-bash-fallback delegation). Updated: `env_test.exs` (strict order/count contract), `test_env_delegation.sh` (12 variables now), `worktree-env.sh` doc comment.
- [x] P4.5 Landed. Found: `wt clean` refuses worktrees whose only dirt is the append-only gate ledger — needs the same `.aiad/audit/*.jsonl` exclusion as the merge-result gate (P4.6).
- [x] P4.6 Found the same unfiltered `git status --porcelain` dirty-check duplicated 5×: `wt_is_dirty` (lib.sh), `wt_status`, `wt_merge`, `wt_abandon`, `wt_clean` (operations.sh) — none excluded `.aiad/audit/*.jsonl`, so any worktree the gate had just written a ledger line into was refused as dirty everywhere, not only in `wt clean`. Consolidated into one `wt_dirty_status`/`wt_dirty_count` pair in `lib.sh` (same `-- . ':!.aiad/audit/*.jsonl'` exclusion as `quality-merge-result.sh:142`); all 5 callers now delegate to it instead of reimplementing the filter. Regression coverage in `scripts/test/wt/test_unit.sh`: clean repo (0), ledger-only dirt (0, excluded), real change alongside ledger noise (1, still caught) — proves the exclusion doesn't also hide real dirt.
- Evidence: `scripts/test/wt/test_unit.sh` — 39/39 passing (5 new: ledger-exclusion dirty-check).

### P5. EPIC 5 — local/remote CI as executors of the same graph
- [ ] P5.1 Audit `.gitlab-ci.yml`, `.gitlab-ci/**`, `scripts/ci/local-gitlab-*.sh` for inline validation logic (EPIC 0: 124 of 161 jobs embed logic).
- [x] P5.2 (`?`) four `quality:*` jobs → `prismatic-dev dev.validate full --context ci`; evidence local only (CI quota exhausted). Scope for EPIC 7: make the quality/validation jobs call `mix dev.validate <profile>`; leave unrelated jobs (deploy, supply-chain) as they are, listed as deferred.
- [x] P5.3 `local-gitlab-ci.sh`, `local-ci-{services,doctor,env}.sh` deleted (zero callers); `local-gitlab-quality.sh`/`-runner.sh` kept (live callers). Local GitLab emulation delegates to the same command or is deleted (decide on caller evidence).
- [ ] P5.4 Note: CI quota on the free plan is exhausted (`ci_quota_exceeded`) — remote runs cannot be used as evidence; local execution of the same spec is the proof.
- [ ] P5.5 Commit, push, verify.
- Evidence: —

### P6. EPIC 6 — delete sediment that EPIC 7 would otherwise measure
- [ ] P6.1 Re-run caller grep for every EPIC 0 DELETE row (175 dead root mix tasks, `.githooks/legacy/**`, 47 orphan hooks, 13 unincluded CI files, 93 unreferenced just recipes).
- [~] P6.2 (`?`) first group deleted: 6 scripts, 2,177 lines, incl. the `install-no-mercy-hooks.sh` installer that overwrote `.githooks/pre-commit`. Delete rows with zero live callers, one commit per group; justify every survivor in the matrix.
- [ ] P6.3 Note peer claim: `justfile` + `.githooks` were claimed by a peer worktree on 2026-08-16 — check `.claude/worktrees/active/` before touching; coordinate or wait.
- [ ] P6.4 Commit(s), push, verify.
- Evidence: —

---

## Phase E — EPIC 7 (82 steps, one per section of the epic)

### E1. Mission outcome contract (§0)
- [ ] E1.1 Transcribe the correctness / performance / operational / evidence criteria into `docs/development/tooling-consolidation/epic7-acceptance.md` as checkable rows.
- [ ] E1.2 Map each row to the step(s) below that prove it.
- [ ] E1.3 Define the two evidence questionnaires (reuse: WHAT/FROM/WHY/WHICH fp/WHICH trust/HOW MUCH; invalidation: WHAT/WHICH input/WHY/WHAT cone) as the required shape of `--explain` output.
- Evidence: —

### E2. Autonomous execution rules (§1)
- [ ] E2.1 Create the EPIC 7 worktree via `just wt-new claude epic7-turnaround`; claim `apps/prismatic_dev`, `scripts/dev`, `docs/development/tooling-consolidation`.
- [ ] E2.2 Record the forbidden-action list in the worktree notes; confirm `46-team-no-bypass-check` and `scan-bypass-patterns.sh` are live so violations would be caught.
- [ ] E2.3 Set up the background commit/push launcher (`nohup` + `git commit -F`, ledger-stash pattern for `.aiad/audit/*.jsonl` if the dirty-tree guard still counts it).
- Evidence: —

### E3. Reality recovery (§2)
- [ ] E3.1 Capture `pwd`, status, branch, HEAD, log -20, `worktree list --porcelain` into the evidence dir.
- [ ] E3.2 Build the capability table (Env / Fingerprint / Worktree / Cache / Artifact / Validation / Scope / Runner / Telemetry → implementation, callers, status ∈ CANONICAL/PARTIAL/DUPLICATED/DEAD/MISSING) — after Phase P, re-derive from the tree, not from Phase P's claims.
- [ ] E3.3 Commit the table as `epic7-capability-table.md`.
- Evidence: plan-time table above; to be re-derived post Phase P.

### E4. Legacy paths actually dead (§3)
- [x] E4.0 Audit done (read-only agent, 2026-08-20): `epic7-residual-paths.{json,md}` — 88 records: 67 live, 17 dead, 2 docs-only, 2 fixture; 49 migrate, 24 delete, 15 keep. Commit+push of an unchanged tree = **6× `mix compile`, 3 with `--force`** (≈11.5 min recompilation), `credo --strict` 3×, `check.precommit` 2×. Two invisible compiles: `quality/gates.ex:158` (`System.cmd mix compile --force` inside `mix quality.gates`, which has no node in `Profiles`) and the merge-result worktree cold build. 4 distinct `MIX_BUILD_PATH` values. Pre-push `performance.check` (needs 4–6 min, 60 s budget) and `quality.gates_fast` (15 s timeout) never produce a verdict. Landmine: `scripts/install-no-mercy-hooks.sh:29` overwrites `.githooks/pre-commit`.
- [ ] E4.1 Grep the listed operations (`mix deps.get|deps.compile|compile|test|credo|format|check.doctrines`, `MIX_BUILD_PATH=`, `MIX_DEPS_PATH=`, `rm -rf _build|deps`, `git clean|reset`, `quality-*`, `local-gitlab-*`, `cache-manager.sh`, `cache.smart`) over `justfile scripts .githooks .gitlab-ci* .claude .aiad lib apps/*/lib/mix`.
- [ ] E4.2 Classify each hit: canonical node / facade / bypass / dead / docs-only.
- [ ] E4.3 Emit `epic7-residual-paths.json` (schema: operation, path, caller, canonical, reason, action).
- [ ] E4.4 Migrate or delete every `canonical:false` row; re-run until zero unexplained.
- Evidence: —

### E5. Turnaround model (§4)
- [x] E5.0 Drafted by design agent: `epic7-turnaround-model.md` (T0–T13 with TODAY file:line and AFTER commands, SLO table S1–S12). Root cause of the 4:38 plan named: `Mix.Task.run` compiles the project to locate an unloaded task module; at the umbrella root that is 98 apps.
- [ ] E5.1 Write the T0–T13 transition table (input fingerprint, expected work, reusable, invalidated, artifact outputs, validation outputs, asymptotic cost).
- [ ] E5.2 Bind each transition to the canonical command that performs it.
- [ ] E5.3 Use the table as the scenario list for E7 and the test list for E53.
- Evidence: —

### E6. Turnaround SLOs (§5)
- [ ] E6.1 Record the target bands verbatim.
- [ ] E6.2 Record the machine class (12 cores, 24 GB, APFS, Elixir 1.19 / OTP 28) and load ceiling for comparable measurements (≤ 10).
- [ ] E6.3 Persist baseline and final numbers in `epic7-performance-report.md`; FULL validation explicitly out of M5M scope.
- Evidence: —

### E7. Benchmark harness (§6)
- [x] E7.1 Landed (`342d0379d2`), 1:1 tests for every module: `Prismatic.Dev.Bench` + `Record`/`Observer`/`Fixture`/`Context`/`Scenario`/`Store`, scenarios B, C, D, E, F, J, `mix dev.bench <scenario|all|list|summary> [--repeat N] [--dry-run] [--format]`; 60 tests with fake runners; records to gitignored `tmp/bench/`. Deviation: measured step is `mix compile --verbose` at root (graph has no verbose pass-through yet), so `nodes_executed/reused` stay empty until E8 wires `dev.validate` evidence.
- [x] E7.0 Design: `epic7-bench-design.md` — record schema `prismatic.dev.bench-run/1`, two module-count observers (`compile --verbose` parse, `_build` mtime delta fallback), scenarios A–O with grep-verified fixtures (leaf `prismatic_resilience.ex`; core `prismatic_web.ex` with 658 `use PrismaticWeb` dependents; HEEx `layouts/app.html.heex`; compile-time key `config/dev.exs:734 dev_routes` + narrow control `:prismatic_core, :mcp_fallback_enabled`; runtime key `runtime.exs:61-66`; H fixture-only — no safe tracked-lock mutation). Three P0 gates with mutation proofs.
- [ ] E7.1 `PrismaticDev.Bench` in `apps/prismatic_dev` (Elixir, not shell): scenario runner + JSON record per run with the listed fields (scenario, SHA, base SHA, toolchain fp, machine class, CPU, mem, fs, cache state, artifact key, start, duration, bytes, nodes executed/reused, compiled apps, exit).
- [ ] E7.2 Output to `tmp/bench/` (gitignored); curated summaries only in docs.
- [ ] E7.3 `mix dev.bench <scenario> [--repeat N]`; secrets never recorded.
- Evidence: —

### E8. Performance scenarios A–O (§7)
- [ ] E8.A cold bootstrap · [ ] E8.B warm new worktree · [ ] E8.C leaf module · [ ] E8.D core module · [ ] E8.E test-only · [ ] E8.F HEEx/asset · [ ] E8.G root mix.exs · [ ] E8.H mix.lock · [ ] E8.I compile-time config · [ ] E8.J runtime-only config · [ ] E8.K commit after FAST · [ ] E8.L push after commit · [ ] E8.M two concurrent worktrees · [ ] E8.N corrupt artifact (fixture namespace) · [ ] E8.O interrupted publish.
- [ ] E8.P Each scenario has a fixture change generator (deterministic edit + revert) so it is repeatable.
- Evidence: —

### E9. Dependency reuse (§8)
- [x] E9.0 Audit done: `epic7-deps-native-path-audit.md`, `epic7-deps-classification.tsv` — 217 deps: 181 pure BEAM, 22 rebar3, 5 NIF-C built locally (argon2_elixir, bcrypt_elixir, exla, file_system, fs), 9 precompiled downloads (4 rustler_precompiled, 3 cc_precompiler, xla, rustler_precompiled), 10 build-env-sensitive (XLA_BUILD, XLA_CACHE_DIR, EXPLORER_BUILD, MDEX_NATIVE_BUILD, VIX_COMPILATION_MODE, CFLAGS, JSX_FORCE_MAPS, PLUG_CRYPTO_2_0, 2 force-build switches) → these env vars belong in the toolchain fingerprint. `deps/exla/cache` = 665 MB of every 779 MB `deps/` copy; 8 worktrees + root ≈ 7.0 GB deps (6.1 GB duplicated exla cache), `_build` copies ≈ 9.1 GB. `MIX_DEPS_PATH` never set by WOS/hooks/CI.
- [ ] E9.1 Classify the 216 deps: pure BEAM / NIF / Rustler / rebar / env-sensitive / platform-sensitive (`mix deps.tree`, presence of `c_src`, `native`, `rebar.config`).
- [ ] E9.2 Measure whether current flow redownloads / recompiles / duplicates deps per worktree (EPIC 0: 760 MB deps × 41 worktrees).
- [ ] E9.3 Dependency artifact key includes toolchain + arch; mismatch is an explicit MISS with reason.
- Evidence: —

### E10. Native / NIF safety (§9)
- [ ] E10.1 Enumerate native outputs in `_build/dev/lib/**/priv/*.so|*.dylib` and their producing deps.
- [ ] E10.2 Add toolchain dimensions (OS, arch, OTP, compiler, SDK, rustc, cc, dep version, feature flags) to the native sub-fingerprint.
- [ ] E10.3 Regression tests: arch mismatch, toolchain mismatch → MISS.
- Evidence: —

### E11. Compile-time dependency graph (§10)
- [ ] E11.1 Use `mix xref graph --format dot|json` and Mix manifests as the authority; do not reimplement.
- [ ] E11.2 Document the division: artifact layer picks the baseline, Mix decides recompilation.
- [ ] E11.3 Scope resolver (`PrismaticDev.Scope`) reads xref for affected apps; record dependency kinds where xref exposes them.
- Evidence: —

### E12. Protocol consolidation safety (§11)
- [ ] E12.1 Experiment: restore seed, add a protocol impl, confirm Mix reconsolidates; restore seed with stale `consolidated/` and confirm detection.
- [ ] E12.2 If Mix does not detect, model `consolidated/` as a sub-artifact with its own fingerprint.
- [ ] E12.3 Regression test.
- Evidence: —

### E13. Source-path / worktree-path safety (§12)
- [x] E13.0 Audit done (see P3.10): 12 727/13 744 files embed the worktree path, all `.beam` (`compile_info.source`, `debug_info.file`) — harmless; the invalidator is the manifest `cache_key` cwd. Dev has no umbrella `consolidated/` (`consolidate_protocols: Mix.env() == :prod`) → E12 applies to prod/test builds only. Side defects: `changelog_live.ex` `@external_resource` resolves one `../` too far; 7 beams hard-code `/Users/korczis/dev/prismatic-platform` from source literals.
- [ ] E13.1 Audit absolute paths in a published seed: BEAM `compile_info`, debug info, `external_resource`, manifests, `priv` symlinks, deps `src` links, native debug symbols (`grep -rl "$OLD_PATH"` over the payload + `:beam_lib.chunks`).
- [ ] E13.2 Classify each: safe / harmless / cache-invalidating / must rewrite.
- [ ] E13.3 Relocation test: publish at path A, restore at path B, no-op compile must be a no-op; symlinks re-pointed at materialization.
- Evidence: —

### E14. APFS copy-on-write proof (§13)
- [ ] E14.1 Detect fs capability (`diskutil info`, `statfs`); choose clone / reflink / copy.
- [ ] E14.2 Measure logical vs physical size before/after (`du -A` vs `du`, or `df` delta) for a real seed.
- [ ] E14.3 Record strategy + numbers in the bench record.
- Evidence: —

### E15. Shared dependency source policy (§14)
- [ ] E15.1 Decide separately: deps SOURCE sharing (read-mostly, shared `MIX_DEPS_PATH` candidate) vs compiled OUTPUT (private, seeded).
- [ ] E15.2 If source is shared: lock around `deps.get`, or immutable per-lock-hash deps snapshot; test two concurrent `deps.get` against the same target.
- [ ] E15.3 Document the decision.
- Evidence: —

### E16. Result-cache trust model (§15)
- [ ] E16.1 Producer classes: LOCAL_UNVERIFIED / LOCAL_VALIDATED / CI_VALIDATED / MAIN_BASELINE / RELEASE_VALIDATED.
- [ ] E16.2 Result record fields: node, node impl version, input fp, producer, tree, scope, result, timestamp, evidence ref.
- [ ] E16.3 Policy table: which execution context accepts which trust level; enforced in `ResultCache.satisfies?/3`.
- Evidence: —

### E17. Failure cache policy (§16)
- [ ] E17.1 PASS reusable under exact fp + trust; FAIL stored as diagnostic only, never gates.
- [ ] E17.2 Surfaced cached failure prints CACHED FAILURE + producer + fp + reproduction command.
- [ ] E17.3 Test: changed input after FAIL → automatic rerun.
- Evidence: —

### E18. Single-flight (§17)
- [ ] E18.1 Key-scoped producer lock; second requester waits on the lock and consumes the published artifact.
- [ ] E18.2 Waiter detects dead producer (PID liveness) → bounded takeover.
- [ ] E18.3 Tests: same-key concurrent, producer killed mid-way.
- Evidence: —

### E19. Crash and stale-lock recovery (§18)
- [ ] E19.1 Lock metadata: PID, host, owner, started_at, key, state.
- [ ] E19.2 Stale = PID dead on same host (primary) + age bound (secondary); never remove a live process's lock.
- [ ] E19.3 Tests: SIGKILL producer, half-created tmp artifact, consumer arrival.
- Evidence: —

### E20. Cache poisoning protection (§19)
- [ ] E20.1 Manifest schema validation; key == hash(manifest identity); payload checksum verified before use.
- [ ] E20.2 Reject path traversal, symlink escape, unexpected file types during materialization.
- [ ] E20.3 No archive extraction over cache root; import path (if any) stages to tmp first.
- Evidence: —

### E21. Artifact manifest (§20)
- [ ] E21.1 Implement the schema (schema, kind, key, source{repository, base_sha, tree}, environment{mix_env, toolchain_fp, dependency_fp, compile_config_fp}, producer{context, validation_level}, payload{checksum, logical_bytes}).
- [ ] E21.2 Schema version bump invalidates old entries deterministically (test).
- Evidence: —

### E22. Artifact selection algorithm (§21)
- [x] E22.1 (`Seed.Select`, exact → ancestor on same baseline → deps-only(partial) → miss; explain per component). Priority: exact fp → exact base commit → nearest compatible ancestor (`git merge-base`) → deps-only → cold.
- [ ] E22.2 Ancestor candidates must pass toolchain + deps + compile-config compatibility.
- [ ] E22.3 `--explain` prints the selection reasoning; never "latest".
- Evidence: like E31.1, this `[x]` predates any commit — the code lived only in the same abandoned worktree (`.claude/worktrees/agent-a22d6ab0c3d907b46`) and was recovered in the same pass (2026-08-22): `Prismatic.Dev.Seed.{Event,Provenance,Publish,Relocate,Restore,Select,Symlinks}` (~1,900 lines) plus `mix dev.seed` and 7 test files (44 tests, 5 doctests, 0 failures). Required 3 small coupled fixes to compile against this branch's own `Prismatic.Dev.Cache.*` (which had diverged since the seed code was written): `Manifest` gained optional `build_root`/`seed` fields (additive, `nil`-default, opt-in validation — ported verbatim from the source worktree's own already-coupled change), `Store` gained `list/1` (kind-filtered listing) and its `Cache` facade delegation plus 4 `seed_*` facade delegations. Found and fixed one real bug while verifying (not present in either worktree before this fix): `Store.install/3` hardcoded a 60s lock-acquire timeout and silently discarded the caller's `:lock_timeout_ms` option — `Publish.publish/2`'s own moduledoc already documented `:lock_timeout_ms` as honored and `{:error, {:lock, :timeout}}` as the failure shape, but neither was true; `publish_test.exs`'s own "held lock → timeout, not a hang" test caught it (60s ExUnit timeout instead of the asserted ~200ms). Fixed: `install/3` → `install/4` threading `opts` through, `:lock_timeout_ms` read with the old 60s constant as fallback, and the acquire-failure branch now tags `:timeout` as `{:lock, :timeout}` per the documented contract. `mix compile --warnings-as-errors` clean; `mix format --check-formatted` clean; `mix credo --strict` clean (pre-existing nesting/complexity advisories in the recovered code, none new).

### E23. Prefetch / warming (§22)
- [ ] E23.1 Warm triggers: main advanced, successful merge, explicit `mix dev.cache warm`.
- [ ] E23.2 Only `dev` and `test` envs, and only if both are shown to be used.
- [ ] E23.3 No daemon.
- Evidence: —

### E24. Cache lifecycle and GC (§23)
- [ ] E24.1 Track kind, size, created, last_use, base rev, pin, active worktree refs, trust.
- [ ] E24.2 Protect current main baseline, recent generations, worktree-referenced, in-progress, pinned.
- [ ] E24.3 `gc plan | --dry-run | --execute`; no `find -mtime -delete`.
- Evidence: —

### E25. Disk-pressure response (§24)
- [ ] E25.1 Configurable size threshold; report + ranked eviction candidates when near it.
- [ ] E25.2 Evict regenerable low-value first; never worktree or source state.
- Evidence: —

### E26. Validation node cost model (§25)
- [ ] E26.1 Record per-node median, p95, hit rate, scope size in `tmp/` or cache root stats (not source-controlled).
- [ ] E26.2 Executor uses it for concurrency and single-flight decisions only.
- Evidence: —

### E27. Safe concurrency limits (§26)
- [ ] E27.1 Inventory concurrency sources (Mix schedulers, ExUnit async, runner jobs, Claude sessions, cache producers, asset builds, native compilers).
- [ ] E27.2 Per-machine substrate budget (max heavy builds / heavy validations / light validations) derived from `System.schedulers_online`; lock-file semaphore.
- Evidence: —

### E28. Resource pressure adaptation (§27)
- [ ] E28.1 Under high load: no duplicate heavy producer, reduced optional parallelism, reuse active producer.
- [ ] E28.2 Distinguish progressing / stalled / waiting-lock / waiting-producer in status output (cpu_time vs etime).
- Evidence: —

### E29. Claude Code fast path (§28)
- [x] E29.0 Design: `epic7-fastpath-design.md` — invocation model (a) `cd apps/prismatic_dev && mix dev.<task>` behind a ≤15-line launcher `scripts/dev/prismatic-dev`; measured 1.07 s for `dev.fingerprint --explain`. (c) `mix run --no-compile` rejected (loads 98 mix.exs, needs beams); (b) escript deferred unless child boot > 2 s. Follow-up: make prismatic_dev deps `only: :test`. Readiness JSON + `wt-status` state machine specified; status reads persisted evidence (`tree_sha`, `fingerprint`, `next_profile`, `index.jsonl`) + `write-tree`/`status --porcelain` only.
- [ ] E29.1 `just wt-new claude <task>` → restore seed → readiness JSON (worktree, base_sha, cache{status, artifact, materialization_ms}, build{private_path, ready}, validation{reusable_nodes}).
- [ ] E29.2 `source scripts/worktree-env.sh` + `just check fast` documented as the only commands Claude needs.
- Evidence: —

### E30. Claude session handoff (§29)
- [ ] E30.1 `just wt-status` → READY / STALE / PARTIALLY_VALIDATED / CACHE_CORRUPT_RECOVERABLE / NEEDS_FULL_VALIDATION from persisted metadata, no recomputation.
- [ ] E30.2 Shows identity, fingerprint, build state, provenance, last FAST result, changed scope, next validation.
- Evidence: —

### E31. Commit fast path (§30)
- [x] E31.0 Design note: ledger `aiad-commit-gate.sh:283-292` records `staged_for_commit` = parent sha (event identity, not content); add `tree_sha`, `diff_sha`, `gate_version`; evidence stores `ledger_ref`, never a copy; E57 AI-review reuse keys on `diff_sha`. Known limitation: `scope.ex:227` uses `--diff-filter=ACMR` so deletions never widen scope — covered by tree fingerprint, noted for E35.
- [x] E31.1 Recovered from an abandoned worktree's untracked files (`.claude/worktrees/agent-a22d6ab0c3d907b46`, never committed anywhere — data-loss risk closed) and integrated: `Prismatic.Dev.Validation.{Trees,NodeFingerprint,Reuse}` (`trees.ex` 232 lines, `node_fingerprint.ex` 249 lines, `reuse.ex` 423 lines — copied verbatim, no adaptation needed) plus their test files (`trees_test.exs` 112, `node_fingerprint_test.exs` 220, `reuse_test.exs` 342 lines). Reconciled against `git_env.ex`/`scope.ex` (already present on this branch): `Trees` is git plumbing (`write-tree`, `merge-tree --write-tree`, `hash-object`, `ls-tree`) that *consumes* `GitEnv.scrubbed/0` for every `System.cmd`, same pattern `Scope.run_git/2` already used — complementary, not a duplicate; no rename needed. Closed 5 real gaps the recovered code depended on that did not yet exist here: `Node.reusable?/1` (new — `:git_policy` class added to `Node.class/0`, excluded from reuse), `ResultCache.latest/1` (new — most-recent record across a node's fingerprints, used by `Reuse`'s miss explainer), `ResultCache.t/0` gained an `:inputs` field (additive JSON round-trip, threaded through `new/1`/`encode/1`), `Scope.mode/0` gained `{:merge, sha}` (diff from `sha`'s own tree to `git merge-tree --write-tree sha HEAD`, isolating the branch-only contribution — verified against the recovered merge-mode test, which caught a first wrong implementation using `merge-base` instead of `sha`'s tree as the diff origin), `Graph.plan/3` gained an `opts[:nodes]` registry-override seam (test fixture injection only). Added `Validation.plan_with_reuse/2` (delegates to `Reuse.plan/2`) and made `Validation.run/2` reuse-aware: HIT nodes are executed as in-process no-ops (`Executor.ex` untouched — its tested dependency-propagation/fail-fast logic still governs a HIT exactly like a pass) then relabelled `:reused` post-hoc; `Evidence` gained `nodes_reused`/`tree_sha`/`head_sha`/`fingerprint_key`/`merge_tree_sha` top-level fields and a `totals.reused` counter (additive; existing exact-match assertion in `evidence_test.exs` updated for the new key). Compile: `mix compile --warnings-as-errors --force` clean in both dev and test envs (whole app, 45/47 files). Tests: `mix test` — 309 tests, 51 doctests, 5 properties, 0 failures (stable across repeat runs); `mix format --check-formatted` exit 0 on all 13 new/changed files (root Quokka config); `mix credo --strict` clean on every changed file after one nesting-depth refactor in `ResultCache.latest/1`. E31.2 (hook wiring) untouched — `.githooks/pre-commit` still calls `mix check.precommit` unchanged; that remains a separate, larger, sequential step.
- [ ] E31.2 Every HIT is fingerprint-backed; prior AI-review gate ledger (`.aiad/audit/commit-gate-passed.jsonl`) integrated, not duplicated.
- Evidence: —

### E32. Pre-push fast path (§31)
- [ ] E32.1 Same decision procedure; runs only pre-push policy + profile delta + remote integrity.
- [ ] E32.2 Branch changed since validation → correct invalidation (test).
- Evidence: —

### E33. Merge-result fast path (§32)
- [x] E33.0 First cut landed on main: `quality-full.sh` in differential mode (`QUALITY_STATUS_FILE` set) no longer executes steps whose fail literal is already in `.aiad/baselines/quality-full-main-failures.txt` — their outcome cannot change the verdict. They are recorded as still failing (conservative, ratchet unchanged); `QUALITY_FULL_RUN_BASELINED=1` restores execution for baseline regeneration. Trigger: the docs-only push of `2cbd020b66` sat >40 min in `mix quality.gates` → full-umbrella Dialyzer, a step the baseline already tolerates. Test: `test/scripts/test_differential_gate.sh` 14/14 with a stub `mix` proving skip / no-skip / absolute-mode behaviour. Remaining push cost is now `check.precommit` + `sobelow` on the merge result.
- [ ] E33.1 Merge-result tree via `git merge-tree --write-tree` (already canonical in `quality-merge-result.sh:222`); fingerprint that tree.
- [ ] E33.2 Reuse nodes whose inputs are identical; run integration-delta nodes.
- Evidence: —

### E34. No-op proof (§33)
- [x] E34.1 `reuse_test.exs`: second identical plan = all HIT; fails with lookups disabled (mutation-proven). Regression test: same tree/toolchain/config/impl twice → second run: 0 modules compiled, 0 expensive nodes executed.
- Evidence: —

### E35. Invalidation proof (§34)
- [ ] E35.1 Implement the 9-row matrix as tests; derive actual results from behavior; document deviations from the table.
- Evidence: —

### E36. Cache explainability (§35)
- [ ] E36.1 `mix dev.cache explain` prints per-component changed/unchanged and the fallback chosen.
- [ ] E36.2 `mix dev.validate --explain` prints per-node miss reason with changed files.
- Evidence: —

### E37. Cache doctor (§36)
- [ ] E37.1 `quick` (root, schema, perms, free space, locks, tmp, baseline availability, worktree refs), `deep` (manifest integrity sample/all), `repair` (regenerable state only).
- Evidence: —

### E38. Observability (§37)
- [ ] E38.1 `:telemetry` events `cache.{lookup,hit,miss,corrupt,publish,restore,gc}`, `validation.node.{hit,run}`, `worktree.{create,ready}`, `build.incremental` with duration/key/kind/scope/reason; no source or secrets.
- Evidence: —

### E39. Performance regression gate (§38)
- [ ] E39.1 Deterministic semantic gates (warm worktree full-compiles; no-op runs all nodes; two same-key producers) as ordinary tests.
- [ ] E39.2 Timing benchmarks on-demand (`mix dev.bench`), not in pre-commit.
- Evidence: —

### E40. Static anti-pattern checks (§39)
- [ ] E40.1 Narrow check for newly added shared writable `MIX_BUILD_PATH`, `rm -rf _build` in workflows, new quality shell pipelines, CI bypassing the validator, second fingerprint impl, time-based cache keys — wired into `mix dev.validate` as a changed-file-scoped node.
- Evidence: —

### E41. Justfile / CLI guarantee (§40)
- [x] E41.0 Audit: `epic7-facade-audit.{md,tsv}` — facade layer 14,780 logic lines, 351 (2.4 %) delegation; justfile 358 recipes, 131 facades, 72 with ≥10 logic lines; `check/precommit/ci/strict` recipes already clean; `pre-push` 478 logic / 8 delegation lines; `validate-*` recipe cluster reimplements doctrine checks; 52 `validate-*.sh`, 7 in mix aliases (2 `|| true`). **Zero-caller scripts (1177 logic lines)**: `local-gitlab-ci.sh`, `local-ci-services.sh`, `local-ci-doctor.sh`, `local-ci-env.sh` → DELETE. `quality-unified.sh` + `cache-manager.sh` are live via `.gitlab-ci.yml:30,51` includes — a CI-only second stack invisible to local gates and to `quality-parity-check.sh`. `scripts/credo-fast.sh:8` diffs `HEAD origin/main` with reversed operands. 14 of 16 matrix verdicts still open. Worktree lifecycle duplicated: `quality-merge-result.sh:337` adds an unregistered worktree.
- [ ] E41.1 For each substrate recipe: short, delegates, no DAG/fingerprint/key logic.
- [ ] E41.2 Measure logic LOC in `justfile`, `scripts/ci`, `scripts/wt`, `.githooks`; report.
- Evidence: —

### E42. Cache delete test (§41)
- [ ] E42.1 Delete cache root in isolated namespace; run the loop; correctness unchanged, only slower.
- Evidence: —

### E43. Worktree delete test (§42)
- [ ] E43.1 Delete disposable worktree; cache still valid; next worktree restores.
- Evidence: —

### E44. Base branch advance test (§43)
- [ ] E44.1 Worktree from A, main → B; selection seeds from A-compatible, not B.
- Evidence: —

### E45. Rebase test (§44)
- [ ] E45.1 Rebase onto B; identity valid, fingerprint changes, baseline selection updates, stale results invalidate.
- Evidence: —

### E46. Cherry-pick / merge test (§45)
- [ ] E46.1 Tree changes without edits are detected by tree identity, not mtime.
- Evidence: —

### E47. Clock independence (§46)
- [ ] E47.1 Touch files with different mtimes; artifact reuse unaffected (test).
- Evidence: —

### E48. Reboot / session restart (§47)
- [ ] E48.1 Produce, kill, new process restores; metadata on disk only; stale locks recover.
- Evidence: —

### E49. Multi-machine boundary (§48)
- [ ] E49.1 Document identity vs transport separation; no networking.
- Evidence: —

### E50. Security review (§49)
- [ ] E50.1 Threat table (symlink, traversal, malicious manifest, perms, remote poisoning, extraction, secrets, command execution via metadata); manifests are data, never `eval`'d.
- Evidence: —

### E51. Documentation (§50)
- [ ] E51.1 One canonical doc `docs/development/developer-turnaround.md` (architecture, identity, lifecycle, worktree integration, validation reuse, trust, fallback, performance model, diagnostics, Claude fast-path section); others link to it.
- Evidence: —

### E52. Migration / compatibility (§51)
- [ ] E52.1 Measure callers of each wrapper; delete those with none; document caller/reason/deletion condition for survivors.
- Evidence: —

### E53. Test suite (§52)
- [ ] E53.1 The 30 listed regression tests present and green; property tests for fingerprint invariants; no timing tests in the unit suite.
- Evidence: —

### E54. Measure before and after (§53)
- [ ] E54.1 Same harness, same machine class, load recorded; table of scenarios BEFORE/AFTER/DELTA + hit ratio, node reuse ratio, compiler invocations, full compiles, bytes materialized, disk amplification.
- Evidence: —

### E55. Turnaround budget breakdown (§54)
- [ ] E55.1 Actual per-phase breakdown for one representative iteration.
- Evidence: —

### E56. Bottleneck prioritization (§55)
- [ ] E56.1 Rank remaining cost by measured share; optimize the largest safe one first.
- Evidence: —

### E57. AI review / external gates (§56)
- [x] E57.0 Audit: the AI review gate has no cache (`.cache/ai_review` is scratch only); the ledger records the parent sha, so identical diffs are indistinguishable; the script itself logs the same diff costing 154 s / 229 s / >300 s in one day (`aiad-commit-gate.sh:52-53`). Review is a pure function of (staged diff, prompt, model) → key on `sha256(git diff --cached)` + model id.
- [ ] E57.1 Key AI review by diff identity + model version; reuse policy + expiry; record in ledger.
- Evidence: —

### E58. Doctrine gate granularity (§57)
- [x] E58.0 Audit: `epic7-gate-granularity.md` — runner dispatches 20 pillars (not 24); `mloc` pillar complete but never dispatched; **`--changed` is a no-op in 6 pillars** (`docs`, `otel`, `m5m`, `nwb`, `nmsc`, `nmnd` read the whole working-tree file); `:doctrines_changed` bundles 3 scope classes so `fingerprint_inputs: [:changed_files]` is unsound (`hygiene.check_gitignore/0` global, `rdme` app-scoped); `@ci_test_exclusions` misses `--exclude benchmark` (494 extra tests vs `mix.exs:576`); `:ratchet_promo_broken_refs` and `:promo_links` declare changed-file inputs but scan globally; 648 root `test/` files unreachable (no `test_paths`); `quality.gates_fast` is a **7th forced recompile** (`gates_fast.ex:168-170`). `mix format <files>` safe only at repo root (Quokka in root `.formatter.exs` only).
- [ ] E58.1 Classify each `check.doctrines` pillar: changed-file / affected-app / global / Git-event / release-only; encode in the graph.
- Evidence: —

### E59. Format / Credo fast path (§58)
- [ ] E59.1 Pass affected files where the tool supports it; global where invariants demand; explain.
- Evidence: —

### E60. Test selection (§59)
- [ ] E60.1 Affected tests from app ownership + xref + integration boundaries + changed support/config; expand when uncertain; record selection reason.
- Evidence: —

### E61. FULL validation de-duplication (§60)
- [ ] E61.1 FULL reuses identical-fingerprint evidence; document which gates require fresh execution and why.
- Evidence: —

### E62. Cache versioning (§61)
- [ ] E62.1 Explicit schema + fingerprint algorithm versions; bump → deterministic invalidate/migrate (test).
- Evidence: —

### E63. Self-healing (§62)
- [ ] E63.1 Auto-recover corrupt entry / stale lock / orphan tmp / invalid seed by discard + recompute; never touch source or Git history.
- Evidence: —

### E64. Failure UX (§63)
- [ ] E64.1 Miss/rejection messages name the component, reason, fallback, and reproduction command.
- Evidence: —

### E65. Status UX (§64)
- [ ] E65.1 One-screen status (worktree, base, seed, source, toolchain, private build, changed apps, FAST evidence, cache size, locks); sub-second.
- Evidence: —

### E66. Operational acceptance test (§65)
- [ ] E66.1 Run steps A–M on a disposable branch with a fixture change; record each timing; discard the branch.
- Evidence: —

### E67. Multi-worktree acceptance test (§66)
- [ ] E67.1 WT-A backend leaf, WT-B template, WT-C test-only concurrently; record hits, single-flight events, paths, load, wall, contention.
- Evidence: —

### E68. Main baseline publish contract (§67)
- [ ] E68.1 Trusted baseline = clean main tree + complete toolchain fp + compile ok + required baseline validation + complete manifest + atomic publish; trust level recorded.
- Evidence: —

### E69. Main update integration (§68)
- [ ] E69.1 One producer per new main revision; others reuse compatible or wait (single-flight on the baseline key).
- Evidence: —

### E70. Cache warming ownership (§69)
- [ ] E70.1 Exactly one warm coordinator (`PrismaticDev.Cache.Warm`); hooks/CI only request.
- Evidence: —

### E71. No background daemon required (§70)
- [ ] E71.1 CLI-only cold start proven in a fresh shell.
- Evidence: —

### E72. Provenance of saved work (§71)
- [ ] E72.1 Every performance claim cites artifact id, source SHA, sizes, durations, modules recompiled.
- Evidence: —

### E73. Final anti-duplication audit (§72)
- [ ] E73.1 Re-run topology scan; one owner each for env, fingerprint, cache identity, publication, seed selection, DAG, scope, worktree lifecycle, local validation, CI validation.
- Evidence: —

### E74. Update canonicalization matrix (§73)
- [ ] E74.1 No INVESTIGATE / WRAP_TEMPORARILY without reason + deletion condition.
- Evidence: —

### E75. Documentation consolidation (§74)
- [ ] E75.1 Grep stale phrases/commands; redirect to the canonical doc; root navigation points to it; no new duplicate reports.
- Evidence: —

### E76. Required output artifacts (§75)
- [ ] E76.1 Canonical doc, benchmark methodology, before/after report, updated matrix — and nothing machine-generated in bulk.
- Evidence: —

### E77. Commit strategy (§76)
- [ ] E77.1 Granular commits in the suggested order, each compiling, tested, coherent, pushed.
- Evidence: —

### E78. Performance regression budget (§77)
- [ ] E78.1 Contract: P0 semantic gates block CI; P1 timing flags by variance.
- Evidence: —

### E79. Final acceptance matrix (§78)
- [ ] E79.1 Fill every row of the six groups with PASS/FAIL + evidence link.
- Evidence: —

### E80. Performance verdict (§79)
- [ ] E80.1 Per benchmark: PASS / PARTIAL / FAIL / NOT_MEASURABLE; for non-PASS: measured, target, largest cause, next action.
- Evidence: —

### E81. Final report (§80)
- [ ] E81.1 16-section report in `epic7-final-report.md`.
- Evidence: —

### E82. Terminal verdict + execution order (§81–82)
- [ ] E82.1 One of COMPLETE / PARTIAL / BLOCKED, exactly as specified.
- [ ] E82.2 Execution followed the 19-item order of §82; deviations named.
- Evidence: —

---

## Refinement log

| When | Step | What changed in the plan | Why |
|---|---|---|---|
| 2026-08-20 | plan | Added Phase P (P1–P6) before E1 | EPIC 1–6 not on main; EPIC 1 recoverable from dangling `62589bd2e8`, EPIC 3 staging lost |
| 2026-08-20 | P1 | `quality-full.sh` delegation moved from P1.4 to E33 | main's differential gate has a literal-string contract with its baseline; replacing it with a wrapper would break the push gate |
| 2026-08-20 | P1 | Added design input to E7/E29: plan/status must run without umbrella compile | `--plan` cost 4 min 38 s in a fresh worktree |
| 2026-08-20 | P1 | Scenario L evidence: docs-only push ran full `quality-full` on merge-result | observed on push of `2cbd020b66` |
| 2026-08-20 | P2 | Added P2.1b: env derivable from identity, not inherited shell state | hook built a second cold `_build` when the commit shell had not sourced the env |
| 2026-08-20 | P1 | AI commit gate round 1 blocked with 3 P1 findings; 2 accepted (process-group kill, silent parse swallow), 1 refuted (output cap is bounded); round 2 blocked by PERF `<>`-in-reduce | fixes + mutation-proven tests; `Scope` now widens unparseable apps to depend on all |
| 2026-08-20 | integration | Six merged worktrees removed (`wt abandon --force` + `wt clean`), 16 stale registry records archived; five finished peer commits cherry-picked (gc-scope, runtime-ci-baseline, orphan docs, credo fix, ADR unify); EPIC 0 evidence docs salvaged | repo toward a clean state; `security-deps-update` (mix.lock conflict), `claude-tooling-modernization` (deletes agent catalog), `repository-consolidation` (984 dirty), `pg-timescale-meili` (fixture debris) left with reasons |
| 2026-08-20 | flow | Sequential commit+push queue runner; rebase onto origin/main before every push (pre-push gate runs `quality-full.sh` from the pushing tree) | a branch without main's gate fix re-ran Dialyzer; runner also unions append-only ledgers around rebase |
| 2026-08-20 | fan-out | P2 (Env+Fingerprint) and P3 (Cache) implemented by parallel agents in isolated worktrees, app-only compile; E4, E9/E10/E13, E5/E6/E8 run as read-only audits in parallel | user requested fan-out; these steps share no files |
| 2026-08-21 | E31.1 | Marked `[x]` VERIFIED (was `[~]` with an uncertain `(?)` note); `Trees`/`NodeFingerprint`/`Reuse` recovered from an abandoned worktree's untracked files and integrated, closing a real data-loss risk | a prior session had written and tested these modules but never committed them anywhere; the worktree they lived in was scheduled for cleanup as part of an unrelated repository-convergence effort |
| 2026-08-22 | E31.1/E22.1 | AI-review round on the E31.1 commit failed with 2 P0/2 P1/1 P2: `Reuse.decide/4` fixed to key non-dev contexts on their real `Mix.env/0` (was hardcoded `:dev`); `NodeFingerprint`/`Reuse` fixed so the unstaged-tracked-file HIT-refusal rule applies to working modes (`{:base,sha}`/`{:merge,sha}`), not just `:staged` (`exact_tree/3` had hardcoded `unstaged: []` for working modes). A second review round on the fixed commit found 1 P0 (documented, not a bug: untracked files are out of scope for reuse identity by design) + 2 more P1 + 1 P2: `Trees.merge_tree/2` now validates the parsed line is a 40-hex oid before trusting it (a warning line ahead of the oid could otherwise corrupt a tree identity); `ResultCache.latest/1` now parses timestamps with `DateTime.from_iso8601/1` instead of comparing ISO8601 strings lexicographically; `Reuse.record/3`'s silent `ResultCache.put/1` failure now logs a warning (still fail-open); `execute_with_reuse/6` now calls `Reuse.hit_ids/1` instead of duplicating its filter inline. Separately recovered E22.1 (`Seed.*`, ~1,900 lines, same abandoned worktree, same "marked `[x]` with no commit" gap) — see E22's own evidence line for detail, including a real `Store.install/3` lock-timeout bug found and fixed while verifying it. | 2 independent AI-review rounds on genuinely different code, not noise on the same finding — each caught real, distinct correctness gaps; the second round's own P0 asked for exactly the kind of "confirm intentional vs. bug" documentation this session already had precedent for from `Trees.unstaged_tracked_changes/1`'s existing docstring |
