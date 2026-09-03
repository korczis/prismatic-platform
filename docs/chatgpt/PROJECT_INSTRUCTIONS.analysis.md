# Repository Analysis — derivation of the ChatGPT Project Instructions

Generated 2026-08-13 from `/Users/korczis/dev/prismatic-platform` @ branch
`refactor/mycelium-real-data-1890`, HEAD `88ae7aafcc`. Method: 8 parallel read-only research
agents (topology, workflow, architecture, doctrine, existing-AI-instructions, danger zones,
vocabulary/identity, testing) followed by direct verification of every contested claim.

Confidence legend: HIGH = read from the authoritative file. MEDIUM = consistent across several
sources but not exhaustively verified. LOW = omitted from the final instructions or explicitly
hedged.

---

## Project Identity

**Claim**: Czech-market OSINT + M&A due-diligence + CER/NIS2 compliance product on an
Elixir/Phoenix umbrella. The AI/agent/doctrine layer is internal development governance.

Evidence: `README.md` (Czech intro + English summary); `apps/prismatic_web/priv/content/_index.md`
(promo home, symlinked as `sites/promo/content`); product landing LiveViews
`live/landing/osint_dossier_live.ex` (49,000 CZK pilot), `live/landing/corporate_dd_live.ex`,
`/hr-screening`, `/cer`; `apps/prismatic_cer/lib/prismatic_cer.ex` names the addressable market
(500–6,000 Czech companies obliged by Law 266/2025 + 264/2025).
Confidence: HIGH.

Capabilities were accepted only where a route or LiveView backs them. M&A deal management and
presales scored as **aspirational** — the `/ma-*` skills exist but no `/ma` routes do; presales has
one LiveView. Recorded in the full version, dropped from the paste-ready version for space.

## Technology Detection

- Elixir umbrella, `apps_path: "apps"`, `elixir: ">= 1.17.0"`, version 0.6.0 (`mix.exs`). CI image
  `elixir:1.19.0-otp-28`.
- `ls -d apps/*/ | wc -l` → **96** app directories (the `ls apps | wc -l` figure of 98 includes
  `README.md` and `README_TEMPLATE.md`). The instructions say 96. CLAUDE.md says 98, AGENTS.md 95,
  `.windsurfrules` 44.
- Phoenix + LiveView + TailwindCSS + Flowbite; 9 endpoints, primary in `prismatic_web`.
- Storage: Postgres/Ecto, ETS (~604 lib files), Redis/redix, Cachex, DETS, DuckDB, KuzuDB
  (prod-disabled), Meilisearch.
- Tooling: `just` (~242 recipes), `mix` aliases, Credo (+ custom checks in `apps/prismatic_credo`),
  Dialyzer, ExCoveralls, StreamData, Mox, Bypass, Playwright.
- CI: GitLab primary (`.gitlab-ci.yml`, 20+ includes), GitHub Actions secondary/mirror.
Confidence: HIGH.

## Architecture

Traced: Endpoint → router pipeline → `live_session :hub` (`router.ex:604-1603`, behind
`pipe_through(:secure_authenticated_browser)` at :602) → LiveView → context module → Repo.
Supervision: `Prismatic.Application` root `:rest_for_one` over six domain supervisors, documented
in its `@moduledoc` and mirrored by `supervision_tree/0`. Mode-gated startup plus
`PrismaticKernel.ProductGate`.
Confidence: HIGH.

## Major Boundaries

Dependency direction verified by reading `mix.exs` deps: `prismatic_core` (36 dependents) ←
`prismatic` (17) ← `prismatic_web` ← `prismatic_api`. `grep` for `prismatic_web`/`prismatic_api`
in `apps/prismatic/mix.exs` returns nothing → the domain app never depends upward. Promoted to a
P0 instruction because it is the one boundary an LLM can cheaply destroy.
Confidence: HIGH.

## Sources of Truth

Chosen because each replaced a *wrong* default an LLM would otherwise use:

| Concern | Canonical | Wrong default it displaces |
|---|---|---|
| Gates | `mix.exs` `check.precommit` / `check.ci` | `.githooks/pre-commit.d/` filenames |
| Banned patterns | `check/doctrines/*.ex` | `.credo.exs` |
| Statistics | `mix health.score`, `PlatformTruth` | CLAUDE.md tables |
| Debt | `.aiad/baselines/*.count` | CLAUDE.md's "5,303 ZERO violations" |
| Completeness | reading code | `PrismaticApi.ImplementationStatus` |

