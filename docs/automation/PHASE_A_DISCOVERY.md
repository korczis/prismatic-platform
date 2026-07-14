# Scripts Consolidation — Phase A: Discovery & Architecture

**Mission**: `.aiad/prompts/scripts-consolidation-dry-enforcement.prompt.md` ("CLAUDE CODE FABLE MASTER PROMPT")
**Phase**: A (Discovery and architecture) — per the mission's own Section 27 staged migration strategy
**Status**: COMPLETE (this phase only — no files under `scripts/` were moved, renamed, or edited)
**Method**: 8 parallel read-only discovery agents, each scoped to one analysis dimension, fanned out against `git ls-files scripts/` (767 tracked files, 486 `.sh` / 233 `.exs` / 20 `.py` / 3 `.rb` / 2 `.js` / 2 `.ex` / 11 `.md` / misc config)
**Worktree**: `wt/claude/scripts-consolidation/20260713-002511`, based on `main` @ `7f074a47432161ecacc059e5acaff16d7bb4dc37`
**Scope note**: `justfile` and `.gitlab-ci.yml` are currently claimed by another active worktree session (`claude-exdoc-docs-portal-20260712-205755`) per the WOS claim registry. This phase treats them read-only; any Phase D (CI/hook integration) work must coordinate or wait for that claim to release.

---

## 1. Inventory summary

| Metric | Value |
|---|---|
| Total tracked files | 767 |
| `.sh`/`.bash` | 487 (480 executable) |
| `.exs` | 233 (132 executable) |
| `.py` | 20 (7 executable) |
| `.md` | 11 |
| `.rb` | 3 |
| `.plist` (macOS launchd) | 3 |
| `.js` | 2 |
| `.ex` | 2 (anomalous — compiled Elixir in a scripts tree) |
| no extension | 2 (`git-hooks/commit-msg`, `wt/wt`) |
| Executable bit set | 626 / 141 non-executable |
| Files directly at `scripts/` root (no subdirectory) | 520 (~68% of the tree — a flat, weakly organized root) |
| Subdirectories | 39 |

**Largest single cluster**: `scripts/features/f001–f100_*.exs` — 100 auto-generated, byte-for-byte-templated demo scripts (fake `:rand.uniform` data, never wired to real functionality, zero callers). Lowest risk, highest count.

**Executable-but-actually-a-library** (should lose `+x`): `scripts/lib/{common,steroid,test-framework}.sh`, `scripts/wt/{lib,operations}.sh` — all are `source`d elsewhere, none are meant to run directly. `scripts/services/lib/*.sh` already gets this right (100644) — existing in-repo precedent to copy.

**Missing `+x` on real entry points**: `scripts/install-clis.sh`, `scripts/security-scanning-suite.sh`.

