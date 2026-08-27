# EPIC 7 — Fast path design: `mix dev.*` without compiling the umbrella (E29–E32)

Read-only design. `WT` = `/Users/korczis/dev/prismatic-worktrees/claude-epic7-turnaround-20260820-172247`, `ROOT` = `/Users/korczis/dev/prismatic-platform`. Measured input: `mix dev.validate fast --plan` from a fresh worktree = 4 min 38 s because the task lives in an umbrella child and any root `mix` invocation compiles all 98 apps before a project task can be loaded.

## 1. Why a root `mix dev.validate` compiles everything

`Mix.Task.run/2` resolves a task module by name; when the module is not loaded and a project is set, Mix runs `compile` and retries (Mix `Mix.Task.get!` → `Mix.Task.run("compile")` path — "task not found, compiling project" behaviour). At the umbrella root the project is `Prismatic.Umbrella.MixProject` (`ROOT/mix.exs:1-9`, `apps_path: "apps"`), so `compile` recurses into every child. The 98-app compile is the cost of *locating* `Mix.Tasks.Dev.Validate`, not of running it. The same applies to `mix dev.bench`, `mix dev.env`, `mix dev.cache`, and any future `wt status` that shells to root `mix`.

## 2. Options

### (a) `cd apps/prismatic_dev && mix dev.validate …` (child-app invocation)

Mix semantics in a child directory: `Mix.Project` loads `apps/prismatic_dev/mix.exs` only (`WT/apps/prismatic_dev/mix.exs:6-20`). `build_path: "../../_build"`, `deps_path: "../../deps"`, `lockfile: "../../mix.lock"`, `config_path: "../../config/config.exs"` are honoured as for any umbrella child built standalone. `MIX_BUILD_PATH` overrides `build_path` (Mix.Project.build_path reads the env var first), so a worktree's private build (`tmp/worktrees/<id>/_build`, `ROOT/scripts/wt/operations.sh:563`) is used and the child's beams land in `<MIX_BUILD_PATH>/dev/lib/prismatic_dev` — the identical layout the umbrella build writes, so no second copy of the app is produced.

What Mix does before the task: `loadpaths` → `deps.loadpaths` for **this child's** deps only (`mix.exs:46-54`: ex_doc/credo/dialyxir `runtime: false`, excoveralls/stream_data test/dev) → `compile` of the child if `Mix.Tasks.Dev.Validate` is not loaded. Cost: first invocation compiles the child (13.5 s measured app-only, plan P1.2) plus its dev deps into the private build if absent; subsequent invocations are a Mix boot + root config evaluation (`config/config.exs` and its `import_config` closure — pure data, no compile) + no-op compile check.

Caveats (verified by reading, not running):
- `deps.loadpaths` fails when the child's deps are missing from `deps/` (memory 2026-08-19: fresh worktree, `import_deps: [:phoenix]`) — but that failure is the **formatter**'s at root, not the child's. The child's own deps are the five above. Recommendation: make `credo`, `dialyxir`, `ex_doc`, `stream_data` `only: :test` in `apps/prismatic_dev/mix.exs` so a `MIX_ENV=dev` invocation has **zero** deps to load; `--no-deps-check` is the stop-gap.
- Root `config.exs` is evaluated by the child (`config_path`). ASSUMPTION: it contains no `Code.require_file`/module calls that need compiled umbrella modules; atoms such as `serializer: Jason` are inert. If it does, split a `config/dev_substrate.exs` and point only prismatic_dev at it.
- `repo_root!/0` uses `git rev-parse --show-toplevel` (`dev.validate.ex:232-244`) and every node runs with `cd: repo_root` through `PortRunner` (`executor.ex:175-181`), so node commands (`mix compile`, `mix check.doctrines`, …) still execute at the umbrella root with the umbrella project. Planning is cheap; execution is unchanged. Correct by construction.
- Root `mix.exs` side effects (`Code.require_file("escript/build/mix_helpers.exs")`, `ROOT/mix.exs:5`) are not evaluated by the child. Good.

### (b) Prebuilt escript `prismatic-dev` cached by toolchain fingerprint

