# Target Capability Model — Prismatic Dev Substrate


**Program invariant**:

```
ONE OPERATION → ONE IMPLEMENTATION → MANY EXECUTION CONTEXTS
```

Execution contexts: human developer · Claude Code · Codex · git worktree · pre-commit ·
pre-push · local CI · local GitLab runner · GitLab CI · deployment pipeline.

**Structural invariant**: modular internals + one public operational surface + no parallel
implementations. The substrate lives in `apps/prismatic_dev` (pure-stdlib umbrella app,
compilable in seconds, no Phoenix/Ecto deps) exposed via `mix dev.*` tasks, with `just` and
shell wrappers as thin UX aliases only.

---

## Capability 1: Env (environment resolution)

**Responsibility**: One deterministic resolver of execution-environment identity.

**Inputs**: repository root, worktree identity, branch, base SHA, current SHA, execution
context (`developer|precommit|prepush|local-ci|gitlab-ci`), requested MIX_ENV, toolchain
(Elixir/OTP/OS/arch), requested services.

**Outputs**: resolved environment description — repo root, worktree id/path, `MIX_ENV`,
`MIX_BUILD_PATH`, `MIX_DEPS_PATH`, cache root, artifact root, test-DB identity, ports,
toolchain fingerprint, CI compatibility variables. Machine-readable (JSON) and shell-eval
(`--export`) forms.

**Invariants**:
- Same inputs → same resolved environment (deterministic).
- Distinguishes repository identity / worktree identity / source identity / compile identity /
  runtime identity / service identity / CI identity.
- Never writes into a worktree it does not own.

**Absorbs** (current implementations): `scripts/worktree-env.sh` env derivation,
`scripts/wt/lib.sh` env math (ports, build paths), `scripts/ci/local-ci-env.sh`,
`local-gitlab-ci.sh` inline `MIX_BUILD_PATH`/`MIX_DEPS_PATH` fallbacks, ad-hoc
`git rev-parse --show-toplevel` sites across scripts.

**Forbidden**: validation semantics, cache policy, git mutations.

## Capability 2: Worktree (session lifecycle)

**Responsibility**: isolation, ownership/claims, concurrency safety, lifecycle
(create/doctor/sync/merge/remove/prune). WOS stays; it stops privately owning build/cache/
validation/environment semantics and delegates to Env/Cache/Validation.

**Inputs**: agent, purpose, base ref. **Outputs**: registered worktree with metadata,
claims ledger entries.

**Invariants**: no two worktrees share a writable `_build`; claims prevent HIGH-RISK path
overlap; metadata records cache seed provenance.

**Absorbs**: `scripts/wt/**` (KEEP as orchestrator, MERGE its private build/test semantics
into Validation/Cache), hooks 53/54 policy checks (stay policy).

**Forbidden**: defining what "fast"/"standard" validation means; owning cache keys.

## Capability 3: Scope (changed-file / affected-app resolution)

**Responsibility**: One deterministic, conservative resolver from (base tree, current tree,
staged/unstaged mode) → changed files → affected umbrella apps + selected gates, with recorded
WHY per selection.

**Invariants**: conservative — root `mix.exs`/`mix.lock`/`config/**` changes expand to ALL;
unknown paths expand rather than silently omit; identical algorithm for hooks, local CI and
remote CI.

**Absorbs**: `git diff --cached --name-only` in `.githooks/pre-commit` + `quality-fast.sh`,
`check.doctrines --changed` internal scoping, `wt test standard` "changed apps" logic,
merge-base computations in `quality-merge-result.sh` and pre-push hooks.

**Forbidden**: running validation itself; caching.

## Capability 4: Fingerprint (identity substrate — EPIC 2 authority)

**Responsibility**: The single cache-key algorithm. Compile identity =
schema ⊕ OS/arch ⊕ OTP exact ⊕ Elixir exact ⊕ MIX_ENV ⊕ mix.lock SHA256 ⊕ root mix.exs ⊕
compile-time config inputs ⊕ per-app mix.exs hashes ⊕ compiler options ⊕ relevant env vars ⊕
(for build seeds) base commit tree identity. Validation-node identity = node implementation
version ⊕ relevant input file hashes ⊕ toolchain ⊕ scope.

**Invariants**: SAME relevant inputs → SAME fingerprint; DIFFERENT compile-relevant inputs →
DIFFERENT fingerprint; no second key algorithm anywhere (replaces `deps_need_update()` in
`local-gitlab-ci.sh`, mix.lock hashing in `.gitlab-ci/scripts/cache-manager.sh`, GitLab YAML
cache keys).

**Forbidden**: storage, transport, policy.

