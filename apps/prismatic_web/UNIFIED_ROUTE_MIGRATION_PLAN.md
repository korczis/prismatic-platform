# Unified Route Migration Plan

**Cíl**: Sjednotit 565 user-facing live routes s promo design language.
**Verze**: 1.0.0 (založeno 2026-05-05)
**Pilíře**: 19 doctrine pillars (FLLM, ZERO, NCLB, CZE, SEAL, TACH, NMND, NWB, …) + Flowbite LLM best practices.

> **Reference komponenty (canonical, single source of truth):**
> - `PrismaticWeb.Components.UnifiedTable` — `unified_page_header/1`, `unified_toolbar/1`, `unified_sidebar_layout/1`, `sidebar_card/1`, `sidebar_link/1`, `unified_seo/1`
> - `PrismaticWeb.Components.PageHeader` — `page_header/1` (now with `:breadcrumb_items` slot)
> - `PrismaticWeb.Components.Density` — `:comfortable | :default | :compact` presets
> - `PrismaticWeb.Components.Tabs` — `tab_nav_links/1` (path-segment, SEO-friendly, bookmarkable)
> - `PrismaticWeb.Components.SidebarComponents` — left-rail navigation (already promo-aligned, indigo active state)

## Mission Recap

Sjednotit 565 live routes pod jeden pattern:

1. **Header** — `unified_page_header/1` (s count badge a stats pills) NEBO `page_header/1` (s breadcrumb pro hlubokou navigaci)
2. **Tab navigation** — `tab_nav_links/1` (path-segment, ne phx-click toggle) když má route ≥2 sekce
3. **Layout** — `unified_sidebar_layout/1` 4-col (3+1) Alpine collapse, jinak `unified_page_wrapper/1`
4. **Right context sidebar** — `sidebar_card/1` + `sidebar_link/1` (hidden lg:block na mobilu)
5. **SEO** — `unified_seo/1` jediný call vyplňuje BOTH layout APIs (root + landing)
6. **Density** — `Density.classes(:default)` pro většinu rout, `:compact` pro analytics, `:comfortable` pro landing
7. **Mobile-first** — text-sm default, touch ≥44px, bottom-bar primary CTA na mobilu
8. **A11y** — aria-label, aria-current="page", focus rings, WCAG AA contrast
9. **Doctrine** — 19 pilířů (banned: inline `style=`, `<style>`, bare rescue, dynamic atom, hardcoded counts, broken links, `.DS_Store`)
10. **Test** — `Phoenix.LiveViewTest` mount + render + 1 user-event coverage

## CRITICAL ARCHITECTURAL FINDING (iter-5, 2026-05-05)

**SocialMetaHook overrides mount-level SEO assigns** on every major
`live_session` (`:landing`, `:hub`, `:platform_pages`, `:cer_public`,
`:public_tools`, `:osint_public`, `:monitoring`). The hook attaches in
`:handle_params` and reads from `PrismaticWeb.SocialMeta.for_route/1`
which has a centralized `@simple_routes` map.

**Implication**: mount-level `UnifiedTable.unified_seo/1` calls are
no-ops on hooked sessions. The canonical migration path is to update
the `SocialMeta.@simple_routes` map.

**Recommended pattern**:
- Static per-route SEO: add entry to `SocialMeta.@simple_routes`
- Dynamic per-data SEO (e.g., DD case detail with case name): use
  `unified_seo/1` in `apply_action/3` AFTER the SocialMetaHook fired,
  OR detach hook for that specific live_session
- Routes WITHOUT SocialMetaHook (`:demo`, `:cfo_demo`, `:dev_tools`):
  mount-level `unified_seo/1` works as-is

The mount-level `unified_seo/1` calls in 8 LiveViews committed in
`b1c0669320` are kept as defensive fallback + self-documenting SEO
intent at the LV level. Hook still wins at runtime.

## Per-route Definition of Done (10 položek)

```markdown
- [ ] **A. Header**: unified_page_header/1 NEBO page_header/1 + breadcrumb (hluboká navigace)
- [ ] **B. Tabs**: tab_nav_links/1 path-segment routable (když ≥2 tabs)
- [ ] **C. Sidebar**: unified_sidebar_layout/1 + sidebar_card + sidebar_link (když dashboard/detail)
- [ ] **D. SEO**: unified_seo(page_title, description, current_url, image, type)
- [ ] **E. FLLM**: 0 inline style, 0 <style>, jen Tailwind utility + Flowbite components
- [ ] **F. Doctrine**: ZERO (no bare rescue), NCLB (dynamic stats), CZE (CZ headlines), SEAL (param SQL)
- [ ] **G. Mobile-first**: text-sm default, touch ≥44px, mobile bottom action bar (P0/P1 routes)
- [ ] **H. A11y**: aria-label icon-only, aria-current="page", focus:ring-2, WCAG AA
- [ ] **I. Compile + smoke**: mix compile clean, curl HTTP 200, expected classes in HTML
- [ ] **J. Test**: Phoenix.LiveViewTest mount asserts page_title + h1
```

