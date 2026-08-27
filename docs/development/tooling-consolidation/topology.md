# Tooling Topology — Dispatch Paths and Duplicate Execution


## 1. The commit → push cycle (the hot path)

```mermaid
flowchart TD
    subgraph COMMIT["git commit (pre-commit, .githooks/pre-commit)"]
        L1["Layer 1: grep ZERO/SEAL<br/>(inline shell, ~1s)"] --> L2
        L2["Layer 2: mix check.precommit<br/>(mix.exs:530)"] --> L3
        L3["Layer 3: OSINT tests (conditional)<br/>MIX_ENV=test mix test 5 files"] --> L3a
        L3a["Layer 3a: AI review gate<br/>03-ai-review-gate → aiad-commit-gate.sh<br/>(~22 min budget)"] --> L4
        L4["Layer 4-6: CZE advisory,<br/>BURL, CDUP hooks"]
    end

    subgraph PRECOMMIT_ALIAS["mix check.precommit (mix.exs:530-554)"]
        P1["format --check-formatted"] --> P2
        P2["compile --warnings-as-errors --force<br/>(FULL recompile ≈254 s)"] --> P3
        P3["check.doctrines --changed<br/>(8 pillars, staged files)"] --> P4
        P4["promo link/anchor checks +<br/>6 validate-*.sh ratchets"] --> P5
        P5["dd.cases.validate + truth.validate"]
    end

    subgraph PUSH["git push (.githooks/pre-push — 852-line Trinity hook)"]
        T1["gitlab sync, zola locks,<br/>bypass audit (policy+business mixed)"] --> T2
        T2["pre-push-aiad-gate-marker<br/>(marker ledger verification)"] --> T3
        T3["quality-merge-result.sh"]
    end

    subgraph MERGE_RESULT["quality-merge-result.sh (scripts/ci/)"]
        M1["fresh temp worktree from origin/main<br/>(git worktree add, 50 980 files)"] --> M2
        M2["identity assertion HEAD==BASE_SHA<br/>(#1929 guard — PRESERVE)"] --> M3
        M3["git merge --no-commit"] --> M4
        M4["mix deps.get (again)"] --> M5
        M5["quality-full.sh (again, on merged tree)"]
    end

    subgraph QF["quality-full.sh (scripts/ci/)"]
        Q1["format (1×)"] --> Q2
        Q2["compile --warnings-as-errors"] --> Q3
        Q3["mix check.doctrines (ALL pillars)"] --> Q4
        Q4["mix check.precommit<br/>(⟲ re-runs format+FORCED compile+doctrines+truth)"] --> Q5
        Q5["credo --strict"] --> Q6
        Q6["mix truth.validate (again)"] --> Q7
        Q7["quality.gates + sobelow + deps.audit + mix test"]
    end

    L2 -.expands to.-> PRECOMMIT_ALIAS
    T3 -.expands to.-> MERGE_RESULT
    M5 -.expands to.-> QF
```

