# EPIC 7 — `Prismatic.Dev.Bench` design (E7 / E8 / E39)

Read-only design. Paths: `WT` = `/Users/korczis/dev/prismatic-worktrees/claude-epic7-turnaround-20260820-172247`, `ROOT` = `/Users/korczis/dev/prismatic-platform`. Nothing was executed with `mix`; every "expected" count is a prediction from Mix's dependency rules and is marked where unverified.

## 1. Placement and constraints

- Module tree: `WT/apps/prismatic_dev/lib/prismatic_dev/bench.ex` (`Prismatic.Dev.Bench`), `bench/scenario.ex` (behaviour + registry), `bench/record.ex` (schema + JSON), `bench/fixture.ex` (deterministic edit/revert), `bench/observe.ex` (module-count observation), `WT/apps/prismatic_dev/lib/mix/tasks/dev.bench.ex`.
- Pure stdlib, same rule as the app (`WT/apps/prismatic_dev/README.md:16-17`, `mix.exs:32-36`): native `JSON`, `System.cmd`, `File`, `:crypto`. Subprocesses go through the existing `Prismatic.Dev.Validation.PortRunner` (hard deadlines) with `GitEnv.scrubbed()` env (`validation/git_env.ex`).
- The bench never runs inside the worktree that hosts the substrate source under test: scenarios that mutate files run in a **bench worktree** created via `wt new ci bench-<scenario>` so a crash cannot leave the developer's tree dirty. Fixtures still revert explicitly.
- Secrets: the record contains no env values, only names of fingerprint components; `System.get_env` is never serialized.

## 2. Run record schema — `prismatic.dev.bench-run/1`

Written to `<repo_root>/tmp/bench/<YYYYMMDDTHHMMSSZ>-<scenario>.json` (`tmp/` is gitignored: `ROOT/.gitignore:356`). With `PRISMATIC_LOG_DIR` set (worktree env, `operations.sh:567`), write under `$PRISMATIC_LOG_DIR/bench/` instead — mirrors `Evidence.evidence_dir/1` (`evidence.ex:70-75`) so worktrees never collide.

| Field | Type | Source |
|---|---|---|
| `schema` | `"prismatic.dev.bench-run/1"` | constant |
| `scenario` | `"A".."O"` | argv |
| `repeat_index`, `repeats` | int | `--repeat N` |
| `repo_sha` | hex | `git rev-parse HEAD` in bench worktree |
| `base_sha` | hex or null | `git merge-base origin/main HEAD` (scenarios L/M) |
| `toolchain_fingerprint` | hex | `Prismatic.Dev.Fingerprint.toolchain/0` (P2.2); until P2 lands: sha256 of `System.version()`, `System.otp_release()`, `:erlang.system_info(:system_architecture)` |
| `machine_class` | string | `"12c-24g-apfs"` derived: `System.schedulers_online/0`, `sysctl -n hw.memsize`, `diskutil info /` ("File System Personality") |
| `cpu_count`, `mem_class_gb` | int | as above |
| `fs_type` | `"apfs" \| "other"` | as above |
| `load_1m` | float | `uptime` parse — row is flagged `comparable: false` when > 10 (E6.2) |
| `cache_state` | `"cold" \| "warm" \| "hit" \| "miss" \| "corrupt"` | scenario precondition actually observed (from `mix dev.cache lookup --json`, P3.7) |
| `artifact_key` | hex or null | cache lookup result |
| `started_at` | ISO 8601 UTC | `DateTime.utc_now/0` |
| `duration_ms` | int | `System.monotonic_time/1` delta around the measured step only (fixture prep/revert excluded) |
| `bytes` | `{build: int, deps: int, unique: int}` | `du -sk` of `MIX_BUILD_PATH` and `deps/`; `unique` = `df` free-space delta around materialization (ASSUMPTION: APFS clone accounting; recorded as-is, never asserted on) |
| `nodes_executed`, `nodes_reused`, `nodes_skipped` | `[node_id]` | parsed from the evidence JSON the measured `mix dev.validate` wrote (`results[].status`, plus a future `:reused` status from the result cache P3.5) |
| `modules_compiled` | int or null | §3 |
| `apps_recompiled` | `[app]` | §3 |
| `exit_status` | int | of the measured command |
| `assertion` | `{name, expected, actual, pass: bool}` | scenario's semantic assertion |
| `evidence_path` | path | the `dev-validate` evidence file |
| `notes` | `[string]` | free-form, e.g. fallback copy strategy |

