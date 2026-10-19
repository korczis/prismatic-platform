# Developer Turnaround — the canonical document

**Status**: canonical (EPIC 7 §50, E51). Other documents link here; none redefine it.
**Scope**: the loop from "new worktree" to "merged", the substrate that makes it fast
(`apps/prismatic_dev`), and the rules that keep it correct. Measured numbers come only
from the [implementation plan](tooling-consolidation/2026-08-20-epic7-turnaround-implementation-plan.md)
and the EPIC 0/7 audits; everything else is labelled *target* or *landing*. Context:
[canonicalization report](tooling-consolidation/canonicalization-report.md),
[baseline](tooling-consolidation/baseline-measurements.md), [Worktree OS](git-worktree-operating-system.md).

## 1. Purpose and the invariant

The substrate exists to make one invariant hold everywhere a build or a validation runs:

| Situation | Guarantee |
|---|---|
| Same immutable input | No recompute. A node or artifact keyed on identical inputs is reused, never re-executed. |
| Changed input | Exactly the cone that depends on the change is redone — no more (no `--force`), no less (no mtime heuristics). |
| Private worktree | Private **writable** state: its own build root (`MIX_BUILD_ROOT`, one tree per Mix env), ports, DB suffix. Isolation is the safety property. |
| Shared artifact | Immutable, checksum-verified state. A shared artifact is never written after publish; a private build is never shared. |

The baseline put it as: *"A private writable build directory does not require a private
cold build"*. Cache is acceleration, never authority: the source repository and git
history are the only truth; deleting the cache root only makes the next run slower.

The human loop this serves (T-numbers refer to the transition model in §2):

```
CREATE WORKTREE -> READY -> EDIT -> FAST VALIDATE -> COMMIT -> PUSH -> MERGE VALIDATE
     T1           T2-T5    T6        T7-T8          T9-T10    T11-T12     T13
```

## 2. Architecture map

One owner per capability; the "must not own" column is as binding as the owner column.

| Capability | Owner (module / file) | Must not own |
|---|---|---|
| Env (worktree identity -> build path, ports, DB suffix) | `Prismatic.Dev.Env` (`apps/prismatic_dev/lib/prismatic_dev/env.ex`) | fingerprints, cache keys, validation. Bash `wt env` / `scripts/worktree-env.sh` are facades. |
| Fingerprint (build-input identity) | `Prismatic.Dev.Fingerprint` (`fingerprint.ex`) | reading or writing the cache; env resolution. |
| Cache / Artifact (store, publish, restore, results, GC, doctor) | `Prismatic.Dev.Cache` facade + `Prismatic.Dev.Cache.{Layout,Manifest,Checksum,Lock,Materialize,Store,ResultCache,GC,Doctor,Trust}` | computing keys (keys are opaque 64-hex inputs); deciding what a profile means. |
| Validation graph (profile meaning, planning, execution, evidence) | `Prismatic.Dev.Validation` + `Validation.{Profiles,Graph,Node,Executor,Evidence,PortRunner,GitEnv}` | env math, artifact storage, worktree lifecycle. |
| Scope (changed files -> affected apps) | `Prismatic.Dev.Validation.Scope` | node definitions; git policy. |
| Runner (bounded concurrency, single-flight) | not yet landed — `Executor` runs sequentially; concurrency belongs to a later epic (plan E26–E28) | validation semantics. |
| WOS (worktree lifecycle, claims, metadata, status rendering) | `scripts/wt/operations.sh` + `scripts/wt/lib.sh` | env math, cache, validation semantics — all delegated since EPIC 4 (§9). |
| Launcher (the one way to invoke the substrate) | `scripts/dev/prismatic-dev` | any logic beyond "derive build path, `cd apps/prismatic_dev`, `exec mix`". |

Git-event policies (AI review, bypass detection, BURL, CDUP) stay in `.githooks/`; they
are policies about the commit event, not about the tree (§8).

