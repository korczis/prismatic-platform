# EPIC 0 — Audit: Environment, Worktree Lifecycle, Build Paths, Caching

Read-only audit, 2026-08-19. Every claim carries file:line. Two of the highest-risk
findings were re-verified independently by the coordinator and are marked VERIFIED.

## Headline findings

### 1. No cache key anywhere includes the OTP or Elixir version — VERIFIED

The repository declares **three different toolchains**:

| Declaration | Elixir | OTP |
|---|---|---|
| `.gitlab-ci.yml:176` | 1.19.0 | 28 |
| `.gitlab-ci/release.yml:36-37` | 1.17.0 | 26.2.5.2 |
| `scripts/ci/local-ci-env.sh:108-109` | 1.16.0 | 26.2 |

All eight GitLab caches key on `files: [mix.lock]` alone. BEAM files are sensitive to
the OTP major version, so any artifact-reuse layer that trusts these keys can hand
OTP-28 artifacts to an OTP-26 runtime.

Worse, `.gitlab-ci/pipeline-efficiency.yml:265-272` defines `.cache_hex_stable` keyed
on the **constant string** `"v6-hex-packages"` while caching `~/.hex/`, `~/.mix/` and
`~/.cache/`. It has no key inputs at all and therefore never invalidates.

**This is the single largest blocker to the artifact-reuse epic.**

### 2. Advertised per-worktree database isolation does not exist — VERIFIED

`scripts/wt/operations.sh:560,572` exports `PRISMATIC_TEST_DB_SUFFIX`. A search across
every `.ex`/`.exs` in the repository returns **zero readers**. `config/test.exs:97,236,
256,304` uses `MIX_TEST_PARTITION` instead.

All active worktrees therefore share one `prismatic_test` database. Concurrent
`mix test` runs corrupt each other — and `docs/development/git-worktree-operating-system.md:454`
asserts isolation, so this is the last place anyone would look.

`PHX_PORT` is decorative for the same reason: `config/dev.exs:442` reads `PORT`
(which `wt env` does also export), while the documentation at line 466 prescribes
`PHX_PORT`.

### 3. `MIX_BUILD_PATH` collapses MIX_ENV and splits the build across two roots

`scripts/wt/operations.sh:553-557` sets the build path to
`$(wt_repo_root)/tmp/worktrees/<id>/_build`, and `wt_repo_root` (`scripts/wt/lib.sh:98-114`)
deliberately returns the **main** tree root. Meanwhile `MIX_DEPS_PATH` is never set by
WOS, so `deps_path` resolves from each app's `mix.exs:10` (`"../../deps"`) against the
**worktree**.

Two consequences:
- Mix treats `MIX_BUILD_PATH` as a terminal path, not a root, so `dev` and `test`
  artifacts compile into the same directory. **Resolved by #2077:** worktrees export
  `MIX_BUILD_ROOT` (Mix appends the env), the launcher and `worktree-env.sh` unset an
  inherited `MIX_BUILD_PATH`, and the fingerprint algorithm version moved to 2 so seeds
  copied out of the shared tree are never restored again.
- Build artifacts under the main tree reference dependency sources under the worktree.

### 4. Five independent build-path mechanisms, none gitignored

| Variable | Location | Path |
|---|---|---|
| `MIX_BUILD_PATH` | `scripts/wt/operations.sh:557` | `$MAIN/tmp/worktrees/<id>/_build` |
| `MIX_BUILD_PATH` | `scripts/ci/local-gitlab-ci.sh:60` | `.local-ci/cache/_build` |
| `MIX_BUILD_ROOT` | `scripts/smart-incremental-build.sh:412` | `_build_smart/<app>` |
| `MIX_BUILD_ROOT` | `scripts/emergency-build-workarounds.sh:51` | `_build_isolated/<app>` |
| `MIX_BUILD_ROOT` | `scripts/emergency-build-workarounds.sh:153` | `_build_cache/<op>` (+ invents `MIX_ENV="dev_$op"`) |

None of `.build_cache`, `_build_smart`, `_build_isolated`, `_build_cache` appears in
`.gitignore`. And `scripts/smart-incremental-build.sh:428-430` **copies artifacts back
into the shared `_build/dev/lib/`** using a cache keyed only on per-file SHA-256 of
`.ex` sources plus app `mix.exs` — ignoring `config/`, `mix.lock`, and MIX_ENV. That is
a direct artifact-poisoning path into the shared build tree.

