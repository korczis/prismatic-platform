# EPIC 0 — Performance Baseline

Measured 2026-08-19 before any consolidation work. Every number here was produced
by running the command, not estimated. Later epics compare against this file.

## Machine

| | |
|---|---|
| Host | Tomass-MacBook-Pro.local |
| CPU | 12 cores |
| Memory | 24 GB |
| Filesystem | **APFS** (supports copy-on-write clones — relevant to artifact reuse) |
| Elixir | 1.19.0 |
| OTP | 28 |
| Load during measurement | 7.67 (1 min) |

Load matters: this repository routinely runs several commit gates at once, and
measurements taken above ~30 load are not comparable. Record it alongside timings.

## Tooling surface

| Surface | Count |
|---|---:|
| `justfile` | 4,716 lines / 187 KB |
| `just` recipes | 349 |
| `scripts/**` | 814 files |
| `.githooks/**` | 117 files |
| `.gitlab-ci/**` | 48 files |
| `.gitlab-ci*.yml` | 3 files |
| Mix tasks (root `lib/`) | 175 |
| Mix tasks (`apps/*/lib/`) | 527 |
| **Mix tasks total** | **702** |

## Worktree creation — cold

`just wt-new claude <purpose>`, timed end to end:

| Measurement | Value |
|---|---|
| Wall time | **12 s** |
| Checkout size | 1.2 GB |
| `deps/` present afterwards | **no** |
| `_build/` present afterwards | **no** |

So a new worktree is created quickly but starts **cold**: it cannot compile or
test until `mix deps.get` and a full compile have run. The 12 s figure measures
checkout only, and understates time-to-productive.

## The duplication this program targets

| Measurement | Value |
|---|---:|
| Total disk across all worktrees | **85 GB** |
| Active worktrees | 41 |
| `_build` per worktree (sampled) | 798 MB – 1.1 GB |
| `deps` per worktree (sampled) | 760 MB |
| Dependency count per worktree | 216 |
| Dependency names identical across two sampled worktrees | **216 / 216** |

Every worktree carries a private copy of an identical 760 MB dependency tree and
builds its own `_build` from scratch. Nothing is shared.

The invariant a later epic must preserve while fixing this:

> A private **writable** build directory does not require a private **cold** build.

Isolation is the safety property worth keeping. Cold rebuilds are the accidental
cost attached to it, and APFS copy-on-write makes cheap materialisation feasible.

## Observed while committing this audit

The commit of these documents — a docs-only change touching no Elixir — was blocked by:

```
** (Mix) Unknown dependency :phoenix given to :import_deps in the formatter
   configuration. Make sure the dependency is listed in your mix.exs ...
```

The worktree was 12 seconds old and had no `deps/`. `mix check.precommit` begins with
`format --check-formatted`, whose `.formatter.exs` uses `import_deps: [:phoenix]`, so
the gate cannot start until a 760 MB dependency tree is fetched — for a change that
contains no code.

This is the cold-start cost in the table above, met immediately and by accident. It is
also a scope defect: the validation profile does not consider what changed before
deciding what to run.

## Not yet measured

These need a controlled run and are deliberately left blank rather than guessed:

- no-op compile time (warm)
- small-change compile time
- FAST / STANDARD validation wall time
- pre-commit wall time
- pre-push wall time

Observed anecdotally during this session: a full commit gate takes **15–25 minutes**,
dominated by AI review, and the pre-push merge-result gate compiles the merged tree
again from scratch. Both belong in the table above once measured properly.
