# EPIC 0 — Audit: Git Hooks and Justfile

Read-only audit, 2026-08-19. Headline findings re-verified by the coordinator.

## Headline: 92 of 117 hook files (79%) never run — VERIFIED

`git config core.hooksPath` = `.githooks`, which makes **basename the sole selector**.
Git executes only files named exactly after a git event. Exactly four qualify:

`pre-commit` (163 LOC) · `pre-push` (852) · `commit-msg` (375) · `post-commit` (73)

Everything else is inert unless a dispatcher calls it by name.

| Bucket | Count |
|---|---:|
| `legacy/` — entire directory | 45 |
| `pre-commit.d/` orphans | 21 |
| top-level `pre-commit-*` orphans | 10 |
| top-level `pre-push-*` orphans | 6 |
| `post-*` orphans | 4 |
| `commit-msg.d/` | 2 |
| loose `.sh` + READMEs | 4 |
| **Never invoked by any path** | **92** |

All 92 carry the executable bit. They look live and they grep as live.
Estimated dead shell in `.githooks/`: **~14,800 LOC**.

Also dead: ~25 symlinks in `.git/hooks/`, fully overridden by `core.hooksPath`.

## Two dispatchers that have diverged

| Path | Invokes | Overlap |
|---|---:|---|
| `.githooks/pre-commit` (hardcoded list, lines 141/150/158) | **3** | — |
| `scripts/hook-executor.sh` (5 phases, wired to `just hook-execute`) | **17** | **2** |

Neither is a superset. Which enforcement you get depends on whether you typed
`git commit` or `just hook-execute`. The executor **omits `03-ai-review-gate`** — the
primary AI-review enforcement — and adds fourteen the git path never runs.

Three defects in `hook-executor.sh`: `HOOK_PIDS` is never declared (`:85`), parallel
`HOOK_STATUS` assignments are lost to subshells (`:80`), and `:149` uses the literal
`.git/MERGE_HEAD` path that `.githooks/pre-commit:30-37` documents as broken in
worktrees and already fixed via `git rev-parse --git-path`.

## `commit-msg.d/` is never dispatched — and a policy claims it is — VERIFIED

`.githooks/commit-msg` contains **zero** references to `commit-msg.d`. Both scripts
there are orphaned:

- `10-gitl-issue-linkage` (102 LOC, self-described v3.0.0 "STRICT")
- `20-worktree-tag-suggest` (61 LOC)

Meanwhile `.aiad/policies/gitl-traceability-doctrine.policy.md:43` asserts GITL `#NNN`
linkage **is** enforced by that hook. It is not enforced at all. Independently
corroborated at `docs/architecture/epistemic-singularity-subsystem-inventory.md:64`.

The current state — policy asserts, code silent — is worse than either fixing or
retracting it.

## Documentation describing files that do not exist

- `.githooks/pre-commit.d/56-fast-flow-budget` — cited `CLAUDE.md:164,167` as FAST's enforcement. **No such file.**
- `.githooks/pre-commit.d/75-session-context-timestamp-enforcement.sh` — cited in `CLAUDE.md` ×4 and `AGENTS.md` ×2. The real file has no `.sh` suffix, and is dead regardless.
- `.githooks/pre-commit.d/README.md:39` claims the `.d/` scripts run "as a fallback when `mix` is unavailable". **No such fallback exists** — `pre-commit:122-124` only echoes "Layer 2 skipped". The README then tabulates 18 scripts as "BLOCKING" that git never invokes.

## Three Trinity templates with unreachable branches

`commit-msg` and `pre-push` are copies of one template dispatching on
`case "$HOOK_NAME"` with four branches each. Since basename is fixed, exactly one
branch per file is reachable — roughly **700 lines of unreachable code**.

`commit-msg`'s dead `pre-commit` branch (`:112-136`) would run
`mix compile --warnings-as-errors`, `mix credo --strict` and `mix quality.gates.check`
— a phantom third enforcement policy that reads as authoritative and has never run.
(`mix quality.gates.check` does not exist either.)

