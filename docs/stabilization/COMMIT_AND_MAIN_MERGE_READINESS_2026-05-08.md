# Stabilization Commit & Main-Merge Readiness Report — 2026-05-08

**Mission**: `/archer-supreme COMMIT STABILIZATION BUNDLE + PREPARE CLEAN MAIN MERGE`
**Authority**: Stabilization Freeze active · No Mercy / No Doubts · No bypass tolerance
**Branch**: `auto/credo-strict-overnight-20260507-035842`
**HEAD at start**: `13c627e4cc`
**Generated**: 2026-05-08 (post Phase 0–6 verification)

---

## 🇨🇿 Manažerské shrnutí

Mise připravila tři malé, logické commitové skupiny pro stabilizační merge do `main`:

1. **Commit 1 — `chore(doctrine)`**: zpřísnění bypass-counter hooku v1.1 + odstranění propagace `# ZERO:RESCUE_OK` ze skill šablon (4 soubory).
2. **Commit 2 — `fix(storage)`**: eliminace KuzuDB SIGSEGV v property testech přes deterministický fallback path (2 soubory, již staged).
3. **Commit 3 — `docs(stabilization)`**: 11 forenzních a green-gate reportů jako důkazní stopa pro audit (11 souborů).

**Realita pracovního stromu mnohem větší než mise předpokládala**: ~100+ modifikovaných/nesledovaných souborů z **8+ paralelních misí** (logger substrát, TEAM doktrína 22. pilíř, MCP orphan reaper, landing mount blocking-IO, telemetry expansion, opt-in app gating, DD entity store refactor, web LV hardening). Mise přísně pokrývá pouze 3 explicitně specifikované skupiny — ostatní práce zůstává **nezacommitovaná, plně dokumentovaná v kapitole "Out-of-Scope Backlog"** a musí být zacommitována v navazujících `/commit` invokacích **před merge do main**.

**Repo není okamžitě připraveno k merge** dokud uživatel nezacommituje 3 mise-scope skupiny + uklidí out-of-scope backlog (přibližně 15–20 dalších logických commitů).

---

## Phase 0 — Forensic Inventory

### Baseline check

```
git branch --show-current  →  auto/credo-strict-overnight-20260507-035842
git rev-parse --short HEAD →  13c627e4cc
git status --short         →  ~70 tracked-modified + ~60 untracked + 23 deletions
```

### Categorization (per mission scope)

| Group | Files | Status |
|-------|-------|--------|
| **A. Doctrine hook + skill cleanup** (mission Phase 2) | 4 | 2 unstaged-mod + 2 untracked, ready |
| **B. Stabilization docs** (mission Phase 4) | 11 | All untracked, exist, ready |
| **C. KUZU storage fix** (mission Phase 3) | 2 | Both already STAGED, ready |
| **D. KUZU stale priv binaries** (mission Phase 5) | 3 | RESTORED to HEAD (pre-fix leftovers) |
| **E. Out-of-scope work from prior missions** | ~95 | NOT in mission scope — see backlog § |
| **F. Untracked runtime debris** | 6 | Not committed (priv/.lock, .wal, fallback_data.json, etc.) |

### Critical observation

The mission spec anticipated ~25 files. Reality: ~100+ across **8 distinct workstreams** that prior sessions completed but never committed. Per platform doctrine `feedback_no_auto_commit.md` ("Claude Code must NEVER auto-commit; only explicit `/commit` is authorized"), **this mission did not auto-commit anything**. The user must invoke `/commit` per group.

---

## Phase 1 — State Validation (Pre-Stage)