## Invariants (selected, with evidence)

**live_session :hub** — `router.ex:602-1603`; hooks `live_session_hook.ex`, `locale_hook.ex`,
`social_meta_hook.ex`, `auth_hooks.ex`. HIGH.

**Root supervisor `:rest_for_one`** — `apps/prismatic/lib/prismatic/application.ex` moduledoc
L20-95, `supervision_tree/0` L245, builders L290/L300/L322. HIGH.

**MLOC migration placement** — `apps/prismatic/lib/mix/tasks/check/doctrines/mloc.ex:132`. HIGH
that the rule is documented; note the module is **not** in `@all_pillars`, so it is currently
unreachable as a check. Kept in the instructions anyway: the placement rule is correct regardless
of whether the checker runs, and violating it creates real migration chaos.

**DOCS pillar (@moduledoc/@doc/@spec/doctest)** — `check/doctrines/docs.ex`
(`check_moduledoc/2`, `check_doc_on_public/2`, `check_spec_on_public/2`,
`check_doctest_on_public/2`). Enforced in `check.ci` only. HIGH.

**TACH (test-per-module)** — `check/doctrines/tach.ex:43-130` + ratchet
`scripts/validate-tach-missing-tests.sh` vs `.aiad/baselines/tach-missing-tests.count` = 2437.
HIGH.

**OSINT adapter contract** — `apps/prismatic_osint_core/lib/prismatic_osint_core/behaviours/source.ex`,
`apps/prismatic_osint_sources/test/support/contract_test.ex` (requires `search/2`,
`get_details/2|1`, `health_check/0`, `rate_limit_info/0`), `adapter_test_case.ex`. HIGH. Added to
the paste-ready version during adversarial review — "add a new external integration" is a top-5
likely task and the draft had no answer for it.

**Banned-pattern lists** — quoted from the `@checks` module attributes of `zero.ex:52-73`,
`seal.ex:75-133`, `perf.ex:58-235`, `nmnd.ex:13-22`, `hygiene.ex:29-56`. HIGH. These regexes are
the single highest-density item in the artifact: each one converts a silently-rejected commit into
avoided work.

## Development Workflow

Canonical runner is `just`, wrapping `mix`; `mix` aliases are authoritative. Mapping stated in
three places (`justfile:517-536`, `mix.exs:457-474`, `.github/workflows/ci.yml:7-8`):
`just check ↔ mix check.fast`, `just precommit ↔ mix check.precommit ↔ .githooks/pre-commit`,
`just ci ↔ mix check.ci ↔ GitLab quality:ci`.
The root `Makefile` exists but is release/docker-scoped and not canonical. HIGH.

Stale command references found: CLAUDE.md cites `just monitor-production` and
`just production-rollback`; neither recipe exists. Recorded, not propagated.

## Test & Validation Workflow

- ~6,761 tests in `apps/*/test/`, ~600 in root `test/`. (A naive repo-wide `find` returns 23,616 —
  14,843 of them inside `.claude/worktrees/`. This alone justifies the search-exclusion rule.)
- No root `test_helper.exs`, no global `ExUnit.configure(exclude:)`; each app sets its own.
- `check.ci` excludes `property`, which is by far the most-used tag (6,685 occurrences) — the
  default gate skips the majority of tagged tests. Noted in the full version.
- Coverage is contradictory: `mix.exs` declares 80%; GitHub `test` job runs
  `mix coveralls.json --minimum-coverage 100`. Reported as contradictory rather than resolved.
- `e2e-playwright/` has zero CI references; the CI Playwright suite is under `sites/promo/`.
Confidence: HIGH except the "100% gate is effectively red" inference (MEDIUM — CI was not run).

## Existing AI Instructions Reviewed