`mix escript.build` in `apps/prismatic_dev` (needs `escript: [main_module: Prismatic.Dev.CLI]` and a `Mix`-free entry). Runs in ~0.3 s with only `erl` on PATH, works before `deps.get` and when the umbrella does not compile. Costs: the CLI cannot call `Mix.Task`/`Mix.Project` APIs (it already shells out, so this is tolerable), a second artifact to cache (`key = sha(apps/prismatic_dev/lib/** , toolchain)`), a rebuild rule, and a drift hazard if anyone edits the app and forgets the rebuild. It also bypasses the `Mix.Tasks.Dev.*` shims (`dev.validate.ex:1` is a declared TACH-exempt shim over `Prismatic.Dev.Validation`), which is fine because the logic is in the library modules.

### (c) `mix run --no-compile --no-deps-check -e …` at root

Still loads the umbrella project: `apps_path` makes Mix evaluate all 98 child `mix.exs` files for `Mix.Project.apps_paths/0` and `deps.loadpaths` (ASSUMPTION: several seconds, not minutes). `mix run` additionally does `app.config`/`app.start` unless `--no-start` is given — starting `prismatic_web` from a hook is unacceptable. `--no-compile` requires the beams to exist already, so it cannot serve a fresh worktree at all. Reject.

### Recommendation

**(a) is the canonical invocation; (b) is not built now.** Rationale: (a) keeps one implementation, one artifact layout, one task surface (`mix help dev.validate` works), and is an O(child) cost after the first run. Encode it once in a tiny launcher so no caller repeats the `cd`:

```
scripts/dev/prismatic-dev        # ≤ 15 lines, no logic:
  root=$(git rev-parse --show-toplevel); eval "$(bash "$root/scripts/wt/wt" env --export 2>/dev/null || true)"
  exec env MIX_ENV="${MIX_ENV:-dev}" mix -C "$root/apps/prismatic_dev" "$@"   # ASSUMPTION: `mix -C` unavailable → `cd` then exec
```

Revisit (b) only if E71 ("CLI-only cold start in a fresh shell") measures the child boot above 2 s on a warm build.

## 3. Callers

| Caller | Today | After |
|---|---|---|
| `just check` / `just fast` | `mix check.fast` (`ROOT/justfile:544-550`) | `just check fast` → `scripts/dev/prismatic-dev dev.validate fast --context developer`; `standard`/`merge`/`full` as positional |
| `wt test <layer>` | `mix dev.validate …` at root (`WT/scripts/wt/operations.sh:640-641`) | same args through the launcher |
| `.githooks/pre-commit` | Layer 1 grep + `mix check.precommit` (`:94`) + `03-ai-review-gate` (`:141`) + BURL/CDUP (`:150-159`) | launcher `dev.validate standard --context precommit --staged` (decision procedure §6) + unchanged Git-only policy hooks |
| `.githooks/pre-push` | `quality-merge-result.sh` (`:226-233`) | launcher `dev.validate merge --context prepush --base <remote-sha>`; `:merge_result` node implements E33 |
| `scripts/ci/quality-fast.sh` | `exec mix dev.validate fast` (`WT/scripts/ci/quality-fast.sh:38`) | `exec scripts/dev/prismatic-dev dev.validate fast` |
| GitLab CI jobs (P5) | inline | launcher; CI quota exhausted so local emulation is the evidence (plan P5.4) |

Rule for all of them: hooks must not rely on an inherited shell env. The launcher resolves env from worktree identity (P2.1b) — `git rev-parse --git-common-dir` gives the main repo, `.claude/worktrees/active/*.json` maps `path` → id (`ROOT/scripts/wt/lib.sh:98-118, 242-244`).

## 4. Readiness JSON for `wt-new` (E29)

Written by `wt_new` after `git worktree add` + `wt_meta_init` (`operations.sh:73-76`) to `tmp/worktrees/<id>/readiness.json` (private, gitignored, same root as `MIX_BUILD_PATH`) and summarised on stdout. Schema `prismatic.dev.worktree-readiness/1`:

