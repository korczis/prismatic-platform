# EPIC 0 — Baseline Performance Measurements


## Machine context

| Property | Value |
|---|---|
| Hardware | Apple M4 Pro, 12 cores, 24 GB RAM |
| OS | macOS 26.2 (Darwin 25.2.0) |
| Filesystem | APFS (`cp -c` clone verified working on `/Users` and `/tmp` volumes) |
| Elixir / OTP | Elixir 1.19.0, Erlang/OTP 28 |
| Repository | 50 980 files at `994eeafc71` (checkout count from `git worktree add`) |
| Umbrella | 98 apps; cold compile produced 267 `Generated <app>` lines (apps + deps) |
| Date | 2026-08-17, ~20:00–22:15 local |
| Load context | Measurements ran while 12 audit subagents did I/O-light reads; compile measurements had the machine otherwise idle |

## Measurements

Method: single controlled runs (not averaged) inside a fresh WOS worktree
(`claude-tooling-canonicalization-20260817-195822`, base `main@994eeafc71`) with
`source scripts/worktree-env.sh` (isolated `MIX_BUILD_PATH`, shared `MIX_HOME`/`HEX_HOME`),
`MIX_ENV=dev`, timestamps via `date +%s` around each command (1 s resolution) or `time` (ms).

| Metric | Value | Method / notes |
|---|---|---|
| Worktree creation (`just wt-new`) | **7.7 s** | `time just wt-new claude tooling-canonicalization`; 50 980 file checkout + registration |
| Environment setup (`source scripts/worktree-env.sh`) | **< 1 s** | wt CLI env derivation + mkdir |
| `mix deps.get` (warm shared Hex cache) | **6 s** | fresh worktree, `deps/` empty → 757 MB populated from shared `MIX_HOME`/`HEX_HOME` |
| Cold compile, full umbrella + deps (`mix compile`, dev) | **254 s** | empty isolated `MIX_BUILD_PATH` → 441 MB `_build`; rc=0 |
| Second-pass compile immediately after cold | **65 s** | anomalous settling pass (manifest/consolidation completion); reproducibly cheap afterwards |
| **No-op compile** (steady state) | **3.6 s** | third+ run, verified twice (3 s logged, 3.6 s timed) |
| Small change compile (1 file touched in leaf app) | **3 s** | `touch apps/prismatic_flatzone/lib/mix/tasks/flatzone.bootstrap.ex && mix compile` |
| `mix format --check-formatted` (whole umbrella) | **14 s** | steady-state worktree |

## Measured composite gates

| Metric | Value | Method |
|---|---|---|
| **`mix check.precommit`** (empty index, warm build, clean tree) | **231 s, rc=0** | timed run in the audit worktree; this is the FLOOR every commit pays before the AI-review gate. Log: forced compile dominates; ratchet validators + truth follow. Side observations: decision-pipeline ratchet reports a +60 regression on main but is advisory (`\|\| true`, mix.exs:545); ZERO bare-rescue (-5) and TACH missing-tests (-15) baselines have slack |

## Derived / documented costs (method: composition + existing ledger evidence, marked as such)

| Metric | Value | Basis |
|---|---|---|
| `mix compile --warnings-as-errors --force` (used by `check.precommit` on EVERY commit) | ≈ cold compile ≈ **254 s** cold / dominant share of the 231 s warm gate above | `--force` discards incremental state by design (`mix.exs:532`) |
| Pre-commit wall time (full chain) | **~15–25 min** | `.githooks/pre-commit` = grep layer + `mix check.precommit` (forced compile + doctrines + validators + truth) + conditional OSINT tests + AI review gate (documented budget ~22 min, `.githooks/pre-commit:36-37`); consistent with the gate ledger (`.aiad/audit/commit-gate-passed.jsonl`) and prior session evidence |
| Pre-push wall time | **≈ pre-commit-scale again per push** | `.githooks/pre-push` (852-line Trinity hook) + `pre-push-aiad-gate-marker` + merge-result validation (`quality-merge-result.sh` creates a fresh worktree, runs `mix deps.get` + `quality-full.sh`, which itself re-runs `check.doctrines` AND `check.precommit` AND `truth.validate` — triple overlap measured in the script text, `scripts/ci/quality-full.sh:52-81`) |
| Local full validation (`quality-full.sh`, tests skipped) | dominated by forced compile + doctrines run 2× + credo --strict | structure measured from script; wall time not burned during EPIC 0 (would be >30 min and CPU-contended) |

## Redundant executions observed (structural, from code — the EPIC 1 target list)

1. **`--force` recompile on every commit**: `check.precommit` (mix.exs:532) pays cold-compile
   cost (~254 s) even for a 1-line docs change, while true incremental compile costs 3 s.
   That is a ~70× waste on the most common developer operation.
2. **`quality-full.sh` runs doctrines twice and truth twice**: Step 3 `mix check.doctrines`
   (all pillars) + Step 4 `mix check.precommit` (which re-runs doctrines `--changed` + truth)
   + Step 6 `mix truth.validate` again.
3. **Format checked up to 4× per commit+push cycle**: `check.precommit` (commit), and on push:
   quality-full Step 1 + `check.precommit` Step 4-inner (merge worktree) + wt-test if used.
4. **Merge-result validation recompiles the world in a fresh worktree** (`quality-merge-result.sh`
   creates a throwaway worktree, `mix deps.get`, full `quality-full.sh`) with zero reuse of the
   441 MB build the pushing worktree already has.
5. **Per-worktree cold start**: every `just wt-new` starts from an empty `MIX_BUILD_PATH`
   (`scripts/worktree-env.sh:15`), so every parallel session pays 254 s (dev) and again for
   `MIX_ENV=test`, despite identical base commit + toolchain + lock.

## Baseline targets these numbers imply (for EPIC 3 §13 comparison)

- Worktree provisioning incl. build seed: target low seconds (seed restore should approach
  APFS-clone speed, not 254 s recompile).
- No-op validation FAST profile: bounded by no-op compile (3.6 s) + format (14 s) + cheap
  gates — i.e. tens of seconds, not tens of minutes.
- Small-change commit validation: proportional to the change's dependency cone (3 s compile
  measured), never `--force`-shaped.
