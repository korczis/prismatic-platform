# Prismatic Dev

## Summary

`prismatic_dev` is the platform's **canonical developer substrate** — the home of the
single implementation of validation semantics for every execution context (developer,
Claude Code, worktree, pre-commit, pre-push, local CI, GitLab CI). It exists as part of
the consolidation program *"one operation → one implementation → many execution
contexts"* (evidence: `docs/development/tooling-consolidation/`).

EPIC 1 delivers the **canonical validation graph**: profiles `fast ⊂ standard ⊂ merge
⊂ full` defined in one place, deterministic planning over the affected scope, execution
with blocking/advisory semantics, and machine-readable evidence. No caller may privately
redefine the meaning of a profile — wrapper scripts only delegate.

The app is deliberately **pure-stdlib** (no Phoenix/Ecto/Jason): it must build and work
even when the rest of the umbrella does not compile.

## Overview

The canonical validation graph (EPIC 1 of the tooling-consolidation program):

- `Prismatic.Dev` — substrate entry point and contract version
- `Prismatic.Dev.Validation` — public API (`plan/2`, `run/2`, `parse_profile/1`)
- `Prismatic.Dev.Validation.Node` — node model (identity, profiles, classes)
- `Prismatic.Dev.Validation.Profiles` — THE node registry (FAST/STANDARD/MERGE/FULL)
- `Prismatic.Dev.Validation.Graph` — registry validation, topological ordering, planning
- `Prismatic.Dev.Validation.Scope` — canonical affected-scope resolver
- `Prismatic.Dev.Validation.Executor` — sequential execution, failure semantics
- `Prismatic.Dev.Validation.Evidence` — machine-readable run records (native `JSON`)
- `Prismatic.Dev.Validation.PortRunner` — subprocess execution with hard deadlines
- `Prismatic.Dev.Validation.GitEnv` — git environment hygiene (#1929 leak class)
- `Mix.Tasks.Dev.Validate` — the one CLI: `mix dev.validate <profile>`

EPIC 2 — environment resolution and build fingerprint:

- `Prismatic.Dev.Env` — worktree environment (`resolve/1`, `to_exports/1`)
- `Prismatic.Dev.Fingerprint` — versioned build fingerprint (`compute/2`, `diff/2`,
  `build_seed_key/1`)
- `Mix.Tasks.Dev.Env` / `Mix.Tasks.Dev.Fingerprint` — `mix dev.env`, `mix dev.fingerprint`

## Usage

```bash
mix dev.validate fast                # immediate feedback
mix dev.validate standard --explain  # + ratchets, affected tests, WHY output
mix dev.validate merge               # + merge-result validation
mix dev.validate full --format json  # complete gates, machine-readable
mix dev.validate fast --plan         # deterministic plan, no execution
```

Legacy entry points (`scripts/ci/quality-fast.sh`, `scripts/ci/quality-full.sh`,
`wt test <layer>`) delegate here — see the canonicalization matrix for their
wrapper status and deletion schedule.

## EPIC 2 — Environment resolution + build fingerprint

`Prismatic.Dev.Env` is the single owner of the worktree layout that
`scripts/wt/operations.sh` (`wt env`) and `scripts/worktree-env.sh` used to compute in
bash. It derives everything from **git + the worktree registry**
(`<main_root>/.claude/worktrees/active/*.json`) and never from inherited environment
variables — the defect being closed is a commit made from a shell that had not sourced
`worktree-env.sh` getting a second cold `_build`. The bash `wt env` becomes a facade.

Reproduced bit-for-bit: `MIX_BUILD_ROOT=<main_root>/tmp/worktrees/<id>/_build` (a root:
Mix builds into `<root>/dev` and `<root>/test`; `MIX_BUILD_PATH` is never exported, #2077), the
FNV-1a port hashing (`wt_port_phx`/`wt_port_live_reload`, verified against the bash
implementation: `some-id` → 4701/5701), and the `PRISMATIC_TEST_DB_SUFFIX` rule.

```bash
cd apps/prismatic_dev
mix dev.env                       # KEY=value lines, same set/order as `wt env`
mix dev.env --export              # eval-able
mix dev.env --format json
mix dev.fingerprint               # components table + key + build_seed_key
mix dev.fingerprint --explain     # + compile-config closure file list
mix dev.fingerprint --env test --format json
```

`Prismatic.Dev.Fingerprint` (algorithm version 1, part of every key) hashes
`toolchain`, `dependencies` (`mix.lock`), `compile_config` (the `import_config` closure
of `config/config.exs`, excluding `config/runtime.exs`), `project` (root + `apps/*/mix.exs`)
and `source_tree` (HEAD tree id + `git diff HEAD` hash when dirty). `key` covers all
components; `build_seed_key/1` excludes `source_tree` and identifies a reusable compiled
baseline. Serialisation is canonical (sorted keys, type-tagged, no timestamps, no
absolute paths) and property-tested with StreamData.

## Structure

- [`lib/`](lib/README.md) — source tree
- [`lib/prismatic_dev/validation/`](lib/prismatic_dev/validation/README.md) — the graph domain
- [`lib/mix/tasks/`](lib/mix/tasks/README.md) — CLI entry points
- `test/` — hermetic unit tests (no subprocess spawns except PortRunner probes)

## Documentation

Canonical program documentation: [`docs/development/tooling-consolidation/`](../../docs/development/tooling-consolidation/canonicalization-report.md).

Part of the [Prismatic Platform umbrella apps](../README.md) — [platform root](../../README.md).

## EPIC 3 — Content-addressed build cache

`Prismatic.Dev.Cache` is the single artifact store for the developer substrate. Cache is
acceleration, never authority: the source repository stays authoritative and deleting the
cache root only makes the next run slower.

- `Prismatic.Dev.Cache` — facade (`publish/4`, `lookup/2`, `verify/2`, `restore/3`, `explain_miss/4`)
- `Prismatic.Dev.Cache.Store` — immutable artifacts, atomic-rename publish, verified restore
- `Prismatic.Dev.Cache.Manifest` / `Checksum` / `Lock` / `Materialize` — data contract,
  integrity, key-scoped locking, clone/reflink/copy
- `Prismatic.Dev.Cache.ResultCache` — validation-node results with trust levels
  (`LOCAL_UNVERIFIED < LOCAL_VALIDATED < CI_VALIDATED < MAIN_BASELINE < RELEASE_VALIDATED`);
  only `pass` records can satisfy a gate, failures are diagnostics
- `Prismatic.Dev.Cache.GC` / `Doctor` — usage-aware eviction (dry-run default, never evicts
  protected, referenced or locked artifacts) and health/repair of derived state only
- `Mix.Tasks.Dev.Cache` — `mix dev.cache <lookup|publish|restore|verify|gc|doctor>`

```bash
cd apps/prismatic_dev
mix dev.cache publish --kind beam-build-seed --key <64hex> --src _build/dev
mix dev.cache lookup  --kind beam-build-seed --key <64hex> --format json
mix dev.cache gc --max-bytes 50000000000   # dry run; add --execute to evict
mix dev.cache doctor deep                  # full checksum verification
```

Root: `$PRISMATIC_CACHE_ROOT` (default `~/.cache/prismatic/dev`), schema version recorded
in `SCHEMA`; a mismatch refuses reads instead of silently reusing. Materialization picks
APFS clone (`cp -c`), reflink, or plain copy — measured `:clone` on this machine — and the
strategy never affects correctness. Details: [`lib/prismatic_dev/cache/README.md`](lib/prismatic_dev/cache/README.md).

## Benchmark harness (EPIC 7)

`Prismatic.Dev.Bench` measures turnaround transitions as **semantic** scenarios: each
run edits one fixture file with a no-op comment (unique marker, reverted by content
restore so dirty trees are safe), runs `mix compile --warnings-as-errors --verbose` at
the repo root through `PortRunner` with `MIX_BUILD_ROOT` from `Prismatic.Dev.Env`, and
asserts on the number of modules Mix compiled (`Observer.modules_compiled/1`). Wall
time is recorded, never judged. Records (`prismatic.dev.bench-run/1`) land in
`<repo>/tmp/bench/<iso-ts>-<scenario>.json` and carry repo/base sha, toolchain, machine
class, cache state, load and per-phase counters — no environment variables.

```bash
cd apps/prismatic_dev
mix dev.bench list                  # B C D E F J with fixtures and expectations
mix dev.bench all --dry-run         # plan only, nothing executed
mix dev.bench C --repeat 3          # leaf edit: expects exactly 1 module compiled
mix dev.bench all --format json
mix dev.bench summary               # median / p95 / n per scenario over tmp/bench
```

Exit 0 when every assertion passed, 1 otherwise, 2 on usage. The runner is injectable
(`Prismatic.Dev.Bench.run(mods, runner: fun)`), which is how the test suite covers every
scenario without spawning a compiler. See [`lib/prismatic_dev/bench/`](lib/prismatic_dev/bench/README.md).

