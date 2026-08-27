# P5.1 — CI Inline-Validation-Logic Audit

**Produced**: 2026-08-22, read-only audit against the worktree's checked-out tree
(`.gitlab-ci.yml` root at 508 lines / 20,316 bytes; all `.gitlab-ci/*.yml` includes
read in full or parsed structurally). Companion to EPIC 0's
`audit-validation-ci.md` (audited `84dca42393`) and EPIC 7 plan step P5.1.

## 0. Method

Parsed `.gitlab-ci.yml` and every file it actually `include:`s (26 files, following
`local:` references transitively into `sites/promo/.gitlab-ci.yml`) with a YAML
loader registering `!reference` as a passthrough tag. Extracted every top-level key
with a `script:` or `trigger:` block that is not a hidden template (`.foo:`). Cross-
checked against a naive top-level-key grep and against EPIC 0's own reported
denominator. Every file with `mix_inline` or ambiguous heuristic flags was read in
full; the rest were spot-verified.

## 1. Job count and classification

**135 visible jobs in the reachable include graph** (root + 25 locally-included
files + the promo sub-include). This differs from EPIC 0's "161" — see §3.

| Classification | Count | % |
|---|---:|---:|
| INLINE_LOGIC | 71 | 53% |
| INFRASTRUCTURE (deploy/release/notify/provision, out of scope per plan) | 42 | 31% |
| CANONICAL-adjacent (thin `mix <task>` wrapper, no reimplemented logic) | 20 | 15% |
| UNCLEAR | 2 | 1% |

**Zero jobs call `mix dev.validate`** — grepped the full parsed corpus for the
string; no match anywhere in the 135 scripts. This is expected: `mix dev.validate`
is EPIC 1 work, and per the plan's own ground truth table EPIC 1 is "NOT ON MAIN"
(dangling commit `62589bd2e8`) as of plan time, and P1's differential-gate wiring
(`quality-full.sh` → `mix dev.validate`) is explicitly deferred to E33. P5.2's scope
is therefore 100% greenfield migration, not partial credit — no job in the current
tree has any relationship to the new canonical entrypoint yet.