**Measured consequence**: one commit+push of a 1-file change executes `mix format` up to 4×,
full forced compile at least 2× (commit + merge-result), doctrines 3× (commit `--changed`,
quality-full all-pillar, quality-full's inner check.precommit `--changed`), truth.validate 3×.
Steady-state incremental compile of the same change costs 3 s (see
`baseline-performance.md`).

## 2. Five parallel definitions of "validation profile"

| Surface | Profile names | Implementation | Evidence |
|---|---|---|---|
| Mix aliases (root `mix.exs`) | `check.fast`, `check.precommit`, `check.ci`, `check.strict` (+ deprecated `precommit`, `pre.commit`, `quality`, `ci`) | alias lists | mix.exs:518-626 |
| Quality scripts | fast, full, merge-result | bash step sequences | scripts/ci/quality-{fast,full,merge-result}.sh |
| WOS | `wt test fast\|standard\|strict\|full\|ui` | own bash `_step` sequence (format+compile+test --stale+credo) | scripts/wt/operations.sh:584-651 |
| Local GitLab emulation | `quick`, `quality`, `test`, `full` | own bash sequences + own MIX_BUILD_PATH/MIX_DEPS_PATH + own mix.lock-hash cache | scripts/ci/local-gitlab-ci.sh:53-101 |
| GitLab CI | job `script:` sequences across `.gitlab-ci/*.yml` | YAML-embedded command lists | .gitlab-ci/quality.yml, test.yml, … |

None of these five call each other consistently: `wt test` does NOT call `quality-fast.sh`;
`local-gitlab-ci.sh quick` does NOT call `check.fast`; each re-declares the same mix commands
with different flags (e.g. compile with/without `--force`, credo `--strict` vs
`--mute-exit-status`, test full vs `--stale` vs tag-excluded).

## 3. Environment resolution — parallel resolvers

```mermaid
flowchart LR
    A["scripts/worktree-env.sh + scripts/wt/lib.sh<br/>MIX_BUILD_PATH=tmp/worktrees/id/_build<br/>ports 4100-4899, test DB suffix"]
    B["scripts/ci/local-ci-env.sh<br/>CI_* simulation, MIX_ENV=test,<br/>hardcoded ELIXIR_VERSION=1.16 (STALE — actual 1.19)"]
    C["scripts/ci/local-gitlab-ci.sh<br/>MIX_BUILD_PATH=.local-ci/cache/_build fallback"]
    D["GitLab YAML variables blocks<br/>per-file MIX_ENV/cache keys"]
    E["mix.exs preferred_cli_env<br/>precommit: :test (mix.exs:61)"]
    A -.no shared authority.- B
    B -.no shared authority.- C
    C -.no shared authority.- D
    D -.no shared authority.- E
```

Note the contradiction: `mix.exs:61` maps the `precommit` alias to `MIX_ENV=test`, while the
pre-commit hook runs `mix check.precommit` (dev env) — the same semantic gate compiles into
two different build trees depending on which spelling invokes it.

## 4. Scope detection — parallel changed-file mechanisms

- `.githooks/pre-commit:44` — `git diff --cached --name-only` (staged)
- `scripts/ci/quality-fast.sh:59` — staged, falling back to `git diff --name-only HEAD`
- `mix check.doctrines --changed` — `Helpers.staged_files()` (Elixir, staged only;
  apps/prismatic/lib/mix/tasks/check/doctrines.ex:144-150)
- `wt test standard` — `mix test --stale` (Mix manifest staleness, a different notion of
  "changed")
- GitLab YAML — at least 6 distinct variants across `.gitlab-ci/*.yml`
  (`origin/$TARGET...HEAD`, `$TARGET_SHA..HEAD`, `HEAD~10` fallback in tamper-guard.yml:71, …)
- `scripts/ci/migration-safety-check.sh:111` — `${CI_MERGE_REQUEST_DIFF_BASE_SHA:-HEAD~1}`

Full grep evidence: matrix records + `duplication-answers.md`.

## 5. Where business logic lives that should not

- **`.githooks/pre-push`** (852 lines): GitLab issue sync, Zola deploy-lock process
  inspection, audit appending, plus gate dispatch — policy and business logic interleaved.
- **`.gitlab-ci/*.yml`**: multi-line `script:` blocks computing changed files, running
  bespoke mix/step sequences (see matrix, `kind: ci_job` records with
  `semantic_group: remote-ci` and `overlaps_with` links).
- **`scripts/ci/local-gitlab-ci.sh`**: private cache keying (mix.lock SHA only — an
  under-specified fingerprint), private env fallbacks, private profile definitions.

## 6. Cycles and near-cycles

- `quality-full.sh` → `mix check.precommit` → (as substring of its purpose)
  the same format/compile/doctrine steps quality-full already ran — a semantic cycle causing
  double execution rather than an infinite loop.
- `.githooks/pre-commit` → `mix check.precommit` → `truth.validate` regenerates
  quality-dna JSON → can dirty the tree that the NEXT gate run then format-checks
  (documented in mix.exs:527-529 comment) — a self-invalidating gate ordering constraint.
