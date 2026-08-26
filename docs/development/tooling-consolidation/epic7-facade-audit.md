# EPIC 7 — Shell/Just Facade Audit (§40, §51, §72)

Root repo: `/Users/korczis/dev/prismatic-platform` @ `2cbd020b66` (branch `main`).
Method: read-only. `git grep` scoped to tracked files, excluding `garden/`, `.claude/worktrees/**`
(worktree copies duplicate every hit) and `.claude/session-context-archive/**`.
"Logic line" = non-blank, non-comment line that is not a pure delegation to
`mix` / `bash scripts/…` / `just …` / `exec …` / `scripts/dev/prismatic-dev`.

> `scripts/dev/prismatic-dev` **does not exist** in the root repo (`ls scripts/dev/` shows 7 files,
> none named `prismatic-dev`). That delegation form contributes 0 lines everywhere. — verified

---

## PART A — LOC measurement

### A.1 Top-level totals

| File | Total | Comment | Blank | Logic | Delegation | Logic that is NOT delegation |
|---|---|---|---|---|---|---|
| `justfile` | 4716 | 1021 | 639 | 3056 | 311 | **2745** |
| `.githooks/pre-commit` | 163 | 64 | 15 | 84 | 0 | **84** |
| `.githooks/pre-push` | 852 | 319 | 55 | 478 | 8 | **470** |
| `.githooks/commit-msg` | 375 | 79 | 50 | 246 | 10 | **236** |
| `.githooks/post-commit` | 73 | 30 | 9 | 34 | 1 | **33** |

`scripts/ci/*.sh` (30 files): **7389 total / 4884 logic / 26 delegation**.
`scripts/wt/*` (3 files): **1586 total / 1171 logic / 0 delegation**.
`scripts/hooks/*.sh` (9 files): **1369 total / 827 logic / 5 delegation**.

**Aggregate facade layer: 14,780 non-blank-non-comment logic lines, of which 351 (2.4%) are delegation.**
97.6% of the shell/just layer is implementation, not facade.

### A.2 Largest `scripts/ci` / `scripts/wt` / `scripts/hooks` files by logic lines

| File | Total | Logic | Deleg |
|---|---|---|---|
| `scripts/wt/operations.sh` | 1071 | 815 | 0 |
| `scripts/ci/local-gitlab-ci.sh` | 683 | 526 | 7 |
| `scripts/ci/local-ci-services.sh` | 615 | 412 | 8 |
| `scripts/ci/validate_hygiene.sh` | 549 | 387 | 0 |
| `scripts/hooks/aiad-commit-gate.sh` | 589 | 329 | 0 |
| `scripts/wt/lib.sh` | 468 | 321 | 0 |
| `scripts/hooks/install.sh` | 455 | 310 | 5 |
| `scripts/ci/quality-merge-result.sh` | 521 | 276 | 0 |
| `scripts/ci/quality-dna-snapshot.sh` | 359 | 275 | 0 |
| `scripts/ci/gitlab-ci-lint-api.sh` | 400 | 222 | 0 |
| `scripts/ci/migration-safety-check.sh` | 319 | 211 | 0 |
| `scripts/ci/local-ci-doctor.sh` | 340 | 205 | 0 |

### A.3 Justfile recipe census

Parsed 358 recipes (script: recipe header = column-0 `name [args]:` not `:=`; attribute lines
`[group(...)]` skipped; body = indented lines).

| Metric | Count |
|---|---|
| Recipes total | **358** |
| Total logic lines inside recipes | **2340** |
| Of those, delegation lines | **315 (13.5%)** |
| Facade recipes (≤3 logic lines AND ≥1 delegation) | **131 (37%)** |
| Implementation recipes (≥10 logic lines) | **72 (20%)** |
| Dependency-only recipes (0 logic lines) | **10** |

The four canonical entry points *are* clean facades — `check` (justfile:544, 2 logic / 1 deleg),
`precommit` (:555, 3/1), `ci` (:577, 3/1), `strict` (:584, 2/1) — each is `echo` + one `mix check.*`.
The mass sits in the 72 implementation recipes.