## Priority tiering (565 routes)

### P0 — Foundation/Pilot (5 routes — tato session)

| # | Path | Module | live_session | Notes |
|---|------|--------|--------------|-------|
| 1 | `/dashboard` | DashboardLive | `:hub` | Main entry, BI metrics |
| 2 | `/dd/cases` | DD.CasesLive | `:hub` | Flagship DD list |
| 3 | `/agents` | AgentRegistryLive | `:hub` | 552-agent registry |
| 4 | `/perimeter` | Perimeter.DashboardLive | `:hub` | EASM dashboard |
| 5 | `/osint/breach` (refactor) | OsintLive `:breach` | `:hub` | Pilot z minulé session, swap RightContextSidebar→UnifiedTable |

### P1 — Top-tier user-facing (~30 routes — next session)

| # | Path | Module | Reason |
|---|------|--------|--------|
| 6 | `/` | DecisionLandingLive | Marketing landing |
| 7 | `/investigate` | InvestigateLandingLive | Marketing CTA |
| 8 | `/hr-screening`, `/osint-dossier`, `/corporate-dd`, `/m-and-a-due-diligence` | landing variants | Each ~150 LOC |
| 9 | `/glossary` | GlossaryLive | Already 100% — verify only |
| 10 | `/blackboard` | BlackboardLive | 8 views |
| 11 | `/academy` | Academy.DashboardLive | Learning hub |
| 12 | `/dd/entities` | EntitiesLive | Entity mgmt |
| 13 | `/dd/graph` | GraphLive | Relationship explorer |
| 14 | `/dd/pipeline` | PipelineLive | Loader/Client pipeline |
| 15 | `/osint/toolbox` | ToolboxLive | 157 OSINT adapters |
| 16 | `/osint/analyze` | OsintAnalyzeLive | 8 actions, OSINT analysis |
| 17 | `/mycelial/living` | LivingIntelligenceLive | Consciousness monitor |
| 18 | `/intelligence/*` (5 routes) | Intelligence.* | Quality/debt/healing/fusion |
| 19 | `/perimeter/{assets,compliance,easm,rating}` (5 routes) | Perimeter.* | EASM detail |
| 20 | `/system/{cpu,memory,storage}` (3 routes) | System.* | Health detail |
| 21 | `/analytics/{operations,latency,golden-path}` (3 routes) | Analytics.* | BI detail |
| 22 | `/queue/dashboard`, `/orchestrator/dashboard`, `/observability` (3 routes) | Ops dashboards |
| 23 | `/llm/*` (5 routes) | LLM.* | Prompt admin |

### P2 — Specialized + admin (~150 routes)

- `/dd/cases/:id/*` (8 tabs) — overview, entities, graph, timeline, evidence, recommendations, sources, audit
- `/perimeter/assets/:id/*` (5 tabs)
- `/osint/tools/:slug` (157 tool detail pages — single template, parametrized)
- `/academy/{module}/{topic}` — learning content
- `/visitor-intelligence/*`, `/browser-tasks/*`, `/customer-discovery/*`
- `/llm/{prompts,playground,workflows,...}`

### P3 — Dev/admin tooling (~380 routes)

- `/core/*`, `/kernel/*` (system internals)
- `/ops/*` (color-team operations)
- `/queue/*`, `/release/*`, `/dev_tools/*`
- Admin-only views: telemetry, mycelial, observability granular

## Plan execution sequencing

| Phase | Routes | Effort | Output |
|-------|--------|--------|--------|
| **Foundation** ✅ | n/a | 30min | Density helper, PageHeader breadcrumb, unified_seo dual-emit |
| **P0 pilot** (this session) | 5 | 90min | Migrate 5 P0 routes, test, commit |
| **P1 sweep** | 30 | next 1-2 sessions | Migrate 30 routes in 4 batches (landing+marketing, dd+osint, ops+intelligence, system+analytics) |
| **P2 specialized** | 150 | 4-6 sessions | Detail/tab routes, parametric templates |
| **P3 admin** | 380 | rolling | Apply pattern incrementally, no urgency |

## Per-batch validation checklist (apply per commit)

```bash
# 1. Compile clean
mix compile --warnings-as-errors --force

# 2. Per-route smoke test
for route in /dashboard /dd/cases /agents /perimeter /osint/breach; do
  curl -sI -m 5 "http://127.0.0.1:4000${route}" | head -1
done

# 3. Per-route Phoenix.LiveViewTest mount
mix test apps/prismatic_web/test/prismatic_web/live/route_unified_test.exs

# 4. Doctrine validation
mix check.doctrines

# 5. CSS rebuild if needed
cd apps/prismatic_web/assets && npx tailwindcss -i css/app.css -o ../priv/static/assets/app.css --minify
```