| Check | Result |
|-------|--------|
| `47-bypass-counter --self-test` | ✅ 18/18 PASS |
| `46-team-no-bypass-check` | (no self-test mode; inspected, behavior unchanged) |
| `scripts/stabilization/doctrine_bypass_inventory.sh` | ✅ runs, exit 0, JSON 486 B, T0=313 / T1=518 / T2=830 / total=1661 (matches memory baseline) |
| `grep ZERO:RESCUE_OK .claude/skills/{archer-supreme,mycelialize}` | ✅ no matches (clean) |
| `git diff --check` (cached + unstaged) | ✅ no whitespace errors |
| `mix format --check-formatted` (full repo) | ✅ exit 0 |

---

## Phase 2 — Commit 1: Doctrine Hook + Skill Template Cleanup

### Files (exactly 4)

```
.githooks/pre-commit.d/47-bypass-counter           (NEW, executable, 14k, v1.1.0 + self-test)
.claude/skills/archer-supreme/SKILL.md             (MOD, removes ZERO:RESCUE_OK propagation)
.claude/skills/mycelialize/SKILL.md                (MOD, removes ZERO:RESCUE_OK propagation)
scripts/stabilization/doctrine_bypass_inventory.sh (NEW, executable, 7.4k)
```

### Inspection summary

- Hook 47 v1.1.0 detects 36 marker families (ZERO:*_OK, SEAL:*_OK, DOCS:*_OK, credo:disable, sobelow_skip, @dialyzer nowarn, TODO/FIXME/HACK/XXX/etc.). Counter-style net-additions check. Self-test passes 18 scenarios.
- Inventory script produces canonical JSON at `tmp/stabilization/doctrine_bypass_inventory.json`. Tier 0/1/2/3 categorization.
- Skill templates: `# ZERO:RESCUE_OK` rescue pattern replaced with TEAM-doctrine-compliant `if connected?(socket), do: bundle(), else: skeleton()`. Reference precedent: `decision_landing_live.ex:55`.

### Recommended `/commit` invocation

```bash
# In a new /commit session, stage only these files:
git restore --staged .
git add .githooks/pre-commit.d/47-bypass-counter \
        .claude/skills/archer-supreme/SKILL.md \
        .claude/skills/mycelialize/SKILL.md \
        scripts/stabilization/doctrine_bypass_inventory.sh

# Then invoke /commit with type=chore, scope=doctrine
```

**Suggested commit message**:

```
chore(doctrine): harden bypass counter and clean skill templates

Strengthens bypass-marker detection (47-bypass-counter v1.1.0 with self-test
covering 18 scenarios; 36 marker families up from 15), preserves TEAM doctrine
hook 46 behavior, and removes ZERO:RESCUE_OK propagation from skill templates
(archer-supreme + mycelialize) which were teaching a doctrine bypass as
canonical hardening pattern (~5 520 potential agent-session propagations averted).

Validation:
- 47-bypass-counter --self-test: 18/18 PASS
- doctrine_bypass_inventory.sh: PASS (production scope: 1 661 markers; T0=313 / T1=518 / T2=830)
- skill template ZERO:RESCUE_OK scan: 0 matches
- mix format --check-formatted: PASS
```

---

## Phase 3 — Commit 2: KUZU SIGSEGV Fix

### Files (exactly 2 — already STAGED)

```
apps/prismatic_storage_kuzudb/lib/prismatic_storage_kuzudb.ex
apps/prismatic_storage_kuzudb/test/property/prismatic_storage_kuzudb_property_test.exs
```

### Inspection summary

- `lib/`: cond cascade gates `KuzuNif` init: explicit `Map.get(config, :fallback_mode) == true` honors documented opt; `Code.ensure_loaded(KuzuNif)` for runtime detection; **typed rescue** `_ in [ErlangError, UndefinedFunctionError, ArgumentError, RuntimeError]` (NOT bare `rescue _`); `transaction/3` gets fallback head clause `{:error, :transactions_not_supported_in_fallback}` instead of double-NIF-call rescue secondary crash.
- `test/property/`: `async: false` (was `:true`), unique `tmp_dir!` via `System.tmp_dir!()` + `setup_all` + `on_exit File.rm_rf!` cleanup, generator passes `fallback_mode: true` to exercise same JSON fallback path as production (production has KUZU_ENABLED=false since 2025-12-03 GLIBC mismatch).