### A.4 Twenty-five largest recipes by logic lines

| Recipe | Logic | Deleg | Location |
|---|---|---|---|
| `help` | 87 | 0 | justfile:4054 |
| `health` | 66 | 0 | justfile:1754 |
| `dx-fix` | 55 | 5 | justfile:1841 |
| `find` | 43 | 2 | justfile:2060 |
| `validate-gitl` | 40 | 0 | justfile:1319 |
| `validate-real` | 37 | 0 | justfile:1523 |
| `dx-onboard` | 34 | 3 | justfile:2015 |
| `validate-know` | 32 | 0 | justfile:1386 |
| `discover` | 31 | 1 | justfile:87 |
| `know-glossary-gaps` | 29 | 0 | justfile:1428 |
| `dx` | 29 | 0 | justfile:1668 |
| `docs` | 29 | 7 | justfile:3527 |
| `status` | 27 | 0 | justfile:55 |
| `dx-deploy` | 27 | 0 | justfile:1980 |
| `network` | 25 | 0 | justfile:123 |
| `deploy-production` | 25 | 2 | justfile:2773 |
| `deploy` | 25 | 2 | justfile:2673 |
| `_check_services` | 25 | 0 | justfile:3839 |
| `hooks-check` | 24 | 0 | justfile:183 |
| `analyze` | 24 | 5 | justfile:3280 |
| `test` | 23 | 7 | justfile:2330 |
| `tach-audit` | 23 | 0 | justfile:1150 |
| `livebook-connect` | 23 | 0 | justfile:2495 |
| `dx-code` | 23 | 2 | justfile:1911 |
| `ai-review-stats` | 23 | 0 | justfile:3023 |

Note the `validate-*` cluster (`validate-gitl` 40, `validate-real` 37, `validate-know` 32,
`know-glossary-gaps` 29, `tach-audit` 23 = 161 logic lines) — these are doctrine validators
implemented in `just`, parallel to `mix check.doctrines` (matrix `doctrines-canonical` = KEEP).

### A.5 `.githooks/pre-push` section breakdown (852 lines)

| Lines | Section | Logic | Comment | What it does |
|---|---|---|---|---|
| 1-32 | header | 11 | 17 | shebang, `set`, `PROJECT_ROOT`, `HOOK_NAME` |
| 33-46 | `trinity_log()` | 4 | 8 | append to audit jsonl |
| 47-69 | `zola_lock_pid_is_build()` | 15 | 5 | validates `/tmp/.zola-deploy.lock` is a real file owned by caller and PID is a zola build — hardening of a world-writable bypass |
| 70-86 | `gitlab_integration()` | 11 | 3 | calls `mix gitlab.sync` (task does not exist, `||`-guarded) |
| 87-101 | `aiad_integration()` | 8 | 3 | AIAD index refresh |
| 102-113 | `self_healing_integration()` | 7 | 2 | `mix autoheal.baseline` (task does not exist) |
| 114-125 | `self_evolution_integration()` | 7 | 2 | evolution hook |
| 126-146 | `trinity_coordination()` | 16 | 2 | orchestrator fan-out |
| 147-188 | `case $HOOK_NAME` dispatch (pre-commit + commit-msg arms) | 30 | 5 | this one file serves 3 hook names; `mix quality.gates.check` (missing task) at :168 |
| 189-204 | stdin ref capture | 6 | 9 | reads push refs once, `-t 0` guard |
| 205-220 | bypass telemetry loop | 11 | 4 | records `SKIP_*` vars, does not block |
| **221-272** | **merge-result gate** | **33** | 19 | invokes `scripts/ci/quality-merge-result.sh:226`; **fail-closed** if missing/non-exec |
| **273-334** | **zola deploy lock guard** | **38** | 21 | skips heavy gates while a promo build holds the lock (jetsam OOM avoidance) |
| **335-673** | **heavy mix gates** | **159** | 170 | `mix compile --warnings-as-errors` (:378), `mix performance.check --json` (:507), `mix quality.gates_fast` (:601), each with its own timeout, `pkill`, log-tail and error-report block |
| 674-741 | mix-unavailable FAIL CLOSED | 41 | 25 | blocks unless `PRISMATIC_ALLOW_TOOLLESS_PUSH=1` |
| 742-852 | irreducible gates (no mix/BEAM) | 81 | 24 | grep-only checks that always run |

