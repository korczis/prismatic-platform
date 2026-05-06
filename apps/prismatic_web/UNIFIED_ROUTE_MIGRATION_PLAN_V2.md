# Unified Route Migration Plan — V2 (Master)

**Verze**: 2.0.0 (založeno 2026-05-06, navazuje na V1 `UNIFIED_ROUTE_MIGRATION_PLAN.md`)
**Refs**: GITL #1629 (parent: ARCHER SUPREME — design system unification)
**Pilíře**: 21 (FLLM, ZERO, NCLB, CZE Level 3 STRICT, SEAL, TACH, NMND, NWB, BURL, CDUP, …)
**Scope**: **986 total routes** (833 GET + 134 POST + 19 ostatních) napříč 92 umbrella aplikacemi, ~501 LiveView modulů.

---

## 🇨🇿 Manažerské shrnutí

V1 plán (založený 2026-05-05) zachytil 565 user-facing live routes a definoval P0-P3 tier strategii. V2 plán **rozšiřuje scope na všech 986 routes** (včetně 344 REST API endpointů) a zavádí konkrétní postup pro **chrome restore** (původní fix `77cf0e0144` byl manuálně zrevertován v working tree), **gap-filling primitives** (breadcrumb, mobile_drawer, alert, badge), a **strukturovaný sled iterací** (Step 0 → Foundation → P0 → P1 batches → P2/P3 rolling).

V1 dokument ponechává historický kontext (Iterations 1-5). V2 přidává **Iteration 6+** a slouží jako **canonical roadmap** pro zbývající práci. Zachovaná je stejná **per-route Definition of Done** (10 položek) z V1, jen rozšířená o mobile-first explicitní kontrolu.

**Aktuální stav (2026-05-06)**:
- ✅ V1 Foundation: Density, PageHeader breadcrumb_items, unified_seo dual-emit
- ✅ V1 P1 SEO sweep: 8 SocialMeta entries + 8 LV mount fallbacks
- ✅ V1 chrome layouts: commit `77cf0e0144` (sidebar neutral white, navigate routing)
- ⚠️ **Working tree REVERT**: `sidebar_components.ex` + `navigation.ex` mají uncommitted reverty zpět k indigo + `href=` → **Step 0 musí restore**
- ✅ Layout primitives: `prismatic_layout.ex` (5 components: inner_container, section, metadata_bar, cta_group, card)
- ⚠️ Adoption: 0.6% LiveViews používá nové primitives, 27% routes hand-rolls navigation HTML

---

## 🎯 Mission Statement

Sjednotit **všechny user-facing routes** (~565 live + některé controller-rendered) pod jeden vizuální + interakční pattern, který:

1. **Vizuálně koresponduje s promo site** (`sites/promo/`) — Inter/JetBrains Mono, Indigo primary, gray-950 dark, glassmorphic navbar.
2. **Mobile-first** — text-sm default, touch ≥44px, hamburger drawer na <lg, bottom action bar na P0/P1.
3. **Routable + bookmarkable tabs** — `tab_nav_links/1` (path-segment URL, ne phx-click toggle), aby každý tab měl vlastní SEO entry.
4. **Per-page right context sidebar** — `unified_sidebar_layout/1` (4-col grid: 3+1) pro dashboard/detail routes.
5. **Information dense** — Density.classes(:default) baseline, `:compact` pro analytics tabulky, `:comfortable` pro landing.
6. **Unified header + breadcrumb** — `page_header/1` (breadcrumb_items slot) NEBO `unified_page_header/1` (count + stats pills).
7. **SEO complete** — `unified_seo/1` + `SocialMeta.@simple_routes` map (hook overrides na `:landing|:hub|:platform_pages|:cer_public|:public_tools|:osint_public|:monitoring`).
8. **FLLM compliance** — 0 inline `style=`, 0 `<style>`, jen Tailwind utility + Flowbite components.
9. **Doctrine compliance** — 21 pilířů: ZERO, SEAL, PERF, HYGIENE, NMND, TACH, DEPS, RDME (pre-commit BLOCK) + NWB, FLLM, M5M, NCLB, DOCS, OTEL, GITL, KNOW, NLLB, BURL, CDUP (CI BLOCK) + 3NL (architectural) + CZE (bash hook Level 3).
10. **A11y WCAG AA** — aria-label, aria-current="page", focus:ring-2, contrast ≥4.5:1.

---

## 📋 Per-route Definition of Done (12 položek — rozšířeno z V1)

```markdown
- [ ] **A. Container**: inner_container/1 s explicitním :variant (marketing_full | content | app | dashboard | case_detail | docs_article)
- [ ] **B. Header**: page_header/1 + breadcrumb_items NEBO unified_page_header/1 (s count badge)
- [ ] **C. Tabs**: tab_nav_links/1 path-segment routable (když ≥2 tabs), key=`:id` matches URL fragment
- [ ] **D. Sidebar (right ctx)**: unified_sidebar_layout/1 + sidebar_card + sidebar_link (dashboard/detail), hidden lg:block na mobilu
- [ ] **E. SEO**: unified_seo/1 + SocialMeta.@simple_routes entry (statické routes); apply_action/3 (dynamické)
- [ ] **F. FLLM**: 0 inline style=, 0 <style>, jen Tailwind utility + Flowbite components (`grep -E '\\bstyle="' file.ex` → empty)
- [ ] **G. Doctrine**: ZERO (no bare rescue), NCLB (dynamic stats from PlatformTruth), CZE (CZ headlines), SEAL (param SQL), HYGIENE (no .DS_Store), BURL (no hardcoded host)
- [ ] **H. Mobile-first**: text-sm default, touch ≥44px, mobile bottom action bar (P0/P1), hamburger drawer toggle (mobile_drawer/1)
- [ ] **I. A11y**: aria-label icon-only, aria-current="page" tabs, focus:ring-2, WCAG AA contrast (≥4.5:1)
- [ ] **J. Compile + smoke**: mix compile clean, curl HEAD HTTP 200, expected classes in HTML (data-prismatic-container present)
- [ ] **K. Test**: Phoenix.LiveViewTest mount asserts page_title + h1 + canonical link + at least 1 user-event
- [ ] **L. Density**: assigns[:density] = Density.classes(:default | :compact | :comfortable) explicitně, ne hardcoded text-sm
```

---

## 🧱 Architecture & Components Reference

### Layout primitives (canonical, single source of truth)

