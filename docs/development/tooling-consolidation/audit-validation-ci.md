# EPIC 0 — Audit: Validation and CI Surface

Read-only audit, 2026-08-19. Every claim carries file:line. The headline finding was
re-verified independently by the coordinator and is marked VERIFIED.

## Headline: the gate pays for the same work five times

### `quality-full.sh` re-runs its own first steps — VERIFIED

`scripts/ci/quality-full.sh` executes:

| Step | Line | Command |
|---|---|---|
| 1 | `:40` | `mix format --check-formatted` |
| 2 | `:48` | `mix compile --warnings-as-errors` |
| 3 | `:56` | `mix check.doctrines` (all pillars) |
| **4** | **`:64`** | **`mix check.precommit`** |
| 6 | `:80` | `mix truth.validate` |

And `mix check.precommit` (`mix.exs:530-553`) begins with:

```
"format --check-formatted",
"compile --warnings-as-errors --force",
"check.doctrines --changed --pillar zero,seal,perf,hygiene,nmnd,tach,deps,rdme",
...
"truth.validate"
```

Step 4 therefore re-executes steps 1, 2, 3 and 6 of the same script. The `--force`
flag is the expensive part: it discards the build produced at line 48 and recompiles
roughly 2,030 files from scratch. `scripts/ci/quality-merge-result.sh:59` documents
this cost, and `:105` records the resulting gate duration as 25–40 minutes.

Because `.githooks/pre-push:230` runs this script on every push, the cost is paid
every time.

### Per commit→push cycle, on a tree that does not change between the two

| Command | Times run | Notes |
|---|---:|---|
| `mix format --check-formatted` | **4×** | |
| `mix compile --warnings-as-errors` | **5×** | 3 of them with `--force` |
| `mix check.doctrines` | **3×** | mixed `--changed` and full-tree |
| `mix credo` | **3×** | blocking in one path, `--mute-exit-status` in another |
| `mix test` | 2× local + 4 CI shards | one is the unscoped full suite |

Nothing modifies the tree between pre-commit and pre-push, so every repetition after
the first is redundant.

## 14 validation profiles across 6 independent implementations

The same names mean different things depending on which implementation you reach:

| Name | Distinct meanings | Where they diverge |
|---|---:|---|
| `precommit` | **4** | `mix.exs:530` alias; `.githooks/pre-commit:52-79` inline grep; `quality-unified.sh:103` (has credo + tests, **no doctrines**); a six-sigma job mode |
| `full` | **3** | `quality-full.sh` (10 steps); `local-gitlab-ci.sh:547` (quick+quality+test+playwright); `quality-unified.sh:157` (dialyzer + docs) |
| `ci` | **2** | `mix.exs:561`; `quality-unified.sh:126` |
| `quality` | **5** | including `local-gitlab-ci.sh:381`, which sets `set +e` and marks every check `\|\| warn` — it **cannot fail** |

`standard` is referenced in prose but is not implemented anywhere.

## Two disconnected quality lineages

GitLab's real quality jobs run `.gitlab-ci/scripts/quality-unified.sh`
(`ultra-quality.yml:52,95,120,151`). Local runs use `scripts/ci/quality-full.sh`.

Neither is a superset of the other:

| | `quality-full.sh` | `quality-unified.sh` |
|---|---|---|
| `check.doctrines` | yes | **no** |
| `sobelow`, `deps.audit` | yes | partial |
| `dialyzer`, `hex.audit` | no | yes |

`quality-full.sh:2` claims to "mirror CI" and `:146` claims "Failures here WILL fail
remote CI". Both statements are false, in both directions.

## Changed-file detection — 9 mechanisms, 6 different bases

Bases in use: index, `HEAD`, `HEAD~1`, `HEAD~10`, two-dot `A..B`, three-dot `A...B`,
and merge-tree.

The repository has already discovered and documented the correct answer, at
`scripts/ci/quality-merge-result.sh:180-247`:

> `A...HEAD` (merge-base) reports only what the branch itself changed. On the fixture
> branch it reported 0 deletions where the tree really did drop 41.
> `A..HEAD` … Measured on a 38-commits-behind branch: 13 "deletions" that a real merge
> preserves.

That script resolves it with `git merge-tree --write-tree` (`:222`). **No other
mechanism in the repository adopted the fix.**

Also notable: only `local-gitlab-ci.sh:318-320` includes untracked files, and its own
comment explains the bug every other local mechanism still has.

At `.gitlab-ci/doctrine-enforcement.yml:99` changed files are computed, printed, and
then discarded — `:102` runs the full scan anyway. The job's own comment records the
outcome: *"red on main since it became blocking, so it never gated a regression"*.

## GitLab CI: 82% of jobs embed validation semantics in YAML

| Classification | Count |
|---|---:|
| Inline mix commands in YAML | **124** |
| Delegates to a repo-owned script | 28 |
| Both | 9 |

Thirteen CI files are present but never `include:`d — roughly 60 jobs of unreachable
logic. `.gitlab-ci.yml:30` states that `ultra-quality.yml` "Replaces quality.yml +
quality-gates.yml + six-sigma.yml"; all three replacements are still on disk.

## Local-CI emulation: reimplementation, not shared code

Three independent emulators exist, and none executes GitLab's actual code path.

`scripts/ci/local-gitlab-quality.sh:72-90` re-types nine `mix` command strings that are
byte-identical to `quality-full.sh:40-105` — copied, not sourced. It never calls
`quality-full.sh`, and never calls `quality-unified.sh`, which is what CI actually runs.

The parity checker cannot detect this. `quality-parity-check.sh` verifies that files
exist, are executable, and contain certain literal strings (`:34-51`, `:116`, `:148`).
It never compares step sequences, and it does not know `quality-unified.sh` exists.

## Dead and doc-only scripts

| Script | Lines | Status |
|---|---:|---|
| `scripts/ci/local-gitlab-ci.sh` | 683 | doc-only; sole caller of `performance-gate.sh` |
| `scripts/ci/local-ci-services.sh` | 615 | doc-only |
| `scripts/ci/gitlab-ci-lint-api.sh` | 400 | doc-only |
| `scripts/ci/local-ci-doctor.sh` | 340 | doc-only |
| `scripts/ci/verify-lean4-integration.sh` | 291 | doc-only (CI snippet never landed) |
| `scripts/ci/test_hopax_ci.sh` | 185 | **true dead code** — zero references |
| `scripts/ci/local-ci-env.sh` | 125 | doc-only |
| `scripts/ci/validate-ci-yaml.sh` | 57 | **true dead code** — zero references |

### The header that lies

`scripts/ci/quality-fast.sh:3` states it is *"invoked by pre-commit hook"*.
`grep -rn "quality-fast" .githooks/` returns nothing. `.githooks/pre-commit:94` runs
`mix check.precommit` directly. The parity checker passes it anyway, because it only
verifies the file is executable.

## The program's own conclusion, from the evidence

The repository already contains the right answers and failed to propagate them:

- the changed-scope answer is `merge-tree --write-tree` (`quality-merge-result.sh:222`)
- the profile answer is the four named aliases in `mix.exs:518-611`

Convergence should make `mix check.<profile>` the single implementation, shell scripts
thin dispatchers, and CI `script:` blocks one-liners — rather than adding a new layer.