Only **8 of 478 logic lines** are delegation. The 159-line heavy-gates block is the single
largest concentration of orchestration logic (retry, timeout, process cleanup, log parsing,
error formatting) that `PrismaticDev.Validation.Executor` is meant to own.

### A.6 `.githooks/pre-commit` section breakdown (163 lines)

| Lines | Section | Logic | What it does |
|---|---|---|---|
| 1-14 | header | 0 | documents the two-layer design |
| 15-24 | `cleanup_descendants()` + trap | 5 | `pkill` orphaned BEAMs on EXIT/INT/TERM |
| 28-42 | merge/rebase skip | 5 | uses `git rev-parse --git-path MERGE_HEAD` so it works in linked worktrees |
| 44-48 | staged-file collection | 3 | `git diff --cached --name-only` |
| **50-81** | **Layer 1 grep ZERO/SEAL** | **~30** | per-file loop, `String.to_atom` + hardcoded-secret regex — the only real inline logic |
| 83-124 | Layer 2 + Layer 3 | ~14 | `mix check.precommit` (:94) then conditional OSINT `mix test` (:107-112) |
| 126-160 | Layers 3a/5/6 | ~9 | `bash .githooks/pre-commit.d/{03-ai-review-gate,47-burl…,48-cdup…}` |

pre-commit is **already close to a facade** (84 logic lines, ~30 of which are Layer 1).
It is the one hook where §51 is nearly satisfied. Contrast with pre-push at 478.

---

## PART B — Wrapper / caller census

Callers classified: **live-runtime** = reachable from a git hook or CI job;
**live-tooling** = reachable only from `justfile` / another script a human runs;
**docs-only**; **tests-only**; **dead** = no reference outside itself.

| Wrapper | Lines (logic) | Live-runtime | Live-tooling | Docs | Tests | Verdict |
|---|---|---|---|---|---|---|
| `scripts/ci/quality-fast.sh` | 94 (59) | — | justfile:4662, local-gitlab-runner.sh:119 | LOCAL_GITLAB_RUNNER_FIRST_CI.md:24 | — | **migrate** |
| `scripts/ci/quality-full.sh` | 180 (105) | via quality-merge-result.sh:460 → pre-push | justfile:4668,4674 | Default.md:26 | test_quality_full_harness_errors.sh:18, test_differential_gate.sh:73 | **document-exception** |
| `scripts/ci/quality-merge-result.sh` | 521 (276) | **.githooks/pre-push:226** | justfile:4680 | Default.md:27 | 6 files in test/scripts | **keep (facade)** |
| `.gitlab-ci/scripts/quality-unified.sh` | 268 (185) | **ultra-quality.yml:52,91,120,121,152** (included at .gitlab-ci.yml:30) | verify-credo-nmnd-integration.sh:61 | OPTIMIZATION_REPORT.md:198 | — | **migrate** |
| `scripts/ci/quality-parity-check.sh` | 204 (160) | — | justfile:4704, install-hooks.sh:125, local-gitlab-quality.sh:93 | Default.md:25 | — | **migrate** |
| `scripts/ci/quality-parity-self-test.sh` | 232 (151) | — | justfile:4710 | LOCAL_GITLAB_RUNNER_FIRST_CI.md:231 | — | **migrate** (to test/scripts) |
| `scripts/ci/local-gitlab-ci.sh` | 683 (526) | — | **none** | — | — | **delete** |
| `scripts/ci/local-gitlab-quality.sh` | 123 (75) | — | justfile:4698 | — | — | **migrate** |
| `scripts/ci/local-gitlab-runner.sh` | 155 (119) | — | justfile:4686,4692,4716 | LOCAL_GITLAB_RUNNER_FIRST_CI.md:60 | — | **keep (facade)** |
| `scripts/ci/local-ci-env.sh` | 125 (34) | — | **none** | audit-env-worktree-cache.md:16 | — | **delete** |
| `scripts/ci/local-ci-doctor.sh` | 340 (205) | — | **none** | — | — | **delete** |
| `scripts/ci/local-ci-services.sh` | 615 (412) | — | **none** | — | — | **delete** |
| `scripts/ci/lib-differential.sh` | 64 (21) | quality-merge-result.sh:473-477 | — | — | test_differential_gate.sh:12 | **keep (facade)** |
| `scripts/ci/install-hooks.sh` | 151 (121) | — | justfile:4656 | Default.md:24 | — | **migrate** |
| `scripts/hooks/install.sh` | 455 (310) | — | **none** | .githooks/README.md:257 | — | **migrate** |
| `scripts/install-no-mercy-hooks.sh` | — | — | scripts/enforce.sh:259 | — | — | **delete** |
| `scripts/pre-commit-no-mercy.sh` | — | — | copied over `.githooks/pre-commit` by install-no-mercy-hooks.sh:29 | — | — | **delete** |
| `scripts/hook-executor.sh` | — | — | justfile:4588,4604 | — | scripts/test-hook-executor.sh:8 | **migrate** |
| `scripts/worktree-env.sh` | — | sourced by devs | justfile:4514 (comment), wt/operations.sh:83,534 | — | — | **migrate** |
| `.gitlab-ci/scripts/cache-manager.sh` | 273 (197) | **.gitlab-ci.yml:394, ultra-monitoring.yml:130** (included at .gitlab-ci.yml:51) | — | OPTIMIZATION_REPORT.md:199 | — | **migrate** |