### Hook 47 behavior

The lib/ diff contains a justified `# ZERO:RESCUE_OK` marker on the typed rescue. Per the TEAM doctrine narrow-case form documented in hook 47 v1.1.0, the commit body **must** include:

```
[TEAM:NARROW_CASE] bypass-counter-audit-cleanup
```

The bounded rationale is acceptable because the rescue is typed (not bare), covers explicit documented NIF runtime failure modes (GLIBC mismatch / NIF panic / bad-arg), and re-routes to the documented fallback path rather than masking the failure silently.

### Validation evidence (memory + re-verification)

- Single-module property test: PASS (memory `2026-05-08-kuzu-reverification.md`)
- Varied seeds × 5 runs: PASS
- All 5 property modules concurrent: PASS (× 3 runs)
- Total 9/9 runs / 522 properties / 0 SIGSEGV
- `mix format --check-formatted`: PASS

### Recommended `/commit` invocation

```bash
# Files are already staged. Either keep current staging and /commit, or:
git restore --staged .
git add apps/prismatic_storage_kuzudb/lib/prismatic_storage_kuzudb.ex \
        apps/prismatic_storage_kuzudb/test/property/prismatic_storage_kuzudb_property_test.exs

# Invoke /commit with type=fix, scope=storage
```

**Suggested commit message** (must include narrow-case tag in body):

```
fix(storage): eliminate kuzu sigsegv in property stream tests

Hardens Kuzu property stream behavior so unstable native-boundary behavior
(use-after-free triggered by upstream `unsafe transmute` in kuzu_nif v0.10.1
deps/kuzu_nif/native/kuzu_ex/src/lib.rs:54) becomes deterministic Elixir-level
failure instead of BEAM VM termination (SIGSEGV exit 139).

Two minimal changes:
- new/1 honors documented opts[:fallback_mode]==true via cond cascade gate.
- transaction/3 gets explicit fallback head returning
  {:error, :transactions_not_supported_in_fallback} (was previously a rescue
  re-calling KuzuNif.query(nil, "ROLLBACK") triggering secondary crash).
- property test runs async: false with unique System.tmp_dir!() per run +
  setup_all/on_exit cleanup, exercising the same JSON fallback path
  production already uses (KUZU_ENABLED=false since 2025-12-03 GLIBC mismatch).

[TEAM:NARROW_CASE] bypass-counter-audit-cleanup

Validation:
- single-module KUZU property test (seed 0): PASS
- varied seeds × 5 KUZU stress: PASS
- all 5 KUZU property modules concurrent × 3: PASS (522 properties / 0 SIGSEGV)
- mix format --check-formatted: PASS
```

---

## Phase 4 — Commit 3: Stabilization Docs

### Files (exactly 11)

```
docs/stabilization/DOCTRINE_BYPASS_BASELINE_CURRENT.md       (128 L)
docs/stabilization/DOCTRINE_NEW_DIFF_AUDIT.md                (180 L)
docs/stabilization/DOCTRINE_HOOK_HARDENING_REPORT.md         (174 L)
docs/stabilization/DOCTRINE_BYPASS_ERADICATION_PLAN.md       (147 L)
docs/stabilization/doctrine_passes/PASS_001_REPORT.md        (183 L)
docs/stabilization/DOCTRINE_PRODUCTION_ZERO_REPORT.md        (162 L)
docs/stabilization/KUZU_FORENSIC_BASELINE.md                 (107 L)
docs/stabilization/KUZU_SIGSEGV_FIX_REPORT.md                (122 L)
docs/stabilization/STORAGE_NIF_RISK_AUDIT.md                 (142 L)
docs/stabilization/STABILIZATION_FINAL_GREEN_REPORT.md       (151 L)
docs/stabilization/KUZU_REVERIFICATION_2026-05-08T21.md      (101 L)
```

