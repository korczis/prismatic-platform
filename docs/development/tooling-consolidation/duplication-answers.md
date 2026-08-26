# EPIC 0 — Duplication Answers (FINAL, synthesis of all 12 partials)

Synthesis of all 12 surface auditors, cross-corroborated against the component ledgers.
Raw grep dumps lived in the audit session workspace; the durable per-claim evidence (file:line) is embedded in [`canonicalization-matrix.json`](./canonicalization-matrix.json) records.

---

## 1. How many mechanisms determine repo root?

**6 mechanisms, ≥300 sites** (239 ROOT-var assignments counted).

1. `git rev-parse --show-toplevel` — 80×/61 files, with 5 fallback sub-variants (bare / `|| pwd` / `2>/dev/null` / `|| echo "."` / guarded).
2. `SCRIPT_DIR`-relative (`dirname $0`/`BASH_SOURCE` + hand-counted `cd ..` depth) — dominant, ~180 of 239 assignments, 367 hits/277 files.
3. Hardcoded `/Users/korczis/dev/prismatic-platform` — 20 files (plists, python/exs fixers, `run-platform-service.sh:22`) — breaks in every worktree.
4. `$CI_PROJECT_DIR` — 8 sites (incl. the 3-way hybrid `ci-qdp-gate.sh:27`).
5. `git rev-parse --git-common-dir` → main-root — the ONLY worktree-aware mechanism, **copy-pasted 3× independently**: `scripts/wt/lib.sh:100-113`, `scripts/worktree-env.sh:41-49`, `.githooks/pre-commit.d/54:43-48`.
6. Env-var/pwd fallbacks (`${PRISMATIC_ROOT:-$(pwd)}` etc.) — 5 sites.

Canonical seed: `scripts/wt/lib.sh:wt_repo_root` (best implementation; only wt tooling uses it).

## 2. How many mechanisms determine changed files?

**6 families**, and the staged family alone has **5 divergent `--diff-filter` variants**:

- **Staged**: ~119 shell sites (`--diff-filter` none≈61 / ACM≈47 / ACMR 7 / ACMRT 2 / A; only **2 NUL-safe**) **plus 8 Elixir `System.cmd` copies** in 6 mix-task files (`check/doctrines/helpers.ex:31` ACM vs `know.ex:20` A — different hooks scan different file sets for the same commit).
- Working-tree vs HEAD — ~17 sites.
- Base-range (`origin/main...HEAD`, 3 different GitLab MR variables, `github.base_ref` ×7).
- Push-range from pre-push stdin refs — 3 hooks (fallback `HEAD~10`).
- Commit-content `diff-tree` — ~5 sites.
- Dirty-state `git status --porcelain` — 33 sites.

## 3. How many mechanisms determine merge-base / base SHA?

**7 mechanisms — and ZERO plain `git merge-base A B` calls anywhere in scope** (only `--is-ancestor` at `pre-push-aiad-gate-marker:378`):

pre-push stdin refs · pre-push-ai-review's unique 3-stage fallback chain (`target_ref..` → `tracking..` → `--not --remotes`) · 3 different GitLab MR variables (`TARGET_BRANCH_SHA` / `DIFF_BASE_SHA` / `origin/$TARGET_BRANCH_NAME...`) · hardcoded `origin/main` (**`quality-merge-result.sh:81` anchors the load-bearing push gate to a spoofable ref NAME** — documented incident class 2026-08-15) · `@{upstream}` (1 site) · `--is-ancestor` (1 site) · depth heuristics `HEAD~1`/`HEAD~10` (silently wrong on long branches).

## 4. How many mechanisms construct MIX_BUILD_PATH / MIX_ENV?

- **MIX_BUILD_PATH/MIX_DEPS_PATH: only 8 sites in 4 files** — `wt/operations.sh:573` (`<main>/tmp/worktrees/<id>/_build`), `worktree-env.sh` (eval of `wt env --export`), `local-gitlab-ci.sh:60-61` (`.local-ci/cache/*`), one test assertion.
- **MIX_ENV: 204 assignment sites in ~90 files** (test 77 / prod 60 / dev 46 / parameterized ~15 / one `emergency_minimal`) + GitLab `variables:` blocks with per-include overrides.