## Capability 5: Cache/Artifact (content-addressed store)

**Responsibility**: Immutable content-addressed artifact store outside worktrees
(`~/.cache/prismatic/`): builds (main `_build` seeds), deps, validation results, PLTs, assets,
metadata, locks. Restore = verify fingerprint + integrity → materialize privately
(APFS `clonefile`/`cp -c` preferred, safe copy fallback) → private writable state.
Publish = trust-gated, tmp+atomic-rename, never overwrite an existing key with different bytes.
GC with dry-run, pins, active-lock safety. Corruption → quarantine + rebuild (cache is
acceleration, not authority).

**Absorbs**: `.gitlab-ci/scripts/cache-manager.sh` (age-based `_build`/deps purging —
superseded), `.local-ci/cache/*` handling in `local-gitlab-ci.sh`, per-worktree cold-build
policy in WOS.

**Forbidden**: product runtime caches (ETS/DETS/Cachex — out of scope), implicit trust of
remote artifacts without fingerprint+integrity verification.

## Capability 6: Validation (canonical DAG — EPIC 1 authority)

**Responsibility**: THE validation model. Nodes with id, prerequisites, scope applicability,
command, fingerprint inputs, blocking/advisory class, failure classification, evidence.
Profiles as composition: `FAST ⊂ STANDARD ⊂ MERGE ⊂ FULL ⊂ RELEASE`. PRECOMMIT/PREPUSH are
execution contexts (policies binding a context to a profile), not alternate implementations.

**Absorbs** (the five parallel implementations measured in this audit):
1. `mix.exs` aliases `check.fast`/`check.precommit`/`check.ci`/`check.strict` (+ deprecated
   `precommit`, `pre.commit`, `quality`, `ci`);
2. `scripts/ci/quality-fast.sh` / `quality-full.sh` / `quality-merge-result.sh`;
3. `.githooks/pre-commit` layered gate sequence (grep layer → `mix check.precommit` → OSINT
   conditional tests → AI gate → CZE/BURL/CDUP);
4. `scripts/wt/operations.sh::wt_test` layers `fast|standard|strict|full|ui`;
5. `scripts/ci/local-gitlab-ci.sh` profiles `quick|quality|test|full` + GitLab YAML job
   sequences.

**Invariants**: no caller may privately redefine profile meaning; node result identity is
explicit (EPIC 3 cacheable); merge-result validation preserves the worktree-identity assertion
from `quality-merge-result.sh` (#1929) and the differential/ratchet semantics (#1930).

**Forbidden**: policy-only hook concerns (bypass protection, commit-message rules, worktree
ownership) — those remain in hooks.

## Capability 7: Runner (bounded execution)

**Responsibility**: Execute a validation plan with bounded concurrency on available machine
resources; never spawn duplicate umbrella builds in parallel; expose per-node timing and
resource usage.

**Absorbs**: `local-gitlab-runner.sh` orchestration, hook-executor parallelism (if wired),
implicit serial execution in quality scripts.

**Forbidden**: redefining node semantics; unbounded parallelism.

## Capability 8: Services (test infrastructure provisioning)

**Responsibility**: Postgres/Meilisearch/etc. availability + isolated identities (test DB
suffix, ports) for a given execution context. Readiness checks prove auth, not just TCP
(`wait-for-postgres.sh` lesson, #1951).

**Absorbs**: `scripts/ci/local-ci-services.sh`, `wait-for-postgres.sh`, GitLab `services:`
stanzas (remote CI keeps provisioning; readiness semantics stay repository-owned).

## Capability 9: Telemetry (evidence)

**Responsibility**: Machine-readable execution records — profile, plan, scope, node durations,
cache hits/misses by reason, bytes restored/published, estimated saved wall time, failures with
local reproduction command. Written outside tracked history (no noisy tracked reports).

**Absorbs**: ad-hoc PASS/FAIL counters in quality scripts, `.aiad/audit/*.jsonl` gate ledger
timing (ledger itself is policy, stays), `local-gitlab-ci.sh` log dirs.

## Capability 10: Docs (single authority)

**Responsibility**: One canonical document per capability; existing docs link, never copy.
Drift verdicts live in `canonicalization-matrix.json` (`kind: doc`).

---

## Anti-goals

- **No god-module**: capabilities are separate modules with contracts; `mix dev.*` is the one
  public surface.
- **No new wrapper** may be introduced if it merely replicates an existing capability
  (EPIC 6 gate).
- **No parity checking as a process** — parity is made architecturally unbreakable by having
  one implementation; the EPIC 5 parity test compares semantic node plans across contexts,
  not scripts.