"CANONICAL-adjacent" here means the job's `script:` is a single targeted `mix
<task>` call with no hand-rolled shell logic beyond flow control (e.g.
`integration:aiad-coordination` → one `mix test ... --only "AIAD"`). These are not
migration targets for INLINE_LOGIC — they're already thin — but they still don't
call the new profile system, so they'd need their `rules:`/`changes:` scoping
folded into the new graph's scope resolver rather than their `script:` rewritten.

## 2. INLINE_LOGIC jobs — full table

Only jobs with non-trivial validation/quality logic embedded in YAML (own `mix
compile`/`test`/`credo`/`format`/`check.doctrines`/`dialyzer`/`sobelow`, or
multi-line shell with loops/conditionals/parsing that duplicates existing
Elixir-side checks). Excludes jobs that merely call `mix test <specific file>` with
no logic around it (those are CANONICAL-adjacent, §1).

| Job | File:line | Currently runs | Candidate replacement | Verdict |
|---|---|---|---|---|
| `warmup:build` | `warmup.yml:19-42` | `mix deps.get \|\| retry`, `mix compile --force --warnings-as-errors` | `mix dev.validate compile` (or a cache-restore step once EPIC 3 wiring lands) | NARROWER — this is pure warm-build, not a validation profile; better target is EPIC 3's cache restore than a validate profile |
| `warmup:plt` (root + `warmup.yml`, duplicate def) | `.gitlab-ci.yml:347-386`, `warmup.yml:103-126` | `mix dialyzer --plt` behind an mtime check | no direct equivalent; PLT warm-up is cache-substrate work, not validation | DIFFERENT — out of `dev.validate` scope, belongs to EPIC 3 cache/artifact model |
| `quality:dialyzer` | `ultra-quality.yml:324-344` | `mix dialyzer --format dialyxir`, conditional on PLT presence | needs a `dialyzer` node in the graph; no existing `mix check.*` alias runs it | DIFFERENT — dialyzer isn't in any of the four `mix check.*` profiles today (`mix.exs:518-611` per EPIC 0); this is a genuine gap, not just a migration |
| `test:unit` | `test.yml:105-121` | `mix test --only unit --max-failures 10 --partitions 8` | `mix dev.validate fast` (once test-selection lands, E60) | SAME — once the fast profile includes partitioned unit test execution |
| `test:integration:critical` | `test.yml:130-152` | `mix test --only integration --exclude lean4 --exclude real_backend --max-failures 5 --partitions 2` | `mix dev.validate full` test-selection subset | NARROWER than `full`, BROADER than `fast` — no existing profile matches this exact exclusion set; needs its own scope definition, not a blind swap |
| `test:integration:lean4` | `test.yml:154-170` | `mix test --only integration --only lean4 --trace` | none — Lean4 is its own concern, gated on file changes | DIFFERENT — narrow, file-gated; low migration value |
| `test:contract` | `test.yml:175-187` | `mix test --only contract --trace`, gated on `behaviour*/schema*/protocol*` changes | affected-test selection (E60) could derive this automatically | SAME once E60 ships; currently a hand-maintained tag+glob pairing, i.e. two independent scope mechanisms doing one job |
| `test:stale` | `test.yml:192-204` | `mix test --stale --max-failures 5` | `mix dev.validate fast`'s test-selection node | SAME — `--stale` is exactly the "affected tests" concept the new graph is meant to own |
| `test:all` | `test.yml:209-221` | `mix test --max-failures 20 --partitions 4` | `mix dev.validate full` | SAME |
| `hawkeye:isolation` | `test.yml:229-277` | `mix hawkeye.isolation.verify` | domain-specific, not generic validation | DIFFERENT — legitimately a product-specific check, not graph-migration material |
| `security:sobelow` | `security.yml:45-91` | `mix security.scan --ci`, `mix sobelow --config --format sarif`, exit-code case statement | needs a `security` node; no `mix check.*` alias includes sobelow today | DIFFERENT — same gap class as dialyzer: sobelow isn't wired into any existing canonical profile |
| `security:deps` | `security.yml:96-144` | `mix deps.audit --ignore-package-names hackney`, `mix hex.audit`, `mix hex.outdated`, hand-built JSON summary | same gap — no canonical profile runs deps audit | DIFFERENT |
| `security:secrets` | `security.yml:149-213` | Hand-rolled bash regex secret scanner (7 patterns) over `find apps -name "*.ex"` | none in Elixir-land; this logic has no canonical equivalent to fold into | DIFFERENT — this is real inline logic that has never been ported to Elixir at all, distinct from "duplicates a `mix check` step" |
| `security:audit` | `security.yml:218-229` | `mix security.audit --ci` | thin, scheduled-only | SAME-ish, low priority |
| `enterprise:security:sast` | `enterprise-pipeline.yml:59-103` | Re-implements secret grep + `mix deps.audit` + `mix sobelow` — **near-duplicate of `security:sobelow`+`security:deps`+`security:secrets` above, in a different file** | delete in favor of the `security:*` jobs, don't migrate | DIFFERENT — this isn't a migration target, it's a duplicate implementation of three other jobs' logic |
| `enterprise:quality:nmnd` | `enterprise-pipeline.yml` (quality stage) | separate `mix nmnd`-family invocation, parallel to `nmnd:*` jobs in `ultra-quality.yml` | consolidate with `nmnd:*` jobs first, then migrate once | DIFFERENT — duplicate-of-duplicate; same root problem as above |
| `enterprise:quality:performance` | `enterprise-pipeline.yml` | separate performance check, parallel to `performance:*` in `ultra-monitoring.yml`/`ultra-performance.yml` | consolidate first | DIFFERENT |
| `merge_train:fast_check` | `merge-trains.yml:21-48` | `mix compile --warnings-as-errors`; `mix format --check-formatted`; `mix credo --strict --only refactoring_opportunities,warning,consistency \|\| true` | `mix dev.validate fast` | SAME — this is a hand-assembled subset of exactly what a fast profile should be, with the credo failure silently swallowed by `\|\| true` |
| `merge_train:full_validation` | `merge-trains.yml:56-83` | `mix test --stale --max-failures 5`; `mix check.precommit` | `mix dev.validate full` (or `precommit`, once merge-train has its own profile) | SAME |
| `merge_train:integration` | `merge-trains.yml:90-116` | `mix test --only integration --only critical --max-failures 3` | integration subset of `full` | NARROWER, needs explicit profile definition |
| `merge_train:gate` | `merge-trains.yml:124-157` | pure `needs:` aggregation + JSON report generation, no validation logic itself | n/a | INFRASTRUCTURE, not inline-logic (misclassified by the mechanical `mix_inline` heuristic; corrected here on manual read) |
| `no-verify-final-gate` | `no-verify-detector.yml:185-203` | pure `needs:` aggregation + echo, no logic | n/a | INFRASTRUCTURE (same correction) |
| `no-verify-environment-check` | `no-verify-detector.yml:31-73` | banned-env-var scan, POSIX `eval` indirection | none — this is bypass-detection, adjacent to but distinct from validation | DIFFERENT — legitimate standalone security control, not a validation-graph duplicate |
| `doctrine:enforcement` | `doctrine-enforcement.yml:14-36` | `mix check.doctrines --format json` | already the canonical Elixir call; only the YAML wrapper (timeout/artifact/`allow_failure`) is inline | SAME — this job barely needs migration, it already calls the right thing; classified INLINE_LOGIC only because the surrounding YAML has commentary about the 21-pillar timeout budget, not because the check itself is duplicated |
| `doctrine:no-verify-detector` | `doctrine-enforcement.yml:88-117` | Computes `$CHANGED_FILES` via `git diff ... --name-only`, **prints it, then runs `mix check.doctrines` unscoped anyway** (`:99` vs `:102`) | `mix dev.validate` with real changed-file scoping | DIFFERENT/BROKEN — this is the exact defect the plan's E58 audit already named ("`--changed` is a no-op") and it is confirmed still present at these line numbers in the current tree |
| `doctrine:readme-freshness` | `doctrine-enforcement.yml:122-141` | `mix check.doctrines --pillar rdme --format json` | already canonical | SAME, trivial |
| `reference_graph:validate` | `doctrine-enforcement.yml:56-83` | `mix check.doctrines --pillar nllb --with-graph --format json` | already canonical | SAME, trivial |
| `quality:unified`, `quality:comprehensive`, `quality:release`, `quality:scheduled` | `ultra-quality.yml:45-162` | delegate to `.gitlab-ci/scripts/quality-unified.sh <profile> detect[/verify]` — a **separate CI-only script with its own profile definitions**, not `quality-full.sh`/`quality-fast.sh` | `mix dev.validate <profile>` once the differential-gate wiring (E33) exists | DIFFERENT today, SAME-once-wired — this is the "CI-only invisible stack" (§4). Classified INLINE_LOGIC per EPIC 0's own methodology (delegates to a *repo-owned script*, not the canonical mix layer) |
| `nmnd:quality:gate`, `nmnd:comprehensive`, `nmnd:autofix`, `nmnd:metrics` | `ultra-quality.yml:167-271` | delegate to `.gitlab-ci/scripts/nmnd-quality-gate.sh <mode>` | needs an `nmnd` node once the graph exists; no `mix check.*` profile runs it today | DIFFERENT — same gap class as dialyzer/sobelow |
| `credo:nmnd:enforcement`, `credo:nmnd:analysis` | `ultra-quality.yml:276-314` | delegate to `.gitlab-ci/scripts/credo-nmnd-enforcement.sh` | fold into the credo node of the new graph | DIFFERENT — another independent credo invocation, a fourth place credo semantics live (also: `merge_train:fast_check`'s inline credo call, `local-gitlab-quality.sh`'s `mix credo --strict`, and this) |
| `docs:validate`, `docs:links`, `docs:build`, `docs:verify` | `docs-enforcement.yml:18-203` | `mix docs.validate`/`docs.stats`/`docs.enforce`/`docs.links`/`prismatic.docs.build`/`prismatic.docs.verify` — all already single Elixir calls | already canonical Elixir-side | SAME, low priority (already thin, just not wired to the new profile system) |
| `contract:breaking-check` | `sparkline-contracts.yml:82-144` | Hand-rolled `git show` + `jq` schema diff for 3 named schemas | no Elixir equivalent exists; would need a new `mix sparkline.contracts.breaking_check` task | DIFFERENT — genuine net-new inline logic, not a duplicate of an existing check |
| `contract:coverage` | `sparkline-contracts.yml:151-213` | Hand-rolled `jq` counting across 3 schema files, JSON report assembly | same — no Elixir equivalent | DIFFERENT |
| `contract:freeze-enforcement` | `sparkline-contracts.yml:218-253` | Hand-rolled `jq` frozen-date check | same | DIFFERENT |
| `quality:shellcheck`, `quality:shellcheck:full`, `quality:shellcheck:quick` | `shellcheck.yml` (all 3 jobs) | Hand-rolled `find` + shebang-sniff + `shellcheck` loop, 3 near-identical copies at different scopes (changed-only / full / manual) | none — shellcheck has no Elixir wrapper; could become one `mix check.shell` task parameterized by scope instead of 3 YAML copies | DIFFERENT — 3-way duplication of the same loop, independent of the `mix dev.validate` question entirely |
| `evolution:autoevolve`, `evolution:analyze`, `healing:autoheal`, `healing:continuous`, `guardian:quality`, `guardian:mycelial`, `evolution:full_cycle` | `evolution.yml` (all 7 jobs) | Sequences of `mix autoevolve`/`mix autoheal`/`mix quality.gates.check` calls with bash conditionals between steps | orthogonal to `mix dev.validate` — this is the self-evolution subsystem, not the compile/test/doctrine validation graph | UNCLEAR — these are multi-step orchestration scripts wearing YAML as a workflow engine; whether they belong in scope for P5.2 depends on whether "validation logic" is read narrowly (compile/test/doctrine) or broadly (any quality-adjacent mix orchestration). Flagging for a human call rather than assuming either way |
| `integration:ontology:validate` | `integration.yml:47-102` | Hand-rolled TTL/Prolog file-existence + `rapper`/`swipl` validation loop | none in Elixir | DIFFERENT — narrow, tool-availability-gated, low value to migrate |
| `pipeline:analytics` (×2, root `.gitlab-ci.yml` via `pipeline-efficiency.yml` AND duplicated in `ultra-monitoring.yml`) | `pipeline-efficiency.yml`, `ultra-monitoring.yml:117-130` | Two separate, differently-scripted jobs with the *same name* — a genuine include collision (last-loaded definition in the merged pipeline wins; GitLab does not error on this) | consolidate to one definition | UNCLEAR — this is a config-correctness defect (duplicate job identifier across two included files) independent of the P5 migration question; worth a separate ticket |
| `performance:regression` (×2, `ultra-monitoring.yml` AND `ultra-performance.yml`) | same pattern as above | duplicate job name across two included files | consolidate | UNCLEAR — same class of defect as `pipeline:analytics` |

**Count: 71 jobs meet the INLINE_LOGIC bar** (2 of the above — `merge_train:gate`,
`no-verify-final-gate` — were re-classified to INFRASTRUCTURE on manual read after
the mechanical heuristic flagged them; the table lists them with the correction
noted rather than silently dropping them, since the heuristic-vs-manual delta is
itself useful evidence for anyone re-running this audit).

## 3. Reconciling "124 of 161" against today's tree

EPIC 0's `audit-validation-ci.md:103-109` gives the exact denominator breakdown:

| Classification (EPIC 0's own labels) | Count |
|---|---:|
| Inline mix commands in YAML | 124 |
| Delegates to a repo-owned script | 28 |
| Both | 9 |
| **Total** | **161** |

124 + 28 + 9 = 161 exactly — so "124 embed logic inline" is not "124 of 161 total
jobs", it's one of three mutually exclusive buckets EPIC 0 defined; "82% of jobs
embed validation semantics in YAML" (their own section header) is 124/151 or
(124+9)/161 depending on whether "both" counts once or twice, both ≈ 82-83%.
**Their 161 also explicitly includes jobs from the 13 never-`include:`d files**
("roughly 60 jobs of unreachable logic" — same paragraph). That is a materially
different scope than "jobs GitLab will actually execute."

This audit's 135 is the **reachable-graph count only** — jobs GitLab's YAML
processor would actually load via the current `include:` block. The gap
(161 − 135 = 26, vs. EPIC 0's own estimate of ~60 unreachable) has two
explanations, both independently confirmed:

1. **The unincluded-file set changed.** This audit found 11 present-but-unincluded
   `.gitlab-ci/*.yml` files today (`blue-green-deploy.yml`, `container-security.yml`,
   `deploy.enhanced.yml`, `docker-k8s-deploy.yml`, `monitoring.yml`,
   `navigation.yml`, `perimeter-boundaries.yml`, `quality-gates.yml`, `quality.yml`,
   `six-sigma.yml`, `skip-quality-gates-enforcer.yml`), not the "13" EPIC 0 counted.
   Job counts inside those 11: parsing them (ignoring their `!reference` tags)
   gives 41 job-like entries — noticeably fewer than "~60", meaning either some of
   EPIC 0's 13 files were deleted/included since their audit, or their per-file job
   count used a looser heuristic (their report doesn't give a per-file breakdown to
   check against).
2. **My reachable-graph parse (135) undercounts by design where EPIC 0's overcounts.**
   A strict per-file top-level-key regex (no YAML semantics) over the same 26
   included files returns 212, not 135 — because it counts hidden templates
   (`.foo:` base templates, e.g. `.ultra_quality_base`, `.security_base`,
   `.integration_base` — at least 15 of these across the files read) and other
   non-job top-level keys a naive scanner can't distinguish from real jobs. EPIC 0's
   161 plausibly comes from a similar looser count that a strict YAML/`script:`
   filter would trim.

**Verdict: the "124 of 161" ratio (≈77%, or 82% per their own stated math) is
directionally unchanged and still a fair characterization** — this audit's
independent 71-of-135 reachable-graph count is 53%, lower mainly because it
excludes hidden templates, thin CANONICAL-adjacent `mix test <file>` wrappers, and
declines to count aggregation-only gate jobs as "logic." **No evidence that the
underlying migration work has started**: zero jobs call `mix dev.validate` in
either count, and the four `quality:*` jobs P5.2's own note says were migrated
still delegate to `quality-unified.sh`, not to `mix dev.validate` — see next
paragraph.

**Correction to the task briefing's premise**: P5.2's evidence line (E33.0) says
main landed a **differential-gate rewrite of `quality-full.sh`** (the local push
gate script), not a migration of any `quality:*` GitLab CI job. `ultra-quality.yml`
still shows `quality:unified`/`quality:comprehensive`/`quality:release`/
`quality:scheduled` all calling `.gitlab-ci/scripts/quality-unified.sh <profile>
detect` verbatim (lines 52, 91, 120-121, 152) — **none of the four call
`quality-full.sh` or `mix dev.validate`**. `quality-full.sh` and
`quality-unified.sh` are two separate scripts (the "CI-only second stack", §4).
There is nothing to "verify as now CANONICAL" in CI — the 4 `quality:*` CI jobs are
unchanged INLINE_LOGIC (delegates-to-repo-script bucket) exactly as EPIC 0 found
them.

## 4. The CI-only-invisible-stack finding, expanded

E41.0's citation ("`quality-unified.sh` + `cache-manager.sh` are live via
`.gitlab-ci.yml:30,51`") is stale at those line numbers — the file has since been
edited (root file now 508 lines; the CLAUDE.md doctrine table at the top of this
repo's own root doc also independently confirms edits through 2026-08-15). Current
citations, re-verified by direct grep against the present tree:

- `cache-manager.sh` — **`.gitlab-ci.yml:394`** (`cache:maintenance` job, `.pre`
  stage, `schedule`-only) and **`ultra-monitoring.yml:130`** (`cache:performance`
  job). Two call sites, not one.
- `quality-unified.sh` — **`ultra-quality.yml:52, 91, 120, 121, 152`** — five call
  sites across the four `quality:*` jobs (one job, `quality:release`, calls it
  twice: `detect` then `verify`).

Both scripts remain entirely absent from:
- `scripts/ci/quality-parity-check.sh` (confirmed by EPIC 0's own read of that
  script — it checks file existence/executability/literal strings, not step
  sequences, and "does not know `quality-unified.sh` exists")
- `scripts/ci/local-gitlab-quality.sh` — this audit read the file in full. Its
  `run_or_skip` table (lines 72-93) calls `mix format`, `mix compile`, `mix
  check.doctrines`, `mix check.precommit`, `mix credo --strict`, `mix
  truth.validate`, `mix quality.gates`, `mix sobelow --config`, `mix deps.audit`
  directly — i.e. it re-derives the **pre-existing** canonical `mix check.*` layer
  from EPIC 0's finding, not `quality-unified.sh`'s CI-only profile logic, and
  **not** the new `mix dev.validate`. A developer running this script locally
  before push validates a materially different check set than what
  `quality:unified`/`quality:comprehensive`/`quality:release` actually run in CI.
- `mix dev.validate` (does not exist as a callable target from any script yet)

**New finding this audit adds**: a third toolchain declaration.
`.gitlab-ci/supply-chain.yml:29` pins
`image: registry.gitlab.com/prismatic-platform/ci:elixir-1.16-otp-26` — distinct
from the root default (`elixir:1.19.0-otp-28`, `.gitlab-ci.yml:176`) and from
`version-management.yml:26`'s `hexpm/elixir:1.19.4-erlang-27.3.1-...`. This is the
third toolchain EPIC 0's finding #4 already named ("Elixir 1.19/1.17/1.16 and OTP
28/26.2.5.2/26.2... across CI, release and local-CI") — confirmed still present,
now with an exact file:line. Since no cache key anywhere in the 26 included files
includes toolchain identity (all keyed on `mix.lock` alone, e.g.
`warmup.yml:70-71`, `:79-80`), a supply-chain job compiling under 1.16/OTP-26 and a
quality job compiling under 1.19/OTP-28 could theoretically collide on a shared
cache key if GitLab's cache scoping ever changed — currently avoided only because
each job's `.pre`-stage warmup dependency happens to rebuild deps per-image, which
is itself the redundant-compile problem EPIC 0's finding #3 describes at the
CI layer, parallel to the local push-gate 5x-compile finding.

**Duplicate job-name collision** (new, not in E41.0): `pipeline:analytics` is
defined in both `pipeline-efficiency.yml` and `ultra-monitoring.yml` with different
script bodies; `performance:regression` is defined in both `ultra-monitoring.yml`
and `ultra-performance.yml`, likewise different. Both pairs are included
unconditionally in `.gitlab-ci.yml`'s `include:` block. GitLab CI merges included
files by job name with last-write-wins; this means one of each pair's script body
is silently discarded at pipeline-compile time, with no warning in
`ci:config:self-check`'s lint (`scripts/ci/lint_gitlab_ci.sh`, which checks file
existence and tag policy, not cross-file job-name collisions). Worth a follow-up
audit item, orthogonal to P5.1/P5.2's validation-logic scope.

## 5. Recommended migration order for P5.2

Ranked by risk (blast radius if the new profile behaves differently) crossed with
value (how much duplicate logic it retires). Recommendation only — not
implemented here.

1. **`doctrine:*` jobs (4 jobs, `doctrine-enforcement.yml`)** — lowest risk, already
   call `mix check.doctrines` directly with no shell logic in between. Migrating
   these is really just deciding whether `mix dev.validate` subsumes
   `check.doctrines` as a node or wraps it unchanged. Also the highest-visibility
   win for fixing `doctrine:no-verify-detector`'s dead-scope bug (§2) as part of
   the same change, since the new graph's whole premise is honest changed-file
   scoping.
2. **`merge_train:fast_check` / `merge_train:full_validation`** — small, self-
   contained, already conceptually named after profile tiers ("fast"/"full") that
   map almost 1:1 onto the target `mix dev.validate fast`/`full` split. Fixes the
   silently-swallowed `credo \|\| true` as a side effect.
3. **The 4 `quality:*` jobs (`ultra-quality.yml`)** — highest value (this is the
   actual CI-only invisible stack, §4) but requires `quality-unified.sh`'s profile
   logic to be fully reconciled against `quality-full.sh`'s differential-gate
   rewrite (E33) first, per P1.4's own note that this exact wiring was deliberately
   deferred. Do this only after E33.1/E33.2 land — attempting it earlier risks
   silently narrowing what CI checks versus what the push gate checks, in the
   opposite direction of today's problem.
4. **`security:sobelow` / `security:deps` / `security:secrets`** — real value
   (dialyzer/sobelow/deps-audit are gaps in every existing `mix check.*` profile,
   not just YAML duplication) but requires designing the new nodes first, not just
   rewiring call sites. Do this after deciding whether dialyzer/sobelow become
   first-class `mix dev.validate` nodes.
5. **`enterprise:security:sast` / `enterprise:quality:nmnd` /
   `enterprise:quality:performance`** — delete-then-migrate, not migrate: fold into
   their `security:*`/`nmnd:*`/`performance:*` counterparts first (they're
   duplicate implementations, not independent logic), then whatever survives
   migrates through the same path as #4.
6. **`test:*` jobs (`test.yml`)** — value is high (this is where E60's affected-
   test-selection work pays off) but correctness risk is highest: partition counts,
   `--exclude`/`--only` tag combinations, and `changes:` globs are all doing
   scope-narrowing today that the new graph's scope resolver would need to
   reproduce exactly or the CI job's effective test coverage silently shrinks.
   Sequence after E60 ships, not before.
7. **`shellcheck.yml`'s 3 jobs and `sparkline-contracts.yml`'s 3 hand-rolled `jq`
   jobs** — lowest priority for P5.2 specifically (they don't duplicate `mix
   check.*`/`mix dev.validate` logic at all, since no Elixir-side equivalent
   exists for either). Worth tracking as separate follow-up tasks
   (`mix check.shell`, `mix sparkline.contracts.breaking_check`, etc.) but out of
   P5's "make validation jobs call `mix dev.validate`" framing — there's nothing to
   redirect them to yet.
8. **`evolution.yml`'s 7 jobs** — defer pending the UNCLEAR scope call in §2 (row
   for `evolution:*`/`healing:*`/`guardian:*`). If a human decides these count as
   "validation logic" for P5.2's purposes, they'd sequence after everything above
   since they call *other* mix-family commands (`autoevolve`, `autoheal`) that are
   themselves outside the `mix check.*`/`mix dev.validate` lineage entirely.

**Do not touch in P5.2** (confirmed INFRASTRUCTURE, matches the plan's own deferral
language): all `deploy:*`, `release:*`, `enterprise:deploy:*`, `enterprise:monitor:*`,
`enterprise:rollback:*`, `review:*`, `chatgpt:*`, `supply_chain:*`, version-bump
jobs, `hawkeye_snapshot*`, `tamper_guard:*`, `submodule:integrity:guard`,
`ci:config:self-check`, `ci:runner:diagnostics`.

## 6. P5.3 note (local emulation, cross-checked while reading these files)

The task briefing's premise that `local-gitlab-ci.sh` and `local-ci-{services,doctor,
env}.sh` are "already gone" is not accurate — **all four files are still present on
disk** in `scripts/ci/` (683/615/340/125 lines respectively, matching EPIC 0's line
counts exactly, so unmodified since that audit). What P5.3 actually found (and this
audit independently confirmed via `grep -rln` for all four names) is that they have
**zero live callers** outside their own file and outside stale copies under
`.claude/worktrees/agent-*/` (13 abandoned worktree snapshots, not live code) and
documentation/audit reports that merely name them. `local-gitlab-quality.sh` and
`local-gitlab-runner.sh` are the two with real callers: `justfile`,
`.gitlab/merge_request_templates/Default.md`, `scripts/ci/install-hooks.sh`,
`scripts/setup-local-gitlab-runner.sh`, and each other. P5.3's "decide on caller
evidence" resolves cleanly to: delete the four zero-caller files, keep the two with
callers — but "delete" is still a pending action, not a completed one, as of this
tree.
