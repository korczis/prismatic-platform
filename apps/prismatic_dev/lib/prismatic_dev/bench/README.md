# prismatic_dev/lib/prismatic_dev/bench

> EPIC 7 benchmark harness internals (design:
> `docs/development/tooling-consolidation/epic7-bench-design.md`).

- `record.ex` — `Prismatic.Dev.Bench.Record`, the `prismatic.dev.bench-run/1` run
  record: repo/base sha, toolchain (`Fingerprint.toolchain/0`), machine class (cpu
  count, memory bucket, fs type, os, arch), cache state, load, phases, assertion.
  Machine facts come from `sysctl`/`/proc/meminfo`, `diskutil`/`stat`, `uptime`
  through an injectable command function; no environment variable is ever serialised.
- `observer.ex` — `Prismatic.Dev.Bench.Observer`: `modules_compiled/1` parses
  `mix compile --verbose` output (`Compiled lib/x.ex` lines, falling back to
  `Compiling N files (.ex)` totals); `beams_changed_since/2` is the `_build` mtime
  fallback.
- `fixture.ex` — `Prismatic.Dev.Bench.Fixture`: deterministic no-op comment edit with a
  unique marker, reverted by content restore (never `git checkout`, so it works on
  dirty trees); `with_fixture/3` reverts even on raise.
- `context.ex` — `Prismatic.Dev.Bench.Context`: execution context with the injectable
  runner (default `PortRunner.run/6` with `MIX_BUILD_ROOT` from `Prismatic.Dev.Env`);
  `exec/4` measures one phase.
- `scenario.ex` — `Prismatic.Dev.Bench.Scenario`: behaviour (`name/0`, `setup/1`,
  `run/1`, `assert/2`, `cleanup/1`, `fixture_path/0`, `expectation/0`), registry and
  `execute/2` (cleanup runs exactly once, even on crash).
- `store.ex` — `Prismatic.Dev.Bench.Store`: writes `tmp/bench/<iso-ts>-<scenario>.json`
  under the repo root (gitignored), `read_all/1`, `summarize/1` (median, p95, n, pass).
- [`scenarios/`](scenarios/README.md) — the scenario modules B, C, D, E, F, J.

Parent: [`../README.md`](../README.md)