### B.1 Findings that change the picture

1. **Three dead `local-*` scripts total 1143 logic lines** — `local-gitlab-ci.sh` (526),
   `local-ci-services.sh` (412), `local-ci-doctor.sh` (205). `git grep` finds no executable
   caller for any of them. `local-ci-env.sh:108-109` additionally declares a *third* Elixir
   toolchain (1.16.0/26.2) which the EPIC 0 matrix cites as evidence for `cache-keys-no-toolchain`.

2. **A second, entirely separate CI quality stack lives under `.gitlab-ci/scripts/`.**
   `.gitlab-ci/scripts/quality-unified.sh` (268 lines / 185 logic) is invoked by
   `.gitlab-ci/ultra-quality.yml:52,91,120,121,152`, and `.gitlab-ci/scripts/cache-manager.sh`
   (273 / 197 logic) by `.gitlab-ci.yml:394` and `.gitlab-ci/ultra-monitoring.yml:130`.
   Both YAML files are in the live include block (`.gitlab-ci.yml:30,51`), so this is
   **live-runtime CI code that no local gate ever executes** — the widest local/CI parity gap
   found, and precisely what `quality-parity-check.sh` cannot detect (it only greps
   `scripts/ci/`). These 382 logic lines are absent from the EPIC 0 matrix entirely.

3. **Three competing hook installers**: `scripts/ci/install-hooks.sh` (121 logic),
   `scripts/hooks/install.sh` (310 logic), `scripts/install-no-mercy-hooks.sh`.
   The last one *overwrites* `.githooks/pre-commit` (`:29`), i.e. it can silently replace the
   canonical gate with `scripts/pre-commit-no-mercy.sh`.

4. **`quality-fast.sh` is not wired to any hook**, despite its own header claiming it is —
   already recorded at `docs/development/tooling-consolidation/canonicalization-report.md:122`.

5. **`quality-full.sh` cannot be a pure facade yet.** Its `fail "<literal>"` strings are a
   contract with `.aiad/baselines/quality-full-main-failures.txt` via `lib-differential.sh`,
   and `test/scripts/test_differential_gate.sh:73` asserts each baseline line still exists as a
   literal in the script. Verdict `document-exception` until `mix dev.validate full` emits a
   baseline-compatible status file (this matches the plan's own note at
   `docs/development/tooling-consolidation/2026-08-20-epic7-turnaround-implementation-plan.md:55`).

### B.2 `scripts/validate-*.sh` census