### 5. A second, unregistered worktree lifecycle exists

`scripts/ci/quality-merge-result.sh:337` creates worktrees at
`tmp/ci-local/merge-result-<ts>` that are invisible to `wt list`, `wt doctor`, and both
worktree pre-commit hooks — no metadata is written. It runs `mix deps.get` and the full
quality gate with **whatever `MIX_BUILD_PATH` the caller exported**, so a run launched
from an activated worktree shell writes into that worktree's build tree.

It does have the repository's only real lock (`:73-125`, mkdir-based with dead-PID
reclaim — the best-documented decision in this area) and its own 24h GC.

## Repository root resolution — 6 techniques, ~209 sites

| Technique | Returns | Example |
|---|---|---|
| `git rev-parse --git-common-dir` → dirname | **main** root | `scripts/wt/lib.sh:98-114` |
| `git rev-parse --show-toplevel` | **worktree** root | `scripts/ci/quality-full.sh:15` (31 sites) |
| script-relative `cd "$(dirname …)/../.."` | script's own tree | `scripts/ci/local-ci-env.sh:23` (~136 sites) |
| `justfile_directory()` | invoked justfile's dir | `justfile:4470+` (~38 sites) |
| **hardcoded absolute path** | always main, machine-specific | `scripts/run-platform-service.sh:22`, `scripts/promo-sanitize.sh:7` |
| `File.cwd!()` | invocation cwd | `lib/prismatic/nclb/application.ex:454` |

The first two disagree inside a linked worktree, and both are used — sometimes in the
same call path.

## Cache inventory — 14 developer/build caches

Full table in the source audit. Recurring defects:

- `deps/.cached` is an **mtime** marker, not a content check
  (`.gitlab-ci/scripts/cache-manager.sh:109`), and `cache-manager.sh:84` *creates* the
  marker when it detects inconsistency instead of invalidating.
- `scripts/ci/local-gitlab-ci.sh:93` writes the new lock-hash **before** confirming the
  update succeeded, so a failed `deps.get` leaves the cache marked fresh.
- `.gitlab-ci/templates.yml:198-210` v5 fallbacks are key-literals with no `files:`
  clause, so they match any lockfile state.

## Compile-time fingerprint surface — ~228 sites

| Category | Count |
|---|---:|
| `Application.compile_env/2,3` | 105 |
| `Mix.env()` in lib code | 82 |
| `Mix.env()` in `config/*.exs` | 19 |
| `System.get_env` at module-attribute level | 19 |
| `@external_resource` | 2 |
| compile-time codegen | ≥10 modules |

The 19 module-attribute `System.get_env` sites are the most dangerous for artifact
reuse: they capture **ambient shell environment** into `.beam` files with no declared
file dependency, so no fingerprint computed over files can detect their staleness.
`apps/prismatic_osint_sources/lib/prismatic_osint_sources/adapters/eu/ebr.ex:121` bakes
an API key in this way.

## Locking — one mechanism, everything else unlocked

The only real lock is the mkdir-based gate lock in `scripts/ci/quality-merge-result.sh:73-125`,
with dead-PID reclaim and an EXIT-trap release. `flock` appears **zero** times in the repo.

Unlocked: worktree metadata writes, `events.jsonl` appends, all `mix deps.get`/`mix compile`
paths, and background `mix deps.compile &` / `mix dialyzer --plt &` in
`cache-manager.sh:121-148`. Two CI jobs write `priv/plts/` under `policy: pull-push`.

## Ports — hash without reservation

`scripts/wt/lib.sh:186-211` derives ports by FNV-1a over the worktree id into an
800-slot space, with no reservation, no liveness check, and no persistence in metadata.
At 29 active worktrees the birthday-collision probability is ≈41%. The current set
happens to be collision-free (verified, minimum gap 1).

## Carried forward

- `.githooks/pre-commit.d/54-worktree-claimed-paths:64` compares worktree paths without
  the symlink normalisation `scripts/wt/lib.sh:400-410` applies, silently skipping on
  macOS `/var` paths.
- `wt clean` (`scripts/wt/operations.sh:836-941`) never removes `tmp/worktrees/<id>/`,
  so per-worktree build trees accumulate unbounded.
- `wt test` (`scripts/wt/operations.sh:584-669`, 86 LOC) is a full duplicate quality
  gate that should collapse into `scripts/ci/quality-*.sh`.