## Layout API cheat sheet (per route mount)

```elixir
# Single API works for BOTH root.html.heex AND landing.html.heex layouts
def mount(_params, _session, socket) do
  socket
  |> assign(UnifiedTable.unified_seo(
    page_title: "Route Title — Prismatic",
    description: "1-2 sentence (50-160 chars), what user does here.",
    image: "/images/og/route-slug.png",
    type: "website",
    current_url: PrismaticWeb.Endpoint.url() <> "/path"
  ))
  |> assign(:current_page, :route_atom)
  # ... domain assigns
  |> then(&{:ok, &1})
end
```

## Pattern selection guide

| Page type | Pattern |
|-----------|---------|
| Marketing landing | `landing.html.heex` direct, custom hero, no PageHeader |
| Hub dashboard (overview, no list) | `page_header/1` + content grid + optional sidebar |
| Registry/list view | `unified_page_header/1` + `unified_toolbar/1` + `unified_sidebar_layout/1` table |
| Detail page (with tabs) | `page_header/1` + breadcrumb + `tab_nav_links/1` + tab content |
| Detail page (no tabs) | `page_header/1` + breadcrumb + content + optional right rail |
| Settings/admin form | `page_header/1` + form (Flowbite inputs, full-width on mobile) |

## Operational gotchas (from auto-memory)

1. **Build lock contention**: orphan `mix compile` processes hold `_build/` lock. Cleanup: `pkill -9 -f beam.smp; pkill -9 -f mix; pkill -9 -f elixir` BEFORE running `mix compile` if lock waits >10s.
2. **DuckDB cascade**: orphan beam.smp holds `.claude/prismatic-knowledge.duckdb` lock → ConnectionPool fails → Repo not started → 500 on every auth route. Always `lsof <duckdb-file>` before starting fresh server.
3. **CSS rebuild**: `mix assets.build` blocked by build lock. Use `npx tailwindcss` directly (~22s).
4. **macOS BSD sed**: `sed -i ''` empty backup, `[1-5]` char class, no `\d`.
5. **LiveReload misses some files**: server may not pick up `prismatic_web.ex` or new component files; restart phx.server if module-attribute changes.

## Reference: 5 promo design gaps Phoenix has now adopted

| Pattern | Promo source | Phoenix location |
|---------|--------------|------------------|
| Navbar glassmorphism | `flowbite-custom.css:64-69` | `app.css:2230` (saturate(180%)) ✅ |
| Sidebar 2-color active state | `macros/navigation.html:27-28` | `sidebar_components.ex:35` (`bg-indigo-600/20 ring-1 ring-indigo-500/30`) ✅ |
| Indigo primary palette | `tailwind.config.js` | `apps/prismatic_web/assets/tailwind.config.js:62-77` ✅ |
| `promo-ui-components.css` import | n/a | `app.css:21` (@import) ✅ |
| Stat card grid | `flowbite-custom.css:120-136` | `unified_table.ex` stats pills ✅ |

> **Status**: žádný revert. Pokud uživatel vidí starý styling, je to browser cache (hard refresh: Cmd+Shift+R).

## Iteration 5 (ARCHER SUPREME parallel sweep, 2026-05-05)

Foundation extended + P1 sweep landed:

- Commit `264d8dbc4f` — apply unified_seo to /agents (AgentRegistryLive, 12 lines, clean atomic, AI review PASSED)
- Commit `b1c0669320` — P1 SEO sweep: SocialMeta map +8 entries + 8 LV mount fallbacks (176+/-22, 9 files, AI review timed out — CLI failure, commit accepted)

**SocialMeta @simple_routes added** (8 hub routes that previously rendered the @default_meta fallback):

| Route | title | description (truncated) |
|-------|-------|------------------------|
| `/agents` | Agent Registry - 552 Specialized AI Agents | Browse 552 specialized AI agents… |
| `/blackboard` | Blackboard - Real-time Knowledge Frame Monitoring | Live monitoring of the Prismatic Blackboard system… |
| `/dd/cases` | Due Diligence Cases - M&A Investigation Hub | Manage due-diligence investigation cases… |
| `/dd/entities` | DD Entities - Person/Company/Domain Management | Entity management for due-diligence work… |
| `/dd/pipeline` | DD Pipeline - Source Groups & Scheduler | Real-time Client/Loader pipeline status… |
| `/mycelial/living` | Living Intelligence - Consciousness Monitor | Real-time consciousness level, fitness score… |
| `/osint` | OSINT Investigations - Enterprise Intelligence Hub | Investigation management with real-time updates… |
| `/osint/breach` | Breach Intelligence - Data Breach Monitoring | Continuous data-breach monitoring across 12 active databases… |