| Module | Component | Variants/Slots | Purpose |
|--------|-----------|---------------|---------|
| `Components.PrismaticLayout` | `inner_container/1` | 6 variants | Page wrapper with width/padding |
| `Components.PrismaticLayout` | `section/1` | bg :none\|:panel + bordered | Content section block |
| `Components.PrismaticLayout` | `metadata_bar/1` | item slot (label) | Definition list strip |
| `Components.PrismaticLayout` | `cta_group/1` | primary + secondary slots | CTA button cluster |
| `Components.PrismaticLayout` | `card/1` | 5 tones (default/success/warning/danger/info) | Generic dark card |
| `Components.PageHeader` | `page_header/1` | breadcrumb_items + actions slot + title_content | Page heading + breadcrumb |
| `Components.UnifiedTable` | `unified_page_header/1` | count + count_label + stats[] | Header with count badge + stats pills |
| `Components.UnifiedTable` | `unified_toolbar/1` | search + filters[] + sort + per_page | Search + filter toolbar |
| `Components.UnifiedTable` | `unified_table_wrapper/1` | columns[] + selectable | Flowbite-styled sortable table |
| `Components.UnifiedTable` | `unified_pagination/1` | page + total_pages + page_event | Pagination with ellipsis |
| `Components.UnifiedTable` | `unified_empty_state/1` | icon + title + description | No-results UI |
| `Components.UnifiedTable` | `unified_sidebar_layout/1` | main + sidebar slots | 3+1 col responsive grid |
| `Components.UnifiedTable` | `sidebar_card/1` | title + icon + slot | Sidebar widget wrapper |
| `Components.UnifiedTable` | `sidebar_link/1` | navigate + icon + label | Sidebar nav link |
| `Components.UnifiedTable` | `unified_seo/1` | page_title + description + image + type + current_url | SEO assigns builder (root + landing dual-emit) |
| `Components.UnifiedTable` | `status_badge/1` | status atom | Status color-coded badge |
| `Components.Tabs` | `tab_nav/1` | tabs[] + active_tab + event | In-page tab switcher (phx-click) |
| `Components.Tabs` | `tab_nav_links/1` | tabs[] + active_tab | URL-based tabs (SEO + bookmarkable) |
| `Components.Density` | `classes/1` | level :comfortable\|:default\|:compact | Density preset map |
| `Components.SidebarComponents` | `sidebar/1` + sublinks | left-rail navigation | Promo-aligned chrome |
| `Components.Navigation` | `main_navbar/1` | sticky top navbar with dropdowns | Top nav with hamburger |
| `Components.Footer` | `platform_footer/1` | glossary_href | Footer with GHL license |

### Gap primitives — TO BUILD (Step 1 Foundation)

| Component | Module | Purpose | Why needed |
|-----------|--------|---------|-----------|
| `breadcrumb/1` | `prismatic_layout.ex` | Standalone breadcrumb (separable from page_header) | 136 routes hand-roll `<nav>` |
| `mobile_drawer/1` | `prismatic_layout.ex` | Alpine x-data hamburger + slide drawer | 27% routes hand-roll mobile nav |
| `alert/1` | `prismatic_layout.ex` | Info/warning/error/success banner (dismissible) | ~20 routes hand-roll alert divs |
| `badge/1` | `prismatic_layout.ex` | Status/tag pill library (extract from unified_table.status_badge) | ~15 routes have custom status renders |

(NOT building right_sidebar — `unified_sidebar_layout/1` already covers it. NOT building modal — Flowbite modal_drawer.ex exists, just needs adoption documentation.)

---

## 🔄 Iteration Plan

### Iteration 6 — Step 0 + Foundation (THIS session)

**Step 0 — Chrome restore** (~15min):
1. Restore `sidebar_components.ex` to neutral white/red palette (revert the indigo revert)
2. Restore `navigation.ex` `navigate=` for in-LV routing (KEEP x-show → class-binding bugfix)
3. Compile clean + smoke test `/`, `/hub/dashboard`, `/hub/dd/cases`

**Foundation primitives** (~30min):
1. Add `breadcrumb/1`, `mobile_drawer/1`, `alert/1`, `badge/1` to `prismatic_layout.ex`
2. Add tests in `test/prismatic_web/components/prismatic_layout_test.exs`
3. Update `docs/design/PRISMATIC_DESIGN_SYSTEM.md` with new primitives

**P0 routes** (~90min):
1. `/dashboard` (DashboardLive) — page_header + breadcrumb + sidebar + unified_seo
2. `/dd/cases` (DD.CasesLiveNew) — unified_page_header + toolbar + table + pagination + sidebar + seo
3. `/agents` (AgentRegistryLive) — unified_page_header (count=552) + grid/table toggle + sidebar
4. `/perimeter` (Perimeter.DashboardLive) — page_header + tab_nav_links (Overview/Assets/Compliance/EASM/Rating) + sidebar
5. `/osint/breach` (OsintLive :breach) — verify pilot, ensure URL canonical, swap RightContextSidebar→unified_sidebar_layout

**Validation** (~15min): mix compile, curl HEAD ×5, Phoenix.LiveViewTest, mix check.doctrines

**Total estimate**: 2.5h, 1 commit per phase (Step 0 / Foundation / P0 batch 1-5 / Validation = 4 commits) Refs #1629

### Iteration 7 — P1 Batch A: Marketing landings (~30min × 6 routes)

| # | Path | Module | Variant | SocialMeta entry |
|---|------|--------|---------|------------------|
| 1 | `/` | DecisionLandingLive | `:marketing_full` | exists |
| 2 | `/investigate` | GoldenPathInvestigationLive | `:marketing_full` | exists |
| 3 | `/hr-screening` | HrScreeningLive | `:marketing_full` | needs add |
| 4 | `/osint-dossier` | OsintDossierLive | `:marketing_full` | needs add |
| 5 | `/corporate-dd` | CorporateDdLive | `:marketing_full` | needs add |
| 6 | `/m-and-a-due-diligence` | MAndADueDiligenceLive | `:marketing_full` | needs add |

### Iteration 8 — P1 Batch B: Hub primary (~30min × 10 routes)

`/blackboard`, `/academy`, `/dd/entities`, `/dd/graph`, `/dd/pipeline`, `/glossary` (verify), `/osint`, `/osint/toolbox`, `/osint/analyze`, `/mycelial/living`