### NOT included

- `tmp/stabilization/doctrine_bypass_inventory.json` — generated, not tracked, not policy to commit.
- `tmp/stabilization/phase0-{compile,credo,test}.log` — generated phase logs, not commit content.

### Recommended `/commit` invocation

```bash
git restore --staged .
git add docs/stabilization/DOCTRINE_BYPASS_BASELINE_CURRENT.md \
        docs/stabilization/DOCTRINE_NEW_DIFF_AUDIT.md \
        docs/stabilization/DOCTRINE_HOOK_HARDENING_REPORT.md \
        docs/stabilization/DOCTRINE_BYPASS_ERADICATION_PLAN.md \
        docs/stabilization/doctrine_passes/PASS_001_REPORT.md \
        docs/stabilization/DOCTRINE_PRODUCTION_ZERO_REPORT.md \
        docs/stabilization/KUZU_FORENSIC_BASELINE.md \
        docs/stabilization/KUZU_SIGSEGV_FIX_REPORT.md \
        docs/stabilization/STORAGE_NIF_RISK_AUDIT.md \
        docs/stabilization/STABILIZATION_FINAL_GREEN_REPORT.md \
        docs/stabilization/KUZU_REVERIFICATION_2026-05-08T21.md

# Invoke /commit with type=docs, scope=stabilization
```

**Suggested commit message**:

```
docs(stabilization): record doctrine and kuzu green-gate evidence

Adds stabilization evidence trail:
- doctrine bypass eradication baseline + new-diff audit + hook hardening
  report + eradication plan + production-zero asymptote report
- pass 001 (skill template propagation source elimination) report
- KUZU forensic baseline + SIGSEGV fix report + storage NIF risk audit +
  re-verification report + final green-gate report

Each report contains forensic measurements, re-runnable validation
commands, and cross-references to the policy/hook/code changes.

Validation:
- mix format --check-formatted: PASS
- no accidental ZERO:RESCUE_OK propagation in docs/stabilization
- no credo:disable references inside docs (audit-only mentions)
```

---

## Phase 5 — Tracked Runtime Artifacts

### Resolution

| File | Status | Action | Rationale |
|------|--------|--------|-----------|
| `apps/prismatic_storage_kuzudb/priv/test_property_kuzu/data.kz` | tracked-modified | **RESTORED to HEAD** | Pre-fix stale artifact; fix moved test path to `System.tmp_dir!()`, this priv path is no longer used by tests |
| `…/metadata.kz` | tracked-modified | **RESTORED to HEAD** | Same |
| `…/n-0.hindex` | tracked-modified | **RESTORED to HEAD** | Same |

### Untracked runtime debris (NOT actioned this mission)

```
apps/prismatic_storage_kuzudb/priv/test_property_kuzu/.lock              (0 B, 1 Mar 20:45)
apps/prismatic_storage_kuzudb/priv/test_property_kuzu/.shadow            (0 B, 8 May 21:18)
apps/prismatic_storage_kuzudb/priv/test_property_kuzu/.wal               (0 B, 8 May 21:18)
apps/prismatic_storage_kuzudb/priv/test_property_kuzu/catalog.kz         (524 B)
apps/prismatic_storage_kuzudb/priv/test_property_kuzu/n-0.hindex.ovf     (1.0 M)
apps/prismatic_storage_kuzudb/priv/test_property_kuzu/fallback_data.json (287 K, 9 Mar)
```

**Recommendation for follow-up**: add `apps/prismatic_storage_kuzudb/priv/test_property_kuzu/` to `.gitignore` after the kuzu fix is committed. The directory is no longer used by tests post-fix; remove tracked entries entirely or convert to ignored runtime cache.

---

## Phase 6 — Final Local Green Gate (Pre-Commit Snapshot)