**Documentation drift discovered immediately**: `scripts/README.md` (last touched 2026-03-05, ~3 months stale against the tree's own churn) headlines an "Enhanced DX Workflow" pointing at `scripts/dx/{onboard,workspace,health-check,quick-fix,performance}.sh` — **none of these 5 files exist**. The README's own "NEW (Recommended)" section is dead on arrival.

---

## 2. Caller graph summary

Roughly **85% of scripts have zero discovered caller** across just/make/mix/CI/githooks/other-scripts. This is *not* proof of deadness (many are documented operator entry points, e.g. `scripts/hawkeye/*`, `scripts/deploy/`), but it does mean the vast majority of the tree is either (a) genuinely orphaned one-time/incident debris, or (b) invoked only by humans/AI agents outside any grep-discoverable surface.

**High-traffic, multi-caller scripts** (touch mix.exs aliases + CI + git hooks simultaneously — highest blast radius to change): `validate-promo-broken-refs.sh`, `validate-fllm-fouc.sh`, `validate-zero-bare-rescue.sh`, `validate-tach-missing-tests.sh`, `hygiene-check.sh`, `pack-sources.sh`, `ai_review.sh`, `gitl-create-issue.sh`, `trinity-git-hooks-installer.sh`, and — as a de-facto dependency of 9+ dispatcher scripts — `scripts/lib/common.sh` itself.

**A currently-broken commit gate**: `.githooks/pre-commit.d/03-ai-review-gate` and `apps/prismatic/lib/mix/tasks/aiad/commit_gate.ex` both reference `scripts/hooks/aiad-commit-gate.sh`, which **does not exist**. The pre-commit hook has an explicit comment marking this as "activation deferred" — intentional, not accidental, but worth carrying into the registry as a known gap.

**One real path-mismatch bug**: `scripts/gitl-create-issue.sh` calls `scripts/lint_gitlab_ci.sh`; the file actually lives at `scripts/ci/lint_gitlab_ci.sh`.

**Wrapper-chain hub**: `justfile` → `scripts/wt/wt` → `{lib,operations}.sh` (all 15 `just wt-*` recipes go through one dispatcher — this is the cleanest existing pattern in the tree and should be the model, not the exception).

---

## 3. Duplicate responsibility clusters (evidence-backed, no action taken)

| Cluster | Members | Canonical candidate (evidence) |
|---|---|---|
| Emergency rollback | `emergency-rollback.sh`, `rollback/emergency-rollback.sh`, `emergency_rollback.sh` | `scripts/emergency-rollback.sh` (newest, 2026-06-06, largest) |
| Quality runner | 22 files incl. `quality.sh`, `quality-v2.sh`, `quality-full.sh`, `quality-quick.sh` | `scripts/quality.sh` explicitly self-describes as the unification target ("One script to rule them all") — `quality-v2.sh` is a *competing* rewrite that needs reconciling, not just the older quick/full pair |
| Zero-downtime deploy | 5 files across `deploy/`, `production/`, root | `zero-downtime-deploy-orchestrator.sh` (deploy half) + `zero-downtime-verification.sh` (verify half, newest) |
| `deployment-verification*` (.exs) | 3 files, same-minute commit | `deployment_verification.exs` (largest, underscore convention). Note: `deployment-verification.exs` hardcodes `cd: "/Users/linhnguyen/dev/prismatic-platform"` — cannot run for any current contributor. |
| Unused-variable fixers | 6 files, 3 languages | No clear winner — needs a real diff/merge, not a pick |
| Unsafe map-access transformers | 5 `.exs` files, 1,866 lines total | `unsafe_map_access_transformer.exs` (largest, no version suffix) — **but a real `mix quality/unsafe_map_access.ex` task already exists**; all 5 scripts are redundant with it |
| Typespec generators (4 files) | `add_{controller,genserver,liveview}_typespecs.exs`, `add_typespecs.exs` | Redundant with existing `mix quality.add_typespecs` task |
| Coverage tooling (5 files) | `analyze_test_coverage.exs`, `enforce_100_percent_coverage.exs`, etc. | Redundant with existing `mix coverage.enforce` / `mix test.coverage.check` tasks |
| "operation-apex"/"operation-sovereign" (10 files, 3,457 lines) | byte-identical skeleton, only names/slogans swapped | Neither — templated AI-generated theater, candidate for wholesale archival, not merge |
| Alias/warning cleanup (10 files, 3 languages) | — | `eliminate-unused-aliases-v2.exs` (explicit v2) |
| `scripts/lib/common.sh` vs `scripts/services/lib/common.sh` | Two independent shared-logging-library implementations, different naming convention (`log_*` vs `info/success/warn/error/die`) | `scripts/lib/common.sh` (642 lines, more complete, already the intended "central node" per the existing README) |
| VET/HOPAX incident-debug cluster | 12 `.exs` files hardcoding a single incident ID (`VET-20251207-019781`) | None — pure one-time debris, should be archived/removed, not consolidated |

**Boilerplate repeated across N+ files** (top signal for a shared-library retrofit, not a rewrite):

| Pattern | Files |
|---|---|
| `set -euo pipefail` header | 453 |
| ANSI color constants defined inline | 267 |
| Reset-color constant | 269 |
| Hand-rolled `log_info()`/`log_error()` instead of sourcing `lib/common.sh` | 109 (of which 478 total logging-function *definitions* exist platform-wide) |
| `jq`/JSON output formatting | 77 |
| Timeout handling | 64 |
| Confirmation prompts (`read -p`) | 36 |
| `flyctl`/Fly.io wrapper calls | 40 |
| `trap ... EXIT` cleanup | 28 |
| Repo-root resolution via `git rev-parse --show-toplevel` | 26 |

**The single highest-leverage, lowest-risk consolidation target**: `scripts/lib/common.sh` already exists, is well-built (642 lines: logging, color, retry-with-backoff, git helpers, confirm/ask, JSON emit, OS detection), and is used by only 16 of 767 files. Retrofitting the ~109+ scripts that hand-roll the same logging/color boilerplate to source it instead is pure DRY win with near-zero behavioral risk — this is the correct **Phase C "high-value entry point"** per the mission's own Section 27.C, not a Phase-E-style rewrite.

---

## 4. Portability findings

| Issue | Files | Severity |
|---|---|---|
| Hardcoded `/Users/korczis/...` | 27 (incl. 2 launchd `.plist` service defs, several `.exs` fallback paths) | Blocks any other contributor/CI runner |
| `sed -i ''` (BSD-only, unguarded — breaks GNU sed on Linux CI) | 16 | Blocks Linux CI |
| `sed -i` GNU-only form | 1 (`aiad-prompt-validate.sh`, 2 lines) | Blocks macOS dev |
| `stat -f` unguarded | 3 | Blocks Linux CI |
| No repo-root resolution before relative paths | 77 | Blocks Linux CI / non-default cwd |
| Hardcoded, non-namespaced `/tmp/*` filenames (collision risk under this repo's own multi-worktree concurrency model) | 84 | Blocks parallel/multi-agent runs |
| `sudo` in non-interactive scripts | 13 | Blocks non-interactive CI |
| `date -d` without a macOS fallback | 1 (silently computes wrong milestone age, doesn't crash) | Blocks macOS dev (silent wrong data) |

Good patterns already exist in-repo to use as the canonical idiom: `scripts/wt/lib.sh` (root resolution via `git rev-parse --git-common-dir`, deliberately avoids `realpath`), `scripts/leon/leon.sh` / `scripts/lib/steroid.sh` (correct `uname`-branched `stat`), `scripts/battle-pack.sh` (`LC_ALL=C`).

---

## 5. Reliability & security findings

| Issue | Files | Severity |
|---|---|---|
| No strict mode on a standalone (non-library) executable | 27 | Medium |
| `curl \| sh` / `wget \| sh` actually executed (not just echoed instructions) | 5 (`security-hardening-implementation.sh` ×2, `security-scanning-suite.sh` ×2, `install-clis.sh` ×1) | High — unverified remote code execution, ironically inside "security hardening" scripts |
| Hardcoded literal secrets/default passwords | 4 concrete (`kubernetes-deploy.sh`, `docker-local.sh`, `setup-fly-deployment.sh` JWT/MCP tokens, `test-vault-integration.exs` embeds a live-looking Vault token) | Medium–High |
| **Defaults to production target with no explicit selection** | 4 (`seed-dd-cases-production.sh`, `seed-dd-full-production.sh` — POST to real prod API if run with zero args; `deploy_intelligence_fusion.sh` — defaults `DEPLOYMENT_ENV=production` + `DRY_RUN=false`; `production/health-monitor.sh`) | **High** — this is exactly the Section 16 "production must never be the implicit default" violation the mission calls out by name |
| `eval` on script-composed (not directly attacker-controlled) commands | ~15 files, 44 occurrences | Medium — fragility, not a live exploit |
| Missing `mktemp` cleanup trap | 22 of 39 `mktemp`-using files | Medium — temp-file leak on early exit |
| `curl`/`wget` with no timeout | 436 of 510 `curl` calls | Medium |
| **Doctrine-contradiction bug**: `scripts/deploy.sh` implements and documents `--skip-quality`, which the *same script's own help text* says is "BANNED under the NO MERCY, NO DOUBTS doctrine" | 1 | Notable — the script's own printed claim is false |

Good pattern already in-repo: `scripts/hawkeye/reset.sh` correctly guards `mix ecto.drop` behind an interactive confirmation + `--force` override.

---

## 6. Documentation & test coverage

- `scripts/README.md` is ~3 months stale and headlines a nonexistent `scripts/dx/` workflow.
- No dedicated `docs/automation/` tree for the scripts subsystem existed before this file.
- 7 of 12 spot-checked doc-referenced script paths across `docs/**/*.md` are broken (file no longer exists).
- ~1,500 candidate env-var identifiers used across scripts; ~21 are mentioned anywhere in the README — the operational env-var surface is almost entirely undocumented.
- Real, working test infrastructure exists (`scripts/tests/` — a homegrown bash test framework built on `scripts/lib/test-framework.sh`, with a real runner supporting `--json`/filtering) but covers only ~6-7 named scripts.
- CI runs `shellcheck` against `scripts/**/*.sh` already (`.gitlab-ci/shellcheck.yml`) but it's `allow_failure: true` (advisory), with a comment noting "86 scripts have shellcheck findings... advisory until remediation lands."
- Estimated test coverage: ~1-2% of files have dedicated unit tests; the rest rely solely on advisory linting.

---

## 7. Elixir (`.exs`) script audit — 233 files

| Classification | Approx. count | Notes |
|---|---|---|
| Demo/example (100 `features/f*` + 6 standalone) | ~106 | Templated, fake data, zero callers — lowest risk |
| One-time migration/diagnostic (incident debris) | ~45 | VET/HOPAX cluster (12 files, single incident ID hardcoded), OSINT-crisis trio, deployment-verification trio |
| Belongs in a Mix task | ~30 | **For at least 3 clusters (typespecs, unsafe-map-access, coverage), an equivalent `mix` task already exists** — these scripts are pure redundant debt, not gaps to fill |
| Diagnostic/inspection | ~19 | `verify_*`/`validation/*` — targets still exist in `apps/`, not dead, but fragile (some `Code.prepend_path` directly rather than starting the app properly) |
| Belongs in ExUnit test suite | ~15 | Raw `IO.puts`/`receive` scripts duplicating what `Phoenix.PubSub` test helpers already do, no pass/fail exit code |
| Legitimate standalone script | ~4 | `utils/mix_helpers.exs` (load-bearing — `Code.require_file`'d by root `mix.exs` itself), `load-testing/enterprise-load-test.exs`, `vault/migrate-secrets.exs`, `load_agents.exs` |
| Code generator | ~5 | |
| Confirmed obsolete/dead | 2 confirmed (`demos/demo_traits_*.exs` reference a `PrismaticTraits` module that no longer exists anywhere in `apps/`), 1 likely (`validate_routes.exs` superseded by `validate_routes_new.exs`) | |

---

## 8. Existing shared-library / bootstrap-pattern findings

Two genuinely-built, competing shared libraries already exist:

1. **`scripts/lib/common.sh`** (642 lines, v2.0.0) — `log_*` naming convention, feature-complete (logging, color, retry-with-backoff, git helpers, confirm/ask, timers, JSON emit, OS detection, arg-parsing helpers). Companion `scripts/lib/steroid.sh` (953 lines, parallel execution/caching/dashboards) and `scripts/lib/test-framework.sh` (694 lines, BATS-inspired). **Only 16 files** actually source it.
2. **`scripts/services/lib/common.sh`** (571 lines) — independently written, `info/success/warn/error/die` naming convention, `find_repo_root` walks up for `mix.exs` instead of using git, adds `.env.service.local` layered config loading, secret redaction, dry-run helpers. Scoped to `scripts/services/*` consumers only.

No persisted machine-readable script registry exists anywhere (`scripts/scripts.sh` has an in-code `CATEGORIES` heuristic categorizer, not a metadata file). No general dependency-`doctor` command exists (`wt doctor` exists but is scoped narrowly to worktree-OS health, not scripts/environment in general). **Three independent CLI-dispatcher families** exist with no cross-routing: `scripts/scripts.sh` (generic discovery/runner), six near-identical "Unified X Control Center" scripts (`deploy.sh`, `quality.sh`, `osint.sh`, `verify.sh`, `enforce.sh`, `setup.sh`), and `scripts/wt/wt` (cleanest of the three, worktree-OS only).

Bootstrap-header analysis: ≥6 distinct shebang×strict-mode×root-resolution "flavor" combinations, with 24+ textually distinct `PROJECT_ROOT=` resolution lines across the tree.

---

## 9. Target architecture (proposed, not yet implemented)

Given the evidence above, a from-scratch rewrite (`scripts/bin/`, `scripts/commands/`, full metadata-per-script contract from mission Section 7/9) is **not justified** for the majority of this tree — the mission's own Section 2.2 ("No blind mass rewrite") and Section 2.3 ("No fake DRY") explicitly forbid this. The evidence instead points to a **retrofit-in-place** strategy:

1. **Keep `scripts/lib/common.sh` as the single canonical shared library.** Deprecate `scripts/services/lib/common.sh` by having it delegate to `scripts/lib/common.sh` for the overlapping ~80% (logging, color, confirm), keeping only its genuinely service-specific additions (`find_repo_root` via `mix.exs` walk, `.env.service.local` loading, PostgreSQL dependency checks) as a thin extension layer that sources the canonical lib first.
2. **Fix the executable-bit bug**: strip `+x` from the 5 library files that are sourced, not run; add `+x` to the 2 real entry points missing it. This is a 7-file, zero-behavior-change fix — good first commit.
3. **Build `scripts/registry.yml`** as the single canonical metadata source (per mission Section 5/9), seeded initially only for the ~115 scripts with a discovered caller (the "stable public" surface) plus the 6 dispatcher/hub scripts — not all 767 at once. Everything else defaults to `lifecycle: unclassified` until triaged, which itself becomes a tracked, ratcheted debt count (mirroring the platform's existing ZERO bare-rescue baseline pattern in CLAUDE.md) rather than a blocking gate from day one.
4. **Consolidate the 3 dispatcher families** behind the existing `scripts/scripts.sh` discovery pattern rather than inventing a 4th (`scripts/prismatic`) — extend `scripts/scripts.sh` to also read `registry.yml` once it exists, and have the 6 "Control Center" scripts delegate their subcommand routing through it instead of each hand-rolling a `case` statement.
5. **Do not touch `justfile`/`.gitlab-ci.yml` in this worktree** until the other active session's claim on those paths releases — Phase D (CI/hook integration) is blocked on that, not on any technical dependency.
6. **Archive, do not merge**, the `operation-apex-*`/`operation-sovereign-*` (10 files) and VET/HOPAX incident cluster (12 files) — these are one-time debris with no reusable logic, and the mission's own Section 31 explicitly says "git already exists... every dead shell script need not become a museum exhibit."
7. **Retire the 30 `.exs` scripts with an existing `mix` task equivalent** by pointing their functionality at the real task and removing the script (with a one-line deprecation note in the migration log), rather than absorbing their logic — the real tasks already do the job.
8. **Fix the 4 concrete "defaults-to-production" scripts first**, ahead of any architectural work — this is the one finding in this report that represents live risk (accidental production writes) rather than technical debt, and is a small, isolated, high-value fix (add explicit `--env=production` requirement, remove the implicit default).

---

## 10. Staged migration plan (mission Section 27, adapted to actual findings)

| Phase | Scope | Blocking dependency |
|---|---|---|
| **A — Discovery** (this document) | Done | — |
| **B — Foundation** | Fix executable bits (7 files); fix the 4 production-default-risk scripts; fix the 1 path-mismatch bug (`lint_gitlab_ci.sh`); build `scripts/registry.yml` schema + seed for the ~115-file stable surface | None — all within `scripts/`, no CI/hook edits |
| **C — High-value retrofit** | Migrate the ~109 files with inline logging/color to source `scripts/lib/common.sh`; consolidate `scripts/services/lib/common.sh` to delegate to it | Depends on B (registry exists to track migration progress) |
| **D — CI/hooks integration** | Wire `registry.yml` validation into `.gitlab-ci/shellcheck.yml` (currently advisory-only); fix the dangling `scripts/hooks/aiad-commit-gate.sh` reference or formally mark it not-yet-built in the registry | **Blocked**: `justfile`/`.gitlab-ci.yml` claimed by another active worktree session |
| **E — Deployment/rollback consolidation** | Resolve the emergency-rollback (3→1), zero-downtime-deploy (5→2), and quality-runner (22→1-2) clusters | Depends on C; highest-risk phase, requires dry-run + test coverage first |
| **F–J** | Domain tools, generator/remediation triage (retire the 30 mix-task-redundant `.exs` scripts, archive the 22-file incident/theater debris), full documentation generation, final enforcement gate activation | Depends on E |

**Explicit waiver carried forward**: this Phase A pass did not read all 767 files line-by-line (impractical at this scale); findings are grep+spot-check based with manual verification of every concrete claim (module existence checks via `grep -rl defmodule`, file-existence checks via `ls`, git-history checks via `git log`). Phase B/C work should re-verify specific files before editing them, not trust this report as exhaustive ground truth.

---

## 11. What was explicitly NOT done in this phase

Per the mission's own Section 2.2 and the fact that `justfile`/`.gitlab-ci.yml` are owned by another active session right now:

- No files under `scripts/` were moved, renamed, merged, or deleted.
- No CI pipeline definitions or git hooks were modified.
- No Mix tasks were added or changed.
- No `scripts/registry.yml` was created yet (schema is proposed above; seeding is Phase B work).
- No duplicate cluster was resolved (canonical candidates above are proposals for review, not decisions acted on).