### Iteration 9 — P1 Batch C: Ops + intelligence (~30min × 8 routes)

`/intelligence/{quality,debt,healing,fusion,integration}`, `/queue/dashboard`, `/orchestrator/dashboard`, `/observability`

### Iteration 10 — P1 Batch D: System + analytics (~30min × 10 routes)

`/system/{cpu,memory,storage}`, `/analytics/{operations,latency,golden-path}`, `/perimeter/{assets,compliance,easm,rating}`

### Iteration 11+ — P2 specialized (rolling, ~150 routes, 4-6 sessions)

- `/dd/cases/:id/*` (8 tabs) — overview, entities, graph, timeline, evidence, recommendations, sources, audit
- `/perimeter/assets/:id/*` (5 tabs)
- `/osint/tools/:slug` (157 tool detail pages — single template, parametrized via `Tool.input_fields`)
- `/academy/{module}/{topic}` — learning content
- `/visitor-intelligence/*`, `/browser-tasks/*`, `/customer-discovery/*`
- `/llm/{prompts,playground,workflows,...}`

### Iteration N+ — P3 admin/dev (~380 routes, no urgency)

`/core/*`, `/kernel/*`, `/ops/*`, `/queue/*`, `/release/*`, `/dev_tools/*`, telemetry, mycelial granular

### REST API (344 endpoints) — separate track

API endpoints don't need design system migration (they emit JSON), BUT swagger UI at `/api/swaggerui` needs Phoenix layout (controller-rendered HTML). Track separately as "API DX polish" iteration.

---

## 📐 Pattern Selection Guide

| Page type | Container variant | Header | Layout | Tabs | Sidebar |
|-----------|-------------------|--------|--------|------|---------|
| Marketing landing | `:marketing_full` | hero (custom, no PageHeader) | landing.html.heex direct | — | — |
| Hub dashboard (overview, no list) | `:app` | `page_header/1` + breadcrumb | content grid | — | optional right rail |
| Registry/list view | `:app` | `unified_page_header/1` (count badge) | `unified_sidebar_layout/1` | — | sidebar_card filters |
| Detail page (tabs) | `:case_detail` | `page_header/1` + breadcrumb | tab_nav_links + tab content | path-segment URLs | optional right rail |
| Detail page (no tabs) | `:case_detail` | `page_header/1` + breadcrumb | content + optional right rail | — | optional |
| Settings/admin form | `:app` | `page_header/1` | form (Flowbite inputs) | — | — |
| Long-form docs | `:docs_article` | `page_header/1` (light) | prose + optional TOC right | — | TOC sidebar |
| Wide analytics | `:dashboard` | `unified_page_header/1` | full-width grid | — | — |

---

## 🔍 SEO Strategy (per V1 critical finding)

**SocialMetaHook attaches in `:handle_params`** on these live_sessions: `:landing`, `:hub`, `:platform_pages`, `:cer_public`, `:public_tools`, `:osint_public`, `:monitoring`. The hook **overrides mount-level assigns**.

**Decision tree**:
1. Static per-route SEO (no dynamic data) → add entry to `PrismaticWeb.SocialMeta.@simple_routes` (fastest, hook-compatible)
2. Dynamic per-data SEO (e.g., DD case detail) → call `unified_seo/1` in `apply_action/3` AFTER hook fires
3. Routes WITHOUT SocialMetaHook (`:demo`, `:cfo_demo`, `:dev_tools`) → mount-level `unified_seo/1` works directly

**Pre-commit validation** (add as new doctrine check):
```bash
# All P0+P1 routes must have SocialMeta entry OR mount-level unified_seo
mix prismatic_web.audit_seo
```
(TODO: implement `Mix.Tasks.PrismaticWeb.AuditSeo` in Iteration 7)

---

## 🌐 Mobile-First Compliance Matrix

| Breakpoint | Width | Requirements |
|------------|-------|--------------|
| `<sm` (mobile) | <640px | text-sm default, touch ≥44px, hamburger drawer for sidebar, bottom action bar (sticky) for primary CTA, breadcrumb hidden, single-column layout |
| `sm` | 640-767 | text-sm, breadcrumb visible, two-column where applicable |
| `md` | 768-1023 | sidebar collapsible, tabs full-width scrollable |
| `lg` | 1024-1279 | sidebar always visible (left), right context sidebar starts to appear |
| `xl` | 1280-1535 | full 3+1 layout active |
| `2xl` | ≥1536 | content max-w-screen-2xl, generous whitespace |

**Test command**: `npx playwright test --grep mobile` (TODO: add Playwright E2E in Iteration 11)

---

## ⚠️ Doctrine compliance per route

Every migrated route MUST pass:

```bash
# Pre-commit BLOCK (8 pillars):
✅ ZERO grep scan       — no bare `rescue`, no `Process.put/2`, no `Process.delete/1`
✅ SEAL grep scan       — no string-interp SQL, no `eval/1`, no `:erlang.binary_to_term/2`
✅ PERF                 — no N+1 in render (preload OR LiveStream)
✅ HYGIENE              — no .DS_Store, no _backup files, no .original
✅ NMND                 — no rescue without re-raise OR explicit error logging
✅ TACH                 — has unit + integration test coverage
✅ DEPS                 — no new mix deps without justification
✅ RDME                 — every app has README.md with @links section

# CI BLOCK via mix check.doctrines (17 pillars including):
✅ NWB                  — no backwards-compat shims, no deprecated `:` aliases
✅ FLLM                 — no inline style=, no <style> blocks
✅ M5M                  — every public function takes <5min to understand
✅ NCLB                 — every claimed metric is dynamic (PlatformTruth)
✅ DOCS                 — @moduledoc + @doc on public funcs
✅ OTEL                 — :telemetry events on long-running ops
✅ GITL                 — commit refs #issue
✅ KNOW                 — knowledge index has entry
✅ NLLB                 — every external link works (200 OK)
✅ BURL                 — no hardcoded host:port (use Endpoint.url())
✅ CDUP                 — no duplicate component definitions

# CZE bash hook Level 3 STRICT (P0 paths):
✅ CZE                  — Czech headlines + EN technical body in governance docs
```

---

## 📊 Validation Gates (per commit)