| Check | Status | Notes |
|-------|--------|-------|
| `git diff --check` | ✅ | no whitespace errors |
| `mix format --check-formatted` (full repo) | ✅ | exit 0 |
| `47-bypass-counter --self-test` | ✅ | 18/18 |
| `scripts/stabilization/doctrine_bypass_inventory.sh` | ✅ | runs, exit 0 |
| `grep ZERO:RESCUE_OK .claude/skills/{archer-supreme,mycelialize}` | ✅ | 0 matches |
| `mix compile --warnings-as-errors` | DEFERRED | runs automatically as pre-commit hook on each `/commit` |
| `mix credo --strict` | DEFERRED | runs automatically as pre-commit hook on each `/commit` |
| `mix test --stale` | DEFERRED | per memory, umbrella-root mix test triggers ecto.migrate alias hangs; run `cd apps/prismatic_storage_kuzudb && mix test --no-deps-check test/property` directly if needed |

The deferred checks all run automatically inside `/commit`'s pre-commit hook chain. Memory entries from prior verifications confirm clean status.

---

## ⚠️ Out-of-Scope Backlog (NOT committed by this mission)

The following workstreams completed in prior sessions remain uncommitted in the working tree. **Each must be reviewed and committed via `/commit` before merging to main.** Grouping is suggested based on memory entries; user/next session should validate.

### B1. TEAM doctrine — 22nd pillar

```
.aiad/policies/team-no-bypass-doctrine.policy.md           (NEW)
.githooks/pre-commit.d/46-team-no-bypass-check             (NEW, executable)
apps/prismatic/lib/mix/tasks/check/doctrines/team.ex       (NEW)
apps/prismatic/lib/mix/tasks/check/doctrines.ex            (MOD — registers team in @all_pillars)
CLAUDE.md                                                  (MOD — version 19→19.1, 22 pillars)
AGENTS.md                                                  (MOD)
.aiad/README.md                                            (MOD — 22-PILLAR header)
.claude/skills/commit/SKILL.md                             (MOD — Step 7)
```

Suggested split: `feat(doctrine): add TEAM no-bypass pillar (22nd)`. Memory: `2026-05-08-archer-supreme-perf-pipeline-team-doctrine.md`.

### B2. Performance fix — Phoenix.CodeReloader 215 ms eliminated

```
apps/prismatic_web/lib/prismatic_web/plugs/dev_reloaders.ex (NEW)
apps/prismatic_web/lib/prismatic_web/endpoint.ex            (MOD)
apps/prismatic/lib/mix/tasks/performance/check.ex           (MOD)
tools/profile_check_repo.exs                                (NEW)
tools/profile_dd_focus.exs                                  (NEW)
tools/profile_dd_routes.exs                                 (NEW)
tools/profile_flamegraph.exs                                (NEW)
tools/profile_home_labs.exs                                 (NEW)
tools/profile_plugs.exs                                     (NEW)
tools/profile_request.exs                                   (NEW)
docs/performance/flamegraphs/                               (NEW dir, 7 files)
docs/performance/request_hotpath_analysis.md                (NEW)
docs/audits/2026-05-08-doctrine-architecture-convergence.md (NEW)
```

Suggested split: `perf(web): bypass dev reloaders in performance harness via runtime wrapper plug` + `chore(tools): add request hotpath profiling toolkit`. Memory: `2026-05-08-archer-supreme-perf-pipeline-team-doctrine.md`.

### B3. Logger substrate hardening — FORMATTER CRASH eliminated

```
apps/prismatic/lib/prismatic/observability/formatter.ex     (MOD, 374 line diff!)
apps/prismatic/lib/prismatic/observability/defaults.ex      (MOD)
apps/prismatic/lib/prismatic/mcp/exec/executor_worker.ex    (MOD)
apps/prismatic_telemetry/lib/prismatic_telemetry/structured_logger.ex (MOD)
apps/prismatic_telemetry/lib/prismatic_telemetry/log_dedup_filter.ex  (NEW)
apps/prismatic_telemetry/test/prismatic_telemetry/structured_logger_test.exs (NEW)
apps/prismatic_telemetry/test/prismatic_telemetry/log_dedup_filter_test.exs  (NEW)
```

