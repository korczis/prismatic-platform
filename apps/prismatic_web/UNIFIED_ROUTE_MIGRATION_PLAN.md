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

## Status tracker

- [x] Foundation: Density helper module
- [x] Foundation: PageHeader breadcrumb support
- [x] Foundation: unified_seo dual-emit (root + landing)
- [x] Per-route plan document (this file)
- [ ] P0/1: /dashboard
- [ ] P0/2: /dd/cases
- [ ] P0/3: /agents
- [ ] P0/4: /perimeter
- [ ] P0/5: /osint/breach (refactor)
- [ ] Compile + smoke test
- [ ] Atomic commit batch
- [ ] P1 sweep planning