## Policy vs generic validation

Of the live hooks, **11 are genuinely event-bound** and belong in `.githooks/`:
AI-review gates, push-ref marker ledger, `--no-verify` detection, bypass counting,
worktree ownership and claims, commit-message format.

**12 are generic validation** that duplicates shipped Elixir:
`Mix.Tasks.Check.Doctrines.{Zero,Seal,Rdme,Perf,Deps,Tach,Docs,Otel,Nmnd,Nmsc,Know,Fllm,Mloc,Orch}`
already exist. `22-zero-enforcement` (168 LOC), `26-seal-enforcement` (266),
`38-rdme-enforcement` (371) and `49-mloc` (112) are a second, weaker implementation.

`pre-commit:55-79` inlines a ZERO/SEAL grep that line 92 then re-runs properly via
`check.doctrines --pillar zero,seal,…` thirteen lines later.

## Justfile: 358 recipes, 26% unreferenced

| Class | n | % |
|---|---:|---:|
| thin alias (≤2 lines) | 108 | 30% |
| small (3–5 lines) | 128 | 36% |
| medium (6–15) | 50 | 14% |
| **substantive inline logic (>15)** | **62** | **17%** |
| deps-only / empty | 10 | 3% |
| **zero references repo-wide** | **93** | **26%** |

The 62 substantive recipes hold roughly **1,600 lines of shell** that belongs in
`scripts/`. Largest: `help` (87), `health` (83), `dx-fix` (66), `find` (54).

### Split-brain naming

`ci-local <job>` (`:4430`) wraps `gitlab-ci-local`, while `ci-local-fast` / `-full` /
`-merge-result` (`:4661-4679`) wrap `scripts/ci/quality-*.sh`. Same prefix, two
unrelated subsystems, two different `[group()]` attributes.

### Seven broken recipes

All call nonexistent tasks, and all are in the 93 unreferenced set — broken *and*
dead, which is why nobody noticed:

`report-nclb` → `mix nclb.stats` · `validate-nclb-evidence` → `mix nclb.discover`,
`mix nclb.pipeline` · `refresh-nclb` · `fix-nclb` → `mix nclb.update-docs` ·
`livebook-install` → `mix livebook.install` · `livebook-template` → `mix livebook.new`

## Ratchets: the real ones are not in hooks

| Measures | Baseline file | Current | Blocking |
|---|---|---:|---|
| Promo broken refs (NLLB) | `promo-broken-refs.count` | 1 | yes |
| Alpine FOUC (FLLM) | `fllm-fouc.count` | 0 | yes |
| Bare rescue (ZERO) | `zero-bare-rescue.count` | 3929 | yes |
| Missing tests (TACH) | `tach-missing-tests.count` | 2396 | yes |
| `set -e` arithmetic | `set-e-arithmetic.count` | 455 | yes |
| Decision pipeline | `decision-pipeline-audit-violations.count` | 4686 | **advisory** (`\|\| true`) |
| i18n audit | `i18n-audit-violations.count` | 86 | **advisory** |
| Broken images | `promo-broken-images.count` | 161 | **unwired — no caller** |
| NMND blocking | `nmnd-blocking.count` | 3467 | **no validator found** |

`docs/quality/ratchets.md:33-39` is stale by roughly 2,000 violations: it lists
fllm-fouc 33, zero-bare-rescue 5400, tach-missing-tests 2579 against actual values of
0, 3929, 2396. Real remediation happened; the runbook was never updated.

A second, orphaned ratchet system exists at `ratchet/baseline.json` (797 compile
warnings, created 2025-10-09) with `tools/ratchet/*.exs`, reachable only through
`just validate-ratchet-baselines`, which has zero callers.

## Corrections to earlier recon

- pre-commit calls **3** hooks, not 4 — `44-cze-language-check` was removed in `0c32c28475`, and its invocation went with it. No dangling reference remains.
- Recipe count is **358 + 6 aliases**, not 349.
- `wt-test` does not exist; the real recipe is `wt-test-suite` (`:4571`).