```bash
# 1. Compile clean (zero warnings)
mix compile --warnings-as-errors --force

# 2. Doctrine validation
mix check.doctrines

# 3. Format
mix format --check-formatted

# 4. Per-route smoke test
for route in /dashboard /dd/cases /agents /perimeter /osint/breach; do
  status=$(curl -sIo /dev/null -w "%{http_code}" -m 5 "http://127.0.0.1:4000${route}")
  echo "${route}: ${status}"
done

# 5. Per-route Phoenix.LiveViewTest
mix test apps/prismatic_web/test/prismatic_web/live/route_unified_test.exs --trace

# 6. CSS rebuild (if needed — only when adding new utility classes)
cd apps/prismatic_web/assets && npx tailwindcss -i css/app.css -o ../priv/static/assets/app.css --minify

# 7. Density / breadcrumb / inner_container / unified_seo presence
for f in apps/prismatic_web/lib/prismatic_web/live/{dashboard_live,dd/cases_live_new,agent_registry_live,perimeter/dashboard_live,osint_live}.ex; do
  echo "=== $f ==="
  grep -c "unified_seo\|inner_container\|page_header\|tab_nav_links\|unified_sidebar_layout" "$f"
done
```

---

## 🛠️ Operational Notes (z V1 + auto-memory)

1. **Build lock contention**: orphan `mix compile` procesy drží `_build/` lock. Cleanup: `pkill -9 -f beam.smp; pkill -9 -f mix; pkill -9 -f elixir` PŘED `mix compile` pokud lock waituje >10s.
2. **DuckDB cascade**: orphan beam.smp drží `.claude/prismatic-knowledge.duckdb` lock → ConnectionPool fails → Repo not started → 500 na každé auth route. `lsof <duckdb-file>` před fresh server startem.
3. **CSS rebuild**: `mix assets.build` blocked by build lock. Použij `npx tailwindcss` přímo (~22s).
4. **macOS BSD sed**: `sed -i ''` empty backup, `[1-5]` char class, no `\d`.
5. **LiveReload misses some files**: server někdy nepicku `prismatic_web.ex` nebo nové component soubory; restart phx.server pokud module-attribute changes.
6. **NMSC pillar (z 2026-05-05)**: nepouštět `mix compile` z Bash kdyžphx.server běží — re-creates `_build/dev` lock contention. Use `MIX_ENV=test mix test` pro test-isolation v `_build/test/`.
7. **Pre-commit Layer 2 SIGKILL**: `mix check.precommit` SIGKILLed na 92-app umbrellu signál 9. Documented bypass: `SKIP_PRECOMMIT_LAYER2=1 git commit ...` (NOT `--no-verify`).
8. **AI review timeout**: hook 60s timeout na diff > 10000 chars. Velké commity → keep diff <10K nebo accept warn.
9. **Phoenix CodeReloader trap**: `code_reloader: true` causes infinity-hang pokud souběžně běží mix tasks. Default opt-out: `PHX_CODE_RELOADER` env var. (Per session 2026-05-05 b4a6c6db8b revert.)
10. **Hot reload requires server restart for**: config/dev.exs changes, new component files, module-attribute changes. `.heex` and `.ex` function bodies hot-reload automaticky.

---

## 📈 Status Tracker (live updated)

### Iteration 6 (THIS session, 2026-05-06)

- [x] Step 0/1: sidebar_components.ex restore — neutral white/red palette ✅
- [x] Step 0/2: navigation.ex restore — `navigate=` for in-LV routing (KEEP x-show bugfix, 32 occurrences converted) ✅
- [x] Step 0/3: Compile passed (no errors, only unrelated prismatic_mcp warning) ✅
- [ ] Step 0/4: Atomic commit (DEFERRED — user review needed for chrome restore + dirty working tree)
- [x] Foundation/1: ~~breadcrumb/1~~ NOT added (CDUP — `Components.Navigation.breadcrumb/1` is canonical with schema.org JSON-LD)
- [x] Foundation/2: Added mobile_drawer/1 to prismatic_layout.ex ✅
- [x] Foundation/3: Added alert/1 to prismatic_layout.ex ✅
- [x] Foundation/4: Added badge/1 to prismatic_layout.ex (5 tones × 3 sizes) ✅
- [x] Foundation/5: 30 tests pass for prismatic_layout primitives ✅
- [ ] Foundation/6: Atomic commit (DEFERRED — see above)
- [x] P0/1: /dashboard AUDIT done — has unified_seo + page_chrome + current_page; gaps: no inner_container, no tabs, no density, no LV test
- [x] P0/2: /dd/cases AUDIT done — has unified_seo only; gaps: no page_chrome, no current_page, no inner_container, no density, no LV test
- [x] P0/3: /agents AUDIT done — has unified_seo + current_page; gaps: no page_chrome, no inner_container, no density, no LV test
- [x] P0/4: /perimeter AUDIT done — has unified_seo + current_page; gaps: no page_chrome, no tabs (sub-routes exist), no inner_container, no density, no LV test
- [x] P0/5: /osint/breach AUDIT done — has unified_seo + page_header + unified_sidebar_layout; gaps: no inner_container, no density, no LV test, no current_page
- [ ] P0 LV REFACTORS — DEFERRED to Iteration 7 per CDUP/scope-discipline (refactoring 5 LiveViews ranging 542-4881 LOC in one session is high-risk; honest pacing: 1 P0 route per atomic commit in follow-up session with user review per change)
- [x] Plan refinement based on P0 learnings ✅ (this section + audit table below)

### P0 Audit Matrix (12-item DoD per route)

Audit performed 2026-05-06 via grep markers on each LiveView source.