**52** scripts match `scripts/validate-*.sh` / `scripts/validate_*.sh` at the top level.
**7 are referenced by `mix.exs` aliases**; **45 are not**.

| Referenced from mix.exs | Line |
|---|---|
| `scripts/validate-promo-broken-refs.sh` | mix.exs:539 |
| `scripts/validate-fllm-fouc.sh` | mix.exs:540 |
| `scripts/validate-zero-bare-rescue.sh` | mix.exs:541 |
| `scripts/validate-tach-missing-tests.sh` | mix.exs:542 |
| `scripts/validate-set-e-arithmetic.sh` | mix.exs:545 |
| `scripts/validate-decision-pipeline-audit.sh` | mix.exs:548 (`|| true`) |
| `scripts/validate-i18n-audit.sh` | mix.exs:551 (`|| true`) |

Two of the seven are `|| true`-guarded, so they cannot fail a build — same defect class as the
matrix's `gates-invoking-missing-tasks`. The other 45 are unreferenced by the build system.

### B.3 Cross-check vs EPIC 0 matrix (`canonicalization-matrix.json`, 16 components, base `84dca42393`)

| Component | Matrix verdict | Still open? | This audit |
|---|---|---|---|
| `root-lib-mix-tasks` (175) | DELETE | **open** | out of scope here |
| `githooks-legacy` (45) | DELETE | **open** | `.githooks/legacy/**` still present, still the bulk of `git diff --cached` sites |
| `githooks-orphans` (47) | DELETE | **open** | still present |
| `commit-msg-d` | INVESTIGATE | **open** | confirmed: no `commit-msg.d` reference in `.githooks/commit-msg` |
| `quality-full-self-dup` | MERGE | **open** | confirmed at quality-full.sh:40,48 vs :64 |
| `cache-keys-no-toolchain` | MERGE | **open** | confirmed: templates.yml:82,96,109,122 all `files:[mix.lock]` only |
| `db-isolation-absent` | INVESTIGATE | **open** | operations.sh:573 still exports `MIX_BUILD_PATH`/suffix |
| `dangling-ai-commands` (454) | MERGE | **open** | out of scope |
| `gates-invoking-missing-tasks` | MERGE | **open** | confirmed at pre-push:79,109,168 (`mix gitlab.sync`, `mix autoheal.baseline`, `mix quality.gates.check`) |
| `quality-gate-implementations` (7) | MERGE | **open** | — |
| `true-dead-ci-scripts` (2) | DELETE | **open** | `test_hopax_ci.sh`, `validate-ci-yaml.sh` still present |
| `doc-only-ci-scripts` (6) | ARCHIVE | **open** | **this audit upgrades 3 of them (local-gitlab-ci, local-ci-services, local-ci-doctor) to DELETE — zero callers, not merely doc-only** |
| `unincluded-ci-files` (13) | DELETE | **open** | — |
| `justfile-unreferenced` (93) | DELETE | **open** | consistent with 358 recipes / 131 facades measured here |
| `doctrines-canonical` | KEEP | settled | agrees |
| `gate-lock` | KEEP | settled | agrees — `quality-merge-result.sh:73-125` |

**14 of 16 verdicts are still open on `main`.** Only the two KEEPs are settled.

---

## PART C — Duplicate-owner check (§72)

Canonical Elixir owner being landed in
`/Users/korczis/dev/prismatic-worktrees/claude-epic7-turnaround-20260820-172247/apps/prismatic_dev`
(15 modules):

`Mix.Tasks.Dev.Env` · `Mix.Tasks.Dev.Fingerprint` · `Mix.Tasks.Dev.Validate` · `PrismaticDev` ·
`PrismaticDev.Env` · `PrismaticDev.Fingerprint` · `PrismaticDev.Validation` ·
`PrismaticDev.Validation.Evidence` · `PrismaticDev.Validation.Executor` ·
`PrismaticDev.Validation.GitEnv` · `PrismaticDev.Validation.Graph` ·
`PrismaticDev.Validation.Node` · `PrismaticDev.Validation.PortRunner` ·
`PrismaticDev.Validation.Profiles` · `PrismaticDev.Validation.Scope`