```json
{ "worktree": {"id": "...", "path": "...", "branch": "...", "base_branch": "main"},
  "base_sha": "…", "tree_sha": "<git rev-parse HEAD^{tree}>",
  "env": {"source": "tmp/worktrees/<id>/env.json", "mix_build_path": "…", "phx_port": 4xxx},
  "fingerprint": {"version": "v1", "toolchain": "…", "deps": "…", "compile_config": "…", "project": "…", "source_tree": "…"},
  "cache": {"status": "hit|miss|corrupt|disabled", "artifact": "<key>|null", "reason": "…", "materialization": "clonefile|reflink|copy|none", "materialization_ms": 0},
  "build": {"private_path": "…", "ready": true, "expected_modules_to_compile": 0},
  "validation": {"reusable_nodes": ["format_check","compile_affected"], "source_evidence": "<path of main baseline FULL evidence>"},
  "next": ["source scripts/worktree-env.sh", "just check fast"] }
```

Producer: `mix dev.cache restore --json` (P3.7) returns the `cache`/`build` blocks; `mix dev.fingerprint --json` (P2.6) the `fingerprint` block; `wt_new` only merges and writes. The only two commands Claude needs (E29.2) are the two in `next`.

## 5. `wt-status` states (E30) — sub-second, no compilation

`wt status` today prints metadata + live git state (`operations.sh:199-252`). After: it **renders persisted state**; all classification is done by the substrate at write time and stored; the read path is `jq` + three git plumbing calls (`rev-parse HEAD`, `write-tree`, `status --porcelain`), all sub-second.

Files read:
1. `.claude/worktrees/active/<id>.json` — identity, `base_commit`, `quality_status` (`lib.sh:256-299`); P2.4 adds `fingerprint` and `last_validation` objects.
2. `tmp/worktrees/<id>/readiness.json` — provenance (artifact key, materialization) from §4.
3. `tmp/worktrees/<id>/env.json` — build path.
4. Latest evidence file in `$PRISMATIC_LOG_DIR/dev-validate/` (`evidence.ex:70-75`): profile, `exit_status`, per-node status, and (new field) `tree_sha`.
5. `$PRISMATIC_CACHE_ROOT/artifacts/<key>/manifest.json` — existence + checksum-verified flag only (no re-hash).

State machine (first match wins):

| State | Condition (all from persisted data + cheap git) |
|---|---|
| `NEEDS_FULL_VALIDATION` | no evidence file for this worktree, or evidence `toolchain` ≠ current, or `base_commit` moved under the branch (`git merge-base --is-ancestor` against recorded base fails) |
| `CACHE_CORRUPT_RECOVERABLE` | readiness `cache.status == "corrupt"` or manifest missing while `build.ready` was claimed |
| `STALE` | `git write-tree` ≠ latest evidence `tree_sha`, or `status --porcelain` non-empty |
| `PARTIALLY_VALIDATED` | tree matches but latest evidence `exit_status == 1` or profile < `standard` |
| `READY` | tree matches, latest evidence `exit_status == 0`, profile ≥ `standard` |

Output (E30.2): identity, fingerprint (component digests), build state (`private_path`, `ready`), provenance (artifact key + materialization), last FAST/STANDARD result (profile, ts, pass/fail, node counts), changed scope (`git diff --cached --name-only | wc -l` + unstaged count), and `next validation` = the smallest profile whose nodes are not all reusable (computed at the last run and stored in evidence as `next_profile`).

## 6. Commit / pre-push decision procedure (E31 / E32)

### Evidence location and shape

Reuse `Prismatic.Dev.Validation.Evidence` — directory `$PRISMATIC_LOG_DIR/dev-validate/` with fallback `<repo>/tmp/dev-validate/` (`evidence.ex:70-75`), file `<ts>-<profile>.json` (`evidence.ex:50-51`). Add to the schema (bump to `prismatic.dev.validation-evidence/2`): `tree_sha`, `index_tree_sha`, `head_sha`, `fingerprint` (the six components), and per node `key` (hash of `fingerprint_inputs` values) plus the new status `:reused`. Add a small index `$PRISMATIC_LOG_DIR/dev-validate/index.jsonl` (one line per run: ts, profile, tree_sha, exit_status, path) so lookup is one file read instead of a directory scan.

### Staged-tree fingerprint