| Source | Size | Consumer | Disposition |
|---|---|---|---|
| `CLAUDE.md` | 35 KB | Claude Code | Intent mined; numbers rejected; Claude mechanics dropped |
| `AGENTS.md` | 43 KB | Codex-style agents | Coding rules mined; agent registry dropped |
| `.windsurfrules`, `.rules` | 2.1 / 2.5 KB | Windsurf | Rejected as stale (44 apps, nonexistent `apps/prismatic_agents/`) |
| `.windsurf/rules/`, `.zed/`, `.gemini/`, `.aide/`, `.kilocode/` | 64 KB – 57 MB | various | Frozen Feb–May 2026; `.aide/aiad-index.json` exported 2025-11-11 with 2 agents |
| `.claude/` | 21 GB | Claude Code | 204 skills, 183 agents — structure noted, content not copied |
| `.aiad/` | 20 MB | tool-neutral | Policies used as *secondary* evidence behind the mix tasks |
| `apps/*/CLAUDE.md` | 92 files | Claude Code | Not merged (per-app scope) |
| `.github/copilot-instructions.md` | — | Copilot | Does not exist |

No existing ChatGPT Project Instructions artifact was found. `.claude/skills/chatgpt-{consult,pack,sync,workflow}`
and `scripts/chatgpt-*.sh` are the *delivery pipeline* (they package and upload context to ChatGPT);
`docs/AIAD-CHATGPT-INTEGRATION-*.md` concerns OpenAI as an LLM provider. Neither serves this
purpose.

Claude-specific mechanics deliberately excluded: slash commands (`/mycelialize`, `/orchestrate`,
`/archer-supreme`, …), the Task tool / sub-agent spawning, `.claude/modules/` tier tables, MCP
process-lifecycle hygiene, `AIAD-Override-*` commit trailers, `@rule` loading, and
"session termination on violation" framing. ChatGPT has no dispatcher for any of it.

## Conflicting / Legacy Guidance

Verified discrepancies between CLAUDE.md and the tree (all reproduced by direct check):

1. **FAST pillar machinery does not exist.** `ls .githooks/pre-commit.d/ | grep -i fast` → empty.
   No FAST policy file. CLAUDE.md:165 asserts it runs; :206 calls it "planned".
2. **Pillar counts conflict four ways**: 24 (CLAUDE.md:6), 23 (:148), 19 (:26, and the AGENTS.md
   banner), 16 (`.gitlab-ci.yml:95`). Registered `@all_pillars` = 20; `check.ci` runs 17;
   `check.precommit` runs 8.
3. **"9 pre-commit BLOCK" is wrong.** `check.precommit` passes
   `zero,seal,perf,hygiene,nmnd,tach,deps,rdme` = 8; DOCS is CI-only despite the comment at
   `.githooks/pre-commit:84`.
4. **`.githooks/pre-commit.d/` is largely dead.** The installed hook dispatches exactly four
   scripts (`03-ai-review-gate` blocking, `44-cze-language-check` advisory via `|| true`,
   `47-burl-base-url-hygiene` blocking, `48-cdup-component-duplication` blocking). The other 36 are
   never executed, and `pre-commit.d/README.md`'s claim that they are a fallback is false — there
   is no fallback loop.
5. **ZERO baseline**: CLAUDE.md says 5,303 violations; `.aiad/baselines/zero-bare-rescue.count` =
   **3,963**.
6. **CZE enforcement level**: CLAUDE.md/AGENTS.md say "Level 3 STRICT blocking"; the policy of
   record says `Enforcement: ADVISORY (Level 2 MODERATE)` with Level 3 explicitly future/opt-in.
   The hook is wired `|| true`. The instructions follow the policy + hook, not the prose.
7. **Regression-test enforcement is inert.** `.githooks/pre-commit-regression-test-enforcement`
   (504 lines) is never invoked by any hook, script, justfile or CI job, and its `fix:` detection
   is dead code (`commit_msg` is hardcoded empty at L364-378). The *rule* was kept; the *claim of
   enforcement* was dropped.
8. **TEAM and SCTX** have policies and hooks but neither is dispatched nor listed in the
   precommit/ci pillar sets — DOC-ONLY in practice.
9. `--no-verify` is only really defended by `.githooks/pre-push-aiad-gate-marker` (rejects pushes
   whose commits lack the `AIAD-Gate` marker); `.githooks/pre-commit-bypass-guard` and
   `46-team-no-bypass-check` are both orphaned.

## Ambiguities (carried into the instructions rather than resolved)

- `IR` = Investigation Representation (`apps/prismatic_ir_pvm`) vs Information Reasoning
  (`apps/prismatic/lib/ir/engine.ex`). Both real; instruction says "confirm which".