| Capability | Root-repo implementations today | Canonical owner |
|---|---|---|
| **Environment resolution** | `scripts/wt/lib.sh:98` `wt_repo_root()`; `scripts/services/lib/common.sh:51` `find_repo_root()`; `scripts/services/lib/common.sh:73` `repo_root()`; `scripts/worktree-env.sh` (env export form); `.githooks/pre-push:1-32` (`PROJECT_ROOT` inline); matrix group A counts **6 techniques / ~209 sites** | `PrismaticDev.Env` |
| **Fingerprinting** | `scripts/lib/steroid.sh:367` `steroid_cache_key()` — the **only** named fingerprint function in the repo | `PrismaticDev.Fingerprint` |
| **Cache identity** | `.gitlab-ci/scripts/cache-manager.sh` (197 logic lines, live); `.gitlab-ci/templates.yml:82,96,109,122,133,144,150` (`files:[mix.lock]`, `prefix: v6-*`); `.gitlab-ci/pipeline-efficiency.yml:211,228,242,254`; `.gitlab-ci/release.yml:46,59`; `scripts/ci/local-gitlab-ci.sh:60`. No key includes OTP/Elixir version — matrix group F: **14 implementations, risk critical** | `PrismaticDev.Fingerprint` |
| **Artifact publication** | `.gitlab-ci/release.yml:214` `mix release prismatic`; `:229` `docker build`; `:244-245` `docker push`; artifact blocks at `.gitlab-ci.yml:324,376,395,449` and `release.yml:103` | *(none yet — gap)* |
| **Build-seed selection** | `scripts/smart-incremental-build.sh:401,412` (`_build_smart/`, `MIX_BUILD_ROOT`); `scripts/emergency-build-workarounds.sh:43,51,139,153` (`_build_isolated/`, `_build_cache/`); `scripts/wt/operations.sh:573` (`MIX_BUILD_PATH=`); `scripts/worktree-env.sh:84`; `scripts/ci/local-gitlab-ci.sh:60`. Matrix group D: 5 mechanisms, none gitignored | `PrismaticDev.Env` (ASSUMPTION — no `BuildSeed` module exists in the worktree) |
| **Validation DAG** | `mix.exs:518` `check.fast`, `:534` `check.common`, `:553` `check.precommit`, `:568` `check.ci`, `:586` `check.strict`; plus `scripts/ci/quality-full.sh`, `quality-fast.sh`, `.githooks/pre-push:335-673`, `justfile` `validate-*` cluster. Matrix group H: **6 implementations / 14 profile names, risk critical** | `PrismaticDev.Validation.Graph` + `.Node` + `.Profiles` |
| **Affected-scope** | see C.1 below — 9 mechanisms / 6 bases | `PrismaticDev.Validation.Scope` |
| **Worktree lifecycle** | `scripts/wt/operations.sh` (`git worktree add` at `:71` error path; 815 logic lines; ~30 `wt_*` fns in `scripts/wt/lib.sh:87-339`); **second, unregistered lifecycle** at `scripts/ci/quality-merge-result.sh:337` `git worktree add "$MERGE_WT" origin/main`, invisible to `wt list`/`wt doctor` | *(none yet — gap)* |
| **Local validation entry** | `justfile:544` `check`, `:555` `precommit`, `:577` `ci`, `:584` `strict`, `:2844` `quality`, `:563` `check-osint`; `scripts/ci/quality-fast.sh`; `scripts/ci/quality-full.sh` | `Mix.Tasks.Dev.Validate` |
| **CI validation entry** | `.gitlab-ci/scripts/quality-unified.sh` (via ultra-quality.yml:52,91,120,152); `mix check.ci` (mix.exs:568); `.gitlab-ci/doctrine-enforcement.yml` (`mix check.doctrines`); `.githooks/pre-push:601` `mix quality.gates_fast` | `Mix.Tasks.Dev.Validate` |

### C.1 Distinct `git diff` base expressions (EPIC 0: 9 mechanisms / 6 bases)