## 3. Observing "modules compiled" without instrumenting Mix

Two independent observers; the record stores both and their agreement.

1. **Output parsing**: run the compile step as `mix compile --warnings-as-errors --verbose` (ASSUMPTION: `--verbose` prints one `Compiling N files (.ex)` line per app and, in recent Elixir, one `Compiled lib/...ex` line per file; counts are taken from the `Compiled ` lines, falling back to summing `Compiling N files`). The canonical node command is `["compile", "--warnings-as-errors"]` (`profiles.ex:76`); the bench passes `--verbose` through a `PRISMATIC_DEV_COMPILE_VERBOSE=1` env honoured by the node, so the validation graph stays the only implementation.
2. **`_build` manifest deltas**: before/after snapshot of `<MIX_BUILD_PATH>/<env>/lib/<app>/.mix/compile.elixir` mtime and of `ebin/*.beam` mtimes (`File.stat!/1`). `apps_recompiled` = apps whose manifest mtime moved; `modules_compiled_by_mtime` = `.beam` files whose mtime moved. Manifest-only movement with 0 beams = "checked, nothing compiled".

Observer disagreement is recorded, not resolved, and fails the P0 no-op gate (§6) only when both say > 0.

## 4. `mix dev.bench <scenario> [--repeat N] [--keep] [--json]`

- `--repeat N` runs prep → measure → revert N times; records are one file per repeat.
- `--keep` leaves the bench worktree for inspection (default: `wt remove`).
- Exit 0 when every repeat's `assertion.pass` is true; 1 otherwise; 2 on usage. Timing is never an exit criterion (E39.2).
- The task is invoked the fastpath way (`cd apps/prismatic_dev && mix dev.bench ...`, fastpath doc §2) so the harness itself never compiles the umbrella.

## 5. Scenarios A–O — fixtures, steps, assertions

Common prep for every mutating scenario: bench worktree W at `HEAD`; `mix dev.env --json` → env; `mix dev.cache restore` (warm scenarios) or none (cold); `mix dev.validate fast` once to reach T5 (0-module compile) unless the scenario says otherwise. Common cleanup: `git -C W checkout -- <fixture paths>`; `git -C W status --porcelain` must be empty; assertion "tree restored" = `git write-tree` equals the pre-fixture value.

Fixture files were chosen by reading code; reference counts below are from `grep` over `apps lib config test` (`*.ex *.exs *.heex`).