### T0–T13 transition model (summary)

Full table (inputs, reusable/invalidated sets, TODAY file:line, AFTER commands):
[epic7-turnaround-model.md](tooling-consolidation/epic7-turnaround-model.md).

T0 main baseline (O(1) lookup) · T1 worktree create (O(repo) checkout, 12 s) · T2 env
resolution (O(1)) · T3 cache lookup (O(1)) · T4 baseline materialization (O(1) on APFS
clone) · T5 no-op compile readiness (0 modules) · T6 edit · T7 affected-scope
resolution (O(delta + apps)) · T8 FAST validation (O(cone)) · T9 commit hooks
(O(delta) when T8 is fresh) · T10 commit complete (ledger, O(1)) · T11 push hooks
(range + merge-result tree, O(delta)) · T12 push complete (`ls-remote` == HEAD) ·
T13 merge-result validation (O(cone of merge delta)).

T5 is the hinge: today the first root `mix` call in a worktree compiles 98 apps; after,
T3+T4 make it a clone plus a 0-module compile.

## 3. Invocation model

Every substrate command runs through `scripts/dev/prismatic-dev`. Two measured reasons:

1. **Task lookup at the umbrella root compiles the umbrella.** `Mix.Task.run/2`
   compiles the project to locate an unloaded task module; at the root that is all 98
   apps. `mix dev.validate fast --plan` from a fresh worktree cost **4 min 38 s** for a
   plan that executes nothing (plan P1 Evidence). Run from `apps/prismatic_dev`
   (pure stdlib, no Phoenix/Ecto/Jason) the same task boots in **835 ms**
   (`dev.fingerprint` from `env -i`, plan E29.0b; 1.07 s for `--explain`, P2.6).
   Node commands still execute at the repository root — the graph passes `cwd`
   explicitly, so planning is cheap and execution is unchanged. Design and rejected
   alternatives (escript, `mix run --no-compile`):
   [epic7-fastpath-design.md](tooling-consolidation/epic7-fastpath-design.md).