- `prismatic_perimeter` vs `prismatic_perimeter_web` vs `prismatic_perimeter_core`: the `_web` app
  holds ~65 forked business-logic files under a directory named `prismatic_perimeter`, and depends
  on `_core`, not on `prismatic_perimeter`. Verified by `diff` on
  `attack_surface/certificate_discovery.ex`. Instruction says which is canonical is **unresolved** —
  ask.
- 52 `*Orchestrator` modules including both `Canonical.Orchestrator` and `UnifiedOrchestrator`;
  ~40 mycelium modules. No single canonical one exists.
- `config/prod.exs:388` sets `:disabled_apps, [:prismatic_storage_kuzudb]` but nothing in
  `apps/*/lib` reads `:disabled_apps` — the key may be dead. The instruction states only the
  verifiable part ("KuzuDB is disabled in production; tolerate its absence", supported by the
  module's own moduledoc: "DISABLED since 2025-12-03").

## Compression Decisions

Priority model: P0 identity/boundaries/invariants/sources-of-truth/traps · P1 conventions,
validation detail, vocabulary · P2 technology inventory, secondary dirs · P3 generic advice.

Kept at full strength (P0): search-exclusion rule, `live_session :hub`, `:rest_for_one`,
dependency direction, sources-of-truth table, the literal banned-pattern list, the traps section,
`check.precommit` vs `check.ci`.

Compressed: the 96-app cluster map → one god-app sentence plus a layering line. The 20-term
vocabulary → dropped entirely from the paste-ready version (recoverable by reading the defining
module; the two genuinely dangerous ones, `IR` and mycelium/orchestrator sprawl, survive inside the
traps section where they change behavior). The doctrine-pillar table → replaced by "the mix.exs
aliases are what block you" plus the literal patterns.

Cut during trimming, in order: M5M task-sizing (recoverable, low behavioral delta for a chat
model); "LiveViews call contexts, not schemas" (MEDIUM confidence, cheaply rediscovered); "pre-push
… compilation proves little" (redundant with the first trap); KuzuDB merged into the README line;
wording compression across ~8 sentences.

Added during adversarial review: the OSINT adapter contract line (task 4, "add a new external
integration", had no answer).

## Excluded Information

- Per-app inventories, the 546/556-agent registry, the 233-command catalog, the workflow counts —
  all contested across sources and none changes an engineering decision.
- All hardcoded platform statistics; replaced by a pointer to `mix health.score` /
  `mix prismatic.stats.validate`.
- Deployment/Fly.io specifics, emergency-deploy env overrides, release packaging — ChatGPT will not
  execute these and they are recoverable from `justfile`.
- Claude Code mechanics (see above).
- Marketing register ("COSMIC CLEARANCE", "impossible missions"); the operational-discipline
  doctrine's own "boring external posture" rule argues against propagating it.
- Generic engineering advice ("write clean code", "add tests", "think step by step").

## Verification Round 2 (2026-08-13, second `/archer-supreme` invocation)

Seven agents re-verified the produced artifact claim by claim rather than re-deriving it. The
round-1 artifact contained **one security-critical error and four factual errors**. All are fixed
in the current `.txt`.

### Corrections applied

| Round-1 claim | Verdict | Corrected |
|---|---|---|
| "New authenticated UI route goes inside `live_session :hub` … outside it the auth hooks are silently dropped" | **WRONG — security-critical** | `live_session :hub` declares only `LocaleHook`, `SocialMetaHook`, `{LiveSessionHook, :hub}`; **none authenticates**. Auth is `pipe_through(:secure_authenticated_browser)` (router.ex:182-186); `current_user` comes from `on_mount {AuthHooks, :mount_current_user}` injected by `prismatic_web.ex:63,83` into every LiveView. Following round-1 literally would have shipped an unauthenticated route believed to be protected. |
| "~79% of lib files in apps/prismatic_osint_sources carry TODO/stub markers" | **INFLATED ~13×** | 10/167 = **6%**. The regex matched `placeholder:` in UI form metadata and the docstring "no stubs". |
| "apps/prismatic_claude returns {:error, :not_implemented} from MCP and agent execution" | **WRONG literal; real defect differs** | Zero such returns exist. The path does always fail, because it calls `Registry.lookup(Prismatic.Agents.Registry, …)` and that module is a `use GenServer`, not a Registry → rescued into `{:error, :execution_error}`. |
| "apps/**/README.md are auto-scaffolded — regenerate, don't hand-edit" | **WRONG** | `mix readme.scaffold` is idempotent and never overwrites; 0 of 4,435 files carry its `# RDME:GENERATED` marker. They are hand-written prose. Only "never cite one as evidence" survives. |
| "~344 LiveViews" | WRONG | 459 `*_live.ex`; 468 files `use PrismaticWeb, :live_view`. |
| "36 of its 40 scripts are orphaned" | numbers off | **34 of 38** (README.md excluded); conclusion unchanged. |
| "~40 mycelium modules" | understated 5× | **211** distinct `defmodule` names containing "Mycel". |
| "52 *Orchestrator … there is no single one — ask which" | incomplete | Git history resolves it: `UnifiedOrchestrator` is live (~82 refs, 6 commits/6mo); `Canonical.Orchestrator` has 3 refs, last touched 2026-04-11. Now stated as a fact, not a question. |
| "`use PrismaticOsintSources.ContractTest`" | syntax wrong + unused | The macro does `Keyword.fetch!(opts, :adapter)`, so the bare form raises; and **0 of 46 adapters use it**. Demoted out of the paste-ready version. |
| DOCS / FLLM / PERF-budgets / MLOC / TACH presented as enforced | OVERSTATED | DOCS + FLLM are CI-only; the doctest check greps for `iex>` and does not execute; FLLM checks CSS hygiene and explicitly does *not* verify Flowbite usage; the latency budgets have no wired-up gate (`performance-gate.sh` is referenced by no CI job); MLOC never runs; TACH has 2,437 grandfathered violations under a ratchet. Wording hedged or the claim dropped. |

### Additions from round 2

- **Registration gap** (highest-value): `Prismatic.OSINT.SourceRegistry` / `SourcesInitializer` — an
  adapter can implement the behaviour perfectly, pass tests, and never run. Round 1 would have led
  ChatGPT to ship exactly that.
- **Missing banned patterns** now included, all from `.credo.exs`-enabled custom checks: `Process.sleep`
  in `lib/` (`Regression.ProcessSleepInLib`), `GenServer.call/2` without timeout
  (`Regression.GenServerCallWithoutTimeout`), `spawn` without link (`Regression.SpawnWithoutLink`),
  `IO.puts` (`Warning.IoPutsInProduction`), `Enum.random` / `:rand.*` for determinism
  (`Warning.EnumRandomInProduction`, `Warning.RandInProduction`), `receive` without `after` (M5M).
  These are the patterns an LLM writing idiomatic Elixir trips *first*.
- **`mix check.doctrines --changed --pillar …`** — the seconds-scale targeted check, previously absent.
- **`check.ci` needs a running Postgres and takes ~5-10 min**; `credo` there is `--mute-exit-status`
  and never fails the gate. Round 1 implied `check.ci` was a self-contained pass/fail.
- **"Fix the code, not the assertion"** and **"grep the umbrella for callsites before renaming"** —
  both gaps found by simulating tasks 2 and 3.
- **ADR requirement** for cross-app moves and dependency/storage swaps (`docs/adr/`, 58 ADRs).

### Peer-session tip, checked (2026-08-13)

A parallel session flagged `docs/reports/doctrine_enforcement_matrix.md` as a place where pillars are
labelled `declarative_only` / `MISLEADING`. Read it: it corroborates two round-2 corrections and is
itself a third data point for the sources-of-truth rule.

- Corroborates: **FLLM** — "Does not verify specific Flowbite component usage" (matrix:58), matching
  the round-2 hedge. **M5M** — flagged `MISLEADING` because its two checks (`process_sleep_over_5min`,
  `infinite_receive_without_after`) are unrelated to the "5-minute task discipline" CLAUDE.md
  advertises; a workflow norm that cannot be statically enforced.
- **But the matrix is itself stale.** Dated 2026-03-27 (`7af6441d88`), it states "Pre-commit: 6 blocking
  + 4 advisory" with "Advisory: PERF -> TACH -> DOCS -> FLLM" (matrix:72-76). Today `mix.exs`
  `check.precommit` passes `--pillar zero,seal,perf,hygiene,nmnd,tach,deps,rdme` — **8 blocking, with
  PERF and TACH among them and DOCS absent entirely**. The artifact is derived from the alias, so it
  is unaffected; the matrix joins CLAUDE.md, AGENTS.md and `.windsurfrules` as prose that disagrees
  with the executable definition. This is precisely the failure mode the artifact's sources-of-truth
  section exists to prevent, so no wording change was needed.

The same tip corrected a misattribution — that `/archer-supreme`'s parallel colored agents come from
`.claude/agents/**/*.md` (native subagent definitions auto-discovered by the harness), not from
`.aiad/protocols/COMMAND_ORCHESTRATION_RUNTIME.md` (an anti-regression guardrail written afterwards).
Verified as not affecting these deliverables: the only mention of sub-agent spawning in this analysis
is in the list of Claude-specific mechanics deliberately **excluded** from the ChatGPT instructions,
and `PROJECT_INSTRUCTIONS.txt` mentions orchestration nowhere.

### Git-history findings (Phase 8, skipped in round 1)

- CLAUDE.md last changed 2026-07-21 with 15 commits in 3 months; `check/doctrines/` last changed
  2026-06-07 with 2. **CLAUDE.md is ~6 weeks fresher and churns 7.5× faster than the checkers it
  describes** — it is aspirational-ahead, which is now stated in the artifact.
- Active migrations an assistant will collide with: mycelium real-data (this branch, 2026-07-26→30),
  prompt-library consolidation (ADR-025, retired old prompt subsystems), ZERO bare-rescue remediation
  in 4 repo-wide tranches (which is why almost every file has a recent commit date that means
  nothing), AIAD gate hardening, canonical domain/provenance spine (ADR-028).
- Recently deleted: `.claude/commands/` (229 files), top-level `prismatic_ui/`, auto-generated mix-task
  property tests. Docs citing those paths are stale.
- Working tree at analysis time: 44 files changed (+2444/-1237), including an uncommitted OSINT
  sanctions name-matching feature and large edits across the Czech OSINT adapters.

### Adversarial task simulation (round 2 result)

ADEQUATE: 1 (add feature), 5 (why does this work), 9 (README vs code), 10 (tests compile).
PARTIAL→fixed: 2, 3, 4, 7, 8 via the additions above. Remaining known-weak: task 6 ("where should
this module live") — with 96 apps there is no crisp new-app-vs-existing-app rule to state, so the
artifact deliberately says nothing rather than inventing one.

## Character Budget

Measured with `wc -m .ai/chatgpt/PROJECT_INSTRUCTIONS.txt` — recording the command so the next
reader can reproduce it rather than trust the figure.

```
PROJECT_INSTRUCTIONS.txt (as committed)
  characters including whitespace : 7823
  lines                           : 56
  approximate tokens              : ~1960 (chars/4 heuristic)

round 1 (superseded)               : 7712 chars
round 2 before gate findings       : 7751 chars
uncompressed round-2 draft         : 9226 chars (trimmed by 1475 in priority order)
```

The final figure exceeds the 7,750 working target by ~73 characters. That is deliberate: the
AI-review gate required two additions to the paste-ready file — the owner-preference caveat on the
Redis and chart-stack rules — and the alternative was cutting a verified fact to protect a margin
derived from an unverified limit. If the field rejects the paste, use the trim order below.

**Verified Project Instructions limit: NOT ESTABLISHED.** OpenAI's help-center article on Projects
returned HTTP 403 and could not be read. Third-party sources (2026) consistently report **8,000
characters** for project-level instructions versus 1,500/5,000 for global custom instructions, but
no official source was reachable, so this is treated as unverified.

Working target: ≤7,750 characters, i.e. the community-reported 8,000 minus a ~250-character safety
margin. The artifact is 7,823 — see the note above on why it overshoots.

If the field rejects the paste, trim in this order — each cut is self-contained and loses the least
behavioral value first:
1. `COMMUNICATION` sentences 2–4 (−330)
2. `REPO-SPECIFIC TRAPS` bullets 4–6 (perimeter fork, orchestrator sprawl, ImplementationStatus) (−600)
3. The OSINT adapter contract line (−260)
4. `ORIENTATION` bullets 1–2 (−320)
5. Escape-hatch marker paragraph (−300)
That sequence reaches ~5,900 characters while preserving every P0 rule.

## Evidence Index

```
Claim:  What blocks a commit is mix.exs, not .githooks/pre-commit.d/
Evid:   mix.exs "check.precommit"/"check.ci" aliases (quoted verbatim);
        .githooks/pre-commit L131-154 dispatches exactly 4 scripts;
        ls .githooks/pre-commit.d/ → 40 entries
Conf:   HIGH

Claim:  Dependency direction prismatic_core ← prismatic ← prismatic_web ← prismatic_api
Evid:   apps/prismatic_web/mix.exs:70; apps/prismatic_api/mix.exs:55,57;
        grep prismatic_web|prismatic_api apps/prismatic/mix.exs → empty
Conf:   HIGH

Claim:  Authenticated UI must live in live_session :hub
Evid:   apps/prismatic_web/lib/prismatic_web/router.ex:602 (pipe_through), :604-1603;
        live/live_session_hook.ex, locale_hook.ex, social_meta_hook.ex, auth_hooks.ex
Conf:   HIGH

Claim:  Literal banned patterns
Evid:   apps/prismatic/lib/mix/tasks/check/doctrines/{zero:52-73, seal:75-133,
        perf:58-235, nmnd:13-22, hygiene:29-56}.ex; .githooks/pre-commit:50,58 (Layer-1 greps)
Conf:   HIGH

Claim:  .claude/worktrees/ are untracked full clones
Evid:   git ls-files .claude/worktrees → 0; directories contain complete apps/, config/, deps/
Conf:   HIGH

Claim:  garden/ is 109 submodules incl. prior platform generations
Evid:   .gitmodules (111 stanzas incl. garden/prismatic, garden/prismatic-legacy,
        data/reference, ai_drift_standalone); .gitattributes export-ignore
Conf:   HIGH

Claim:  OSINT sources and prismatic_claude are largely scaffolding
Evid:   132/167 lib files with stub markers in apps/prismatic_osint_sources;
        apps/prismatic_claude/lib/prismatic_claude/mcp.ex:684,693,714;
        bridges/mcp_bridge.ex:1465; apps/prismatic_ir_pvm/lib/stubs/mcp_client_adapter.ex
Conf:   HIGH

Claim:  ImplementationStatus hardcodes 100%
Evid:   apps/prismatic_api/lib/prismatic_api/implementation_status.ex — check_endpoint/2
        ignores args, list_by_status/0 hardcodes completion_percentage: 100.0
Conf:   HIGH

Claim:  Test env replaces MCP/agents/Ollama/perimeter/audit with mocks
Evid:   config/test.exs:23,215,273-275,279,293,326,330-332
Conf:   HIGH

Claim:  Baselines are the real debt figures
Evid:   .aiad/baselines/*.count read directly: zero-bare-rescue 3963,
        tach-missing-tests 2437, nmnd-blocking 3467, fllm-fouc 0, promo-broken-refs 1
Conf:   HIGH

Claim:  FAST pillar machinery absent
Evid:   ls .githooks/pre-commit.d/ | grep -i fast → empty; no .aiad/policies/*fast*
Conf:   HIGH

Claim:  Redis is real but ruled out for new work
Evid:   redix in mix.lock; PrismaticWeb.Redis child at
        apps/prismatic_web/lib/prismatic_web/application.ex:202; redis/{cache,llm_cache,
        session_store,rate_limiter}.ex; config/runtime.exs:69-120.
        The "no new Redis" half is an explicit standing directive from the project owner
        recorded in operator memory, not a repository artifact.
Conf:   HIGH (Redis exists) / MEDIUM (the directive — no in-repo policy file states it)

Claim:  Chart stack pinned to Chart.js + Cytoscape.js + p5.js
Evid:   Project-owner directive (2026-05-11) recorded in operator memory, overriding an
        earlier Contex/ECharts/D3 proposal. Not codified in .aiad/policies/.
Conf:   MEDIUM — behaviorally load-bearing, so included; re-verify before relying on it.

Claim:  OSINT adapter contract callbacks
Evid:   apps/prismatic_osint_core/lib/prismatic_osint_core/behaviours/source.ex;
        apps/prismatic_osint_sources/test/support/contract_test.ex, adapter_test_case.ex;
        ~20 adapter tests under test/adapters/czech/
Conf:   HIGH

Claim:  96 umbrella apps
Evid:   ls -d apps/*/ | wc -l → 96 (the "98" figure counts two README files)
Conf:   HIGH
```

## Security review of the artifact

The three `.ai/chatgpt/` files are **clean**: no secrets, tokens, keys, credentialed connection
strings, internal hostnames or customer names. The one price figure that appears (analysis doc only)
is public list pricing already rendered on the marketing landing page.

### Sensitivity classification and where these files may live

`PROJECT_INSTRUCTIONS.txt` describes exploitable operational detail: the live_session auth-boundary
class, which subsystems return fabricated `{:ok, …}`, the suppression-marker inventory, and the
existence of gate-skipping env vars. That is a curated orientation map, and it is classified
**internal**.

Verified repository visibility, 2026-08-13 — `gh repo view korczis/prismatic-platform --json
isPrivate,visibility` → `{"isPrivate":true,"visibility":"PRIVATE"}`, and the GitLab remote is
likewise private. **Both remotes are private, so committing these files here is not publication**
and this classification is satisfied by the repository as it stands.

Note for anyone re-checking this: `CLAUDE.md`'s footer advertises "Open Source" and links a GitHub
URL. That footer is a claim, not a permission bit, and it disagrees with the API. Resolve visibility
with `gh repo view`, never with the footer — a reviewer reading the footer will conclude these files
are being published and will be wrong. (This is the same transcription-over-verification failure the
rest of this document catalogues, and it caught the artifact's own commit once.)

**Standing condition**: if this repository is ever made public, or these files are mirrored to one,
they require review before that happens. The same applies to sharing them outside the team or with
a client. Nothing here needs redaction for internal use.

### The export itself is the disclosure — read this before pasting

The private-repo argument above covers *storage*. It does not cover *purpose*. This artifact exists
to be pasted into a ChatGPT Project, which sends it to OpenAI — a third party outside the
organisation. **That paste, not the commit, is the disclosure event**, and no repository setting
constrains it. Anyone treating "the repo is private" as sufficient has answered the wrong question.

What actually leaves the boundary, stated plainly so the decision is informed rather than implicit:
the auth-boundary mechanics (that `live_session` does not authenticate), which pre-commit scripts
are dispatched and which are inert, the banned-pattern list, the names of subsystems that return
fabricated `{:ok, …}`, and the existence of gate-skipping env vars. Together that is a reasonably
precise map of where this codebase is weakly defended.

The judgement made here, which the reader may overturn: this content is **operationally necessary**
rather than gratuitous. An assistant that does not know `live_session` fails to authenticate will
ship unauthenticated routes; one that does not know which gates are inert will trust a green run
that proves nothing. Withholding it produces worse code and a false sense of enforcement. The
export was explicitly requested by the repository owner, who is the party bearing the risk.

If that trade is not acceptable for a given audience, the paste-ready file degrades cleanly: drop
the `REPO-SPECIFIC TRAPS` section and the "only 4 of the 38 scripts" clause from `SOURCES OF TRUTH`.
The result is a weaker but still useful artifact, and the security-posture surface is largely gone.
Do not instead paste it into a shared, team-wide, or public ChatGPT Project — a personal Project is
the intended container.

### Separate finding — leaked credentials in git history

A read-only audit found credential material reachable in git history. Both remotes are private, so
the exposure is internal rather than public. No values were read or reproduced at any point, and
nothing was rotated — that is the repository owner's decision.

**The detail is deliberately not in this repository.** Inventory, exposure verdicts, blast radius
and rotation order live in **confidential GitLab issue #1908**. Writing an exploit chain into the
object store of the repository it applies to would widen the blast radius to every clone, backup,
CI artifact export and future visibility change — before any key has been rotated. The tracking
issue already serves remediation; git history would only serve an attacker.

This is worth stating as a rule rather than an incident note: **a vulnerability writeup belongs in
the tracker, not in the tree, until it is remediated.** An earlier revision of this commit violated
that and was blocked by the AI review gate, correctly. The local working file used to draft the
issue is untracked and stays that way.

## Known limitations of this artifact

- Two instructions (no-new-Redis, pinned chart stack) derive from the project owner's standing
  directives held in operator memory rather than from a repository file. They are behaviorally
  load-bearing and were included deliberately; if they are ever codified in `.aiad/policies/`,
  update this note.
- Counts (~344 LiveViews, 52 orchestrators, ~79% stub ratio, marker tallies) are point-in-time as
  of 2026-08-13 and will drift. They are used as *magnitude* signals, never as precise claims — the
  instructions tell ChatGPT to recompute statistics rather than quote them.
- The repository was analyzed on branch `refactor/mycelium-real-data-1890` with a large dirty
  working tree; a handful of mycelium/OSINT files were mid-edit. No conclusion in this document
  rests on an uncommitted file.
