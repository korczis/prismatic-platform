---
title: Doctrine Debt + Architecture Convergence Audit
date: 2026-05-08
classification: audit
status: AUDIT_ONLY (no code changes; planning deliverable)
scope: 6 tracks — bypass markers, migration ownership, router split, DD runtime
companion_artifacts:
  - tmp/audits/doctrine_bypass_inventory.json (machine-readable, 326 KiB)
  - tools/audits/build_inventory.py (regenerator script)
related_policies:
  - .aiad/policies/team-no-bypass-doctrine.policy.md
  - .aiad/policies/cdup-component-duplication-prevention.policy.md
related_audits:
  - docs/architecture/logger-substrate-audit.md (2026-05-08)
  - docs/performance/request_hotpath_analysis.md (2026-05-08)
---

# Doctrine Debt + Architecture Convergence Audit

> 🇨🇿 **Manažerské shrnutí**: Tento audit mapuje technický dluh platformy ve čtyřech rovinách: bypass markery (8 716 výskytů, drtivá většina jsou nevyplněné scaffold testy), migrace databáze (170 migrací rozdělených mezi `apps/prismatic` a `apps/prismatic_web` plus 24 sirotkovských v repo rootu — žádný `Repo` modul v `prismatic_web`), monolitický router (2 563 řádků, 998 rout, 13 `live_session` bloků s mega-blokem `/hub` zabírajícím 37 % souboru) a DD subsystém (4+ paralelních implementací persistence pro entity, případy, evidence). Žádný kód nebyl změněn — toto je **plánovací deliverable**. Doporučené první akce: zavedení gate "no new bypass" s baselinem, fáze 1 router-split (extrakce `/dev` → samostatný modul, ~46 LOC úspora), redukce DD legacy file-based store na read-through cache nad Postgres. Všechny změny vyžadují další PR + review; tento dokument je vstup do plánování, nikoliv implementační patch.

## Table of Contents