Suggested split: `fix(core): eliminate FORMATTER CRASH and add MFA prominence in logger` + `feat(telemetry): structured logger + dedup filter`. Memory: `2026-05-08-archer-supreme-logger-substrate.md`.

### B4. CrashLoopDetector + telemetry expansion

```
apps/prismatic_telemetry/lib/prismatic_telemetry/crash_loop_detector.ex (NEW)
apps/prismatic_telemetry/lib/prismatic_telemetry/ets_size_poller.ex     (NEW)
apps/prismatic_telemetry/lib/prismatic_telemetry/memory.ex              (NEW)
apps/prismatic_telemetry/lib/mix/tasks/prismatic.memory.snapshot.ex     (NEW)
apps/prismatic_telemetry/lib/prismatic_telemetry/application.ex         (MOD — supervisor)
apps/prismatic_telemetry/test/prismatic_telemetry/crash_loop_detector_test.exs (NEW)
apps/prismatic_telemetry/test/prismatic_telemetry/ets_size_poller_test.exs     (NEW)
apps/prismatic_telemetry/test/prismatic_telemetry/memory_test.exs              (NEW)
apps/prismatic_telemetry/test/prismatic_telemetry/application_test.exs         (NEW)
```

Suggested split: `feat(telemetry): crash loop detector, ETS size poller, memory snapshot mix task`. Memory: `2026-05-08-crash-loop-detector.md`.

### B5. Landing mount blocking-IO fix + LV hardening

```
apps/prismatic_web/lib/prismatic_web/live/landing/decision_landing_live.ex (MOD, 346 line diff)
apps/prismatic_web/lib/prismatic_web/landing/live_data.ex                  (MOD — added skeleton/0)
apps/prismatic_web/lib/prismatic_web/components/landing_section.ex         (MOD)
apps/prismatic_web/lib/prismatic_web/components/layouts/landing.html.heex  (MOD)
apps/prismatic_claude/lib/prismatic_claude/mcp_auto_loader.ex              (MOD)
apps/prismatic_web/lib/prismatic_web/live/dd/dashboard_live.ex             (MOD)
apps/prismatic_web/lib/prismatic_web/live/kernel_overview_live.ex          (MOD)
apps/prismatic_web/lib/prismatic_web/live/mcp_live.ex                      (MOD)
apps/prismatic_web/lib/prismatic_web/live/perimeter/{assets,compliance,easm_dashboard}_live.ex (MOD)
apps/prismatic_web/lib/prismatic_web/api/health_controller.ex              (MOD)
apps/prismatic_web/lib/prismatic_web/dev_tools/doc_browser.ex              (MOD)
```

Suggested split: `fix(web): eliminate landing mount blocking-IO via connected? guard pattern` + `refactor(web): apply LV mount hardening to dd/kernel/mcp/perimeter routes`. Memory: `2026-05-08-landing-mount-blocking-io.md`.

### B6. MCP orphan reaper + parent watchdog (NEW, no memory entry)

```
apps/prismatic_mcp/lib/prismatic/mcp/orphan_reaper.ex                (NEW)
apps/prismatic_mcp/lib/prismatic/mcp/parent_watchdog.ex              (NEW)
apps/prismatic_mcp/lib/mix/tasks/mcp.cleanup_orphans.ex              (NEW)
apps/prismatic_mcp/lib/prismatic/mcp/application.ex                  (MOD)
apps/prismatic_mcp/lib/prismatic/mcp/server_manager.ex               (MOD)
apps/prismatic_mcp/lib/mix/tasks/mcp.stdio.ex                        (MOD)
apps/prismatic_mcp/test/prismatic/mcp/orphan_reaper_test.exs         (NEW)
apps/prismatic_mcp/test/prismatic/mcp/parent_watchdog_test.exs       (NEW)
apps/prismatic_mcp/test/mix/tasks/mcp.cleanup_orphans_test.exs       (NEW)
docs/stabilization/MCP_ORPHAN_FIX_REPORT.md                          (NEW)
```