Excluding `.githooks/legacy/**` (45 dead files, all `--cached`), the live bases are:

| # | Base expression | Sites (file:line) |
|---|---|---|
| 1 | `--cached` (index vs HEAD) | `.githooks/pre-commit:44,59,66`; `.githooks/commit-msg:264`; `.githooks/pre-commit-bypass-guard:150`; `.githooks/pre-commit-forbidden-patterns:32`; `.githooks/pre-commit-ip-leakage-prevention:38`; `.githooks/pre-commit-ansi-blocker:24`; `.githooks/pre-commit-archer-supreme:29,37,45,53,61,69,91`; `.githooks/pre-commit-nmnd-supreme:31,39,47,58,84` |
| 2 | `origin/<target>...HEAD` (three-dot merge-base) | `.gitlab-ci/doctrine-enforcement.yml:99`; `.gitlab-ci/shellcheck.yml:195`; `.gitlab-ci/tamper-guard.yml:71`; `scripts/enforcement/HARD_ENFORCEMENT_v8.sh:691,694,695`; `scripts/hawkeye-scope-check.sh:47` |
| 3 | `main...HEAD` (no `origin/` prefix) | `scripts/hawkeye-scope-check.sh:51` |
| 4 | `HEAD~1` | `.gitlab-ci/quality-gates.yml:557,576`; `.gitlab-ci/shellcheck.yml:197`; `scripts/shellcheck-lint.sh:180`; `scripts/hawkeye/test-ci-isolation.sh:19`; `scripts/ci/migration-safety-check.sh:114`; `scripts/validate-agent-changes.sh:24` (`HEAD~1..HEAD`) |
| 5 | `HEAD origin/main` (two-dot, reversed operand order) | `scripts/credo-fast.sh:8` |
| 6 | `HEAD~5` / `HEAD~10` (arbitrary depth) | `scripts/chatgpt-status-pack.sh:65` (`HEAD~5 HEAD`); `.gitlab-ci/tamper-guard.yml:71` (fallback `HEAD~10`) |
| 7 | `$CI_MERGE_REQUEST_DIFF_BASE_SHA` with `HEAD~1` fallback | `scripts/ci/migration-safety-check.sh:111` |
| 8 | `$SINCE_REF...HEAD` (caller-supplied) | `scripts/pack-sources.sh:1877,1881` |
| 9 | `git merge-tree --write-tree` (true merged-result, **not** a diff base) | `scripts/ci/quality-merge-result.sh:222`; `merge-base` validated at `:200` |

This confirms EPIC 0's count and shows the drift is worse in one respect: #5
(`git diff --name-only HEAD origin/main` in `scripts/credo-fast.sh:8`) has its operands
reversed relative to every other site, so it reports files changed *on main since the branch
point* rather than files the branch changed. Mechanism #9 is the only correct one and, as the
matrix notes, was never propagated.

---

## Summary

- **§40 (LOC in facade layer):** 14,924 logic lines across justfile + hooks + `scripts/{ci,wt,hooks}`,
  of which only **2.4% are delegation**. The justfile alone holds 2745 non-delegating logic lines.
- **§51 (facade thinness):** `pre-commit` (84 logic) is nearly there; `pre-push` (478 logic, 159 in
  one block) is not. 131 of 358 recipes are true facades; 72 are implementations.
- **§72 (duplicate owners):** every one of the ten capabilities has ≥2 root-repo implementations.
  Worktree lifecycle and artifact publication have **no** canonical Elixir owner in the incoming
  `prismatic_dev` app yet — those are the two gaps to close.
- **Immediate deletions with evidence:** `local-gitlab-ci.sh`, `local-ci-services.sh`,
  `local-ci-doctor.sh`, `local-ci-env.sh` (1177 logic lines, zero callers);
  `install-no-mercy-hooks.sh` + `pre-commit-no-mercy.sh` (can silently overwrite the canonical hook).
- **A whole second CI quality/cache stack (`.gitlab-ci/scripts/quality-unified.sh` + `cache-manager.sh`,
  382 logic lines) runs only in GitLab, is invisible to every local gate and to the EPIC 0 matrix.**
