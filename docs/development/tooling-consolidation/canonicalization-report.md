# EPIC 0 — Canonicalization Report and Kill Matrix

Evidence base for the tooling-consolidation program. Produced 2026-08-19 by four
parallel read-only audits against `84dca42393`. Nothing was modified.

Companion files:
- `canonicalization-matrix.json` — machine-readable ledger
- `baseline-measurements.md` — performance baseline
- `audit-validation-ci.md`, `audit-env-worktree-cache.md`, `audit-hooks-justfile.md`, `audit-mix-tasks-ai-tooling.md`

## Executive summary

The platform does not have one tooling system with some duplication. It has several
parallel systems that each believe they are authoritative, and a documentation layer
describing a fifth system that does not exist.

Four findings dominate everything else. Each was verified independently:

**1. A quarter of all mix tasks can never run.** `mix.exs:9` sets `apps_path: "apps"`,
so Mix ignores `elixirc_paths` in the umbrella root. All 175 files under
`lib/mix/tasks/` are dead — the comment at `mix.exs:228` describes behaviour that does
not occur. Anyone editing one of those files changes nothing.

**2. 79% of git hooks never execute.** `core.hooksPath=.githooks` makes basename the
sole selector, so only four files can ever fire. 92 of 117 are unreachable, carrying
roughly 14,800 lines of shell — all with the executable bit set, so they look live.

**3. The push gate pays for the same work five times.** `quality-full.sh` runs format
and compile, then calls `mix check.precommit`, whose first two steps are format and
`compile --warnings-as-errors --force`. The `--force` discards the build it just made
and recompiles ~2,030 files. Per commit→push cycle on an unchanged tree: format 4×,
compile 5×, doctrines 3×.

**4. No cache key includes the toolchain, and three toolchains are declared.**
Elixir 1.19/1.17/1.16 and OTP 28/26.2.5.2/26.2 across CI, release and local-CI. Every
cache keys on `mix.lock` alone. This blocks artifact reuse outright.

### What makes this tractable

The repository already contains the right answers and failed to propagate them:

- the correct changed-scope computation is `git merge-tree --write-tree`
  (`quality-merge-result.sh:222`), with both `A..B` and `A...B` explicitly rejected in
  a comment citing measured incidents
- the correct validation model is the four `mix check.*` aliases (`mix.exs:518-611`)
- the correct doctrine model is `check/doctrines.ex` with 24 pillar modules — one
  source, consistently called

Convergence means propagating these, not inventing a new layer.

## Semantic groups

| Group | Impls | Entrypoints | Risk | Note |
|---|---:|---:|---|---|
| Build caching | 14 | 6 | **critical** | no toolchain in any key |
| Validation graph | 6 | 14 | **critical** | `precommit` means 4 different things |
| Changed-file scope | 9 | 9 | high | 6 different bases |
| Environment resolution | 6 | 3 | high | ~209 sites, 2 hardcode an absolute path |
| Build orchestration | 5 | 5 | high | 4 build dirs not gitignored |
| Hook dispatch | 2 | 4 | high | 3 vs 17 hooks, overlap 2 |
| Local CI | 3 | 3 | high | none runs GitLab's real path |
| Remote CI | 161 | 161 | high | 124 embed logic inline |
| Worktree lifecycle | 2 | 17 | medium | second lifecycle is unregistered |
| Developer UX (just) | 358 | 358 | medium | 93 unreferenced, 62 hold shell |

## Kill matrix

### DELETE — dead, with evidence of absence

| Target | Size | Evidence |
|---|---:|---|
| `lib/mix/tasks/**` | 175 files | no beam in `_build`; umbrella ignores `elixirc_paths` |
| `.githooks/legacy/**` | 45 files, ~8,400 LOC | no reference from any dispatcher, script, recipe or CI |
| `.githooks/` orphans | 47 files, ~6,400 LOC | never invoked by git, `hook-executor.sh`, or CI |
| `.git/hooks/*` symlinks | ~25 | fully overridden by `core.hooksPath` |
| Unincluded CI files | 13 files, ~60 jobs | absent from the only `include:` block |
| Unreferenced just recipes | 93 | zero `just X` references repo-wide |
| `scripts/ci/test_hopax_ci.sh`, `validate-ci-yaml.sh` | 242 LOC | zero references including docs |

**Deletion gate for every row:** re-run the reference-corpus grep immediately before
removing. Six epics of drift will have moved things.

### MERGE — real behaviour to preserve, duplicate to eliminate