## 5. Which create per-worktree builds vs assume shared `_build`?

**Isolated (3 mechanisms only):** WOS worktrees (`tmp/worktrees/<id>/_build`), local-CI cache (`.local-ci/cache/_build`, orphaned script), GitLab per-job caches keyed on `mix.lock`.
**Shared (everything else):** ~900 mix invocations — all justfile `mix test` sites, `.githooks/pre-commit:94` (`mix check.precommit`), all mix.exs aliases, ~248 `mix compile` sites in scripts/, 65 in hooks. Consequence is a documented incident class (`_build` lock deadlock hangs :4000; `emergency-build-workarounds.sh:201` deletes `_build/*.lock`). Locking is near-absent platform-wide: **1 pidfile** (`/tmp/.zola-deploy.lock`, regression-tested) + WOS claimed-paths advisory JSON (no flock, enforcement hook 54 not dispatched); `flock`/mkdir-lock: 0 sites.

## 6. Which cache implementations exist, over what?

| Cache | Implementation | Over what | Status |
|---|---|---|---|
| GitLab v6 keys (`files: [mix.lock]`, `v6-deps`/`v6-plt` + fallbacks) | `.gitlab-ci/templates.yml:79-135` | deps/, _build/, priv/plts | **canonical**, but legacy **v5 string keys coexist** (`:202-240`) |
| GitHub `hashFiles('**/mix.lock')` | 8 workflows, **4 incompatible key formats** (`aiad.yml:45` pins `mix-1.17`) | deps + _build per workflow | drifted, workflows miss each other's caches |
| `.local-ci` sha256(mix.lock) → `mix_lock_hash` | `scripts/ci/local-gitlab-ci.sh:75-97` | deps, _build (isolated) | orphaned; **salvage into Cache capability before archiving** |
| `cache-manager.sh` | `.gitlab-ci/scripts/cache-manager.sh` | deps/.cached marker (no hashing), `mix.lock -nt` mtime freshness (copy-pasted 3×), 7d purge, 2GB LRU .beam trim, `cache_performance.json` monitor | live (root `cache:maintenance` + ultra-monitoring) |
| Per-file sha256 change cache | `scripts/smart-incremental-build.sh:236-255` | source files | orphaned; duplicates Mix compiler manifests — ARCHIVE |
| md5 command-output cache | `scripts/lib/steroid.sh:367-370` | command outputs | one caller (enforce.sh, itself dying) — MERGE/ARCHIVE |
| AI-review result cache | `.cache/ai_review/` (`ai_review.sh`) | validation results (per-diff review verdicts) | live |
| Gate ledger | `.aiad/audit/commit-gate-passed.jsonl` | validation attestations (timestamp-window, parent-sha) | live but semantically fragile (4 consumers, 1800s vs 600s windows) |
| CI artifacts as "state" | `quality-dna-snapshot.sh` → `deployment-history.json` (90d artifact) | quality regression baseline | **likely never restored between pipelines** — broken-by-design persistence |
| Test/validation caches | none dedicated (`mix cache.smart` exists, zero callers) | — | promote or archive |

## 7. Which validation profiles exist, and do they overlap?

**≥14 named profiles; heavy semantic overlap, three contradictory "truths":**

- `mix check.fast` — format+compile (canonical quick).
- `mix check.precommit` — format, compile -Werror, 8-pillar `check.doctrines --changed`, 7 bash ratchets, promo link checks, truth.validate. **What the hook actually runs** (`.githooks/pre-commit:94`). NO credo, NO test (hook comment stale).
- `mix check.ci` — + strict truth, stats.validate, consistency, 17 pillars, health.score. **NO remote CI job runs it** (orphaned quality.yml was the only one).
- `mix check.strict` — 3-env compile (only such path).
- `scripts/ci/quality-fast.sh` (staged grep; SEAL check vacuous) / `quality-full.sh` (re-runs format+compile+truth already inside its own step 4 `check.precommit`) / `quality-merge-result.sh` (fail-closed merge-result gate; the real push gate).
- `.gitlab-ci/scripts/quality-unified.sh` — **the actual CI profile**: credo --strict + tests, no check.doctrines/validators — a third command set.
- `.githooks/pre-push` — trinity pipeline: compile -Werror, performance.check (self-documented NOT ENFORCING — times out every push), quality.gates_fast (self-deadlocks on build lock), merge-result, AIAD marker + AI review.
- `just quality` / `mix quality` alias / `quality-ultimate` / `enforce-quality` — four more divergent definitions.
- wt-test layers (`fast/standard/full`) — third parallel gate-chain definition (`mix test --stale` used nowhere else).

