# EPIC 7 — Mission Outcome Contract (E1)

**Written**: 2026-08-22 · **Worktree**: `claude-epic4-wos-consolidation-20260821-192140`
**Source provenance**: see "Source-text caveat" below — **the original EPIC 7 prompt
text (with literal `§0`–`§82` section bodies) was not found anywhere in this
repository.** Every row below is reconstructed from the plan file's own
paraphrase (`2026-08-20-epic7-turnaround-implementation-plan.md`), the design
docs it references (`epic7-turnaround-model.md`, `epic7-fastpath-design.md`,
`epic7-bench-design.md`), and `docs/development/developer-turnaround.md`
(the canonical doc, itself written against the same missing spec — see its
own line 372 admission, quoted below). Where a criterion's exact wording
matters and isn't recoverable, that is stated explicitly rather than invented.

## Source-text caveat

A repo-wide search for the literal phrases `MISSION OUTCOME`, `§0`, `§1`, `§2`
(as section markers, not incidental section-symbol usage elsewhere in the
repo) found **zero files containing the original EPIC 7 prompt body**. The
plan file (`2026-08-20-epic7-turnaround-implementation-plan.md`) references
`§0`–`§82` throughout as pointers into a longer spec, but only ever quotes
one-line paraphrases of each section, never the section's full criteria text.

The strongest confirming evidence that this is a real gap, not a search
failure, is `docs/development/developer-turnaround.md:372`, written by an
earlier design pass of this same program:

> "**Targets** (S1–S12, proposed; the verbatim §5 bands were not found in the
> repository — reconstructed from the turnaround-model design and current
> measurements)"

I.e., the authors of the canonical doc already searched for the same text
this task asked me to find, for the same reason (they needed §5's verbatim
SLO bands), and recorded that they could not find it either. This task's
rows below inherit that same limitation for every criterion, not only §5.

**Consequence for this document**: the table below is a checkable
reconstruction from the plan's own summaries, not a transcription of a
source text. Rows are phrased as testable claims the plan and its Phase P/E
evidence already commit to, cross-referenced to the E-step(s) that carry the
supporting evidence today. Where the plan's own wording is ambiguous about
whether something is a hard requirement or an aspiration, that ambiguity is
named in the "Notes" column rather than resolved by invention.

---

## 1. Correctness criteria