| Source | Target | Preserve | Eliminate |
|---|---|---|---|
| `quality-full.sh` step 4 | itself | the 10-step sequence | the self-re-run of steps 1/2/3/6 |
| `local-gitlab-quality.sh:72-90` | `quality-full.sh` | per-step reporting | 9 hand-copied command strings |
| `quality-unified.sh` | canonical validation | dialyzer, hex.audit | its separate profile definitions |
| 7 quality-gate tasks | `gates_fast.ex` | anything unique | ~4,800 duplicate lines |
| 12 generic-validation hooks | `mix check.doctrines` | nothing — the Elixir already exists | ~2,200 lines of weaker shell |
| 62 substantive just recipes | `scripts/` | the logic | shell inside a dispatch table |
| `check.ci` ∩ `check.precommit` | one alias composing the other | both profiles | 9 verbatim duplicated steps |

### WRAP_TEMPORARILY

`just` recipes and `scripts/ci/quality-*.sh` keep their public names during migration
but must stop owning implementation. Each needs a deletion epic assigned.

### ARCHIVE

Six doc-only CI scripts (2,454 LOC) referenced solely from session notes.

### INVESTIGATE — cannot be closed on evidence alone

| Item | Question |
|---|---|
| `commit-msg.d/` | GITL policy asserts STRICT enforcement; the hook is never dispatched. Wire it, or retract the policy. |
| `PRISMATIC_TEST_DB_SUFFIX` | Exported, zero readers. Implement isolation, or correct the docs that promise it. |
| `promo-broken-images.count` (161), `nmnd-blocking.count` (3467) | Baseline files with no validator wired. |
| `osint_czech_legal` bilingual output | Emits Czech at runtime by design. Product decision, not cleanup. |

## Documentation drift

| Document | Status | Detail |
|---|---|---|
| `.githooks/pre-commit.d/README.md` | **contradictory** | describes a `mix`-unavailable fallback that does not exist; tabulates 18 "BLOCKING" scripts git never runs |
| `CLAUDE.md:164,167` | **stale** | cites `56-fast-flow-budget`; no such file |
| `CLAUDE.md` ×4, `AGENTS.md` ×2 | **stale** | cite `75-session-context-timestamp-enforcement.sh`; real file has no `.sh` and is dead |
| `docs/quality/ratchets.md:33-39` | **stale** | ~2,000 violations out of date; real remediation happened, runbook did not follow |
| `justfile:175` | **false** | claims `pre-push → mix check.ci`; pre-push never calls it |
| `scripts/ci/quality-fast.sh:3` | **false** | claims it is invoked by the pre-commit hook; no hook references it |
| `scripts/ci/quality-full.sh:2,146` | **false** | claims to mirror CI and that failures will fail remote CI; neither direction holds |
| `.claude/skills/{deployment,emergency}-operations.md` | **fabricated** | 55/55 and 53/53 commands do not exist |
| `.claude/skills/doctrine-mission/SKILL.md:245` | **current** | states plainly that no CLI exists and none is planned — the correct pattern |

## Target capabilities

Boundaries the evidence supports. Not an implementation plan.

| Capability | Owns | Must not own | Absorbs |
|---|---|---|---|
| **Env** | repo root, worktree identity, build paths, toolchain identity | validation, caching | 6 root mechanisms, 5 build-path mechanisms |
| **Scope** | changed files, affected apps, merge-result set | execution | 9 changed-file mechanisms |
| **Fingerprint** | typed keys over toolchain, deps, config, source | storage | nothing — does not exist yet |
| **Cache** | content-addressed store, integrity, locking, GC | deciding what to build | 14 cache implementations |
| **Validation** | the DAG, profiles, node results | env, caching, transport | 6 profile implementations, 14 names |
| **Runner** | execution contexts (dev, hook, local CI, GitLab) | defining validation | 3 local emulators |

Critical invariant, stated because the current design conflates the two:

> A private **writable** build directory does not require a private **cold** build.

Isolation is the safety property worth keeping. 85 GB across 41 worktrees, each with an
identical 760 MB dependency tree, is the accidental cost attached to it.

## Readiness for Epic 1

Ready. The validation surface is fully mapped, the canonical target (`mix check.*`) is
identified, and the duplication is quantified.

Two things Epic 1 must not do:
- do not fix the 17-vs-20 pillar-count discrepancy while consolidating profiles; they
  are separate defects and conflating them corrupts the description of CI
- do not delete `quality-full.sh` before `quality-unified.sh` delegates to it, since
  neither is currently a superset of the other

One prerequisite that is not Epic 1's job but blocks Epic 3: **no cache key includes
the toolchain**. That must be fixed in Epic 2 before any artifact is reused.