| Sc | Name | Fixture (exact edit) | Preconditions | Measured step | Pass assertion (deterministic) | Revert |
|---|---|---|---|---|---|---|
| A | cold bootstrap | none | fresh worktree, empty cache root (`PRISMATIC_CACHE_ROOT` pointed at a temp dir), no `deps/`, no `_build` | `mix deps.get` + `mix dev.validate fast` + `mix dev.cache publish` | `exit_status == 0`; after publish `mix dev.cache lookup` returns HIT for the same key; `modules_compiled > 0` | remove temp cache root |
| B | warm new worktree | none | cache root holds the baseline for `HEAD` (from A) | `wt new` → `dev.cache restore` → `mix compile` | `cache_state == "hit"`; `modules_compiled == 0` on the first compile after restore (this is the P0 gate G1, §6) | `wt remove` |
| C | leaf module | append `\n  # bench-C #{token}\n` inside the moduledoc-free function body region of `apps/prismatic_resilience/lib/prismatic_resilience.ex` (leaf: no other app depends on `prismatic_resilience` — no `apps/*/mix.exs` outside it names it; siblings reference it only as `PrismaticResilience.X` in docs; test file references it at runtime) | T5 reached | `mix dev.validate fast` | `modules_compiled == 1` (`PrismaticResilience` only; runtime callers in its own test dir are not compiled in `:dev`); `nodes_executed ⊇ [:compile_affected, :doctrines_changed]`; `:format_check` executed (whole-tree today) | `git checkout -- <file>` |
| D | core module | same comment edit inside `apps/prismatic_web/lib/prismatic_web.ex` (658 `use PrismaticWeb, ...` sites = compile-time dependents) | T5 | `mix dev.validate fast` | `modules_compiled >= 658` and `apps_recompiled == ["prismatic_web"]` (ASSUMPTION: a comment-only change still changes the file digest, and Mix recompiles compile-time dependents of a changed file even when exports do not change — true for `use`/`import` deps) | checkout |
| E | test-only | same comment edit in `apps/prismatic_resilience/test/prismatic_resilience_test.exs` | T5 | `mix dev.validate standard --skip-tests` then `mix dev.validate standard` | first run: `modules_compiled == 0` (test files are not compiled in `:dev`); second run: `:tests_affected` executed with `--stale` selecting exactly 1 test file (parse "N tests" from output tail; assert the ExUnit summary names ≤ 3 tests — the file has 3) | checkout |
| F | HEEx / asset | append `<!-- bench-F token -->` to `apps/prismatic_web/lib/prismatic_web/components/layouts/app.html.heex` (embedded by `embed_templates "layouts/*"`, `layouts.ex:31`, tracked as `@external_resource`) | T5 | `mix dev.validate fast` | `modules_compiled == 1` (`PrismaticWeb.Layouts`) — ASSUMPTION: no module has a compile-time dependency on `Layouts`; if the observed count is higher, record the dependents list as the finding rather than loosening the assertion | checkout |
| G | root `mix.exs` | append `# bench-G token` after `ROOT/mix.exs:5` (comment region, no config change) | T5 | `mix dev.validate fast` | `project` fingerprint component changed → `cache_state == "miss"` with reason `project`; `modules_compiled == 0` (Mix does not recompile sources on an umbrella root `mix.exs` comment change — ASSUMPTION; Mix compares the project config, not the file digest) | checkout |
| H | `mix.lock` | **fixture-only**: no tracked-lock mutation is safe (any edit is a real dependency change and would be fetched by `deps.get`). The bench evaluates `Prismatic.Dev.Fingerprint` on an in-memory copy of `mix.lock` with one entry's hash flipped and asserts key divergence; the end-to-end variant is `NOT_MEASURABLE` until a dev-only, pure-Elixir dependency bump is chosen and reviewed (candidate: `stream_data` in `apps/prismatic_dev/mix.exs:52`, dev+test only) | — | fingerprint unit | `deps` component differs, all others equal; `artifact_key` differs | none |
| I | compile-time config | toggle `config/dev.exs:734` `config :prismatic_web, dev_routes: true` → `false` (read by `Application.compile_env(:prismatic_web, :dev_routes, false)` in `layouts.ex:18` and `router.ex`) | T5 | `mix dev.validate fast` | `modules_compiled >= 2` (`Layouts`, `Router`) and `compile_config` fingerprint component changed; narrow control variant: add `config :prismatic_core, mcp_fallback_enabled: false` to `config/dev.exs` (only reader: `apps/prismatic_core/lib/prismatic_core/mcp/tools/blackboard.ex:41`) → `modules_compiled == 1` | checkout |
| J | runtime-only config | add `config :prismatic, Prismatic.Cache, bench_marker: true` after `config/runtime.exs:61-66` | T5 | `mix dev.validate fast` | `modules_compiled == 0`; `compile_config` component unchanged (runtime.exs is outside the closure, P2.3); `source_tree` changed so `:format_check` still runs | checkout |
| K | commit after FAST | scenario C edit, `git add`, then `git commit` via the real hook chain with `CLAUDE_COMMIT_SKILL=1`-style sentinel NOT set (real path) | T5 + FAST evidence for the staged tree | hook wall time; parse precommit evidence | all FAST nodes `reused`; `nodes_executed` ⊆ Git-policy nodes (`ai_review`, `burl`, `cdup`, `no_bypass`); ledger gained exactly one line whose `tree_sha` equals `git write-tree` before commit | `git reset --hard HEAD~1` in W; delete the ledger line by `ts` (bench worktree ledger only — ledger lives at `$PROJECT_ROOT/.aiad/audit/`, i.e. inside W) |
| L | push after commit | commit from K; push to a throwaway remote branch `refs/heads/bench/<ts>` on a **local bare clone** (never `origin`) | K done | `git push` wall; parse prepush evidence | when `git merge-tree --write-tree origin/main HEAD` equals HEAD tree, `:merge_result` node `reused`; no second worktree created (`git worktree list` count unchanged) | delete bare clone |
| M | two concurrent worktrees | none (scenario B ×2 in parallel) | cache warm | both restores concurrently | both `cache_state == "hit"`; `MIX_BUILD_PATH` values differ; no file under the cache root modified after publish (manifest mtime stable) | `wt remove` ×2 |
| N | corrupt artifact | in a **fixture cache namespace** (`PRISMATIC_CACHE_ROOT=tmp/bench/cache-N`): publish, then flip one byte in `artifacts/<key>/payload/.../ebin/Elixir.PrismaticResilience.beam` | published | `mix dev.cache restore` | `cache_state == "corrupt"`; lookup reports checksum mismatch and falls back to MISS; `exit_status == 0` for the overall flow (self-healing E63) | remove namespace |
| O | interrupted publish | fixture namespace; start `mix dev.cache publish`, kill the OS process group at 50 % of the previous run's duration | published baseline absent | second `publish` | no partial `artifacts/<key>/` directory visible (tmp → rename contract, P3.2); lock file removed or marked stale with dead PID; second publish succeeds | remove namespace |