| # | Claim | How to verify | Proven by (E-step) | Status (2026-08-22) |
|---|---|---|---|---|
| C1 | One canonical validation graph serves developer CLI, worktree commands, hooks, local CI, and GitLab CI — no second implementation | Read `Prismatic.Dev.Validation` `@moduledoc` (`apps/prismatic_dev/lib/prismatic_dev/validation.ex:1-19`, ASCII diagram) + grep for independent `mix compile`/`mix test`/`mix credo` invocations outside `Prismatic.Dev.*` | E4 (legacy paths), E41 (facade audit), E73 (anti-duplication audit) | PARTIAL — `apps/prismatic_dev` is canonical for the paths that delegate to it (P4.2/P4.3 wired `wt env`/`wt test`/`wt doctor`); E41.0 audit found `quality-unified.sh` + `cache-manager.sh` still live via `.gitlab-ci.yml:30,51` as an invisible CI-only second stack |
| C2 | A build/validation artifact is reused only when its fingerprint (toolchain + deps + compile-config + project + source-tree, as applicable) exactly matches, or an explicit compatible-ancestor rule applies | Read `Prismatic.Dev.Fingerprint` (`fingerprint.ex:1-56`) + `Prismatic.Dev.Validation.Reuse` decision procedure (`reuse.ex:1-53`, refusal rules) + `Seed.Select` priority chain (exact → ancestor → deps-only → cold) | E22 (artifact selection), E34 (no-op proof), E35 (invalidation proof) | PARTIAL — `NodeFingerprint`/`Reuse` exist and are tested (309 tests per E31.1's evidence line); E35's formal 9-row invalidation matrix is not yet written as tests |
| C3 | A no-op re-run (identical tree, toolchain, config, node impl) executes zero expensive work the second time | `reuse_test.exs` — second identical plan is all `:hit` | E34.1 | VERIFIED per E31.1/E34.1's own evidence line ("second identical plan = all HIT; fails with lookups disabled (mutation-proven)") |
| C4 | A relocated seed (published at path A, restored at path B) compiles as a true no-op | Publish/restore fixture test asserting `mix compile` reports nothing to compile after relocation | E13.3, P3.10 | BLOCKED — P3.10 names the concrete defect (`compile.elixir` manifest `cache_key` embeds absolute cwd, `mix/compilers/elixir.ex:103`) and lists 4 categories of path rewrite needed (manifest cache_key, `@external_resource`, 10 `compile.erlang` beam paths, 76 relative symlinks); the relocation rewrite itself is not marked done anywhere in the plan |
| C5 | Cache poisoning is structurally prevented (manifest schema validation, checksum-before-use, no path traversal / symlink escape, no `eval` of untrusted data) | Read `Cache.Manifest`, `Cache.Store.restore/4`, threat table | E20, E50 | NOT INDEPENDENTLY RE-VERIFIED in this pass — `epic7-cache-security-review.md` exists in the doc set (found via repo listing) but was out of this task's scope to re-audit |
| C6 | Env is derivable from worktree identity (git + registry), never inherited shell state | `Prismatic.Dev.Env.resolve/1` reads `git rev-parse --show-toplevel`/`--git-common-dir` + `<main_root>/.claude/worktrees/active/*.json`, never `System.get_env` for its own identity | P2.1b, P2.4 | VERIFIED — confirmed by direct read of `apps/prismatic_dev/lib/prismatic_dev/env.ex:92-120` in this pass; no `System.get_env` call anywhere in the resolution path |
| C7 | Deletions are not invisible to scope resolution (a deleted file must still widen validation scope) | `Scope` changed-file detection filter | E31.0 names this as a known limitation, not yet fixed | KNOWN GAP — `Scope.run_git/2`-family calls use `--diff-filter=ACMR` (`scope.ex:236,240`), which excludes deletions by design (matches legacy `ACM` plus renames, per `scope.ex:17-21`'s own documented rationale); E31.0 flags this as "covered by tree fingerprint, noted for E35" but does not claim it is closed |

## 2. Performance criteria

| # | Claim | How to verify | Proven by (E-step) | Status (2026-08-22) |
|---|---|---|---|---|
| P1 | A validation plan/status query never forces a full 98-app umbrella compile | Time `mix dev.fingerprint --explain` and `mix dev.validate <profile> --plan` from `apps/prismatic_dev` vs. from repo root | E7 (bench harness), E29 (fast path) | MIXED — P2.6 measured `mix dev.env`/`mix dev.fingerprint --explain` at 1.07 s from `apps/prismatic_dev` (no umbrella compile); P1's own evidence line measured the **opposite** invocation (root-level `mix dev.validate fast --plan` in a fresh worktree) at **4 min 38 s**, attributing the cost to `Mix.Task.run` compiling all 98 apps to locate the task module at the umbrella root — this is exactly the defect E29's launcher (`scripts/dev/prismatic-dev`) exists to route around |
| P2 | SLO bands S1–S12 for the T0–T13 transition model are met | Compare measured numbers in `epic7-performance-report.md` against the target bands | E6, E54, E80 | NOT MEASURABLE from verbatim targets — the target bands themselves are not recoverable from the repo (see Source-text caveat); `developer-turnaround.md:372` proposes bands reconstructed from design + current measurements, explicitly flagged "proposed" |
| P3 | A warm worktree (`wt new` on a cache hit) restores a usable build without a cold compile | `wt new` → `readiness.json` reports `cache.status="hit"`, `build.ready=true`, and the reported materialization strategy | P4.2 | VERIFIED per P4.2's own evidence (this worktree's own most recent commit, `6144b3ded8`, is exactly this feature) — 87/87 env-delegation tests, 8 new for the seed-restore path, "stable across 3 repeat runs" |
| P4 | APFS clone/reflink is used over full copy where the filesystem supports it, with strategy recorded and never affecting correctness | `Cache.Materialize` strategy detection + measured logical-vs-physical size delta | E14, P3.9 | PARTIAL — P3.9 states materialization was "measured `:clone` (APFS)"; E14's `du -A`/`df` size-delta measurement is not separately recorded |

## 3. Operational criteria

| # | Claim | How to verify | Proven by (E-step) | Status (2026-08-22) |
|---|---|---|---|---|
| O1 | No `--no-verify`; no shared writable `_build`; no new parallel cache/validation/env/WOS implementation | `46-team-no-bypass-check` + `scan-bypass-patterns.sh` scans; manual re-grep for a second fingerprint/cache impl | E2.2, E40 | see `epic7-execution-rules.md` §"Forbidden-action list" and §"Hook wiring reality" for the full finding — summary: `scan-bypass-patterns.sh` is live (CI job `.gitlab-ci/no-verify-detector.yml`); `46-team-no-bypass-check` exists as a file but **is not invoked by the installed `.githooks/pre-commit` dispatcher** (confirmed by reading the dispatcher in full — see below) |
| O2 | Work happens in a dedicated worktree, never root `main` | `git rev-parse --show-toplevel` != the registered main root; worktree is claimed in `.claude/worktrees/active/*.json` | E2.1 | VERIFIED (worktree) / GAP (claim) — this session is running in `claude-epic4-wos-consolidation-20260821-192140`, correctly a linked worktree, not root `main`; however `claimed_paths: []` in its registry JSON is empty (see `epic7-execution-rules.md`) — the worktree exists but declares no path claim |
| O3 | Commits run in the background (`nohup` + `git commit -F`), max 1–2 concurrent gates on this machine | Presence of a background-commit-launcher pattern in scripts/session practice; absence of a synchronous foreground `git commit` blocking on `mix check.precommit` | E2.3 | Documented as an environment-level constraint in `epic7-execution-rules.md` (this task did not itself commit — instructed not to) |
| O4 | Every push is verified by `git ls-remote` SHA == local HEAD | grep for `ls-remote` verification in push scripts/session practice | plan's own "Rules in force" preamble (not a numbered E-step) | NOT INDEPENDENTLY VERIFIED in this pass (no push was performed) |

## 4. Evidence criteria

| # | Claim | How to verify | Proven by (E-step) | Status (2026-08-22) |
|---|---|---|---|---|
| E1 | Every non-trivial step's completion is `VERIFIED` (not "command exited 0") — checked from a second path | Compare each `[x]` step's "Evidence" line against actual repo state (compile, test, file existence) | Plan's own Legend + "Completion semantics" preamble (lines 11-23) | Methodology is followed in the plan itself (e.g. P4.4's `PRISMATIC_TEST_DB_SUFFIX` finding: confirmed by grep before deciding wire-up vs. drop, not assumed) |
| E2 | `--explain` output on cache/validation lookups follows the two evidence-questionnaire shapes (reuse / invalidation) defined below | Manual inspection of `mix dev.cache explain` / `mix dev.validate --explain` / `Reuse` miss-reason strings against the shapes in §5 | E1.3 (this document), E36 | PARTIAL — `Reuse.serve_or_refuse/3` (`reuse.ex:311-348`) and `explain_miss/3` (`reuse.ex:353-376`) already answer most of the reuse questionnaire's fields (see mapping table in §5); `mix dev.cache explain` as a standalone CLI surface (E36.1) is not yet implemented |
| E3 | Every performance claim in program docs cites artifact id, source SHA, sizes, durations, modules recompiled | Spot-check a sample of `[x]` steps in the plan for citation density | E72 | Plan already does this densely for landed steps (e.g. P3.10, P4.2, E31.1 all cite exact file:line and measured numbers) |