**Overlap verdict:** fast≈quick, precommit⊂full, and "CI" has three contradictory definitions (`check.ci` vs `quality-unified.sh` vs pre-push). `ci-parity-check` exists because of this and should be CI-wired.

## 8. Which commands run format/compile/credo/test/check.doctrines multiple times for identical input in one commit+push cycle? (actual chain)

**Commit** (`git commit` → `.githooks/pre-commit`):
1. Layer-1 inline ZERO/SEAL grep (duplicate of quality-fast.sh logic);
2. `mix check.precommit` → format ①, compile -Werror ①, check.doctrines(8) ①, 7 ratchet scripts ①, truth.validate;
3. OSINT tests (conditional);
4. `03-ai-review-gate` → `aiad-commit-gate.sh` → `ai_review.sh --staged` (≈22min ceiling) **+ optional `AIAD_GATE_DOCTRINE=mix` re-runs `mix check.precommit` entirely** → format ②, compile ②, doctrines ②, ratchets ②;
5. commit-msg Trinity (regex only).

**Push** (`.githooks/pre-push`):
6. `quality-merge-result.sh` → fresh worktree → `quality-full.sh` → format ③, compile ③, doctrines ③, **its step 4 runs `mix check.precommit` again** → format ④, compile ④, ratchets ③;
7. hook's own `mix compile --warnings-as-errors` → compile ⑤;
8. `mix performance.check` (times out — non-verdict), `quality.gates_fast` → compile-ish + credo re-run;
9. `pre-push-aiad-gate-marker` + `pre-push-ai-review` (per-commit AI re-review of already-reviewed commits).

**GitHub mirror** adds a 4th ratchet execution: ZERO/TACH/FLLM ratchets run as standalone ci.yml jobs + inside check.precommit + inside check.ci + in pre-push-validation (`ci.yml:126,142` + `mix.exs:538-539,572-573` + `.githooks/pre-push-validation:64-86`).
**Net:** ~4-5 compiles, 3-4 ratchet sweeps, 2 full doctrine runs per commit+push, 15-25 min commit gate (memory-corroborated). Largest FAST-pillar lever in the program.

## 9. Which hooks merely dispatch vs contain business logic?

- **Pure dispatch:** `pre-commit.d/03-ai-review-gate` (exec shim → `aiad-commit-gate.sh`); justfile wt-*/dx-*/pack-* recipe families.
- **Dispatch + inline business logic:** `.githooks/pre-commit` (Layer-1 ZERO/SEAL grep inline — a drifted copy of quality-fast.sh); `.githooks/pre-push` (inline lock handling, waiver classification, ~60% dead trinity-template branches); `.githooks/commit-msg` (monolith: ANSI strip + Conventional Commits + regression-test rule + GITL v3.0.0 inline — never dispatches `commit-msg.d/`).
- **Business logic, no dispatcher runs them:** 34/38 `pre-commit.d/*` (incl. WOS 53/54, TEAM 46, SCTX 75); all 23 suffixed standalone hooks; `.githooks/legacy/` (45 scripts).
- **Second dispatcher with different semantics:** `scripts/hook-executor.sh` (18 hooks/5 phases, 44-cze BLOCKING vs advisory in the real dispatcher) — reachable only via `just hook-execute`.

## 10. Which YAML contains business logic (instead of delegating)?