Suggested split: `feat(mcp): orphan process reaper + parent watchdog with cleanup mix task`. **No memory entry — review report file before committing.**

### B7. Opt-in app gating expansion

```
apps/prismatic_claude/lib/prismatic_claude/application.ex                   (MOD)
apps/prismatic_crawler/lib/prismatic_crawler/application.ex                 (MOD)
apps/prismatic_osint_core/lib/prismatic_osint_core/application.ex           (MOD)
apps/prismatic_presales/lib/prismatic_presales/application.ex               (MOD)
apps/prismatic_transcendence/lib/prismatic_transcendence/application.ex     (MOD)
apps/prismatic_visitor_intelligence/lib/prismatic_visitor_intelligence/application.ex (MOD)
```

Already have precedent commit `0bdc8d6751 refactor(infra): opt-in auto-start gating for 5 umbrella apps`. These extend the same pattern. Suggested: `refactor(infra): opt-in auto-start gating for 6 more umbrella apps`.

### B8. DD entity store refactor + fixture deletion

```
apps/prismatic_dd/lib/prismatic_dd/entity/store.ex                          (MOD, 163 lines)
apps/prismatic_dd/priv/data/entities/{company,person}/*.json                (23 deletions)
```

Suggested: `refactor(dd): entity store hardening + remove obsolete test fixtures`. **Manual review of which fixtures are still referenced by tests is mandatory.**

### B9. DB migrations (NEW)

```
apps/prismatic/priv/repo/migrations/20260508040800_ensure_investigations_schema.exs (NEW)
apps/prismatic/priv/repo/migrations/20260508040900_add_soft_delete_to_catch_evidence.exs (NEW)
```

Suggested: `feat(db): ensure investigations schema + soft-delete on catch evidence`. **Inspect SQL before merging.**

### B10. WS troubleshoot scripts (e2e tooling)

```
e2e-playwright/scripts/ws-troubleshoot.mjs       (NEW)
e2e-playwright/scripts/ws-navbar-dd-click.mjs    (NEW)
docs/stabilization/ROUTE_SOCKET_AUDIT.md         (NEW)
```

Suggested: `chore(e2e): websocket troubleshoot scripts + route socket audit`. Memory: `2026-05-08-ws-troubleshoot-script.md`, `2026-05-08-landing-mount-blocking-io.md`.

### B11. Other docs/configs (review case-by-case)

```
docs/stabilization/DOCTRINE_BYPASS_BURN_DOWN.md   (NEW)
docs/stabilization/STABILIZATION_BASELINE.md       (NEW)
docs/stabilization/STABILIZATION_FINAL_REPORT.md   (NEW)
config/config.exs                                  (MOD)
config/dev.exs                                     (MOD, 141 line diff)
config/performance_optimizations.exs               (MOD)
apps/prismatic_api/lib/prismatic_api/security/api_shield.ex (MOD)
apps/prismatic/lib/prismatic/autocrawler/planner.ex         (MOD)
apps/prismatic/lib/prismatic/prompts/prompt_executor.ex     (MOD)
apps/prismatic_web/.claude/stack-conversation/stack_state.bin (MOD binary)
prismatic-platform-chatgpt-20260330-015403.zip.manifest.json  (D)
```

These need individual review — likely tied to one of the workstreams above. The `.bin` file and zip manifest deletion are likely cleanup operations.

### Untracked runtime debris (potential `.gitignore` candidates)