---

## 5. The two `--explain` evidence-questionnaire shapes (E1.3)

These are the required shapes any `--explain` surface (cache lookup,
validation-node reuse decision, artifact selection) must answer. They are
derived from the plan's one-line paraphrase at E1.3 ("reuse:
WHAT/FROM/WHY/WHICH fp/WHICH trust/HOW MUCH; invalidation:
WHAT/WHICH input/WHY/WHAT cone") expanded against the fields that
`Prismatic.Dev.Validation.Reuse` and `Prismatic.Dev.Cache` already compute,
since the original spec's own wording for these two questionnaires was not
recoverable (see Source-text caveat).

### Reuse questionnaire

| Question | Field it maps to today | Source |
|---|---|---|
| WHAT was reused | node id / cache kind | `Reuse.decision/2` keyed by `node.id`; `Cache.lookup(kind, key)` |
| FROM WHICH artifact | the `ResultCache` record / cache manifest key | `record.input_fingerprint` (`reuse.ex:223`); `Cache.Manifest` |
| WHY compatible | the served/refused reasoning string | `Reuse.serve_or_refuse/3` reason strings (`reuse.ex:319-347`) — e.g. "cached PASS (LOCAL_VALIDATED, developer, 2026-...)" |
| WHICH fingerprint matched | the per-input digest set | `NodeFingerprint.components/2` `:inputs` map (`node_fingerprint.ex:148-157`) |
| WHICH trust level | producer vs. required trust level | `record.producer.validation_level` vs. `reuse.required_level` (`reuse.ex:316-326`, `Cache.Trust`) |
| HOW MUCH work avoided | not yet a field — no duration/bytes-avoided accounting on a HIT | GAP — `finalize_result/4` (`validation.ex:192-199`) marks a HIT `exit_code: 0` but does not record what the equivalent RUN would have cost; this is unimplemented, not merely unverified |

### Invalidation questionnaire

| Question | Field it maps to today | Source |
|---|---|---|
| WHAT was invalidated | node id / cache kind that missed | `Reuse.lookup/2` `:miss` branch → `explain_miss/3` (`reuse.ex:303-304,353-376`) |
| WHICH input changed | the specific input name + detail (file path / app name) | `changed_since/2` + `detail/3` (`reuse.ex:378-408`) — e.g. "input file changed: apps/x/lib/y.ex", "affected app changed: prismatic_web" |
| WHY | the miss reason string itself | `explain_miss/3` return value (also used verbatim as the `Reuse` decision reason) |
| WHAT downstream cone was affected | dependents closure of the affected app(s) | `Scope.dependents_closure/2` (`scope.ex:206-216`) — computed for scope resolution, but not yet surfaced as part of a miss explanation string |

Both questionnaires are answerable in large part from code that already
exists (`Reuse`, `NodeFingerprint`, `Scope`), but neither is exposed today as
a single `--explain` CLI command that renders all six/four fields together —
that assembly is E36's open work, not E1's.

---

## Notes on this document's own limits

- This table does not re-verify every `[x]` line in the plan; it cites the
  plan's own evidence where the claim is about the program's shape, and adds
  fresh citations (file:line, this pass) only where I read the code directly
  in the course of building the E3 capability table (see
  `epic7-reality-recovery.md`).
- "NOT MEASURABLE" rows are not failures — they are rows whose target
  criterion text does not exist in-repo to measure against, which is a
  distinct condition from a measured-and-failing criterion.