`git write-tree` on the index (in a hook, the index is the commit's content; `GIT_INDEX_FILE` must be scrubbed when not set by git itself — `git_env.ex:17-19` already lists it). For nodes keyed on `:changed_files` the key is `sha256(sorted [path, blob_sha])` from `git diff --cached --name-only -z` (`scope.ex:223`) joined with `git ls-files -s -- <paths>`. Working-tree-dependent nodes (`format_check`, `compile_affected` read the working tree, not the index) require the additional guard `git status --porcelain` empty for unstaged modifications of tracked files; otherwise their HIT is refused with reason `unstaged changes present` (the memory item "pre-commit hook scope" is exactly this hazard).

### HIT definition

A node result is a HIT when **all** hold: (1) an evidence entry exists with `status == :passed`; (2) `entry.key == current key` for that node, where key covers the node's `fingerprint_inputs` resolved against the current index tree / toolchain / lockfile / base sha; (3) `entry.impl_version == node.impl_version` (`executor.ex:31`); (4) the entry is not from a profile run with `--skip-tests` when the node is a test node; (5) for `:merge_result`, `entry.merge_tree_sha == git merge-tree --write-tree <base> HEAD` (`quality-merge-result.sh:222`). FAIL entries are never reused (diagnostic only, E17). No time-based expiry (E47) — identity only.

### Pre-commit procedure

1. Launcher resolves env (P2.1b); compute `index_tree_sha = git write-tree`.
2. `dev.validate standard --context precommit --staged`: plan → for each selected node, HIT → `:reused`, else run. Evidence written with `tree_sha = index_tree_sha`.
3. Git-only policies stay in the hook, not the graph: bypass detection (`46-team-no-bypass-check`), BURL (`pre-commit:150`), CDUP (`:158`), AI review (`03-ai-review-gate` → `aiad-commit-gate.sh`). They are policies about the commit event; the graph validates trees.
4. Block on `exit_status == 1`; print per-node `reused/ran` with reasons (E36.2).

### Pre-push procedure

Same steps with `--context prepush --base <remote sha of the ref being pushed>` read from the hook's stdin ref list (`pre-push:179-184`). Profile `merge`: `:deps_unused` only when lockfile changed (`profiles.ex:256`); `:merge_result` HIT when merge tree equals a validated tree, else run (E33). Remote integrity: after push, `git ls-remote <remote> <ref>` must equal local HEAD; the hook prints both. Invalidation test (E32.2): amend/rebase between validation and push changes `tree_sha`, so every tree-keyed HIT is refused — assert in a test by rewriting one commit.

### Ledger integration — not duplication

`scripts/hooks/aiad-commit-gate.sh` appends `{"ts","type":"gate_passed","staged_for_commit":<git rev-parse HEAD = PARENT sha>,"branch","user","hostname"}` to `.aiad/audit/commit-gate-passed.jsonl` (`aiad-commit-gate.sh:121, 283-292, 584`) and writes `.aiad/reports/commit-gate/latest.json` with `commit_at_invocation` (`:235, 252-254`). The ledger therefore identifies the *event*, not the *content*; two commits with identical trees from the same parent are indistinguishable, and one tree committed twice is logged twice.

Integration: (1) add fields to `_record_pass` — `tree_sha` (`git write-tree`), `diff_sha` (`sha256` of `git diff --cached --binary`), `gate_version` — additive keys, existing consumers that read `.staged_for_commit` keep working; (2) the precommit evidence file records `ledger_ref: {ts, tree_sha}` pointing at that line rather than copying it; (3) E57 AI-review reuse reads the ledger by `diff_sha` + model version (the ledger is the single source for "this diff was reviewed"), so the review verdict is not stored a second time in evidence; (4) `wt status` shows "AI review: reviewed <ts> for this diff" from the ledger line. Ledger stays tracked-but-read-from-disk as today (memory: four consumers, worktree-local); the bench scenario K asserts exactly one new line per commit.

## 7. Tests that pin the fast path (E53 additions)

- `fastpath_child_invocation_test.exs`: in a temp umbrella with two apps, invoking the task from the child dir compiles only the child (observe `_build/dev/lib/*` dirs created).
- `hook_env_derivation_test.exs`: run the launcher with `env -i PATH=… HOME=…` from a registered worktree path; assert `MIX_BUILD_PATH` equals the registry value (P2.1b).
- `status_offline_test.exs`: `wt status` with `mix` removed from `PATH` still renders all five states from fixture JSON files.
- `hit_refusal_test.exs`: unstaged tracked modification → `format_check` not reused; staged-only change → reused.