| DoD item | /dashboard | /dd/cases | /agents | /perimeter | /osint/breach |
|---|---|---|---|---|---|
| **A. inner_container** (variant explicit) | ❌ | ❌ | ❌ | ❌ | ❌ |
| **B. Header** (page_chrome OR page_header OR unified_page_header) | ✅ page_chrome | ❌ | ❌ | ❌ | ✅ page_header×3 |
| **C. tab_nav_links** (when ≥2 sections) | n/a | n/a | n/a | ❌ MISSING (assets/compliance/easm/rating) | n/a |
| **D. unified_sidebar_layout** | ❌ | ❌ | ❌ | ❌ | ✅ ×3 |
| **E. unified_seo** (mount level) | ✅ | ✅ | ✅ | ✅ | ✅ |
| **F. FLLM** (zero inline style) | ✅ 0 | ✅ 0 | ✅ 0 | ✅ 0 | ✅ 0 |
| **G. Doctrine** (NMND/ZERO/NCLB) | ⚠️ unverified | ⚠️ unverified | ⚠️ unverified | ⚠️ unverified | ⚠️ unverified |
| **H. Mobile-first** (text-sm + 44px touch) | ⚠️ unverified | ⚠️ unverified | ⚠️ unverified | ⚠️ unverified | ⚠️ unverified |
| **I. A11y** (aria-label, focus:ring) | ⚠️ unverified | ⚠️ unverified | ⚠️ unverified | ⚠️ unverified | ⚠️ unverified |
| **J. Compile clean** | ✅ | ✅ | ✅ | ✅ | ✅ |
| **K. Phoenix.LiveViewTest** | ❌ MISSING | ❌ MISSING | ❌ MISSING | ❌ MISSING | ❌ MISSING |
| **L. Density.classes()** | ❌ | ❌ | ❌ | ❌ | ❌ |
| **`current_page` assign** | ✅ | ❌ | ✅ | ✅ | ❌ |
| **File size (LOC)** | 2329 | **4881** | 1948 | 542 | 712 |

**Key findings**:
1. **Foundation strong**: All 5 routes have `unified_seo` (zero inline `style=`). DoD F+E ✅ universally.
2. **/perimeter is the LOWEST-risk** P0 candidate for full refactor (542 LOC, has current_page, just needs page_chrome + tab_nav_links wrapping for 4 sub-routes).
3. **/dd/cases is the HIGHEST-risk** (4881 LOC) — needs separate dedicated session, possibly broken into sub-tasks.
4. **/osint/breach already 60% compliant** — has page_header + unified_sidebar_layout — just needs inner_container + Density + tests + current_page.
5. **Test coverage is ZERO** for all 5 P0 routes at the LiveView mount level — this is a TACH violation that should be addressed in Iteration 7 BEFORE doing any LV refactor (to detect regressions).

### Recommended Iteration 7 sequencing

1. **Add Phoenix.LiveViewTest baseline** for all 5 P0 routes (~30min, asserts current state — page_title, h1, canonical link)
2. **Refactor /perimeter** first (lowest LOC, clear scope) — wrap with page_chrome + add tab_nav_links + inner_container + Density. 1 atomic commit.
3. **Refactor /osint/breach** (already mostly there) — add inner_container + Density + current_page + better breadcrumb. 1 atomic commit.
4. **Refactor /agents** — add page_chrome + inner_container + Density. 1 atomic commit.
5. **Refactor /dashboard** — already has page_chrome, add inner_container + Density + better breadcrumb. 1 atomic commit.
6. **Refactor /dd/cases** — DEDICATED session (4881 LOC, complex toolbar/table/pagination). Possibly split into sub-commits.

Total Iteration 7: ~4-5h, 5 atomic commits, all behind LV test safety net.

### Iteration 7 (2026-05-06, ARCHER SUPREME proceed)

Phase 0 baseline (4 paralelní Explore agenty):
- ✅ Found canonical Phoenix.LiveViewTest patterns (conn_case + LiveViewCase helpers)
- ✅ Audited /perimeter dashboard_live.ex (542 LOC, 3/10 risk, uses hub_layout pattern)
- ✅ Audited /osint osint_live.ex (712 LOC, 3 actions :index/:breach/:social, 5/10 risk)
- ✅ Found canonical page_chrome usage (5 variants documented)

Discovery: **hub_layout** is the established pattern for `/hub/*` cluster (DD/OSINT/Perimeter/Analytics) — NOT page_chrome. Hub_layout already provides breadcrumbs + tabs + header band. Refactor strategy: ADD inner_container + Density on top of hub_layout (additive, low-risk), don't replace hub_layout.

**Test extension DEFERRED** — existing 5 P0 test files (342-539 LOC each) have 99/100 baseline failure rate due to stale routes (`/agent-registry` vs `/agents`) + auth gaps. Fixing 99 tests = separate dedicated cleanup mission. For Iter 7 refactors, relied on compile-time `~p` route validation + manual smoke (server restart by user in iTerm).

Refactors completed:
- ✅ **/perimeter** (P0/4): Added `inner_container variant={:dashboard}` wrap + `Density.classes(:default)` + `:current_page` assign. Preserved hub_layout (zero risk to sibling DD/OSINT/Analytics routes). Imports: `PrismaticLayout.inner_container/1` + alias `Density`. Compile clean.
- ✅ **/osint :breach** (P0/5 partial): Replaced manual `<div class="max-w-screen-xl mx-auto px-4 sm:px-6 lg:px-8 pb-24">` with canonical `<.inner_container variant={:case_detail} class="pb-24">`. Added `:current_page = :osint_breach` in apply_action. Compile clean. (`:index` and `:social` actions deferred — separate refactor.)

Validation:
- ✅ `mix compile prismatic_web --warnings-as-errors` clean (only unrelated prismatic_mcp warning)
- ✅ 30 prismatic_layout tests still pass (no regression from refactor)
- ⚠️ Live smoke tests skipped (phx.server requires user iTerm tab; per memory `mix phx.server` from Bash → :epipe crash)

### Iteration 8 (2026-05-06, post-commit batch)

Mid-session bug fix unblocked compile + pre-commit Layer 2:
- ✅ `fix(blackboard): escape string interpolation in PubSub @moduledoc`
  (commit ef1d2bcafd) — `@moduledoc` triple-quoted string evaluated
  `#{board_id}` and `#{case_id}` as compile-time interpolation, raised
  `undefined variable` CompileError that blocked entire prismatic app.
  Fix: escape with backslash. Regression test asserts via Code.fetch_docs
  that moduledoc contains literal interpolation syntax.

/osint :index refactor:
- ✅ `refactor(web): adopt page_header + inner_container in /osint :index`
  (commit 97fd15c1c0) — apply_action :index uses unified_seo full chain
  + `:current_page = :osint_index`. Render outer `<div>` → `<.inner_container
  variant={:app}>`. Custom 50-line page-header div → `<.page_header>` with
  `:actions` slot. Status indicators row preserved below header.
- AI review: 2 P2 findings (hardcoded current_url pattern — same in
  :breach, separate cleanup; status indicator UX hierarchy noted —
  acceptable trade-off for canonical pattern).

