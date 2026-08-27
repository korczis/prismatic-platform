# EPIC 7 — Reality Recovery (E3)

**Written**: 2026-08-22 · **Worktree**: `claude-epic4-wos-consolidation-20260821-192140`
**Method**: every command below was run for real in this pass; output is
pasted verbatim, not summarized. The capability table (E3.2) is re-derived
by reading the actual `.ex` source files in this worktree — it is **not**
copied from the plan's Phase P table. Where this pass's findings confirm
Phase P's claims, that is stated with a fresh citation; where they differ,
the difference is stated explicitly, per the task's own instruction.

---

## E3.1 — Captured identity evidence

### `pwd`

```
/Users/korczis/dev/prismatic-worktrees/claude-epic4-wos-consolidation-20260821-192140
```

### `git status`

```
On branch wt/claude/epic4-wos-consolidation/20260821-192140
Changes to be committed:
  (use "git restore --staged <file>..." to unstage)
	modified:   apps/prismatic_dev/lib/prismatic_dev/cache/result_cache.ex
	modified:   apps/prismatic_dev/lib/prismatic_dev/validation.ex
	modified:   apps/prismatic_dev/lib/prismatic_dev/validation/evidence.ex
	modified:   apps/prismatic_dev/lib/prismatic_dev/validation/graph.ex
	modified:   apps/prismatic_dev/lib/prismatic_dev/validation/node.ex
	new file:   apps/prismatic_dev/lib/prismatic_dev/validation/node_fingerprint.ex
	new file:   apps/prismatic_dev/lib/prismatic_dev/validation/reuse.ex
	modified:   apps/prismatic_dev/lib/prismatic_dev/validation/scope.ex
	new file:   apps/prismatic_dev/lib/prismatic_dev/validation/trees.ex
	modified:   apps/prismatic_dev/test/prismatic_dev/validation/evidence_test.exs
	new file:   apps/prismatic_dev/test/prismatic_dev/validation/node_fingerprint_test.exs
	new file:   apps/prismatic_dev/test/prismatic_dev/validation/reuse_test.exs
	new file:   apps/prismatic_dev/test/prismatic_dev/validation/trees_test.exs
	modified:   docs/development/tooling-consolidation/2026-08-20-epic7-turnaround-implementation-plan.md

Untracked files:
  (use "git add <file>..." to include in what will be committed)
	docs/development/tooling-consolidation/epic7-p5-ci-audit.md
```

This staged state belongs to the concurrent agent named in this task's own
briefing (integrating `apps/prismatic_dev/lib/prismatic_dev/validation/*.ex`
in this same worktree). It was left untouched by this pass — no `git add`,
`git commit`, `git reset`, or `git checkout` was run at any point (only
read-only `status`/`log`/`branch`/`worktree list`/`config --get`). The
staged diff is exactly E31.1's described recovery
(`Trees`/`NodeFingerprint`/`Reuse` new files plus their integration edits to
`validation.ex`, `evidence.ex`, `graph.ex`, `node.ex`, `scope.ex`,
`result_cache.ex`) — this pass independently confirms the file list matches
the plan's own description of that step, from the outside, without reading
E31.1's text first and then looking for confirmation; the git status was
captured before this document cross-referenced it against the plan text.

### `git branch --show-current`

```
wt/claude/epic4-wos-consolidation/20260821-192140
```

### `git log -1`

```
commit 6144b3ded8e56db2d897c7e2510d47cf20215b9f
Author: Tomas Korcak <korczis@gmail.com>
Date:   Sat Aug 22 01:21:40 2026 +0200

    feat(wt): wt-new restores a warm build seed on cache hit

    P4.2 from the EPIC 7 turnaround plan.
    ...
    87/87 env-delegation tests passing (8 new: publish a fixture seed, wt new,
    assert cache hit + real materialization strategy + payload present on
    disk), stable across 3 repeat runs. shellcheck -S error clean.

    Refs: #1955

    Co-Authored-By: Claude <noreply@anthropic.com>
```

### `git log -20 --oneline`

