# EPIC 7 `apps/prismatic_dev` Divergence Audit
Read-only. No repository file was modified. Canon reference:
`/Users/korczis/dev/prismatic-worktrees/claude-epic7-turnaround-20260820-172247/apps/prismatic_dev`
(git log: `342d0379` EPIC7 bench harness, `ffb2f0f8` wt OS, `9d518bf6` EPIC 3 cache/store,
`1ea30b64` EPIC 2 env/fingerprint, `84a24dd7` EPIC 1 validation graph — this is exactly
what has landed as of this read.)

12 agent worktrees under `.claude/worktrees/agent-*` still hold uncommitted
`apps/prismatic_dev` content (all `?? apps/prismatic_dev/` except
`agent-ad50920ff2d36934a`, which is `git add`-staged `A`):
a1d7ac152d7f14de6, a4e47b4af37a6325b, a5aa0148b5404a3c0, a7f21ae89fad56d8f,
a22d6ab0c3d907b46, a57cc3f834d526c8b, a971c3a7cebc5e08d, a4952a6bc210d56b2,
a75852f7c4b8beed8, aa88a9f1f04262e60, ad50920ff2d36934a, aee937dd25c7fb7fd.

## Prior review's specific findings — status

**Still OPEN, not landed.** Checked directly against canon's current file content:

- `Cache.Store.list/1` (kind-scoped): canon `store.ex:148` has only `list/0`
  (`@spec list() :: [{String.t(), String.t()}]`). Confirmed absent from canon
  — `agent-a75852f7c4b8beed8`'s `store.ex` is the one worktree that is
  byte-identical to canon (checksum `dfbf844e`) and it does NOT have `list/1`
  either. **7 of the remaining 11 worktrees** independently add `list/1`
  (kind-scoped, `@spec list(String.t()) :: [String.t()]`) with a
  **word-for-word identical** body: `a4e47b4af37a6325b`, `a7f21ae89fad56d8f`,
  `a22d6ab0c3d907b46`, `ad50920ff2d36934a`, `aee937dd25c7fb7fd` add it onto an
  otherwise-stale pre-EPIC-3 `store.ex` (see finding #1); `a22d6ab0c3d907b46`
  adds it onto canon's current base. No conflicting-signature risk on this
  function specifically — safe to graft once its host `store.ex` generation
  is resolved (finding #1).
- `Cache.ResultCache.latest/1`: canon `result_cache.ex` has no `latest/1` (only
  `get/3`). Confirmed absent. **3 worktrees** (`a1d7ac152d7f14de6`,
  `a22d6ab0c3d907b46`, `ad50920ff2d36934a` — the "reuse cluster") add it,
  byte-identical across all three.
- `:inputs` struct field on `ResultCache`: canon's `defstruct` (line 30) has no
  `:inputs` key. Confirmed absent. Same 3-worktree reuse cluster adds
  `inputs: %{}` (default), a `stringify_keys/1` normalizer, and an
  `:invalid_inputs` validation clause — identical across all three.

So the prior review was accurate: these are real, still-open extensions, not
yet reconciled with canon, proposed consistently by one 3-worktree cluster.
They are additive (new field with a default, new arity) and pose low risk in
isolation, but depend on the unlanded `Validation.Reuse`/`NodeFingerprint`
epic (see below) as their only caller, so they cannot land alone without also
landing that caller or leaving dead code.

## Two large unlanded feature clusters found

### Cluster A — "Seed" (build-seed publish/select/restore), 6 worktrees
`a4e47b4af37a6325b`, `a7f21ae89fad56d8f`, `a22d6ab0c3d907b46`, `a57cc3f834d526c8b`,
`ad50920ff2d36934a`, `aee937dd25c7fb7fd`. Adds `lib/prismatic_dev/seed/{event,provenance,
publish,relocate,restore,select,symlinks}.ex`, `lib/mix/tasks/dev.seed.ex`,
`test/support/seed_fixture.ex` and matching tests. None of this exists in canon.

### Cluster B — "Reuse" (result-cache-backed validation-node reuse), 3 worktrees
`a1d7ac152d7f14de6`, `a22d6ab0c3d907b46`, `ad50920ff2d36934a`. Adds
`lib/prismatic_dev/validation/{node_fingerprint,reuse,trees}.ex` plus tests, and
rewrites `validation/node.ex`, `validation/executor.ex`, `cache/store.ex` (list/1),
`cache/result_cache.ex` (latest/1, :inputs) to match. **This rewritten
`node.ex`/`executor.ex` is what canon has ALREADY landed byte-for-byte** — the
other 8 worktrees still carry the pre-Cluster-B `node.ex`/`executor.ex`, now
stale. `a22d6ab0c3d907b46` and `ad50920ff2d36934a` belong to BOTH clusters A and B.

## Ranked findings

### 1. [CRITICAL — silent logic divergence] `Store.install/3` claim protocol: 3 worktrees carry a proven-unsafe visibility protocol; canon has already replaced it
Files: `apps/prismatic_dev/lib/prismatic_dev/cache/store.ex` in
`agent-a1d7ac152d7f14de6`, `agent-a4952a6bc210d56b2`, `agent-aee937dd25c7fb7fd`
(near-identical to each other) vs. canon (and `agent-a75852f7c4b8beed8`, which
already matches canon exactly, checksum `dfbf844e`).

- Canon's protocol (landed in EPIC 3, `9d518bf6`): claim via `File.mkdir(dest)`
  (fails on ANY existing dir, empty or not), then two-phase rename
  (`payload` then `manifest.json`), lookup keyed on
  `File.regular?(manifest_path)`, plus a post-copy `verify_destination/3`
  re-hash against the manifest checksum, plus `inside?/2` exact-segment
  symlink-containment check.
- The 3-worktree version: claim via a single `File.rename(staging, dest)`,
  relying on `rename` failing when `dest` already exists — but **POSIX
  `rename` succeeds silently onto an EMPTY existing directory**. Canon's own
  code comment states this exact bug was found and fixed by review
  ("a review proved it by renaming onto an empty artifact dir"). Lookup is
  keyed on `File.exists?/File.dir?(artifact_dir)`, so an empty
  interrupted-claim directory reads as a permanent, un-recoverable
  `{:ok, :already_published}` false-positive with no path to ever republish.
  Also carries the symlink-containment bug
  `String.starts_with?(resolved, root <> "/")` (a string-prefix check canon
  replaced with exact `Path.split` segment comparison after a review caught
  `/cache/payload-evil` being accepted for root `/cache/payload`).
- **Compiles fine, passes silently in isolation, behaves wrong under
  concurrency/interruption** — the highest-risk category in this audit.
  Canon added a regression test for exactly this
  (`apps/prismatic_dev/test/prismatic_dev/cache/store_test.exs`, describe
  block `"immutability under rename semantics"`) that does not exist in any
  of the 3 stale worktrees; run against their `store.ex` it would fail.
- **Resolution**: canon's `store.ex` is authoritative. Discard the 3
  worktrees' `store.ex`/`gc.ex`/`lock.ex`/`env.ex` bodies entirely — they
  predate the EPIC-3 hardening pass — and re-apply only their genuinely new,
  independent work (see #2, #5, #6 below) on top of canon's current file.

### 2. [HIGH — conflicting signature change] `Fingerprint.compute/2` return shape: 1 worktree changed `t()` → `{:ok, t()} | {:error, term()}`, 11 others (incl. canon) kept `t()`
Files: `apps/prismatic_dev/lib/prismatic_dev/fingerprint.ex` in
`agent-a57cc3f834d526c8b` only.
- Every other worktree and canon: `@spec compute(String.t(), atom()) :: t()`.
- `a57cc3f834d526c8b` alone rewrote `dependencies/1`, `compile_config/2`,
  `project/1`, `source_tree/1`, `compute/2` to all return
  `{:ok, _} | {:error, {tag, path, posix}}`, propagating any non-`:enoent`
  file-read or git failure instead of silently degrading to `nil`/empty
  content — a real, well-reasoned bug fix (a degraded fingerprint component
  is currently indistinguishable from a legitimately empty one, which is
  dangerous for build-seed reuse decisions).
- This worktree **self-consistently updated every one of its own callers**:
  `bench.ex` (now `case Fingerprint.compute(...) do`), `mix/tasks/dev.fingerprint.ex`
  (`with {:ok, fingerprint} <- ...`), `seed/publish.ex`, `seed/restore.ex`,
  `seed/select.ex` (all `{:ok, fp} <- Fingerprint.compute(...)`), and its own
  `test/mix/tasks/dev.env_test.exs` / `fingerprint_test.exs`. It is internally
  coherent — the risk is entirely at the inter-worktree merge boundary.
- **Concrete hazard**: if this worktree's `seed/publish.ex` or `seed/select.ex`
  (Cluster A) were grafted onto canon's `fingerprint.ex` (or vice versa) without
  reconciling, the `with {:ok, fp} <- Fingerprint.compute(...)` clause would
  never match a bare `%Fingerprint{}` return, silently falling through to
  the `with`'s implicit `{:error, ...}` path (`Fingerprint.compute/2` returning
  a struct is not `{:ok, _}`) — every Cluster-A seed operation would return
  a spurious error instead of running. **This compiles cleanly and fails at
  runtime on the very first call.**
- **Resolution**: this is a genuine improvement worth landing, but it must
  land as ONE atomic change: `fingerprint.ex` + all 5 of its callers across
  whichever cluster is merged first. Recommend landing Cluster A (Seed) using
  the OTHER 5 worktrees' bare-`t()`-based `publish.ex`/`select.ex`/`restore.ex`
  first (matches canon's current `Fingerprint`), then applying
  `a57cc3f834d526c8b`'s tuple-returning rewrite as a **separate, dedicated**
  follow-up pass that touches `fingerprint.ex` and re-adapts the just-landed
  seed callers together, not interleaved.

### 3. [HIGH — conflicting signature change] `Seed.Publish.publish/4` locking: 3 mutually different implementations across the 6 Cluster-A worktrees
File: `apps/prismatic_dev/lib/prismatic_dev/seed/publish.ex`.
- `a4e47b4af37a6325b` / `a7f21ae89fad56d8f` / `ad50920ff2d36934a` (3-way
  identical): no caller-side lock; relies on `Store.install/3`'s own
  per-key lock; module doc explicitly states "this module never locks itself"
  to avoid deadlocking against that install lock.
- `a22d6ab0c3d907b46`: adds a `:lock_timeout_ms` option threaded through to a
  new `Store.install/4`, still relying on `Store`'s lock (compatible in
  spirit with the first group, but a different arity — needs
  `Store.install/4` from the same worktree, see #4).
- `aee937dd25c7fb7fd`: introduces its OWN caller-side lock via
  `Prismatic.Dev.Cache.Lock.with_lock/3` wrapping `stage_and_publish/4`,
  contradicting the other groups' explicit "never locks itself" design
  rationale (double-locking risk if ever combined with a `Store.install`
  that also locks the same key — canon's `Store.install/3` DOES take the key
  lock, so grafting `aee937dd25c7fb7fd`'s `publish.ex` onto canon's `store.ex`
  as-is would self-deadlock on every publish).
- `a57cc3f834d526c8b`: uses `{:ok, fp} <-` (see #2) — same file also differs
  on the `Fingerprint` return-shape axis, independent of the locking axis.
- **Resolution**: `aee937dd25c7fb7fd`'s caller-side-lock design must NOT be
  grafted onto canon's `store.ex` without removing `Store.install/3`'s
  internal lock or removing `Lock.with_lock` from `publish.ex` — pick one
  layer. Recommend the `a4e47b4af37a6325b`/`a7f21ae89fad56d8f` version (no
  caller-side lock) as the merge base, since it matches canon's actual
  `Store.install/3` locking model as landed; then graft `a22d6ab0c3d907b46`'s
  `:lock_timeout_ms` option (a clean superset) on top once `Store.install/4`
  is added to canon.

### 4. [MEDIUM — conflicting signature change] `Store.install/3` vs `install/4`: `a22d6ab0c3d907b46` alone adds an `opts` parameter
File: `apps/prismatic_dev/lib/prismatic_dev/cache/store.ex`, private
`install/3`→`install/4` in `agent-a22d6ab0c3d907b46` only (the other Cluster-A/B
worktrees keep `install/3`). Purely additive/threading-only change: adds
`:lock_timeout_ms` support and a new `{:error, {:lock, :timeout}}` return
case, distinguishable from every other install failure — low risk, but must
land together with `publish.ex`'s matching call-site update from the same
worktree (see #3) since the arity changed.

### 5. [MEDIUM — safe superset, but stale relative to canon's own hardening] `Store.delete/2` → `delete/3` checksum-guarded eviction
File: `apps/prismatic_dev/lib/prismatic_dev/cache/store.ex`,
`agent-a4e47b4af37a6325b` only. Adds `delete/3` with an `expected_checksum`
guard against a GC/publish TOCTOU race (GC decides to evict based on a
point-in-time read; a concurrent publish can replace the artifact before the
unguarded `rm_rf` runs). This is real, valuable, and independent of the
claim-protocol fix in #1 — but it is written on top of the SAME stale
pre-EPIC-3 `install/3` body as the #1 cluster (checksum `56220769`, not
`dfbf844e`). **Resolution**: rebase this `delete/3` addition onto canon's
current `store.ex`, not onto this worktree's own stale base — the underlying
`Lock.with_lock` and `read_manifest` calls it uses are unaffected by the
claim-protocol difference, so the port should be mechanical.

### 6. [MEDIUM — real bug canon already fixed; do NOT graft this worktree's version] `Env` git-common-dir expansion
File: `apps/prismatic_dev/lib/prismatic_dev/env.ex`. All Cluster-A/B worktrees
except `a75852f7c4b8beed8` carry
`main_root = common_dir |> Path.expand(repo_root) |> Path.dirname() |> canonical()`.
Canon (with an explanatory comment) has
`main_root = common_dir |> Path.expand(cwd) |> Path.dirname() |> canonical()`.
`git --git-common-dir` prints a path relative to git's `cwd`, not to
`repo_root`; expanding against `repo_root` "walked two levels above the
repository and invented a foreign main root" (canon's own comment,
verified true for the standard `apps/prismatic_dev` subdir case). This is
**stale-and-superseded**: every worktree still holding the old `repo_root`
expansion should discard it, not merge it.

### 7. [MEDIUM] `Lock.held_for_gc?/2` and `GC` plan fields (`over_budget`, `pinned_bytes`): stale in the same 3 worktrees as #1
Files: `apps/prismatic_dev/lib/prismatic_dev/cache/lock.ex`,
`cache/gc.ex` in `a1d7ac152d7f14de6`, `a4952a6bc210d56b2`, `aee937dd25c7fb7fd`.
Canon added cross-host stale-lock detection (`held_for_gc?/2`, 24h grace
period for locks left by a different host, since `kill -0` cannot probe a
remote pid) and `over_budget?`/`pinned_bytes` reporting in the eviction plan.
The 3 worktrees still call `Lock.held?/2` from GC and lack both fields.
Stale-and-superseded — no action needed beyond not regressing canon.

### 8. [LOW — safe superset, self-contained] `Node.class` gains `:git_policy`; `NodeFingerprint`/`Reuse`/`Trees` (Cluster B)
Files: `validation/node.ex`, `validation/executor.ex`,
`validation/node_fingerprint.ex`, `validation/reuse.ex`, `validation/trees.ex`
— **already landed in canon exactly as authored** by the 3-worktree Cluster B
(checksums identical). `executor.ex`'s `failure_status/1` was correctly
widened from an exhaustive 2-clause match
(`%Node{class: :advisory}` / `%Node{class: :blocking}`, which would
`FunctionClauseError` on any third atom) to
`%Node{class: :advisory}` / catch-all `%Node{}`, and the blocking-check
in `Graph`/`Executor` was changed from `class == :blocking` to
`class != :advisory` — both correctly account for the new `:git_policy`
value. Verified `evidence.ex`, `profiles.ex`, `dev.validate.ex`,
`node_test.exs`, `executor_test.exs` are untouched (byte-identical) by this
cluster, so no other exhaustive-match site was missed. **No action needed —
already resolved correctly.**

### 9. [LOW] `Cache` facade delegates to unlanded `Seed.*` + `Store.list/1`
File: `apps/prismatic_dev/lib/prismatic_dev/cache.ex` — the 8-worktree common
variant (all Cluster-A worktrees) adds `list/1`, `seed_publish/2`,
`seed_select/2`, `seed_explain/2`, `seed_restore/2` `defdelegate`s. Clean
superset; currently dead/uncompilable stub if landed alone since it
`alias`es `Prismatic.Dev.Seed` before that namespace exists anywhere in
canon. Land together with Cluster A.

### 10. [LOW] `Manifest`/`ResultCache` seed-provenance fields
File: `apps/prismatic_dev/lib/prismatic_dev/cache/manifest.ex` — Cluster A
adds optional `build_root`/`seed` keys with `nil` defaults and
`optional_string/2`/`optional_seed/1` validators; correctly optional so
existing (non-seed) artifacts are unaffected. Superset-adds-only, safe to
graft with Cluster A. `cache/result_cache.ex`'s trivial `result_file/1`
helper-extraction refactor in `a4952a6bc210d56b2` (checksum `f2a9b0ee`) is
behaviourally identical to canon — cosmetic only, discard as redundant.

### 11. [LOW] `Seed.Publish`/`Select`/`Restore` internal logic differences unrelated to #2/#3
- `select.ex`: `a57cc3f834d526c8b` extracts a `fetch_fingerprint/3` helper
  that accepts an already-computed `%Fingerprint{}` via `opts[:fingerprint]`
  (avoiding a redundant recompute when `Restore.restore/2` already has one) —
  a real optimization, but entangled with its #2 tuple-return rewrite; the
  other 5 worktrees compute unconditionally via `Keyword.get_lazy`. Worth
  reharvesting once #2 is resolved.
- `restore.ex`: only the `Fingerprint.compute` call-site axis (#2) differs;
  otherwise identical across all 6 Cluster-A worktrees.

### 12. [INFORMATIONAL — no risk] Isolated, not-yet-wired additions
- `apps/prismatic_dev/lib/prismatic_dev/cache/materialize/probe.ex` and
  `lib/prismatic_dev/fingerprint/native_toolchain.ex` (`agent-a75852f7c4b8beed8`
  only, otherwise this worktree's `store.ex`/`cache.ex`/`manifest.ex` are
  already canon-identical): explicitly self-documented as standalone,
  "not yet wired into `Fingerprint`" — their only callers are the same
  worktree's own `dev.fingerprint.ex --native` flag and `dev.cache.ex`,
  a clean additive opt-in. Safe to graft as-is.
- `apps/prismatic_dev/lib/prismatic_dev/acceptance_marker.ex`
  (`agent-ad50920ff2d36934a` only): explicitly "no production code depends
  on this module" per its own moduledoc. Zero risk, trivial to graft or drop.

## Test-file contradiction check (finding: none found)
Checked `node_test.exs`, `executor_test.exs`, `graph_test.exs`,
`scope_test.exs`, `evidence_test.exs`, `profiles_test.exs`,
`parity_scenarios_test.exs`, `dev.env_test.exs`, `store_test.exs` for
assertions that would silently pass against one worktree's implementation
but contradict another's. The only near-miss is `store_test.exs`'s
`"immutability under rename semantics"` describe block (#1): it does not
exist in the 3 stale worktrees, so there is no silently-passing-stale-test
risk — the test is simply absent there, and would fail loudly (correctly)
if pointed at their `store.ex`. `parity_scenarios_test.exs` is identical and
present in all 12 worktrees (landed with EPIC 1) — common ground, no risk.

## Recommended merge order
1. Land **Cluster A (Seed)** using `a4e47b4af37a6325b`'s or `a7f21ae89fad56d8f`'s
   `publish.ex`/`select.ex`/`restore.ex` (no caller-side lock, bare-`t()`
   `Fingerprint.compute`) as the base — these match canon's current
   `Store.install/3` and `Fingerprint.compute/2` exactly. Bring `cache.ex`,
   `manifest.ex` supersets along (#9, #10).
2. Separately, apply `a4e47b4af37a6325b`'s `Store.delete/3` checksum-guard
   (#5) rebased onto canon's current `store.ex` (NOT onto its own stale base).
3. Separately, evaluate `a57cc3f834d526c8b`'s `Fingerprint.compute/2` →
   `{:ok, t()} | {:error, term()}` rewrite (#2) as one atomic change touching
   `fingerprint.ex` + `bench.ex` + `dev.fingerprint.ex` + the just-landed
   `seed/{publish,restore,select}.ex` + their tests together.
4. Discard, do not merge: the 3-worktree stale `store.ex`/`gc.ex`/`lock.ex`/
   `env.ex` cluster (#1, #6, #7) — canon has already superseded all of it.
   Discard `aee937dd25c7fb7fd`'s caller-side `Lock.with_lock` design in
   `publish.ex` (#3) as incompatible with canon's `Store`-internal locking.
5. Cluster B (`Reuse`/`NodeFingerprint`/`Trees`, and the `Store.list/1` +
   `ResultCache.latest/1`/`:inputs` extensions) is already fully compatible
   with canon's landed `node.ex`/`executor.ex` — land it next with no
   further reconciliation needed against those two files. Reconcile only
   against whatever `store.ex`/`result_cache.ex` state Cluster A leaves
   behind (arity/field additions, not conflicting).
6. Land `a75852f7c4b8beed8`'s `--native` probe additions (#12) any time —
   fully independent.