2. **Env is derived from identity, never inherited.** A `git commit` from a shell that
   had not sourced `worktree-env.sh` built a second cold `_build` (253 MB) beside the
   session build (529 MB) — two cold builds for one worktree (plan P2.1b). The launcher
   unsets `GIT_DIR`/`GIT_WORK_TREE`/`GIT_INDEX_FILE`/`GIT_OBJECT_DIRECTORY`/
   `GIT_COMMON_DIR` (the #1929 leak class), resolves the main repo via
   `git rev-parse --git-common-dir`, matches the worktree path against
   `.claude/worktrees/active/*.json`, falls back to the directory basename, and sets
   `MIX_BUILD_ROOT=<main>/tmp/worktrees/<id>/_build`, so Mix builds into `<root>/dev`
   and `<root>/test`. In the main checkout the default `_build` is used.
   `Prismatic.Dev.Env.resolve/1` applies the same rule in Elixir. An inherited
   `MIX_BUILD_PATH` is dropped: Mix uses it as the final build directory without the env
   segment, so dev and test once shared one tree and a dev-built `prismatic_web.app`
   broke the next `mix test` (#2077).
   Rule for hooks, `wt`, CI and Claude sessions alike: never call root `mix dev.*`.

## 4. Artifact identity

`Prismatic.Dev.Fingerprint` (algorithm **v1**; the version is part of every key)
hashes named components separately so `--explain` can name which one moved:

| Component | Input |
|---|---|
| `toolchain` | OS, arch, OTP/ERTS/Elixir versions, `cc` and `rustc` versions when on `PATH` |
| `dependencies` | sha256 of `mix.lock` |
| `compile_config` | `config/config.exs` plus every file reached through literal `import_config` (recursive, `#{config_env()}.exs` expanded for the requested env) |
| `project` | root `mix.exs` and every `apps/*/mix.exs` |
| `source_tree` | git tree id of `HEAD`, combined with a hash of `git diff HEAD` when dirty |
| `mix_env` | the Mix environment |

- `key` = sha256 of a canonical serialisation of all components (sorted keys,
  type-tagged, no timestamps, no absolute paths; property-tested with StreamData).
- `build_seed_key/1` = the same over everything **except** `source_tree`. It identifies
  a reusable compiled baseline; `source_tree` identifies the exact tree on top.
- `diff/2` powers `mix dev.fingerprint --explain`.

Deliberately excluded, and why:

- `config/runtime.exs` — runtime-only; it never changes compiled output (plan P2.3:
  48 modules use `Application.compile_env`, zero module-attribute `get_env` reads, and
  Mix tracks `compile_env` per module as the final authority on recompilation).
- Untracked files — `source_tree` is git tree identity plus the tracked dirty diff. An
  untracked file is not a build input until it is added; keying on directory scans would
  reintroduce mtime/clock dependence (§11, E47).
- Build-env variables (`XLA_BUILD`, `EXPLORER_BUILD`, `MDEX_NATIVE_BUILD`, `CFLAGS`,
  `JSX_FORCE_MAPS`, `PLUG_CRYPTO_2_0`, ...) belong in `toolchain` per the
  [deps audit](tooling-consolidation/epic7-deps-native-path-audit.md) Part 1 — **landing** (E9.3/E10.2).

Versioning rule: bumping the fingerprint algorithm version or the cache `SCHEMA`
invalidates deterministically. A `SCHEMA` mismatch on disk refuses reads and writes
with `:schema_mismatch` — there is no silent reuse across layouts (plan E62).

## 5. Cache lifecycle

Owner: `Prismatic.Dev.Cache.*` — see
[`apps/prismatic_dev/lib/prismatic_dev/cache/README.md`](../../apps/prismatic_dev/lib/prismatic_dev/cache/README.md).

**Layout** (`$PRISMATIC_CACHE_ROOT`, default `~/.cache/prismatic/dev`):

```
<root>/SCHEMA                          schema version, single line
<root>/artifacts/<kind>/<key>/         immutable: manifest.json + payload/ (+ access.json)
<root>/tmp/<random>/                   staging for in-flight publishes
<root>/locks/<kind>-<key>/             key-scoped lock dirs (owner.json)
<root>/results/<node_id>/<fp>.json     validation-node result records
```

**Publish** (`Store.publish/5`): materialize into `tmp/<random>/payload` -> checksum the
**installed** copy, never the source (hashing a live source dir raced with the compiler)
-> write `manifest.json` + fsync -> `File.rename/2` onto `artifacts/<kind>/<key>`.
Rename is the single visibility point; readers see nothing or a complete artifact. An
existing destination yields `{:ok, :already_published}` — never an overwrite.

**Immutability**: the only write inside an artifact after publish is the `access.json`
last-use touch. Manifests are data (JSON), validated (`no ..`, no absolute kind/key,
strings ≤ 4 KiB, known schema/levels) and never evaluated.

**Lookup / verify / restore** (`Store.restore/4`): verify manifest -> `lookup` ->
enumerate payload entries -> containment check -> materialize -> **re-check the
destination** -> re-hash destination against the manifest checksum. Containment is by
**exact path segments, never string prefix** (`/a/b` does not contain `/a/bc`);
rejected: absolute paths, `..` components, absolute symlink targets, relative symlink
targets resolving outside the payload. A violation or checksum mismatch after the copy
removes the destination, so a broken build never looks ready.

**Materialization** (`Materialize`): `:clone` (macOS `cp -c`, APFS clonefile, O(1)
copy-on-write) -> `:reflink` (Linux `cp --reflink=always`) -> `:copy` (`File.cp_r`).
Detected by probing a one-byte file in the cache `tmp/` dir (same filesystem as the
destination); measured `:clone` on this machine. The strategy is recorded in evidence
and never affects correctness. Symlinks are copied as symlinks, never followed.

**Locks** (`Lock`): `locks/<kind>-<key>/` created with `File.mkdir` (atomic; `EEXIST`
= held); `owner.json` records pid, host, start time, key. Stale = owner host is this
host **and** pid is dead. Age alone never justifies takeover unless the caller passes
`force_stale_after_ms` explicitly. No global lock.

**GC** (`GC.plan/1`, `GC.run/2` with `dry_run: true` default): never evicts keys in
`protect`, keys in `referenced` (active worktrees), artifacts whose lock has a live
owner, or staging dirs younger than one hour or with a live owner. Ranking, first to
go: lowest trust level, then least recently used, then largest. No `find -mtime -delete`.

**Doctor**: `quick` (root, schema, writable, free space, stale locks, orphan tmp,
manifest sample), `deep` (quick + full checksum verify of every artifact), `repair`
(removes ONLY dead-owner locks, dead-owner tmp dirs, and artifacts failing verification —
quarantined to `tmp/quarantine-<key>` first). The doctor never touches source trees or
git.

**Deletion = only slower**: `rm -rf $PRISMATIC_CACHE_ROOT` changes no verdict; the next
run recomputes (regression test: plan E42).

## 6. Relocation

Finding ([deps-native-path audit](tooling-consolidation/epic7-deps-native-path-audit.md)
Part 2): `_build` is **not relocatable as-is**. Element 5 of every `compile.elixir`
manifest is `cache_key = {opts, srcs, File.cwd!(), ...}`; all 274 manifests store the
absolute app dir, and a mismatch sets `force: true` (`mix/compilers/elixir.ex:103`). A
seed restored under a different worktree path therefore recompiles everything, even
with identical sources. Beam-internal absolute paths (`compile_info.source`,
`debug_info.file`, 12 727 files) are harmless — Mix never reads them for staleness.

What a restore into path P' must rewrite for `mix compile` to be a no-op: (1) the cwd
in element [5] of all 274 `compile.elixir` manifests, re-encoded with
`term_to_binary(..., [:compressed])`; (2) absolute `@external_resource` entries in
source records (or accept per-module recompiles); (3) the 10 `compile.erlang`
manifests' absolute beam output paths; (4) the 76 relative `priv`/`src`/`include`
symlinks — the `..` depth differs between the default `<WT>/_build/dev` layout and the
`MIX_BUILD_PATH` layout; (5) `deps/exla/cache` (665 MB, symlinked from
`priv/libexla.so`) must exist beside the build; (6) recorded
`mix.exs`/`config/*.exs`/`mix.lock` mtimes must be preserved or `Mix.Project`-dependent
recompiles follow the checkout.

The relocation regression test is: publish at A, restore at B, `mix compile` reports
nothing to compile. **Status: landing** — an agent is implementing the rewrite
(plan P3.10, E13.3); it is not part of `Materialize` today.

## 7. Trust model (§15)

Levels (`Prismatic.Dev.Cache.Trust`, weakest first):
`LOCAL_UNVERIFIED < LOCAL_VALIDATED < CI_VALIDATED < MAIN_BASELINE < RELEASE_VALIDATED`.
A record satisfies a requirement when its level ranks at or above it
(`Trust.satisfies?/2`, `ResultCache.satisfies?/2`).

| Producer level | Produced by | Accepted by (policy, landing — plan E16.3) |
|---|---|---|
| `LOCAL_UNVERIFIED` | any local run without a passed validation record | developer / Claude FAST loop only |
| `LOCAL_VALIDATED` | local run whose node passed | developer, worktree, pre-commit |
| `CI_VALIDATED` | CI executor of the same graph | pre-commit, pre-push |
| `MAIN_BASELINE` | clean `main` tree, complete toolchain fp, compile ok, required baseline validation, complete manifest, atomic publish (plan E68) | pre-push, merge-result |
| `RELEASE_VALIDATED` | release gate | everything, including release |

In place today: `ResultCache` records at `results/<node_id>/<input_fingerprint>.json`
satisfy a gate only when `:pass`, same `node_impl_version`, and producer level at or
above the required one; manifest producer contexts are `local` and `ci`. The
per-context column is the proposed policy, not yet enforced by a context argument.

- **PASS-only reuse**: `:fail` records are kept for diagnostics and surfaced as
  `{:cached_failure, record}` — they never satisfy anything and never gate.
- **Cached-failure UX** (plan E17.2): print `CACHED FAILURE`, producer, fingerprint,
  and the reproduction command; a changed input after a FAIL reruns automatically.
- **Git-policy nodes are never reused**: AI review, bypass detection, BURL, CDUP,
  `gitl`/`team` pillars read the commit event (staged index, commit message, ref list),
  not the tree ([gate granularity audit](tooling-consolidation/epic7-gate-granularity.md)
  §0 "git-event-specific"). They run every time; only tree-keyed nodes are cached.

## 8. Validation reuse across FAST -> commit -> push -> merge (§30–§33)

Profiles are cumulative: `fast ⊂ standard ⊂ merge ⊂ full`, defined once in
`Prismatic.Dev.Validation.Profiles`. Every node declares `fingerprint_inputs` from
`{:tree, :changed_files, :toolchain, :lockfile, :base_sha}` — e.g. `compile_affected`
`[:tree, :toolchain, :lockfile]`, `doctrines_changed` `[:changed_files, :toolchain]`,
`merge_result` `[:tree, :base_sha, :toolchain]`, `deps_unused` `[:lockfile]`. A node's
input fingerprint = hash(node id, `impl_version`, resolved input values). Evidence is
written outside tracked history: `$PRISMATIC_LOG_DIR/dev-validate/` (fallback
`<repo>/tmp/dev-validate/`).

**Decision procedure** (same at every stage; detail in
[fastpath design §6](tooling-consolidation/epic7-fastpath-design.md)):

1. Launcher resolves env; compute the tree identity for the stage (`git write-tree` on
   the index for pre-commit; HEAD tree for push; merge tree for merge-result).
2. Plan the profile over the affected scope. For each node: HIT when a `:pass` record
   exists with the same key, same `impl_version`, sufficient trust, not from a
   `--skip-tests` run for a test node, and (for `:merge_result`) the same merge tree —
   else run.
3. Working-tree-reading nodes (`format_check`, `compile_affected`) refuse a HIT while
   unstaged modifications of tracked files exist (reason: `unstaged changes present`).
4. Git-event policies run in the hook, always (§7).
5. Write evidence with `tree_sha`; block on `exit_status == 1`; print `reused/ran` per
   node with reasons.

Stage mapping: FAST = `dev.validate fast --context developer`; commit =
`dev.validate standard --context precommit --staged`; push =
`dev.validate merge --context prepush --base <remote sha>`; merge-result = the
`:merge_result` node over `git merge-tree --write-tree <base> HEAD` (already canonical in
`scripts/ci/quality-merge-result.sh:222`). When the merge tree equals an already
validated tree, HEAD evidence is reused; otherwise the main baseline is restored and
only integration-delta nodes run (plan E33).

**Ledger identity problem** (plan E31.0/E31.0b): `scripts/hooks/aiad-commit-gate.sh`
records `staged_for_commit` = `git rev-parse HEAD` at invocation, i.e. the **parent**
sha — an event identity, not a content identity. Two commits with identical trees from
the same parent are indistinguishable. Observed consequence: rebasing the gate-passed
P1/P2 commits onto `main` produced two false `enforcement_breach` rows ("no gate_passed
marker within 10 min") because post-commit keyed on the new SHA, while the pre-push
sentinel matched by committer timestamp and let the push through. Direction: add
`tree_sha` (`git write-tree`), `diff_sha` (sha256 of `git diff --cached --binary`) and
`gate_version` as additive ledger fields; evidence stores a `ledger_ref`, never a copy;
AI-review reuse (plan E57) keys on `diff_sha` + model version. A rebase of reviewed
content must then be a HIT. **Status: landing.**

Known limitation: `Scope` base mode uses `--diff-filter=ACMR`, so deletions never widen
scope; `:tree` fingerprints still catch deletions for cached results (plan E35).

## 9. Worktree integration

WOS owns lifecycle and metadata; the substrate owns everything else (EPIC 4 section of
[git-worktree-operating-system.md](git-worktree-operating-system.md)).

**`just wt-new <agent> <purpose>`** writes `tmp/worktrees/<id>/readiness.json`
(schema `prismatic.dev.worktree-readiness/1`): `worktree{id,path,branch,base_branch}`,
`base_sha`, `tree_sha`, `cache{status,artifact,reason,materialization,materialization_ms}`,
`build{private_path,ready}`, `validation{reusable_nodes}`, `next[]`. No `mix` runs at
creation (no deps yet); `cache.status` is `"miss"` until restore is wired (§15).

**`wt env [--export]`** prints exactly what `mix dev.env` answers — same eleven
variables, same order — through the launcher. No bash fallback exists; the test suite
shadows the launcher with a failing stub to prove it.

**`wt status`** renders persisted state plus three git plumbing calls, sub-second, no
compilation. `STATE`, first match wins:

| STATE | Rule |
|---|---|
| `NEEDS_FULL_VALIDATION` | private build dir does not exist |
| `CACHE_CORRUPT_RECOVERABLE` | `readiness.json` reports `cache.status == "corrupt"` |
| `STALE` | build dir but no evidence; tree dirty; newest evidence is for another tree (`tree_sha`/`head_sha` mismatch); newest evidence failed |
| `READY` | clean tree and a passed `merge`/`full` record exists for exactly this tree |
| `PARTIALLY_VALIDATED` | clean tree but only `fast`/`standard` passed for this tree |

**`wt doctor`** adds: launcher present and executable; substrate answers `dev.env`
within 5 s; registry-derived build path equals `dev.env`'s `build_path`; no stray
`<worktree>/_build` or `<worktree>/apps/prismatic_dev/_build` beside the private build
(reported, never deleted). **`wt test <layer>`** maps exactly onto `mix dev.validate`
(`fast`, `standard`, `strict` = `standard --with credo_strict`, `full`).

**Isolated per worktree**: `MIX_BUILD_ROOT=<main>/tmp/worktrees/<id>/_build` (one tree per env),
`PHX_PORT = 4100 + fnv1a32(id) rem 800`, `LIVE_RELOAD_PORT = 5100 + ...`,
`PRISMATIC_TEST_DB_SUFFIX = "_" <> id` (sanitised, ≤ 32 chars), log and cache dirs.
Shared: `MIX_HOME`/`HEX_HOME`. Deps *source* sharing (`MIX_DEPS_PATH`) is an open
decision (plan E15); today each worktree carries ~779 MB `deps/`, ~682 MB of it exla.

## 10. Failure fallback and self-healing boundaries (§62–§63)

**Auto-recovered (derived state only)**: corrupt artifact -> quarantined, recomputed;
stale lock with dead owner on this host -> removed; orphan `tmp/` staging dir with dead
owner -> removed; invalid or unverifiable seed -> discarded, cold path; schema mismatch
-> refused, cold path. **Never touched**: source trees, worktree files, `deps/`, git
history/index/refs, a live process's lock, anything outside `$PRISMATIC_CACHE_ROOT`.

Every miss or rejection names the component, the reason, the fallback and a
reproduction command (plan E64). Example shapes:

```
MISS  beam-build-seed  reason=toolchain changed (otp 27.3 -> 28.0)  fallback=cold compile
      reproduce: mix dev.fingerprint --explain
CACHED FAILURE  node=compile_affected  producer=LOCAL_VALIDATED@host  fp=3f9c...  -> re-running
RESTORE REFUSED  reason=restore_corrupt expected=ab12... actual=cd34...  dest removed
LOCK WAIT  key=beam-build-seed/9e1f...  owner pid 48213 alive on this host  -> no takeover
```

## 11. Performance model and current measurements

Cost classes: O(1), O(delta), O(cone), O(repo). The model's goal is that nothing on the
inner loop is O(repo) once a baseline exists. Machine class for comparable numbers:
12 cores, 24 GB, APFS, Elixir 1.19.0 / OTP 28, 1-min load ≤ 10.

**Measured** (source in brackets; nothing here is estimated):

| Quantity | Value | Source |
|---|---|---|
| `mix deps.get`, fresh worktree, hex cache warm | 5.75 s (216 deps) | plan P1 Evidence |
| `mix dev.validate fast --plan`, cold, root invocation | 4 min 38 s | plan P1 Evidence |
| launcher `dev.fingerprint` from `env -i` | 835 ms | plan E29.0b |
| `dev.fingerprint --explain` from `apps/prismatic_dev` | 1.07 s | plan P2.6 |
| app-only compile of `prismatic_dev` | 13.5 s | plan P1.2 |
| worktree checkout | 12 s, 1.2 GB | baseline |
| commit + push of an unchanged tree | 6x `mix compile`, 3 with `--force` (≈ 11.5 min recompilation), `credo --strict` 3x | plan E4.0 |
| `--force` recompile floor | ≈ 231 s (2 035 files) | `Profiles` D1 |
| docs-only push on the merge-result gate | ~50 min (full `quality-full` in a fresh worktree); gate documents 25–40 min. Observed 2026-08-20: >40 min of it inside `mix quality.gates`, whose `check_dialyzer/0` (`apps/prismatic/lib/mix/tasks/quality/gates.ex:211`) runs `mix dialyzer` over the umbrella — a step already in the failure baseline. Since `95cf941178` baselined steps are skipped in differential mode; the next docs-only push took ~25 min | turnaround model T11; audit-validation-ci; plan E33.0 |
| full commit gate | 15–25 min anecdotal, dominated by AI review | baseline |
| materialization strategy | `:clone` (APFS) | cache README |
| disk | 85 GB across 41 worktrees; `_build` 0.8–1.1 GB, `deps` ~779 MB each | baseline; deps audit |

The differential merge-result gate on `main` (#1930) already skips against a baseline
failure list; the substrate replaces the cold rebuild behind it (§8, T13).

**Targets** (S1–S12, proposed; the verbatim §5 bands were not found in the repository —
see the ASSUMPTION note in the turnaround model):

| SLO | Target |
|---|---|
| S1 create / S2 time-to-ready | ≤ 15 s / ≤ 60 s warm; cold bootstrap of a new main sha ≤ 15 min, once |
| S3 plan / status without compile | ≤ 2 s / ≤ 1 s |
| S4 / S5 FAST leaf / core change | ≤ 30 s / ≤ 5 min |
| S6 no-op FAST re-run | ≤ 5 s, 0 modules, 0 expensive nodes |
| S7 pre-commit (excl. AI review) | ≤ 2 min; AI review reused on identical diff |
| S8 / S9 pre-push no delta / merge-result | ≤ 1 min / ≤ 15 min, baseline restored not rebuilt |
| S10 / S12 concurrency / disk | both READY ≤ 60 s, no shared writable `_build`; < 50 MB unique blocks at T5 |

Harness and scenarios A–O: [epic7-bench-design.md](tooling-consolidation/epic7-bench-design.md) (`mix dev.bench` — landing, E7.1).

## 12. Multi-machine boundary (§48)

Identity and transport are separate layers. Identity (fingerprint components, keys,
manifests, trust levels, checksums) is already machine-independent by construction:
no absolute paths, no timestamps, toolchain as an explicit component. Transport does
not exist and is not planned inside this program: there is no networking, no daemon,
no remote cache (plan E49, E71).

A future transport **must**: move artifacts as opaque `(kind, key, manifest, payload)`
tuples; verify checksum and manifest schema on arrival exactly as a local restore does;
preserve the producer trust level, never upgrade it; stage into `tmp/` and publish by
the same atomic rename. It **must not**: compute or rewrite keys; treat a manifest as
executable; extract archives over the cache root; bypass path containment; select by
"latest" (selection is exact fp -> exact base commit -> nearest compatible ancestor ->
deps-only -> cold, plan E22).

## 13. Diagnostics cheat-sheet

All via the launcher (`scripts/dev/prismatic-dev`, `pdev` below):

| Question | Command |
|---|---|
| Which build input changed? | `pdev dev.fingerprint --explain` (`--env test`, `--format json`) |
| What env does this worktree resolve to? | `pdev dev.env` / `--export` / `--format json` |
| Is the artifact there and intact? | `pdev dev.cache lookup --kind beam-build-seed --key <k> --format json`; `pdev dev.cache verify ...` |
| Why a miss? | `Prismatic.Dev.Cache.explain_miss/4` (per-component changed/unchanged); `mix dev.cache explain` CLI — landing, plan P3.7/E36 |
| Cache health | `pdev dev.cache doctor quick` / `deep` / `repair` |
| What would GC do? | `pdev dev.cache gc --max-bytes N` (dry run; `--execute` to evict) |
| What will validation run, and why? | `pdev dev.validate <profile> --plan --explain` |
| Worktree state | `just wt-status [--format json] [--no-fingerprint]`, `just wt-doctor` |
| Benchmarks | `mix dev.bench list` — landing (plan E7.3) |

## 14. Claude Code fast path

```bash
just wt-new claude <task>                       # worktree + readiness.json (T1)
cd ../prismatic-worktrees/claude-<task>-*
source scripts/worktree-env.sh                  # facade over `wt env --export` (T2)
just wt-claim apps/<path>                       # declare scope
just wt-status                                  # expect NEEDS_FULL_VALIDATION or READY
# edit
scripts/dev/prismatic-dev dev.validate fast --context developer      # T8 (or: just wt-test fast)
just wt-doctor                                  # overlap + substrate checks
# commit via /commit (gate runs in the background; never --no-verify)
git ls-remote origin <branch> | cut -f1; git rev-parse HEAD           # T12: must match
```

Never: root `mix dev.*`, a shared writable `_build`, a second env/cache/validation
implementation beside the canonical one.

## 15. Known gaps (honest)

| Gap | Plan step |
|---|---|
| Fingerprint -> cache wiring: nothing calls `Cache.lookup/restore` with a `build_seed_key`; `wt new` always reports `cache.status = "miss"` | P3.7, P4.2, E29.1 |
| Relocation rewrite of `compile.elixir` cache_key / `compile.erlang` / symlinks (§6) | P3.10, E13.3 |
| Result-cache wiring into `Executor` (`:reused` status, per-node `key` in evidence schema `/2`) | E31.1, E34 |
| Hook integration: pre-commit still runs `mix check.precommit --force`; pre-push still runs `quality-merge-result.sh` cold (`quality-full.sh` delegation deferred from P1.4) | E31–E33 |
| Ledger `tree_sha`/`diff_sha`/`gate_version`; AI-review reuse by diff identity | E31.0, E57 |
| Trust policy per execution context; build-env vars and native sub-fingerprint in toolchain | E16.3, E9.3, E10.2 |
| CI executors calling `mix dev.validate` (CI quota exhausted; local execution is the evidence) | P5 |
| Runner: bounded concurrency, single-flight, load adaptation | E18, E26–E28 |
| `mix dev.bench`, `mix dev.cache explain`, telemetry events | E7, E36, E38 |
| Deps source sharing (`MIX_DEPS_PATH`, exla cache dedup); sediment deletion; verbatim §5 SLO bands | E15, P6, E6.1 |