1. [Track A — Bypass marker inventory + classification + gate design](#track-a--bypass-marker-inventory)
2. [Track B — Migration ownership audit](#track-b--migration-ownership-audit)
3. [Track C — PrismaticWeb.Router split plan](#track-c--prismaticwebrouter-split-plan)
4. [Track D — DD canonical runtime audit](#track-d--dd-canonical-runtime-audit)
5. [Cross-cutting recommendations](#cross-cutting-recommendations)
6. [Action items priority matrix](#action-items-priority-matrix)
7. [References](#references)

---

## Track A — Bypass marker inventory

### Headline numbers (from `tmp/audits/doctrine_bypass_inventory.json`)

- **Total unique hits**: 8,716 (across 14 marker families, post-dedup on `(file, line, marker)`)
- **JSON inventory size**: 326 KiB (hits[] truncated to top 1,000 by classification priority; `summary.full_count = 8716`, `summary.truncated_at = 1000`)
- **Regenerator**: `tmp/audits/build_inventory.py` (Python; reads pre-collected `tmp/audits/raw/*.txt` grep dumps)

### Classification mix

| Classification | Count | % | Notes |
|---|---:|---:|---|
| `real_debt` | 5,733 | 65.8% | **Dominated by ~5,500 scaffold-test TODOs** — single logical debt item, not 5,500 |
| `acceptable_exception` | 1,534 | 17.6% | Markers with same-line rationale or ticket reference |
| `false_positive` | 880 | 10.1% | Strings inside literals, doc/policy explanations, forensics dumps |
| `unclassified` | 565 | 6.5% | Bare exemption headers needing human triage |
| `generated_or_vendor` | 4 | <0.1% | Credo regression-check fixtures |

### Top markers by raw count

| Marker | Count | Note |
|---|---:|---|
| `# TODO` | 5,948 | ~5,500 are auto-generated scaffold-test bodies; ~63 in production `lib/` |
| `TACH:EXEMPT` | 587 | 80% bulk-stamped `Pre-existing module, marker-only change` — hollow rationale |
| `REAL:DEMO_OK` | 478 | Demo/simulation OK in moduledoc/test |
| `[skip-gitl]` | 376 | Mostly forensics dumps quoting old commit msgs (`false_positive`) |
| `REAL:SIMULATION_OK` | 310 | Simulation modules whitelisted |
| `credo:disable-for-this-file` | 296 | File-level rule suppression headers |
| `TACH:PROPERTY_OK` / `INTEGRATION_OK` / `E2E_OK` | 165 | Coverage-tier exemptions |
| `--no-verify` | 91 (50 unique-line) | 9 are inside `apps/prismatic/lib/prismatic/aiad/no_verify_enforcer.ex` itself (meta-enforcer false positives — see classifier tuning below) |
| `ZERO:RESCUE_OK` | 80 | Defensive rescue boundaries |
| `OTEL:NO_LOGGING_OK` | 79 | Logging-omission exemptions |
| `credo:disable-for-next-line` | 57 | Pin-point suppression |
| `# FIXME` | 21 | Real bugs flagged |
| `# XXX` | 10 | All in one validator (Czech ISIR case-number format string `KSXX ## XXX ####/YYYY` — false positives) |
| `# HACK` | 6 | Documented hacks |

### Top apps by marker concentration

| App | Hits |
|---|---:|
| `apps/prismatic_web` | 4,940 (57%) |
| `apps/prismatic` | 750 |
| `apps/prismatic_claude` | 431 |
| `apps/prismatic_core` | 413 |
| `apps/prismatic_osint_core` | 255 |
| `apps/prismatic_agents` | 251 |
| `apps/prismatic_api` | 242 |
| `apps/prismatic_mcp` | 174 |
| `apps/prismatic_academy` | 162 |
| `apps/prismatic_storage_core` | 138 |

`prismatic_web` carries 57% of the marker mass — driven by ~2,000 scaffold-test TODOs in `apps/prismatic_web/test/`.

### Top 5 surprises

1. **`apps/prismatic/lib/prismatic/investigations/osint_enrichment/validator.ex` has 5× `# XXX`** — these are NOT bypass markers; they are the literal Czech ISIR insolvency case-number format `KSXX ## XXX ####/YYYY` documented in code. Classifier should whitelist via context (`KS` prefix or surrounding format string).

2. **`mendelized_consciousness.ex` carries `credo:disable-for-this-file` for both `RandInProduction` and `EnumRandomInProduction` without same-line rationale.** Easy win: add `# Why: Mendelian transcendental — randomness IS the algorithm`.

3. **`apps/prismatic/lib/prismatic/aiad/no_verify_enforcer.ex` is misclassified** — it carries 9× `--no-verify` references (the strings the enforcer searches for), but the `is_meta_enforcer` heuristic only checks `/check/doctrines/` paths. Fix: extend heuristic to include `*_enforcer.ex` filename suffix.

4. **TACH:EXEMPT at scale (587 hits)** — ~80% have identical comment `# TACH:EXEMPT - Pre-existing module, marker-only change`. This signals a bulk-stamp event that bypassed proper backfill. Technically `acceptable_exception` (has rationale), but the rationale is hollow. Recommendation: open per-app audit issues to backfill real test coverage or remove the marker.

5. **GITL discipline is healthy** — 376 hits of `[skip-gitl]` but only ~1–2 in actual code; the rest are forensics dumps in `apps/prismatic_core/.claude/reports/forensics/*.txt` quoting old commit messages.

### "No new bypass" gate design

**Goal**: prevent regression — new bypass markers MUST come with owner, expiry, issue ID, and removal plan.

#### Annotation format (the contract)

Single-line, machine-parseable, human-readable:

```
# BYPASS:ALLOWLIST owner=korczis expiry=2026-08-31 issue=PLAT-1234 reason="Migration TBD pending Ecto upgrade"
# credo:disable-for-this-file Credo.Check.Warning.IoPutsInProduction
```

Required fields:
- `owner=<github-handle | gitlab-handle>` — single point of accountability
- `expiry=YYYY-MM-DD` — hard deadline; gate rejects expired entries (with 14-day grace)
- `issue=<PLAT-NNNN | GH-NNN | MR-NNN>` — must match `^[A-Z]+-\d+$` or `^GH-\d+$` or `^MR-\d+$`
- `reason="<short rationale>"` — natural-language; minimum 10 chars; banned tokens: `TODO`, `FIXME`, `quick fix`, `temporarily`

Optional:
- `removal_plan="<sentence>"` — defaults to `reason` text
- `last_review=YYYY-MM-DD` — surfaced in audit reports

#### Where the baseline lives

- **Path**: `.aiad/baselines/doctrine_bypass_baseline.json` (committed)
- **Format**: same schema as `tmp/audits/doctrine_bypass_inventory.json`, but stripped to fingerprints `{file, line, marker, content_sha256_first_8}`
- **Generation**: `mix bypass.baseline` rewrites the file from current tree

#### How the gate detects "new" bypasses

`mix check.bypass_baseline` task runs in CI + advisory pre-commit:

1. Rebuilds inventory from current HEAD
2. Computes set difference vs baseline keyed on `(file, line, marker)`
3. Tolerates removals (paying down debt is free)
4. Tolerates moves (same `(marker, content_sha256_first_8)` re-anchored)
5. **Fails on additions** unless new hit carries valid `BYPASS:ALLOWLIST` annotation

#### Where the gate runs

| Stage | Mode | Behavior |
|---|---|---|
| Local pre-commit | advisory | Warns; does not block (avoids `--no-verify` temptation) |
| Pre-push | advisory | Same as pre-commit |
| GitLab CI `quality` stage | **blocking** | MR cannot merge with unannotated additions |
| Nightly `audit` cron | reporting | Opens auto-issue tagged `doctrine-debt-drift` for expired entries |

#### Implementation outline (NOT to be built this session)

Files to add in a follow-up MR:

1. `apps/prismatic/lib/mix/tasks/bypass/baseline.ex` — generates baseline JSON
2. `apps/prismatic/lib/mix/tasks/check/bypass_baseline.ex` — diff + annotation validator
3. `apps/prismatic/lib/prismatic/bypass/parser.ex` — `BYPASS:ALLOWLIST` annotation parser
4. `apps/prismatic/lib/prismatic/bypass/inventory.ex` — Elixir refactor of the Python builder
5. `.aiad/policies/bypass-allowlist.policy.md` — bilingual policy doc
6. `.aiad/baselines/doctrine_bypass_baseline.json` — initial baseline (full 8,716-hit set, fingerprinted)
7. `.githooks/pre-commit.d/45-bypass-baseline-advisory` — bash hook calling `mix check.bypass_baseline --advisory`
8. CI job in GitLab pipeline `quality` stage (no GitHub Actions per scope constraint)

#### Migration path for the existing 8,716 hits

- **Pre-existing entries grandfathered** into the baseline without annotations on day 1
- Tracking issue (proposed: `PLAT-DOCTRINE-DEBT-EPIC`) lists categories:
  - 5,500× scaffold-test TODOs → `test-debt-program`, single-shot fix campaign via `mix test.scaffold.audit`
  - 587× TACH:EXEMPT pre-existing → audit per-app, replace bulk-stamp with real rationale or remove
  - 296× `credo:disable-for-this-file` → already mostly justified (Mix tasks legitimately need IO.puts); add explicit rationale on header
  - 376× `[skip-gitl]` (mostly forensics) → exclude `.claude/reports/forensics/` from scan
- **Net new bypasses post-baseline** must use the annotation format from day 1

---

## Track B — Migration ownership audit

### Migration directory inventory

| Path | App | Count | Date Range |
|---|---|---:|---|
| `apps/prismatic/priv/repo/migrations/` | `prismatic` | 104 | 2023-12-12 → 2026-05-08 |
| `apps/prismatic_web/priv/repo/migrations/` | `prismatic_web` | 66 | `001` (legacy unprefixed) → 2026-03-28 |
| `apps/sparkline/priv/repo/migrations/` | `sparkline` | 18 | 2025-12-29 → 2026-03-11 |
| `apps/prismatic_ir_pvm/priv/repo/migrations/` | `prismatic_ir_pvm` | 11 | 2025-11-14 → 2026-03-11 |
| `apps/prismatic_prisc/priv/repo/migrations/` | `prismatic_prisc` | 5 | 2025-12-29 |
| `apps/prismatic_hawkeye/priv/repo/migrations/` | `prismatic_hawkeye` | 2 | 2025-12-28 → 2026-01-01 |
| `apps/prismatic_cer/priv/repo/migrations/` | `prismatic_cer` | 2 | 2025-12-06 → 2025-12-08 |
| `apps/prismatic_kernel/priv/repo/migrations/` | `prismatic_kernel` | 1 | 2025-10-06 |
| `apps/prismatic_audit/priv/repo/migrations/` | `prismatic_audit` | 1 | 2025-12-15 |
| `apps/ai_drift/priv/repo/migrations/` | `ai_drift` | 1 | 2026-03-11 |
| **`priv/repo/migrations/`** (repo root) | **— (orphan)** | **24** | **2024-10-18 → 2026-04-08** |
| `apps/prismatic_web/apps/prismatic/priv/repo/migrations/` | (ghost) | 0 | empty/untracked |

### Repo modules

6 real `Repo` modules across the umbrella, each targeting a different OTP app. **4 apps ship migrations without any `Repo` module**: `prismatic_web`, `prismatic_cer`, `prismatic_kernel`, `prismatic_audit`. Their migrations execute via cross-app Repo discovery (config wiring `config :prismatic_web, ecto_repos: [Prismatic.Repo]` at `config/config.exs:962-964`).

### Drift symptoms

1. **Two migration trees writing to the same DB.** `Prismatic.Repo` runs both `apps/prismatic/priv/repo/migrations/` (104) AND `apps/prismatic_web/priv/repo/migrations/` (66) against `prismatic_dev`. Total active migration set = 170 files split across two trees, ordered only by timestamp. Pre-timestamp web files (`001_*` … `010_*`) sort lexically BEFORE all timestamped files — they always run first regardless of intent.

2. **Apps with migrations but no Repo module** — `prismatic_web` (66), `prismatic_cer` (2), `prismatic_kernel` (1), `prismatic_audit` (1). The platform's own `mix check.doctrines/mloc` (`apps/prismatic/lib/mix/tasks/check/doctrines/mloc.ex:132`) flags this exact pattern as a violation.

3. **Cross-app schema ownership confirmed by content.** `apps/prismatic_web/priv/repo/migrations/001_create_users.exs` creates `:users`. `010_create_tenants.exs` creates `:tenants`. `20251005184900_create_investigations.exs` creates `:investigations`. These tables are core domain entities consumed by schemas in `apps/prismatic/lib/...`, inverting the dependency: domain app reads tables created by web app's migration tree.

4. **Orphaned root migrations** — `priv/repo/migrations/` at repo root contains 24 business-critical migrations (`20241018000001_create_investigation_cases_table.exs`, `20260326200000_create_dd_investigations_and_findings.exs`, `20260408050000_create_dd_decision_envelopes.exs`, etc.) that belong to no OTP app.

5. **Filename collisions risk** — `apps/prismatic/...20260223120000_create_osint_tool_runs.exs` AND `apps/prismatic_web/...20260223120000_create_osint_tool_runs.exs` share the same timestamp prefix. Same with `20260216220000_ensure_investigations_schema.exs`.

6. **Skip-suffixed migrations** — 13 files end in `.skip` or `.skip.skip` (mostly billing-related). Pattern suggests an earlier attempt to disable web-tree migrations rather than relocate them — incomplete cleanup.

7. **Ghost directory** — `apps/prismatic_web/apps/prismatic/priv/repo/migrations/` exists empty + untracked. Filesystem artifact from stale checkout.

### Web-owned migration classification

Of 66 files in `prismatic_web/priv/repo/migrations/`:
- **~7 web-legitimate**: sessions, user_tokens, MFA/lockout on users, oban_jobs, fix_sessions_binary_id
- **1 unclear**: conversion_events
- **~58 domain-misplaced**: users, tenants, investigations, llm_*, ops_*, agent_*, billing/subscriptions, czech legal, societies, validation, demo_runs, error_tracker, prospects, audit_logs

### Convergence plan (do NOT execute)

**Phase 0 — Lockdown** (no code changes, just freeze):
1. Stop adding new migrations to `apps/prismatic_web/priv/repo/migrations/` and `priv/repo/migrations/` (root). Optionally enforce via pre-commit guard.
2. Audit `schema_migrations` table in production: dump applied versions to confirm migration boundary.

**Phase 1 — Web → Domain Relocation** (single PR, no behavior change):
3. `git mv apps/prismatic_web/priv/repo/migrations/<file>.exs apps/prismatic/priv/repo/migrations/<file>.exs` for ~58 domain-misplaced files (preserve filenames AND `.skip` suffixes verbatim).
4. Keep web-legitimate files in `apps/prismatic_web/priv/repo/migrations/` until Phase 2.
5. Resolve filename collisions: rename newer-side `20260223120000_create_osint_tool_runs.exs` based on production `schema_migrations.inserted_at` order.
6. Remove `config :prismatic_web, ecto_repos: [Prismatic.Repo]` after `apps/prismatic_web/priv/repo/migrations/` is empty (or contains only Phase 2 candidates).

**Phase 2 — Resolve "no Repo, has migrations" apps**:
7. For `prismatic_cer` (2), `prismatic_kernel` (1), `prismatic_audit` (1): pick (A) `git mv` migrations into `apps/prismatic/priv/repo/migrations/`, OR (B) add real Repo module. **Recommended**: option A.
8. For `prismatic_web` remaining 7 web-legitimate migrations: same choice. If keeping in `prismatic_web`, add `apps/prismatic_web/lib/prismatic_web/repo.ex` AND separate database in `config/dev.exs`.

**Phase 3 — Repo-root orphan**:
9. `git mv priv/repo/migrations/*.exs apps/prismatic/priv/repo/migrations/` (24 files). All clearly belong to `Prismatic.Repo`. Verify no exact-timestamp duplicates against existing `apps/prismatic/...` tree.
10. Delete empty `priv/repo/` and `priv/repo/migrations/` from repo root.

**Phase 4 — Cleanup**:
11. Delete ghost `apps/prismatic_web/apps/prismatic/priv/repo/migrations/`.
12. Audit `perimeter_standalone/` migrations (out of current scope).
13. Update `mix check.doctrines/mloc` whitelist if any migration must remain outside canonical path.

**Deploy ordering**: file moves first (one PR), config cleanup AFTER deploy verifies no migration regression (separate PR). All `git mv`s preserve git history and `schema_migrations` compatibility (Postgres keys on bare version integer, not path).

---

## Track C — PrismaticWeb.Router split plan

### Verified structural facts

- **2,563 LOC** total
- **998 route declarations** (`live`, `get`, `post`, `put`, `delete`, `forward`, `match`)
- **78 `scope` blocks**, **25 `pipeline` declarations**, **13 `live_session` blocks**
- **`/hub` LiveView mega-scope (lines 576–1527)** holds **~37%** of file content (952 lines, 939 routes). Splitting this single block yields the biggest LOC win.
- **`/api` admin bundle (lines 2241–2504)** is the second-largest contiguous block (263 lines).

### Hard couplings (cross-cut)

1. **Aliases (lines 34–48)** — 11 plug aliases must be re-aliased in any extracted router.
2. **`live_session :hub` on_mount hooks** — `LocaleHook`, `SocialMetaHook`, `LiveSessionHook` live in `PrismaticWeb.*`. Extracted DD/OSINT routers would need to import them or duplicate (duplication breaks `LiveSessionHook` dispatch).
3. **Layouts** — `{PrismaticWeb.Layouts, :app}` and `:root`/`:landing` referenced ~13 times.
4. **Phoenix verified routes (`~p"/path"`)** — These macros work at compile time and resolve via the application's endpoint module. **`forward "/prefix", OtherRouter` does NOT carry `~p` references**. Verified routes inside the parent app referencing `~p"/api/v1/dd/cases"` will fail to verify if those routes are extracted via `forward`. **This is the dominant blocker.**
5. **OpenAPI spec module `PrismaticWeb.ApiSpec`** — Referenced in 8 pipelines via `plug PutApiSpec`.
6. **`Application.compile_env(:prismatic_web, :dev_routes)` at line 2514** — Compile-time gate; must be preserved.

### Phoenix routing capabilities — what actually works

| Mechanism | Works? | Helper Impact |
|---|---|---|
| `forward "/api/v1", PrismaticApiWeb.Router` | YES | `~p"/api/v1/..."` paths in target router NOT visible to parent's verified-route compile check |
| `import_routes Module` | NO | Phoenix has no such macro |
| Endpoint-level `Plug.Router` mounts | YES | Mount entirely separate Phoenix endpoints (already done for `prismatic_api`, `prismatic_perimeter_web`, `prismatic_hawkeye_web`) |

**Recommendation**: Use `forward` for prefixes that don't share `~p` references. For shared-helper prefixes, keep inline OR migrate `~p` callers to absolute string literals before extracting.

### Staged split plan

| Stage | Extract | LOC | Mechanism | Target Module | Risk |
|---|---|---:|---|---|---|
| **1** | `/dev` LiveDashboard + DevTools | ~46 | `forward` | `PrismaticWeb.DevTools.Router` | LOW |
| **2** | `/admin` (UnifiedConsole, deploy, observability) | ~46 | `forward "/admin"` | `PrismaticWeb.Admin.Router` | LOW |
| **3** | `/api/v1/visitor-intelligence` + beacon | ~50 | 3× `forward` | `PrismaticWeb.Api.VisitorIntel.Router` | LOW |
| **4** | `/api/cer` + `/api/perimeter` REST | ~75 | `forward` | `PrismaticWeb.Api.Compliance.Router` | LOW–MED |
| **5** | `/mcp` (mcp_protected) + `/mcp/validation` | ~62 | `forward "/mcp"` | `PrismaticWeb.Mcp.Router` | MEDIUM |
| **6** | `/webhooks/*` (stripe, dodo, mcp context, billing) | ~25 | `forward "/webhooks"` | `PrismaticWeb.Webhooks.Router` | LOW |
| **7** | `/api` public bundle (lines 1842–1967) | ~125 | `forward` group | `PrismaticWeb.Api.Public.Router` | MEDIUM |
| **8** | `/api` protected admin bundle (lines 2241–2504) | ~265 | `forward` | `PrismaticWeb.Api.Admin.Router` | MEDIUM |
| **9** | `/hub/dd/*` — extract `live_session :hub_dd` IN-PLACE | ~80 | sub-`live_session` | (no new module) | MEDIUM |
| **10** | `/hub/osint/*` — extract `live_session :hub_osint` IN-PLACE | ~110 | sub-`live_session` | (no new module) | MEDIUM |
| **11** | `/hub/ops/*` (90 ops routes) — extract `live_session :hub_ops` IN-PLACE | ~180 | sub-`live_session` | (no new module) | MEDIUM |
| **12** | `/hub/perimeter/*` → `forward` to existing `PrismaticPerimeterWeb.Router` | ~10 | `forward "/hub/perimeter"` | existing | HIGH |

**Cumulative LOC reduction (Stages 1–8 mechanical)**: ~700 lines off the parent router. Stages 9–11 (in-place reorganization): additional ~370 lines moved into clearly-bounded sub-blocks.

### Forbidden patterns

1. DO NOT duplicate pipelines across forwarded routers without a shared source (use `PrismaticWeb.RouterPipelines` macro module).
2. DO NOT `forward` deeper than 1 level (debugging nightmare).
3. DO NOT break `~p"/url"` Phoenix verified routes (compile -Werror after every extraction).
4. DO NOT move `LiveDashboard` mount across modules (special handling required).
5. DO NOT move CSRF/session pipelines to forwarded routers (must stay at endpoint level).
6. DO NOT mix `live` and forwarded LV routes inside the same scope.
7. DO NOT split mid-`live_session`.
8. DO NOT forget the catch-all 404 at line 2562.
9. DO NOT break `Application.compile_env(:prismatic_web, :dev_routes)` gate at line 2514.
10. DO NOT extract single-purpose routes like `/locale`, `/health*` (zero LOC saved, adds forward layer).

### Recommended FIRST stage

**Stage 1 — `/dev` extraction**. Lowest risk: dev-only routes, gated by compile-env, never referenced from production LV. Validates the `forward` mechanism end-to-end with minimal blast radius. Establishes the `PrismaticWeb.RouterPipelines` shared-pipeline pattern for subsequent stages. ~46 LOC saved.

**Concrete first commit**:
1. Create `apps/prismatic_web/lib/prismatic_web/dev_tools/router.ex` (~60 LOC)
2. Move lines 2520–2557 verbatim
3. Replace lines 2513–2558 in parent with conditional `forward`
4. Run `mix phx.routes | grep -E '^GET\s+/dev'` — verify count unchanged
5. Boot dev server, hit `/dev/dashboard`, `/dev/docs`, `/dev/tests`
6. Commit with `refactor(router): extract /dev routes to PrismaticWeb.DevTools.Router (-46 LOC)`

**Second-priority stage**: Stage 11 — In-place `/hub/ops/*` extraction into `live_session :hub_ops`. Highest LOC concentration (~180 lines), zero `~p` impact, no new module needed.

---

## Track D — DD canonical runtime audit

### Headline finding

The DD subsystem has accumulated **at least four parallel implementations**, explicitly documented in `apps/prismatic_dd/lib/prismatic_dd/canonical_case.ex:1-50` as "two parallel DD case worlds". The recent deletion of 32 `priv/data/entities/*.json` files (per `git status`) is one step in collapsing the legacy file path.

**Canonical baseline**: `Prismatic.Investigations` (Ecto schemas, Wave 1 complete per `apps/prismatic/CLAUDE.md`) + `PrismaticDd.Schemas.*` + `PrismaticDd.Persistence.WriteThrough` together already form the canonical persistence layer. The legacy ETS+file `PrismaticDd.Case.Store`/`PrismaticDd.Entity.Store` modules are write-through wrappers that should become **read-through caches** over Postgres.

### Parallel paths identified

| Path | Classification | Evidence (file:line) |
|---|---|---|
| `apps/prismatic_dd/priv/data/entities/{company,person}/*.json` | **DEMO/LEGACY** (in deletion) | 32 deletions in `git status`; loaded by `Entity.Store.load_all_from_disk/0` at `entity/store.ex:295-336` only when Postgres empty/disabled |
| `apps/prismatic_dd/priv/data/cases/{case-intellexa-cz-connection,2026-02-05-REDACTED-network}/` | **DEMO** (still on disk) | `Case.Store.load_all_from_disk/0` at `case/store.ex:411-427` |
| `apps/prismatic_web/priv/dd_cases/` | **LEGACY** (parallel file store) | `case_store.ex:38-43`; only consumer is `Cases.UnifiedCasesLive:220` |
| `cases/<slug>/{index.html,manifest.json,case.md,DD_REPORT.md,reports/*}` | **STATIC PUBLISH ARTIFACT** | 4 dirs at repo root; served via `endpoint.ex:108-110` |
| `Cases.UnifiedCasesLive` (route `/hub/cases` + `/hub/dd/cases/unified`) | **LEGACY DUPLICATE** of `DD.CasesLiveNew` | Router lines 1248, 1250; 348 LOC vs 1031 in CasesLiveNew |
| `PrismaticDd.Bulk.{Orchestrator,GroupProcessor,CheckpointStore,InfluenceScorer,PowerGraphBridge}` | **LEGACY** (superseded) | `apps/prismatic_dd/CLAUDE.md` explicit: "Being superseded by the Client/Loader pipeline" |
| `mix dd.seed.*` tasks (10 tasks) | **LEGACY** (use `mix System.cmd("mix"...)` + ETS checkpoints) | `apps/prismatic_dd/CLAUDE.md` "Bulk Seeding (Legacy)" section |
| `Investigations.Case` (`investigation_cases`) vs `PrismaticDd.Case` (`dd_cases`) | **PARALLEL CASE SCHEMAS** | Different identifier semantics: Investigations = `(identifier, identifier_type)` unique; PrismaticDd.Case = string slug PK |
| `Investigations.Storage.create_case/1` vs `PrismaticDd.Case.Store.save/1` | **PARALLEL CONTEXTS** | Different LiveViews call different paths; no cross-population |

### Proposed golden path

| Concern | Golden path | To deprecate |
|---|---|---|
| **Create (Investigation)** | `Prismatic.Investigations.Storage.create_case/1` (Ecto, `investigation_cases`) | Future merge of `PrismaticDd.Case` semantics into Investigations |
| **Create (DD Case shell)** | `PrismaticDd.Case` + `Persistence.WriteThrough.upsert_case/1` (Postgres `dd_cases`) | `PrismaticWeb.DD.CaseStore` (web/file-only); `PrismaticDd.Case.Store` ETS+disk → read-through cache |
| **Entity** | `PrismaticDd.Schemas.EntityRecord` (`dd_entities`) read via Postgres; ETS as **read cache** | `priv/data/entities/**.json` (full deletion); disk-fallback branch |
| **Entity (Investigations)** | `Investigations.CompanyEntity` + `IRResult.osint_data` JSONB | — (no parallel) |
| **Evidence (decision)** | `PrismaticDd.Schemas.EvidenceItem` (`dd_evidence_items`) wrapped by `Decision.EvidenceBundle` | `Blackboard` as evidence cache (keep but document as ephemeral) |
| **Evidence (collection)** | `Investigations.IRResult` (`ir_results`) | — (canonical) |
| **Graph** | `PrismaticDd.Schemas.RelationshipRecord` (`dd_relationships`) source of truth + `KuzuSync` as derived index | `Graph.Store` ETS becomes pure read cache; `Bulk.PowerGraphBridge` removed when Bulk retires |
| **Decision** | `Prismatic.Epistemic.VerdictSchema` + `VerdictArtifactEnforcer` | Inline scoring helpers in LiveViews |
| **Report** | `Investigations.EpistemicReport.to_markdown/1` → `ReportExporter.to_markdown/2` | `cases/<slug>/index.html` files = **publish artifact** (keep, mark generated) |
| **Persistence** | PostgreSQL primary; Meilisearch search (write-through); KuzuDB graph (write-through); ETS read cache | All file-based JSON (entities, cases) |

### Migration sequence (do NOT execute)

1. **Audit caller graph for `priv/data/entities/*.json`** — verify only `entity/store.ex:373` and `prismatic_flatzone/lib/prismatic_flatzone/dd_bridge.ex:31` reference these. Decide flatzone NZ asset migration. *(Risk: low; audit only.)*

2. **Migrate flatzone's NZ asset** — insert into `dd_entities` and update `DDBridge.load_nz_asset/0` to query Postgres. *(Risk: low.)*

3. **Promote `PrismaticDd.Entity.Store` to read-through cache** — flip default for `:persist_to_postgres` to `true` in non-test envs (currently `false` per `Persistence.WriteThrough.enabled?/0:26`). Remove disk fallback behind `DD_LEGACY_DISK=1` opt-in. *(Risk: medium; gate by env.)*

4. **Add `@deprecated` attributes** to `PrismaticWeb.DD.CaseStore` and `PrismaticDd.Case.Store.persist_to_disk/1`. *(Risk: low; compile warnings only.)*

5. **Document canonical flow** — write `docs/architecture/dd-runtime-canonical.md` consolidating all paths. *(Risk: zero.)*

6. **Consolidate `Cases.UnifiedCasesLive` → `DD.CasesLiveNew`** — port to `Investigations.list_cases/1` OR delete + redirect `/hub/cases` to `/hub/dd/cases`. Router comment lines 1296-1300 already states "Original file-based DD.CasesLive + DueDiligenceLive modules deleted" — finish that work. *(Risk: medium.)*

7. **Retire `PrismaticDd.Bulk.*`** — `apps/prismatic_dd/CLAUDE.md` already notes "Being superseded". Add deprecation logs. Run feature parity tests before removal. *(Risk: high if production seeding still uses bulk.)*

8. **Move static cases to `priv/static_cases/`** — currently at repo root, served via `Plug.Static` from `../../../../cases`. Improves release packaging. *(Risk: low.)*

9. **Delete legacy ETS file fallback paths** — only after step 3 has been live in production for one release cycle with no disk-fallback hits in telemetry. *(Risk: medium-high.)*

10. **Schema unification (LONG TERM)** — evaluate merging `Investigations.Case` and `PrismaticDd.Case` into a single canonical schema. UUIDs prevent slug-based URLs; needs careful URL-routing strategy. *(Risk: very high.)*

### Open questions for human review

- **Q1**: Is `PrismaticDd.Case` workflow-shell role permanent, or should it eventually fold into `Investigations.Case`?
- **Q2**: Should `dd_evidence_items` and `ir_results` ever cross-link via FK?
- **Q3**: For static manifests at `cases/<slug>/` — generated from runtime cases (i.e., `mix dd.publish <case_id>`), or hand-authored?
- **Q4**: Is there a third file-based case store besides `priv/dd_cases/` and `data/cases/`?
- **Q5**: 4 parallel "cases" LiveViews (`Investigation.CasesLive`, `OsintCasesLive`, `LegalCasesLive`, `Academy.CasesLive`) — unify or keep domain-separated?

---

## Cross-cutting recommendations

These insights span multiple tracks:

1. **Test debt is a single epic, not 5,500 separate items.** Track A's `real_debt` count is dominated by auto-generated scaffold-test TODOs. Recommendation: open `PLAT-TEST-SCAFFOLD-EPIC` and track via `mix test.scaffold.audit` (to be created), not via per-line annotations.

2. **`prismatic_web` is overweight on multiple axes.** Track A: 57% of bypass markers. Track B: ships 66 migrations including 58 domain-misplaced. Track C: 2,563-LOC router. The pattern: `prismatic_web` has accumulated responsibilities that belong to `prismatic` (domain) or new dedicated apps. Long-term direction: shrink `prismatic_web` to view-layer-only.

3. **Canonical convergence in DD informs the migration audit.** If DD's `Investigations.*` becomes the canonical create/persistence path (Track D), then the migration audit's recommendation to consolidate web migrations into `apps/prismatic` becomes the natural placement (Track B). Both tracks point to `apps/prismatic` as the canonical domain home.

4. **The router split's `/hub/dd/*` extraction (Stage 9) intersects with DD canonical convergence.** When DD persistence consolidates onto `Investigations.*`, the `/hub/dd/cases/unified` route becomes a redirect (Track D step 6) — this in turn unblocks Stage 9 of router split.

5. **Doctrine debt (Track A) and migration audit (Track B) both require baselines.** Both proposals need committed baseline files (`.aiad/baselines/doctrine_bypass_baseline.json` for Track A; production `schema_migrations` dump for Track B). Same baseline-driven gate pattern.

6. **`mix check.doctrines` already infrastructure-ready for new pillars.** Per Track A's gate proposal (`mix check.bypass_baseline`) and the platform's existing 22-pillar pattern (TEAM doctrine added 2026-05-08), adding new gates is a known pattern requiring policy file + hook + CI module + registration.

7. **Phoenix verified routes (`~p`) are the dominant blocker for router split.** Track C identifies this; Track D's "consolidate `Cases.UnifiedCasesLive` → `DD.CasesLiveNew`" intersects (URL changes break callers). Recommendation: precede any router split with a `~p` audit pass that converts cross-cutting verified-route references to absolute string literals.

---

## Action items priority matrix

Ordered by ROI (latency-of-fix vs blast-radius-of-debt):

| # | Action | Track | Effort | Impact | Risk | Sequence |
|---:|---|---|---|---|---|---|
| 1 | Tighten classifier (whitelist `KSXX ## XXX` validator + `*_enforcer.ex` filename suffix) | A | 1h | Cleaner inventory | None | Anytime |
| 2 | Build `mix bypass.baseline` + `.aiad/baselines/doctrine_bypass_baseline.json` | A | 1d | Stops new bypass debt | Low | Foundation |
| 3 | Stage 1 router split (`/dev` extraction) | C | 0.5d | -46 LOC, validates `forward` mechanism | Low | Foundation |
| 4 | Audit caller graph for `priv/data/entities/*.json` | D | 2h | Confirms safe to delete | None | Foundation |
| 5 | Lockdown phase: stop adding migrations to web/root (advisory hook) | B | 0.5d | Stops drift | Low | Foundation |
| 6 | Migrate flatzone NZ asset to `dd_entities` | D | 2h | Unblocks step 9 (legacy fallback removal) | Low | After step 4 |
| 7 | Document DD canonical flow (`docs/architecture/dd-runtime-canonical.md`) | D | 1d | Onboarding + decision context | None | Anytime |
| 8 | Stage 11 router split (`/hub/ops/*` in-place sub-`live_session`) | C | 1d | -180 LOC, navigability | Low-Med | After Stage 1 |
| 9 | Web migrations Phase 1 (git mv 58 domain-misplaced files) | B | 1d | Unifies migration ownership | Med | Coordinated PR |
| 10 | Add `@deprecated` attributes to `PrismaticWeb.DD.CaseStore` + `PrismaticDd.Case.Store.persist_to_disk/1` | D | 2h | Compile warnings drive callers off legacy | Low | Anytime |
| 11 | Promote `Entity.Store` to read-through (flip `:persist_to_postgres` default + gate disk fallback) | D | 1d | Eliminates legacy file path runtime | Med | After step 6 |
| 12 | Consolidate `Cases.UnifiedCasesLive` → `DD.CasesLiveNew` + redirect `/hub/cases` | D | 2d | Removes parallel implementation | Med | After step 11 |
| 13 | Stages 2-3 router split (`/admin`, visitor-intel API) | C | 2d | -100 LOC | Low | After Stage 1 |
| 14 | Phase 2 of migration audit (resolve "no Repo, has migrations" apps) | B | 2d | Architectural cleanup | Med | After Phase 1 |
| 15 | TACH:EXEMPT bulk audit (per-app rationale or removal) | A | 1w | Reduces 587 hollow exemptions | Low | After step 2 |
| 16 | Scaffold test debt program (`mix test.scaffold.audit` + tracking issue) | A | 2w | Reduces 5,500× TODO mass | Low | Multi-session |
| 17 | Stages 4-8 router split (API extractions) | C | 1w | -560 LOC | Med | Iterative |
| 18 | DD Bulk pipeline retirement (after parity tests) | D | 1-2w | Removes legacy seeding path | High | Long term |
| 19 | Repo-root migrations Phase 3 (24 file move) | B | 1d | Eliminates orphan tree | Med | After Phase 1 |
| 20 | Long-term: Investigations.Case + PrismaticDd.Case schema unification | D | Multi-month | Eliminates parallel case worlds | Very High | Future major version |

**Foundation block (steps 1-7)** is ~3-4 days of work for a single contributor. Everything else builds on it.

---

## References

### Companion artifacts (this session)

- **JSON inventory**: `tmp/audits/doctrine_bypass_inventory.json` (326 KiB, 8,716 hits, top 1,000 retained by classification priority)
- **Inventory regenerator**: `tmp/audits/build_inventory.py` (Python; reads `tmp/audits/raw/*.txt` grep dumps)
- **Inventory analyzer**: `tmp/audits/analyze.py` (computes summary stats from JSON)

### Related session artifacts (2026-05-08)

- `docs/architecture/logger-substrate-audit.md` — Phase 0 logger substrate audit (5-track parallel)
- `docs/runbooks/debugging-mcp-stdio.md` — MCP stdio invariant + debug procedure
- `docs/performance/request_hotpath_analysis.md` — eprof-based perf analysis (Phoenix.CodeReloader 215ms findings)
- `docs/performance/flamegraphs/` — 3 SVG flamegraphs + eprof_top30.md
- `.aiad/policies/team-no-bypass-doctrine.policy.md` — 22nd platform pillar (TEAM)
- `.aiad/baselines/doctrine_bypass_baseline.json` — **PROPOSED, NOT YET CREATED** (this audit's Track A deliverable)

### Memory entries (this session)

- `2026-05-08-archer-supreme-logger-substrate.md` — logger work
- `2026-05-08-archer-supreme-perf-pipeline-team-doctrine.md` — perf + TEAM doctrine integration
- `feedback_team_no_bypass.md` — TEAM doctrine origin (user directive)

### Key file references

**Track A (bypass markers)**:
- `apps/prismatic/lib/prismatic/aiad/no_verify_enforcer.ex` (meta-enforcer false positives, 9 hits)
- `apps/prismatic/lib/prismatic/investigations/osint_enrichment/validator.ex:342,928,1278,1714,1723` (Czech ISIR format strings, 5 hits)

**Track B (migrations)**:
- `config/config.exs:962-964` (web→Prismatic.Repo binding)
- `apps/prismatic/lib/mix/tasks/check/doctrines/mloc.ex:7,132` (canonical migration path enforcement)
- `apps/prismatic_web/priv/repo/migrations/` (66 files; 58 domain-misplaced)
- `priv/repo/migrations/` (repo-root orphan, 24 files)

**Track C (router)**:
- `apps/prismatic_web/lib/prismatic_web/router.ex` (2,563 LOC, the audit target)
- `apps/prismatic_api/lib/prismatic_api/router.ex` (existing standalone router, reference pattern)
- `apps/prismatic_perimeter_web/lib/perimeter_web/router.ex` (existing perimeter router)

**Track D (DD)**:
- `apps/prismatic_dd/lib/prismatic_dd/canonical_case.ex:1-50` ("two parallel DD case worlds")
- `apps/prismatic_dd/lib/prismatic_dd/persistence/write_through.ex:1-343` (canonical pattern)
- `apps/prismatic/lib/prismatic/investigations/storage.ex` (canonical façade)
- `apps/prismatic_dd/CLAUDE.md` (explicit "Client/Loader Pipeline (NEW)" vs "Legacy Bulk Processing" sections)

---

*End of audit. No code changes were made. This is a planning input requiring follow-up PRs ranked per the action items priority matrix.*