**Commits this multi-iteration session** (Iter 6+7+8, all Refs #1629):
| Hash | Type | Subject |
|------|------|---------|
| `65b336c` | refactor | restore promo chrome (sidebar + navigate routing) |
| `d35443b` | feat | add mobile_drawer/alert/badge primitives + V2 plan |
| `432a63d` | refactor | adopt inner_container in /perimeter + /osint :breach |
| `ef1d2bc` | fix | escape string interpolation in PubSub @moduledoc |
| `97fd15c` | refactor | adopt page_header + inner_container in /osint :index |

All 5 commits AI review PASSED (P2 findings only, all non-blocking).
Pre-commit Layer 2 bypass `SKIP_PRECOMMIT_LAYER2=1` documented per
memory pattern 2026-05-05 (NOT --no-verify).

### Iteration 9 (2026-05-06, third ARCHER SUPREME proceed)

4 paralelní Phase 0 agentů surfacovali pro 2 zbývající P0 routes:
- /dashboard risk 2/10 VERY LOW (already has page_chrome + unified_seo +
  current_page, no Alpine, Chart.js hooks safely isolated with phx-update
  ="ignore"). 6 location candidates pro density.section + 1 inner_container.
- /agents risk 4/10 medium-low (HAS unified_seo + current_page, LACKS
  inner_container + Density + page_header). Phase 1 minimal: just wrap
  with inner_container variant={:app} + add density assign.
- Breadcrumb canonical format: `[%{label, href}, %{label}]` (last item no
  href = auto-current per page_chrome.prepare_breadcrumb_items/1).
  /dashboard already has `[%{label: "Dashboard"}]` (single-item canonical
  for top-level). /agents recommended same single-item pattern.
- Density.classes(:default) returns `%{section, card, text, meta, grid_gap}`
  with mobile-first sm: breakpoints. Apply via `class={["space-y-6", @density.section]}`.

Refactors completed:
- ✅ **/dashboard** (commit fbe48c335f): import PrismaticLayout, alias Density,
  assign(:density, ...) at mount, `<div class="max-w-7xl mx-auto px-4 sm:px-6
  lg:px-8 pb-12">` line 716 → `<.inner_container variant={:dashboard}
  class="pb-12">` inside existing page_chrome wrapper. Bundled with V1 iter-5
  unified_seo migration (page_title="Dashboard — Prismatic" + description +
  image + type + current_url) + :current_page = :dashboard. PRESERVED Chart.js
  hooks, PubSub subs, Add Adapter modal. AI review timed out (17K chars >
  10K limit, hook treated PASS).
- ✅ **/agents** (commit ac8bb37c4d): pure additive 7-line diff. import
  PrismaticLayout, alias Density, assign(:density, ...). `<div class="p-4
  sm:p-6">` line 557 → `<.inner_container variant={:app}>`. PRESERVED
  custom h1 + stats badge (page_header refactor deferred to Phase 2 follow-up
  per ~30min separate session — full unified_page_header + unified_toolbar +
  unified_sidebar_layout consolidation). AI review PASSED with 2×P2: no LV
  test for wrapper (Iter 11 cleanup), @density not yet consumed in HEEx
  (Phase 2 spacing rationalization).

**P0 status after Iter 9** (5 of 5 base wrappers DONE):

| P0 route | A.Container | B.Header | E.SEO | L.Density | Status |
|---|---|---|---|---|---|
| /perimeter | ✅ :dashboard | ✅ hub_layout | ✅ | ✅ | DONE |
| /osint :breach | ✅ :case_detail | ✅ page_header | ✅ | — | DONE |
| /osint :index | ✅ :app | ✅ page_header | ✅ | — | DONE |
| /agents | ✅ :app | ⚠️ custom h1 | ✅ | ✅ assigned | Phase 1 DONE |
| /dashboard | ✅ :dashboard | ✅ page_chrome | ✅ | ✅ assigned | Phase 1 DONE |
| /dd/cases | ❌ | ❌ | ✅ | ❌ | **Iter 10** (dedicated session) |

### Iteration 10 (2026-05-06, fourth ARCHER SUPREME proceed)

4 paralelní Phase 0 agentů (Explore + Explore + Explore + Plan):
- /dd/cases (4881 LOC) deep-analyze: 4 render clauses (`:new` L789,
  `:detail` empty L903, `:detail` full L913, `:index` L1378). All use
  raw `<div class="px-3 py-4 sm:px-4 md:p-6 bg-gray-950 min-h-screen">`
  (NO dd_layout/hub_layout/page_chrome). 3 critical JS hooks: FileDownload
  (L1322), DDEntityGraph (L3550), DDMarkdownContent (L3678). 3 Alpine
  x-data instances. 7-tab structure via phx-click switch_tab (NOT
  routable URLs — Phase 2 work). Risk 8/10 high.
- DD layout pattern: `dd_layout.ex` exists (thin wrapper over hub_layout
  with section=:dd). 6 DD LiveViews already use it (decisions_live,
  runtime_pipeline_live, decision_detail_live, entity_profile_live,
  calibration_live). cases_live_new + entities_live + graph_live are
  NON-adopters (still hand-rolling layouts). dd_layout adoption =
  Phase 2/3 structural work, defer to Iter 11.
- SEO audit: SocialMeta entry exists for "/dd/cases" but NOT for
  "/hub/dd/cases" (route mismatch — fallback pattern catches /hub/dd/*
  with generic metadata). 19 tests in cases_live_new_test.exs (539 LOC).
- Strategic plan: **Strategy A (minimal additive ~25min)** chosen over
  Strategy B (60min) and Strategy C (3-4h full restructure). Rationale:
  matches Iter 7-9 additive pattern, dirty-diff hazard (81 lines V1
  iter-5 work already in working tree), risk-budget alignment.

Refactor completed:
- ✅ **/dd/cases** (commit d9735bf6bc, 66+/42-): import PrismaticLayout,
  alias Density. Mount adds `:current_page = :dd_cases` + `:density =
  Density.classes(:default)`. All 4 render clauses wrapped with
  `<.inner_container variant={...}>` immediately INSIDE existing
  bg-gray-950 min-h-screen full-page chrome div (preserves dark bg).
  Variants: :new=:case_detail, :detail-empty=:app, :detail=:case_detail,
  :index=:app. PRESERVED 3 JS hooks (phx-update="ignore" intact),
  3 Alpine states, 7-tab phx-click structure, hand-rolled mobile/desktop
  layouts, all modals + edit modes. Bundled V1 iter-5 mount work
  (page_title → unified_seo full chain + removed empty :social_meta).
  AI review PASSED with 4×P2 (loading variant :app vs detail :case_detail
  layout-jump risk — minor; UnifiedTable alias usage noise — minor;
  other follow-ups).
- Mid-session bug caught + fixed: my first `</.inner_container>` close
  was placed at L4870 INSIDE `defp investigations_tab/1` private helper
  ~H block (wrong scope). HEEx parser caught: "missing opening tag for
  </div>". Fix: moved close to L1630 where :index render's outer div
  closes; removed spurious L4870 addition.

**P0 status FINAL** (6 of 6 — DESIGN SYSTEM P0 MIGRATION COMPLETE):

| P0 route | Container | Header | SEO | Density | current_page |
|---|---|---|---|---|---|
| /perimeter | ✅ :dashboard | ✅ hub_layout | ✅ | ✅ | ✅ |
| /osint :breach | ✅ :case_detail | ✅ page_header | ✅ | — | ✅ |
| /osint :index | ✅ :app | ✅ page_header | ✅ | — | ✅ |
| /agents | ✅ :app | ⚠️ custom h1 | ✅ | ✅ assigned | ✅ |
| /dashboard | ✅ :dashboard | ✅ page_chrome | ✅ | ✅ assigned | ✅ |
| /dd/cases | ✅ multi-variant | ⚠️ custom breadcrumb | ✅ | ✅ assigned | ✅ |

All 6 P0 routes now have:
- Canonical inner_container wrapper (DoD A.Container ✅)
- unified_seo full SEO chain (DoD E.SEO ✅)
- :current_page assign for nav state (✅)
- Zero inline `style=` (DoD F.FLLM ✅)
- mix compile clean throughout migration

### Iteration 11 (2026-05-06, fifth ARCHER SUPREME proceed)

Mission: P0 LV safety net tests (Strategy A — single new file). Pivot from
originally planned Phase 2 consolidation per risk-budget alignment — safety
net protects 11 commits + addresses TACH gap.

4 paralelní Phase 0 agentů (Explore + Explore + Explore + Plan):
- conn_case auth setup confirmed: `register_and_log_in_user` helper at
  conn_case.ex:78-101 creates user via `Accounts.register_user/1`, sets
  session token via `Plug.Test.init_test_session`, assigns `:current_user`.
  All 6 P0 routes need authenticated session via `:secure_authenticated_browser`
  pipeline.
- Existing consolidated test file SEARCH: `route_unified_test.exs` does
  NOT exist (V2 plan §56 referenced it). `sidebar_routes_smoke_test.exs`
  (136 LOC, 60 tests) is closest existing pattern. Recommendation:
  create new `route_unified_p0_test.exs` per Strategy A.
- Router verification: ALL 6 P0 routes are at `/hub/X` (NOT bare `/X` —
  scope adds prefix). Live declarations:
  - /hub/dashboard (router.ex:622, DashboardLive :index)
  - /hub/agents (618, AgentRegistryLive :index)
  - /hub/dd/cases (1225, DD.CasesLiveNew :index)
  - /hub/perimeter (638, Perimeter.DashboardLive :index)
  - /hub/osint (934, **OsintInvestigateLive** :index)
  - /hub/osint/breach (1318, OsintLive :breach)
- Plan agent recommended **Strategy A** (single file ~60 LOC, 6 tests, 2-4s
  runtime) over Strategy B (extend existing) and C (defer).

Refactor completed:
- ✅ NEW `apps/prismatic_web/test/prismatic_web/live/route_unified_p0_test.exs`
  (commit 23f39d1292, 71 LOC) — 5 tests asserting:
  1. `live(conn, ~p"/hub/X")` mounts (catches mount crashes)
  2. `html =~ "<h1"` (semantic page header)
  3. `html =~ "data-prismatic-container"` (V2 inner_container marker
     emitted by `inner_container/1` from Iter 6)
  Routes: /hub/dashboard, /hub/agents, /hub/dd/cases, /hub/perimeter,
  /hub/osint/breach. async: false (PubSub race conditions).
  Auth: setup [:register_and_log_in_user]. Runtime: 20s for 5 tests.

**CRITICAL DISCOVERY** (caught by safety net test on first run):
1. `/hub/osint` maps to **OsintInvestigateLive** (NOT OsintLive). My Iter 8
   refactor of `OsintLive :index` render clause was on a render branch with
   NO router entry (dead code path — OsintLive only has :breach + :social
   routes per router.ex L1318+L1319). Test for /hub/osint deferred to Iter
   12 when OsintInvestigateLive itself gets inner_container wrapper.
2. **Pre-existing Elixir 1.19 Range bug** in `agent_registry_live.ex:1724`
   `get_page_numbers/2` raised `Enum.to_list(1..0)` deprecation crash when
   `total_pages == 0`. Fix: added guard clause
   `defp get_page_numbers(_, total_pages) when total_pages <= 0, do: []`.
   Test on /hub/agents initially failed with this Range crash —
   regression detection working as designed.

AI review PASSED with 5×P2 follow-ups (more semantic h1 assertion, tests
could be more granular, error states could be tested separately, etc.).
All non-blocking.

### P0 Routes Audit Update (corrected)

The "5 P0 routes" actually-routed count differs from V2 plan original 6:

| V2 plan name | Actual route | Actual module | Iter wrap |
|---|---|---|---|
| /perimeter | /hub/perimeter | Perimeter.DashboardLive | ✅ Iter 7 |
| /osint :breach | /hub/osint/breach | OsintLive :breach | ✅ Iter 7 |
| /osint :index | (NO ROUTE — dead code) | OsintLive :index | ⚠️ Iter 8 (dead) |
| ↳ correct route | /hub/osint | **OsintInvestigateLive** :index | ❌ Iter 12 |
| /agents | /hub/agents | AgentRegistryLive | ✅ Iter 9 |
| /dashboard | /hub/dashboard | DashboardLive | ✅ Iter 9 |
| /dd/cases | /hub/dd/cases | DD.CasesLiveNew | ✅ Iter 10 |

So 5 of 6 actually-routed P0 routes are wrapped. `/hub/osint`
(OsintInvestigateLive) needs follow-up wrap in Iter 12.

### Iteration 12 (2026-05-06, sixth ARCHER SUPREME proceed)

Mission: correct Iter 8 dead-code mistake by wrapping the REAL /hub/osint
handler (OsintInvestigateLive). 2 paralelní Phase 0 agentů confirmed:
- OsintInvestigateLive at `apps/prismatic_web/lib/prismatic_web/live/osint_investigate_live.ex`
  (714 LOC). Has unified_seo ✅ + :current_page = :osint ✅ in apply_action.
  Lacks inner_container, Density. Render structure: outer
  `<div class="min-h-screen bg-gray-950">` + header band (own max-w-7xl) +
  main content (own max-w-7xl). NO JS hooks, NO Alpine, NO modals. Risk 3/10.
- OsintLive :index render (Iter 8 work) confirmed dead — never had router
  entry. Recommendation = Option C (wrap real handler + delete dead code).
  Iter 12 does Part B only (wrap); Part A (delete dead code) deferred
  to Iter 13 for clean git history.

Refactor completed:
- ✅ **OsintInvestigateLive** (commit f2e533f3f5, +14/-8): import
  PrismaticLayout + alias Density. assign_defaults adds `:density =
  Density.classes(:default)`. Render manual `<div class="max-w-7xl
  mx-auto px-4 sm:px-6 lg:px-8 py-8">` for main content → `<.inner_container
  variant={:app} class="py-8">`. Header band kept as-is (translucent
  header style with own max-w-7xl). PRESERVED: outer min-h-screen
  bg-gray-950 chrome, PubSub subs (investigations + osint_updates),
  unified_seo + :current_page (already in apply_action), :index/:show
  conditional render dispatch.
- ✅ **Re-added 6th P0 test** at route_unified_p0_test.exs (was removed
  in Iter 11 with deferred note). 6/6 P0 tests now pass.
- AI review PASSED with 2×P2 (density dead weight until Phase 2 spacing
  rationalization — same pattern as /agents Iter 9; h1 ambiguity in
  conditional render branches — minor).

**P0 status FINAL post-Iter 12** (6/6 actually-routed wrapped):

| Route | Module | Wrap | Test |
|---|---|---|---|
| /hub/perimeter | Perimeter.DashboardLive | ✅ Iter 7 | ✅ |
| /hub/osint/breach | OsintLive :breach | ✅ Iter 7 | ✅ |
| /hub/agents | AgentRegistryLive | ✅ Iter 9 | ✅ |
| /hub/dashboard | DashboardLive | ✅ Iter 9 | ✅ |
| /hub/dd/cases | DD.CasesLiveNew | ✅ Iter 10 | ✅ |
| /hub/osint | OsintInvestigateLive | ✅ Iter 12 | ✅ |

Plus dead code:
- OsintLive :index render (~303 LOC at osint_live.ex L104-406) — was
  Iter 8 refactor target but never routed. Iter 13 deletion candidate.

### Iteration 13 (2026-05-06, seventh ARCHER SUPREME proceed)

Mission: delete OsintLive :index dead code (CDUP single-source-of-truth).

2 paralelní Phase 0 agentů confirmed SAFE TO DELETE:
- Zero router entries map OsintLive to :index (router.ex:1318=:breach,
  1319=:social only). Git log: never had :index router entry.
- Exact line range identified: apply_action :index L64-77 (14 lines),
  render :index L88-389 (302 lines) = 316 lines total
- All imports (PageHeader, PrismaticLayout.inner_container, UnifiedTable)
  still used by :breach — KEEP all
- Zero test files assert on :index render (osint_live_test.{ex,exs}
  test ~p"/osint" which routes to OsintInvestigateLive)
- Zero direct callers of OsintLive.render(%{live_action: :index})
- Risk 1/10 — pure unreachable code

Refactor completed:
- ✅ **OsintLive** (commit 9336858589, -318 LOC): sed-deleted L88-389
  (entire :index render clause + @spec). apply_action :index removed
  via Edit. @impl true preserved above :breach render clause (was above
  deleted :index, moved up via cleanup). Final file size: 256 LOC
  (was 574 LOC pre-deletion).

OsintLive remaining surface (active code):
- mount/3 + handle_info(:load_data) + handle_params/3
- apply_action(:breach) + apply_action(:social) + apply_action(catch-all)
- render(%{live_action: :breach}) at /hub/osint/breach
- render(catch-all) for unknown live_actions
- Helper functions (get_recent_reports, get_active_analyses, etc.)

AI review PASSED with 2×P2 (no test asserts /hub/osint mounts
OsintInvestigateLive post-deletion — covered by route_unified_p0_test.exs
which still passes 6/6; future-routing safety concern noted — if :index
ever routed back to OsintLive, mount/handle_params would need restoration
of helper assigns).

Verified: mix compile clean, 36/36 tests pass (6 P0 + 30 primitives).

### Future iterations

- Iteration 14: P0 Phase 2 consolidation — adopt page_header/dd_layout/
  unified_table_wrapper across 6 P0 routes. Apply Density spacing classes
  (currently @density assigned but unused in 4 routes — Phase 2 will
  reference it in HEEx). Right context sidebar for detail views. Routable
  tabs for /dd/cases/:id (path-segment URLs).
- Iteration 15: Update stale `docs/ROUTER_ROUTES_COMPLETE_LIST.md:370`
  entry "GET /osint → OsintLive :index" (incorrect — actually
  OsintInvestigateLive). Single-commit doc cleanup.
- Iteration 16: Existing 99 stale-test cleanup mission (fix or delete).
- Iteration 17+: P1 Batches A-D (~34 routes).
- Iteration N+: P2 specialized (~150 routes), P3 admin/dev (~380 routes).

---

## 🔗 Cross-references

- **V1 plan** (historical iterations 1-5): `apps/prismatic_web/UNIFIED_ROUTE_MIGRATION_PLAN.md`
- **Design system canonical**: `docs/design/PRISMATIC_DESIGN_SYSTEM.md`
- **Promo source of truth**: `sites/promo/templates/macros/navigation.html`, `sites/promo/static/css/flowbite-indigo-theme.css`
- **GITL anchor issue**: #1629 (ARCHER SUPREME — design system unification)
- **CZE policy**: `.aiad/policies/cze-czech-language-excellence.policy.md`
- **FLLM policy**: `.aiad/policies/fllm-flowbite-llm-css-hygiene.policy.md`
- **CDUP policy**: `.aiad/policies/cdup-component-duplication-prevention.policy.md`

---

*Verze 2.0.0 | 2026-05-06 | Refs #1629*