```
6144b3ded8 feat(wt): wt-new restores a warm build seed on cache hit
a9602a3dd8 fix(wt): dirty-check excludes ledger, wire MIX_TEST_PARTITION
f648e66ea1 Merge branch 'wt/claude/epic7-retry-blocked-jobs/20260821-125806' into wt/claude/epic4-wos-consolidation/20260821-192140
a5829f9b22 Merge branch 'wt/claude/coop-with-peer-audit/20260820-193846' into 'main'
ba1716082d chore(audit): record the gate ledger for the preceding attempt
a626f12d51 fix(core): reject unsigned GitLab webhooks instead of trusting them
c2b9187b0c feat(osint): report sanctions near-misses instead of discarding them
93a611eb04 feat(githooks): wire TEAM no-bypass check into commit-msg
8ceb81cd29 chore(infra): declare one intentional rescue to unblock the ZERO ratchet
a79cbabcdc chore(audit): record the gate ledger for the preceding attempt
e150e688e7 chore(audit): record rebase-replay enforcement-breach ledger entry
9268967494 chore(audit): record post-rebase gate ledger entry
39d3320780 chore(hooks): checkpoint enforcement hook updates (#1909)
086d109c3a chore(audit): record gate ledger entry for prior push
f364274679 chore(audit): sync gate ledger and bypass-attempt entries
782f2f94c4 Merge branch 'wt/claude/coop-with-peer-audit/20260820-193846' into 'main'
67b3fa6e08 test(githooks): add dispatcher positive-path test for SCTX
ef873b855a chore(tooling): delete the dead local-CI harness and hook installer
3cee700c69 test(githooks): prove the dispatcher propagates SCTX's exit code
b6c28f2b97 fix(format): exclude .aiad/cache/**/*.json from the formatter inputs
```