- `.gitlab-ci/quality-gates.yml` (orphaned, 588 lines): inline bypass-var scan, sha256 tamper checks, evidence chain — duplicates hooks 46/47 + tamper-guard.yml + `mix aiad.tamper_guard`.
- `.gitlab-ci/integration.yml:integration:ontology:validate`: inline rapper/swipl loops duplicating `.aiad/bin/load-ontology.sh` (used by 2 sibling jobs).
- `.gitlab-ci/doctrine-enforcement.yml:doctrine:no-verify-detector`: computes CHANGED_FILES then ignores it, re-runs full check.doctrines.
- `.gitlab-ci/merge-trains.yml`: third inline copy of compile/format/credo.
- `.github/workflows/dx-brutalist-analysis.yml` + `deployment_quality_gates.yml`: quoted-heredoc **fabricated reports** committed/emitted regardless of results.
- `release-automation.yml`: hand-rolled changelog + `git push origin HEAD:main` from CI.
- justfile inline logic: QDP formula (`debt-status`), GITL regexes (`validate-gitl` vs `gitl-audit` — two different linkage definitions), `promo-verify-links` href grep, `ai-review-override-create` unescaped JSON write.
- Setup copy-paste: deps+ecto sequence ≥6× across templates.yml/test.yml/integration.yml; PLT logic in 5 places.

## 11. Scripts referenced ONLY by docs (nothing executes them)?

`scripts/quality.sh`, `quality-v2.sh`, `quality-quick.sh` (docs/tooling-status pointers only) · `scripts/quality-full.sh` (only `scripts/README.md:120` — DELETE, name-collides with canonical) · `scripts/git-no-verify-blocker.sh` (docs-only) · `scripts/blue-green-deploy.sh` (docs-only callers) · `scripts/verify.sh` + `validate-gitlab-ci.sh` (verify.sh:281 is its only caller; verify.sh itself docs-only) · `scripts/ci/test-quality-gates.sh` (docs-only) · `scripts/install-git-hooks.sh` (**.githooks/README.md still routes humans to it** while the enforced chain prescribes `scripts/ci/install-hooks.sh`) · `docs/ci-cd/lean4-adapter-ci.md` → `verify-lean4-integration.sh` (planned wiring never landed) · dead CI files still claimed live by docs: `perimeter-boundaries.yml` (perimeter audit doc), `skip-quality-gates-enforcer.yml` (`GITLAB_CI_HARDENING_REPORT.md:31`).

## 12. Legacy-marked but still called?

- `justfile:lock/smoke/demo-seed/screenshots/package-demo` → `_legacy_*` bodies (self-declared legacy, still aliased; `_legacy_ci` fully dead).
- `.gitlab-ci/templates.yml` v5 cache tier — marked legacy, anchors may still be extended (verify before delete).
- `scripts/validate-zero-bare-rescue.sh` + 6 sibling ratchets — ADR-002 designates their replacement (`mix ratchet.check`), yet they are **triple-wired and load-bearing** (WRAP_TEMPORARILY).
- `.githooks/pre-commit-regression-test-enforcement` — dead copy under active maintenance (touched 2026-07-26); the live rule is inline in `commit-msg:252-281`.
- 5 quality skills declared "replaced by /quality" still registered and live (quality-gates, quality-sprint, validate, cascade, credo-sprint); `/validate` still referenced by `/commit`.
- GitLab built-in security templates + gated legacy includes (deploy.enhanced etc.) — root comments mark replacements, files remain.

## 13. Spelling-only / alias-only differences?

- `just test-fast` ≡ `just test fast` (byte-identical body); `validate-rdme` ≡ `rdme-coverage` (byte-for-byte); `smoke` vs `smoke-test` (different things, colliding names); `fix` vs `dx-fix` (different scope, same verb).
- Three hook installers respelling the same two commands (`hooks-install`/`setup-hooks`/`install-hooks`).
- `ci-list`/`ci-local` vs `ci-local-gitlab-list`/`ci-local-gitlab-job` — same semantics, two engines.
- Same-basename different-content pairs: `scripts/quality-full.sh` vs `scripts/ci/quality-full.sh`; `scripts/zero-downtime-deploy.sh` (22.9KB) vs `scripts/production/zero-downtime-deploy.sh` (14.5KB); `scripts/deploy-production.sh` vs `scripts/deploy/production/deploy-production.sh`; `emergency-rollback.sh` / `emergency_rollback.sh` / `rollback/emergency-rollback.sh`; `benchmark_startup.exs` vs `startup_benchmark.exs`; `scripts/tests/**` vs `test/scripts/**` (two shell-test trees; only the latter is wired).
- Ghost-name aliasing: `mix quality.gates.check` (invoked by live CI + 2 hooks; real task is `quality.gates_fast`, whose own moduledoc advertises the ghost name).