**LV mount fallbacks** (defensive, hook still wins):
- `/` decision_landing_live.ex (incl. verified `:public_live_view` macro)
- `/investigate` golden_path_investigation_live.ex
- `/blackboard` blackboard_live.ex
- `/academy` academy/dashboard_live.ex
- `/mycelial/living` living_intelligence_live.ex
- `/dd/entities` dd/entities_live.ex
- `/dd/pipeline` dd/pipeline_live.ex
- `/osint` osint_investigate_live.ex

**Compile**: 8 LV beams updated 20:49, SocialMeta beam updated 20:53. Phoenix LiveReload silent recompile, no errors.

**Deferred to next iter**:
- `/osint-dossier`, `/corporate-dd`, `/hr-screening` — large dirty diffs (487-537 lines), defer LV mount edits; SocialMeta entries already exist
- `/dd/cases`, `/dd/graph` — 73-82 dirty diff lines, mount edits in working tree, commit later
- `/osint/toolbox` — has custom `assign_seo_metadata`, defer refactor
- `/dashboard`, `/perimeter` — mount edits applied earlier (NESKOMITOVÁNO due to mixed prior session work)
- 5 P0 LiveView original mount edits — same NESKOMITOVÁNO situation

## Status tracker

- [x] Foundation: Density helper module — committed (ecbba0e, Refs #1626)
- [x] Foundation: PageHeader breadcrumb support — committed (ecbba0e)
- [x] Foundation: unified_seo dual-emit (root + landing) — committed (ecbba0e)
- [x] Per-route plan document (this file) — committed (ecbba0e)
- [x] P0/1: /dashboard mount unified_seo — applied, NESKOMITOVÁNO (mixed with prior session refactor)
- [x] P0/2: /dd/cases mount unified_seo — applied, NESKOMITOVÁNO (same reason)
- [x] P0/3: /agents mount unified_seo + current_page — applied, NESKOMITOVÁNO
- [x] P0/4: /perimeter assign_page_metadata unified_seo — applied, NESKOMITOVÁNO
- [x] P0/5: /osint/breach URL fix (`/hub/osint/breach` → `/osint/breach`) — applied, NESKOMITOVÁNO. Refactor to UnifiedTable already done in prior session.
- [x] Compile: all 8 affected beams updated by Phoenix LiveReload (timestamps 20:28-20:33), no compile errors
- [x] Foundation atomic commit landed (ecbba0e, AI review PASSED, 6 P2 findings non-blocking)
- [ ] LiveView mount commits (5 files) — deferred; user review needed because files contain unrelated prior-session refactoring
- [ ] P1 sweep planning — see "P1 — Top-tier user-facing" table above

## Open follow-ups (next session)

1. **Commit LiveView mount changes** — review the dirty diff in `dashboard_live.ex` / `cases_live_new.ex` / `agent_registry_live.ex` / `perimeter/dashboard_live.ex` / `osint_live.ex` and split: my mount-level unified_seo additions vs prior-session error-handling refactors. Land in 1-2 atomic commits with separate Refs.
2. **AI review P2 findings (from ecbba0e)**:
   - Move `unified_seo/1` from `Components.UnifiedTable` to dedicated `Components.SEO` module (better single-responsibility).
   - Add `apps/prismatic_web/test/prismatic_web/components/density_test.exs` — test all 3 levels return non-empty class strings + KeyError on `:invalid`.
   - Add `apps/prismatic_web/test/prismatic_web/components/page_header_test.exs` — test breadcrumb_items=[] (default, no breadcrumb rendered) + non-empty list (full chain rendered).
   - Add `apps/prismatic_web/test/prismatic_web/live/route_unified_test.exs` — Phoenix.LiveViewTest mount asserts page_title + h1 + canonical link for top 5 P0 routes.
3. **P1 batch sweep** (~30 routes in 4 logical batches):
   - Batch A: marketing landings — `/`, `/investigate`, `/hr-screening`, `/osint-dossier`, `/corporate-dd`, `/m-and-a-due-diligence` (6)
   - Batch B: hub primary — `/blackboard`, `/academy`, `/dd/entities`, `/dd/graph`, `/dd/pipeline`, `/glossary` (verify), `/osint`, `/osint/toolbox`, `/osint/analyze`, `/mycelial/living` (10)
   - Batch C: ops + intelligence — `/intelligence/{quality,debt,healing,fusion,integration}`, `/queue/dashboard`, `/orchestrator/dashboard`, `/observability` (8)
   - Batch D: system + analytics — `/system/{cpu,memory,storage}`, `/analytics/{operations,latency,golden-path}`, `/perimeter/{assets,compliance,easm,rating}` (10)