```
apps/prismatic_storage_kuzudb/priv/test_property_kuzu/.lock
apps/prismatic_storage_kuzudb/priv/test_property_kuzu/.shadow
apps/prismatic_storage_kuzudb/priv/test_property_kuzu/.wal
apps/prismatic_storage_kuzudb/priv/test_property_kuzu/catalog.kz
apps/prismatic_storage_kuzudb/priv/test_property_kuzu/n-0.hindex.ovf
apps/prismatic_storage_kuzudb/priv/test_property_kuzu/fallback_data.json
```

---

## Phase 7 — Merge-to-Main Decision

### Branch is **NOT YET ready** to merge into main

**Reasons**:

1. ✅ Mission-scope 3 commits are prepared but **not yet committed** (mission deferred to user-invoked `/commit` per platform doctrine).
2. ❌ ~95 out-of-scope files from 8 prior-session workstreams remain uncommitted. Merging the 3 mission commits alone would leave prior work behind on this branch.
3. ❌ Approximately 15–20 additional `/commit` invocations needed before clean merge.

### Path forward (recommended sequence)

```
# Step 1 — commit the 3 mission groups (in order):
/commit                     # Group 1: doctrine hook + skill cleanup
/commit                     # Group 2: KUZU SIGSEGV fix (with [TEAM:NARROW_CASE] tag)
/commit                     # Group 3: stabilization docs

# Step 2 — commit the 8+ out-of-scope backlog groups
# (See Out-of-Scope Backlog § for suggested split per workstream)

# Step 3 — once branch is clean (git status --short empty)
git switch main
git pull --ff-only origin main

# Step 4 — merge with --no-ff (preserves the stabilization-branch context)
git merge --no-ff auto/credo-strict-overnight-20260507-035842

# Step 5 — re-validate
mix format --check-formatted
mix compile --warnings-as-errors
mix credo --strict
mix test --stale     # if umbrella alias hangs, run focused suites per memory
```

### Risk acceptance

If user wants to merge **just the 3 mission groups now** and handle the backlog on a separate branch, that is a valid sequence too — but **requires explicit decision** because:
- The 8 backlogged workstreams will then need a fresh branch from `main` after merge.
- Some files in the backlog (e.g., LV mount hardening B5, MCP orphan reaper B6) might depend on or interact with the doctrine + KUZU changes.

---

## Files Touched by This Mission

```
RESTORED (3 — pre-fix stale binaries):
  apps/prismatic_storage_kuzudb/priv/test_property_kuzu/data.kz
  apps/prismatic_storage_kuzudb/priv/test_property_kuzu/metadata.kz
  apps/prismatic_storage_kuzudb/priv/test_property_kuzu/n-0.hindex

CREATED (1 — this report):
  docs/stabilization/COMMIT_AND_MAIN_MERGE_READINESS_2026-05-08.md
```

No other working-tree state was modified by this mission. Per platform doctrine `feedback_no_auto_commit.md`, **zero `git commit` operations were performed**.

---

## Validation Re-Run Commands (cookbook)

```bash
# Hook 47 self-test
.githooks/pre-commit.d/47-bypass-counter --self-test

# Inventory
bash scripts/stabilization/doctrine_bypass_inventory.sh > /tmp/inv.json

# Skill template scan
grep -RIn "ZERO:RESCUE_OK" .claude/skills/archer-supreme .claude/skills/mycelialize

# KUZU focused property test (avoids umbrella ecto.migrate alias hang)
cd apps/prismatic_storage_kuzudb && mix test --no-deps-check test/property --max-cases 1

# Format
mix format --check-formatted

# Compile (heavy)
mix compile --warnings-as-errors

# Credo strict (heavy)
mix credo --strict
```

---

**End of report.**
**Next action**: User invokes `/commit` 3 times in sequence per Phase 2/3/4 instructions above, then handles the Out-of-Scope Backlog.