Reference-count evidence for C: `grep -rlF PrismaticResilience apps lib config test` hits only `apps/prismatic_resilience/**` and promo content `.md` files. No `apps/*/mix.exs` outside the app lists `prismatic_resilience`.

## 6. P0 semantic gates (E39.1) as ExUnit tests — no wall clock

Location: `WT/apps/prismatic_dev/test/prismatic_dev/bench/semantic_gates_test.exs`, tagged `@moduletag :semantic_gate`. They run against a throw-away git repo + cache root created in `tmp/` by the test (pattern from the PortRunner probes; no network, no umbrella compile). Each gate asserts on **counts and sets**, never on durations.

**G1 — warm worktree does not full-compile** (scenario B).
Setup: synthetic Mix project (one app, two modules) published to a temp cache root; `git worktree add`; `Cache.restore`. Act: run `mix compile --verbose` through `PortRunner` with `MIX_BUILD_PATH` pointing at the restored build. Assert: `Observe.modules_compiled(output, build_before, build_after) == 0` and `apps_recompiled == []`. Mutation proof: delete one `.beam` from the restored copy → the same assertion must fail with count `1` (test proves the gate can fire; memory 2026-08-16 "vacuous mutation guards").

**G2 — no-op run executes no expensive node twice** (E34).
Setup: temp repo, `Prismatic.Dev.Validation.run(:fast, repo_root: ..., write_evidence: true)` twice with identical tree/toolchain/impl. Assert on the second evidence: every node in `results` whose `fingerprint_inputs` ⊆ {`:tree`, `:toolchain`, `:lockfile`, `:changed_files`} has `status == :reused` (new status introduced with P3.5) and `nodes_executed == []`. Mutation proof: touch one tracked file between runs → `:format_check` and `:compile_affected` are executed, `:doctrines_changed` is executed only if the file is staged (`scope.ex:223`).

**G3 — two same-key producers publish once** (E18 single-flight).
Setup: temp cache root; spawn two `Task`s calling `Cache.publish(key, payload_dir)` concurrently (in-process, deterministic via a `:test` hook that pauses the first producer after lock acquisition). Assert: exactly one `artifacts/<key>/manifest.json`, manifest `producer_pid` equals one of the two, the other returns `{:ok, :reused}`; no `tmp/` residue. Mutation proof: disable the lock via the test hook → the test detects two `publish` attempts (assert fails on `attempts == 2`).

Gate exit semantics: G1–G3 run in the ordinary `mix test` of `apps/prismatic_dev` (P0, blocking); timing scenarios A–O run only via `mix dev.bench` (P1, variance-flagged, E78).

## 7. Open items (not decidable by reading)

- Exact `--verbose` line format on Elixir 1.19 (§3 observer 1) — confirm on first run; observer 2 is the fallback.
- Whether scenario G truly yields 0 modules (Mix recompiles everything when `:elixirc_options`/`:erlc_options`/`compilers` change; a comment does not change `Mix.Project.config/0`).
- Scenario F dependents of `PrismaticWeb.Layouts` (any `alias`/`import` at compile time would add to the count).