Note (cross-referenced against `epic7-execution-rules.md`'s E2.3 finding):
`93a611eb04 feat(githooks): wire TEAM no-bypass check into commit-msg` is on
this branch's own history — it wires TEAM enforcement into the
**commit-msg** hook, a different hook from `pre-commit`. This pass's finding
that `46-team-no-bypass-check` (a `pre-commit.d/` file) is unwired from the
`pre-commit` dispatcher is not contradicted by this commit; it is a
different hook stage. Whether the commit-msg wiring actually reaches the
same `46-team-no-bypass-check` script content or a separate copy of the
TEAM logic was not re-verified in this pass — flagged here as a follow-up
rather than silently assumed resolved by that commit's presence.

### `git worktree list --porcelain` (relevant excerpt — full output has 40+ entries)

```
worktree /Users/korczis/dev/prismatic-platform
HEAD e941f09127852c57c9cb1a49d72bff66498319d5
branch refs/heads/main

worktree /Users/korczis/dev/prismatic-worktrees/claude-epic4-wos-consolidation-20260821-192140
HEAD 6144b3ded8e56db2d897c7e2510d47cf20215b9f
branch refs/heads/wt/claude/epic4-wos-consolidation/20260821-192140
```

This worktree's `HEAD` in git's own table (`6144b3ded8`) matches `git log
-1` above exactly, and matches the registry JSON's `last_known_head` field
**only loosely** — the registry's `last_known_head` is `086d109c3a...`
(this worktree's `base_commit`), i.e. the registry has not been updated
since the worktree branched, while the worktree itself has advanced 13
commits past that base. This is a live drift between registry metadata and
actual git state at the moment of this capture, not a contradiction — it
simply means `updated_at`/`last_known_head` in the JSON are stale relative
to the worktree's real progress (see `epic7-execution-rules.md`, E2.1, for
the full registry JSON).

The full `git worktree list --porcelain` output additionally shows: 3 `tmp/ci-local/merge-result-*` detached worktrees at the same SHA
(`497af997d4`, evidence of recent merge-result gate runs), several
`.claude/worktrees/agent-*` legacy single-purpose worktrees, and one nested
worktree (`claude-ssh-signing-dx-20260821-211301/tmp/ci-local/merge-result-*`)
— a merge-result gate worktree created *inside* another worktree's own tree,
which is a detail worth flagging for whoever next audits WOS worktree
nesting/cleanup, though outside this task's scope to resolve.

---

## E3.2 — Capability table (re-derived from the tree)

Every "Implementation" cell below was confirmed by opening the named file in
this pass. Every "Confirms/Differs" cell states explicitly whether this
matches Phase P's claim in the plan (`2026-08-20-...plan.md`) or differs from
it, per the task's instruction not to copy the plan's summary verbatim.

| Capability | Implementation module(s) | Who calls them | Status | Confirms / Differs vs. Phase P |
|---|---|---|---|---|
| **Env** | `Prismatic.Dev.Env` (`apps/prismatic_dev/lib/prismatic_dev/env.ex`, 361 lines) — `resolve/1`, `to_exports/1`, `build/1`, `registry_entry/2` | `mix dev.env` (`lib/mix/tasks/dev.env.ex`); `scripts/wt/operations.sh` `wt_env` (confirmed at line 1015, calls `_wt_substrate dev.env` at line ~1040) | **CANONICAL** | Confirms P2.1/P2.4/P4.2 exactly. Fresh finding beyond Phase P's summary: `registry_entry/2` (`env.ex:288-304`) reads `<main_root>/.claude/worktrees/active/*.json` by wildcard-and-match-on-`path`, not by filename — so it works even though this worktree's own registry entry is stored under the **origin** repo's `.claude/` tree (`/Users/korczis/dev/prismatic-platform/.claude/worktrees/active/…json`), not replicated into the linked worktree's own file tree. This is a load-bearing detail Phase P's one-line "CANONICAL-in-bash" summary (P2.1) does not surface. |
| **Fingerprint** | `Prismatic.Dev.Fingerprint` (`fingerprint.ex`, 415 lines) — `compute/2`, `from_components/1`, `build_seed_key/1`, `diff/2`, `canonical/1` (stable type-tagged serialization) | `Prismatic.Dev.Validation.Reuse.decide/4` (`reuse.ex:171`); `Prismatic.Dev.Validation.NodeFingerprint.context/3` (`node_fingerprint.ex:78`); `mix dev.fingerprint` task; `wt new` (P4.2) | **CANONICAL** | Confirms P2.2 (component set: toolchain/dependencies/compile_config/project/source_tree/mix_env, `@algorithm_version 1`) exactly, with line-cited detail P2.2's summary didn't include: `build_seed_key/1` is literally `@components -- [:source_tree]` (`fingerprint.ex:37`), and the canonical encoder type-tags every value (`"N"`/`"T"`/`"F"`/`"i…"`/`"s…"` prefixes, `fingerprint.ex:283-317`) specifically so two structurally different values never collide under the same hash — a correctness detail worth citing for anyone building a second hasher against this format later. |
| **Worktree** | `scripts/wt/operations.sh` + `scripts/wt/lib.sh` (bash) delegate to `Prismatic.Dev.Env`/`.Validation`/`.Cache` via `_wt_substrate` (a launcher wrapper calling `scripts/dev/prismatic-dev`) | Developer `wt` CLI; hooks 53 (`worktree-root-guard`)/54 (`worktree-claimed-paths`) | **PARTIAL** | Confirms P4.2/P4.3's delegation claims exactly (`wt_env`→`dev.env`, `wt_test`→`dev.validate` at `operations.sh:1111-1112` calling `mix dev.validate "${canon_args[@]}" --context worktree`, `wt_doctor`/`wt new` → `dev.cache restore` at line 216). **Differs from a naive reading of "consolidated onto the substrate"**: this worktree's own registry entry (E2.1 above) has `claimed_paths: []` — the claim-declaration half of the Worktree capability (as opposed to the env/build-path half) is not populated for this specific worktree, even though the delegation machinery that would consult it (hook 54) exists and is presumably wired (not independently re-verified for hook 54 specifically in this pass — only 46/47/48/75/03 were checked against the `pre-commit` dispatcher). |
| **Cache** | `Prismatic.Dev.Cache` facade (`cache.ex`, 143 lines) over `Cache.{Store,Layout,Manifest,GC,Doctor,ResultCache,Lock,Materialize,Checksum,Trust}` (10 submodules, confirmed present via directory listing) | `mix dev.cache {lookup,publish,restore,gc,doctor,explain}`; `Prismatic.Dev.Validation.Reuse` (via `ResultCache` for node-result reuse, a distinct concern from build-artifact caching); `wt new`/`wt doctor` | **CANONICAL** | Confirms P3.1-P3.9's module inventory exactly — every submodule the plan names (`Store`, `Lock`, `Materialize`, `ResultCache`, `GC`) exists on disk with the matching filename. Fresh detail beyond Phase P: `Cache.explain_miss/4` (`cache.ex:78-120`) is a fully generic component-diff explainer (works over any `%{component_name => value}` map pair, not cache-specific), which is the same shape `Reuse.explain_miss/3` independently reimplements for node-level misses (`reuse.ex:353-376`) — two structurally similar but textually distinct explainers for build-cache misses vs. validation-node misses. Not a duplication bug (they explain different identity spaces — cache manifest components vs. per-node fingerprint inputs) but worth flagging for E36 (cache explainability) to decide whether to unify their output shape. |
| **Artifact** | `Cache.Manifest` (schema: kind/key/source/environment/producer/payload, per P3.1's layout) + `Cache.Materialize` (clone/reflink/copy) | `Cache.Store.publish/5`, `Cache.Store.restore/4` | **PARTIAL** | Confirms P3.1/P3.10's existence claims. Did not re-verify P3.10's relocation-rewrite status in this pass beyond what the plan already states as unresolved (`[x] P3.10` marks the *audit* done, not the rewrite) — E13.3's relocation regression test is listed `[ ]` (not started) in the plan, and nothing in this pass's file reads contradicts that. |
| **Validation** | `Prismatic.Dev.Validation` (`validation.ex`, 224 lines, currently staged/modified by the concurrent agent) — `plan/2`, `plan_with_reuse/2`, `run/2`; `Validation.Graph` (DAG, `graph.ex`); `Validation.Node` (registry entry type, `node.ex`); `Validation.Profiles` (`:fast ⊂ :standard ⊂ :merge ⊂ :full`) | `mix dev.validate`; `wt_test` (`operations.sh:1111`); pre-commit Layer 2 indirectly via `mix check.precommit` (not yet delegating to `dev.validate` directly — confirmed no `dev.validate` call inside `.githooks/pre-commit`'s own text) | **CANONICAL** (core graph) / **PARTIAL** (hook integration) | Confirms P1's landing and E31.1's integration claims with a fresh, independent read: `Node.reusable?/1` (`node.ex:159-160`) is exactly `class == :git_policy → false; _ → true`, and the `:git_policy` class (`node.ex:53`) is confirmed present in the `class()` typespec. **Differs from a surface reading of "consolidated"**: `.githooks/pre-commit` itself (the actually-installed dispatcher, confirmed via `git config core.hooksPath`) still calls `mix check.precommit` (line 94), which is the pre-EPIC-7 legacy path, not `mix dev.validate --context precommit` — the plan's own T9 row in `epic7-turnaround-model.md` already documents this exact gap ("`.githooks/pre-commit:94` → `mix check.precommit`" listed under "TODAY", with "`mix dev.validate standard --context precommit --staged`" listed under "AFTER" as not-yet-done), so this is a confirmation of an already-known gap, not a new one. |
| **Scope** | `Prismatic.Dev.Validation.Scope` (`scope.ex`, 348 lines) — `resolve/2`, `app_graph_with_warnings/1` (AST-based `in_umbrella: true` parsing, not regex), `dependents_closure/2` | `Validation.plan/2` (`validation.ex:52`); `NodeFingerprint.context/3` (indirectly, via the scope passed in) | **CANONICAL** | Confirms P-series's general "one scope resolver" framing. Fresh, load-bearing finding not in Phase P's table: `git_changed_files/2`'s `:staged` and `{:base, sha}` branches both use `--diff-filter=ACMR` (`scope.ex:236,240`), which **excludes deletions from scope detection** — this is E31.0's own named limitation ("`scope.ex:227` uses `--diff-filter=ACMR` so deletions never widen scope"), confirmed by direct read at the (now slightly different, current) line numbers 236/240 rather than E31.0's line 227 — the file has moved since E31.0 was written, consistent with the concurrent agent's currently-staged edit to this same file. |
| **Runner** | `Prismatic.Dev.Validation.PortRunner` (`port_runner.ex`, 136 lines) — `Port.open/2`-based subprocess execution with hard deadline, process-group TERM-then-KILL termination | `Prismatic.Dev.Validation.Executor` (plan-level sequential orchestration, `executor.ex`) | **CANONICAL** | Not itemized as its own row in Phase P's table (which predates this module's landing) — this is new-since-Phase-P territory rather than a confirm/differ case. Worth citing precisely because it closes a real defect class named in its own moduledoc: "`System.cmd/3` has no timeout, and killing a `Task` that wraps it leaves the OS process running" (`port_runner.ex:1-10`) — the same problem class `.githooks/pre-commit`'s own `cleanup_descendants` trap (lines 19-24) works around at the shell level for `mix credo --strict`/`mix test` runaways. `Executor` itself documents that true concurrent scheduling is future work: "bounded-concurrency scheduling belongs to the Runner capability of a later epic" (`executor.ex:7`) — so today's "Runner" is deadline/timeout enforcement for one subprocess at a time, sequential at the plan level, not yet a concurrency scheduler. |
| **Telemetry** | none | — | **MISSING** | Confirms Phase P/E38's own framing exactly — E38.1 is listed `[ ]` (not started) in the plan, and this pass independently confirms it by direct evidence rather than trusting the checkbox: `grep -rl ":telemetry\|Telemetry" apps/prismatic_dev/lib/` returns **zero files**, and `apps/prismatic_dev/mix.exs`'s `deps/0` (5 entries: `ex_doc`, `credo`, `dialyxir`, `excoveralls`, `stream_data`) does not list `:telemetry` as a dependency at all. This is not "unwired" (a module exists but nothing calls it) — there is no telemetry-emitting code anywhere in this app to wire up. E38's target event names (`cache.{lookup,hit,miss,corrupt,publish,restore,gc}`, `validation.node.{hit,run}`, `worktree.{create,ready}`, `build.incremental`) exist only as prose in the plan, not as `:telemetry.execute/3` calls anywhere in the tree. |

### Summary of drift vs. Phase P specifically requested by the task

The task asked to call out anything that DIFFERS from what the plan's Phase
P section currently claims, expecting `node_fingerprint.ex`/`trees.ex`/
`reuse.ex` to plausibly now exist even though Phase P's table predates them.
Confirmed exactly that, plus two narrower drifts Phase P's own table (a
6-row EPIC-level summary, not a 9-row capability table) was never granular
enough to state either way:

1. **Confirmed present, as expected**: `node_fingerprint.ex` (249 lines),
   `reuse.ex` (423 lines), `trees.ex` (232 lines) all exist under
   `apps/prismatic_dev/lib/prismatic_dev/validation/`, currently staged
   (not yet committed) by the concurrent agent, matching E31.1's own
   description of this exact recovery-and-integration step almost exactly
   (module names, line counts within a few lines of E31.1's own count,
   same integration points into `validation.ex`/`evidence.ex`/`graph.ex`/
   `node.ex`/`scope.ex`).
2. **New drift #1 (Scope)**: E31.0 cited `scope.ex:227` for the
   deletion-blindness defect; this pass finds the equivalent code now at
   lines 236/240, because the concurrently-staged diff has shifted the
   file. The defect itself is unchanged and still present — only its line
   number moved.
3. **New drift #2 (Worktree claim)**: nothing in Phase P's table addresses
   `claimed_paths` at all (it wasn't a granular enough table to have a row
   for it) — this pass surfaces, as new information, that this specific
   worktree's own claim array is empty, which is a real operational gap for
   E2's rules (see `epic7-execution-rules.md`) that a 6-row EPIC-level
   summary table could never have shown.
