# Canonical Validation Graph

> **Single source of truth for validation.** This document describes the canonical
> validation graph (EPIC 1 of the consolidation program). The meaning of the FAST /
> STANDARD / MERGE / FULL profiles is defined exclusively in
> `apps/prismatic_dev/lib/prismatic_dev/validation/profiles.ex` — no script, hook,
> justfile recipe or CI YAML may redefine it. Other documents link here; they do not copy.

**Implementation**: `apps/prismatic_dev` (`Prismatic.Dev.Validation.*`) ·
**CLI**: `mix dev.validate <profile>` · **Evidence base**:
[canonicalization-report.md](./canonicalization-report.md)

## Graph model

Validation is a DAG of nodes (`Prismatic.Dev.Validation.Node`). Each node
carries: `id` · `description` · `requires` (prerequisites) · `profile`
(minimal profile including it — profiles are cumulative) · `applicability`
(scope predicate) · `command` (`{:mix, args}` / `{:shell, argv}` /
`{:fun, m, f}`) · `class` (`:blocking` / `:advisory`) · `supersedes`
(cumulative-profile dedup) · `fingerprint_inputs` + `impl_version` (explicit
result identity, ready for the content-addressed cache of EPIC 3) ·
`absorbed_from` (provenance to the legacy surface it replaced) · `timeout_ms`.

Planning (`Graph.plan/3`) is pure and deterministic: same profile + scope +
options ⇒ same plan. Skipped nodes remain visible in the plan with reasons —
evidence explains what did NOT run and why.

## Profiles

`FAST ⊂ STANDARD ⊂ MERGE ⊂ FULL` (cumulative, `supersedes` deduplicates
incremental/strict pairs):

| Profile | Adds | Typical use |
|---|---|---|
| **FAST** | format check · incremental compile `--warnings-as-errors` · 8-pillar `check.doctrines --changed` | inner dev loop |
| **STANDARD** | ratchet validators (ZERO bare-rescue, TACH missing-tests, set-e-arithmetic, FLLM-FOUC, promo-refs) · advisory ratchets (decision-pipeline, i18n) · content-scoped promo/dd gates · OSINT-scoped pipeline tests · advisory credo · affected tests (`--stale`, CI tag exclusions) · truth.validate (last) | pre-commit context |
| **MERGE** | lock-scoped `deps.unlock --check-unused` · **merge-result validation** (isolated worktree, #1929 identity assertion preserved verbatim) | pre-push context |
| **FULL** | forced compile (supersedes incremental) · 17-pillar doctrines (supersedes `--changed`) · strict truth · stats/consistency/health gates · `credo --strict` · sobelow · hex.audit · full test suite | CI-equivalent, release preparation |

**RELEASE** is deferred: deployment validation is owned by the three-phase
deploy doctrine (`.aiad/policies/production-validation-doctrine.policy.md`);
unification happens in a later epic (repository-backed reason recorded in the
canonicalization matrix).

**PRECOMMIT / PREPUSH are execution contexts, not profiles**: hooks bind a
context to a profile (`--context precommit` etc.). Policy-only concerns
(bypass protection, commit-message rules, worktree ownership, AI review)
remain in hooks.

## Affected scope

`Prismatic.Dev.Validation.Scope` — one algorithm for every caller:

    changed files (staged | --base SHA, --diff-filter=ACMR, NUL-safe)
      → owning apps (apps/<name>/ prefix)
      → affected apps (reverse closure over in_umbrella dep graph,
                       parsed from AST — immune to the two documented
                       regex hazards: commented deps, runtime: forms)
      → root invalidation (mix.exs, mix.lock, config/**, .tool-versions ⇒ ALL)

Conservative by construction: un-narrowable scope expands. Every selection
records WHY (`--explain`).

## Local execution

```bash
mix dev.validate fast                 # inner loop
mix dev.validate standard --explain   # with WHY output
mix dev.validate merge                # pre-push equivalent
mix dev.validate full --format json   # CI-equivalent, machine-readable
mix dev.validate fast --plan          # deterministic dry-run plan
mix dev.validate standard --with credo_strict   # legacy `wt test strict` mapping
mix dev.validate full --base origin/main --skip-tests
```

Robust bootstrap path when the umbrella does not compile:
`cd apps/prismatic_dev && mix dev.validate --plan fast` (the app is
pure-stdlib and builds alone).

## Hooks and wrappers

| Legacy surface | Now | Status |
|---|---|---|
| `scripts/ci/quality-fast.sh` | wrapper → `mix dev.validate fast` | WRAP_TEMPORARILY (EPIC 6 deletes) |
| `scripts/ci/quality-full.sh` | wrapper → `mix dev.validate full` (SKIP_TESTS honored) | WRAP_TEMPORARILY |
| `scripts/ci/quality-merge-result.sh` | KEPT as the `merge_result` node implementation (its mutation suites stay valid); exports the re-entrancy guard; gate-ledger noise excluded from its dirty check | MERGE (absorption completes with suite retarget in a later epic) |
| `wt test fast/standard/strict/full` | delegates (`strict` = `standard --with credo_strict`) | delegating |
| `mix check.precommit` / `check.ci` aliases | unchanged in this epic (root `mix.exs` is outside this program's claimed paths; hook migration is EPIC 4/6 coordination) | pending |
| `.githooks/*`, `justfile` recipes | unchanged — claimed by a peer worktree at audit time | pending coordination |

Regression suite: `test/scripts/test_quality_wrappers_delegate.sh`
(mutation-guarded; proves wrappers delegate, the re-entrancy guard is
load-bearing, and ledger-only dirt no longer blocks the push gate while real
dirt still does). Just-recipe wiring is pending the `justfile` claim
(tracked in the matrix).

## Failure semantics

Blocking node failure ⇒ run fails (exit 1); transitive dependents are skipped
with `dependency failed`; independent nodes still run (maximal information per
invocation). `--fail-fast` halts at the first blocking failure. Advisory
failures are recorded in evidence, never change exit status. Timeouts
terminate the OS process group (TERM → KILL) and fail like blocking failures.

## Machine-readable evidence

Every run writes `prismatic.dev.validation-evidence/1` JSON (native `JSON`
module, no deps) into `$PRISMATIC_LOG_DIR/dev-validate/` or
`<repo>/tmp/dev-validate/` — never into tracked history. The record contains
the full plan (selected + skipped with reasons), per-node status/duration/
exit code/output tail, node identity (`id`, `impl_version`,
`fingerprint_inputs`), scope summary with WHY, totals, wall time and exit
status. `--format json` emits the same record on stdout.

## Deliberate semantic changes vs legacy (the non-silent list)

| # | Change | Justification |
|---|---|---|
| D1 | forced full recompile moved from every commit to FULL | measured 231 s/commit floor vs 3 s incremental; FULL retains the forced node — nothing lost, relocated |
| D2 | promo/dd gates content-scoped | link graphs cannot change without content changes; root invalidation still expands conservatively |
| D3 | pre-commit Layer-1 grep dropped as separate node | strict subset of the zero/seal pillars already in `doctrines_changed` (drifted duplicate) |
| D4 | `SKIP_FORMAT_CHECK=1` ignored by the fast wrapper | strictly stronger; format is the cheapest gate |
| D5 | mix.lock now arms `deps_unused` at MERGE | closes the audited gap: DEPS pillar was never triggered by lockfile changes |

Full old-vs-new tables: [parity-old-baseline.md](./parity-old-baseline.md) +
`parity_scenarios_test.exs` (the NEW side, enforced by tests).
