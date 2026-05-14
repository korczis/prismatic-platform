# Dashboard Build Plan — Phase 0 Audit + Forward Backlog

**Status**: Phase 1 (FOUNDATION) — **EXECUTING** (D1-D9 default-locked, 7/7 steps drafted)
**Worktree**: `claude-dashboards-base-20260511-212101`
**Branch**: `wt/claude/dashboards-base/20260511-212101`
**Generated**: 2026-05-11
**Updated**: 2026-05-11 (P1 default-locked + drafted)
**Author**: Claude (read-only audit + Phase 1 implementation)

> **CZE note**: Headlines + rationale CZ; technical body, file paths, code snippets, banned-pattern names EN per CZE pilier #19.

## Phase 1 status (2026-05-11)

D1-D9 locked to conservative defaults (per `/archer-supreme pokracuj` directive):

| ID | Decision | Choice | Note |
|----|----------|--------|------|
| D1 | Route collision | A — Replace old (NWB) | Old routes to be deprecated in Phase 3 cleanup |
| D2 | DashboardTheme location | A — `prismatic_ui` (canonical) + `PrismaticWeb.DashboardTheme` alias | Linter required dual definition for web-side use |
| D3 | Component namespace | B — Per-domain submodules under `PrismaticWeb.DashboardComponents.*` | NOT `PrismaticWeb.Components.DashboardComponents` (legacy MCP) |
| D4 | Refactor analytics_charts | A — Refactor to consume tokens | `generate_colors/1` now reads `chart_palette_extended/0` |
| D5 | Sparkline | A — Chart.js mini | New `DashboardSparkline` hook (legacy `Sparkline` SVG kept for A/B tests) |
| D6 | Network graph for /agents | B — SVG sim in P0, Cytoscape→P1 | Defer to Phase 2+ if needed |
| D7 | Partial-data UX | A — "--" + tooltip + loading badge | Pattern not yet templated; first usage in P2 |
| D8 | Stylebook route | A — `/dev/dashboards/_preview` in `:dev_tools` | dev_routes-gated, no auth |
| D9 | Playwright fixtures | B — Per-dashboard + shared factory | `tests/dashboards/preview.spec.ts` baseline added |

### P1 file inventory

| Step | Files created/edited | Status |
|------|----------------------|--------|
| P1.1 | `prismatic_ui/lib/prismatic_ui/themes/dashboard_theme.ex` (new, ~180 LOC) + test (13 cases passing) | ✅ green |
| P1.1 | `apps/prismatic_web/lib/prismatic_web/dashboard_theme.ex` (linter-created mirror) | ✅ created |
| P1.1 | `apps/prismatic_web/assets/css/dashboard-theme.css` (new) + `app.css` import | ✅ created |
| P1.1 | `apps/prismatic_web/assets/tailwind.config.js` extend `dashboard.*` | ✅ extended |
| P1.5 | `apps/prismatic_web/lib/prismatic_web/dashboard_components.ex` (umbrella) | ✅ created |
| P1.3 | `apps/prismatic_web/lib/prismatic_web/dashboard_components/sparkline.ex` + `assets/js/hooks/dashboard-sparkline.js` + `hooks.js` registration | ✅ created |
| P1.4 | `apps/prismatic_web/lib/prismatic_web/dashboard_components/pipeline.ex` (`pipeline_step/1`, `pipeline_flow/1`) | ✅ created |
| P1.6 | `apps/prismatic_web/lib/prismatic_web/components/analytics_charts.ex` `generate_colors/1` refactored | ✅ updated |
| P1.2 | `apps/prismatic_web/lib/prismatic_web/live/dashboards/preview_live.ex` + route in `router.ex` | ✅ created |
| P1.7 | `scripts/check_dashboard_hex_literals.sh` + `e2e-playwright/tests/dashboards/preview.spec.ts` | ✅ created |

### P1 validation status

| Gate | Result |
|------|--------|
| `mix format --check-formatted` (prismatic_ui + prismatic_web new files) | ✅ pass |
| `mix compile` (prismatic_ui) | ✅ pass (with pre-existing undefined-module warnings) |
| `mix test prismatic_ui/test/prismatic_ui/themes/dashboard_theme_test.exs` | ✅ 13 tests, 0 failures |
| `scripts/check_dashboard_hex_literals.sh` | ✅ no violations |
| `mix compile` (apps/prismatic_web) | ⏳ deferred (deps not installed in worktree) |
| Playwright `tests/dashboards/preview.spec.ts` | ⏳ deferred (needs running server) |

### Side fix (P1.1 unblock)

`prismatic_ui/lib/prismatic_ui/components/tables.ex:35` had Elixir 1.19 stricter
docstring interpolation error (`"mailto:#{user.email}"` inside `@moduledoc`).
Escaped to `\#{user.email}`. Pure documentation fix, no runtime behavior change.

### Next steps

1. Worktree `mix deps.get` (umbrella deps) → fast follow before P2.
2. `mix compile` validation on prismatic_web (will confirm router + LiveView + components wire correctly).
3. Boot dev server + Playwright run to verify `/dev/dashboards/_preview` actually renders.
4. Begin Phase 2.1 (Orchestrate `MetricsCollector` GenServer + dashboard context).

---

---

## 0. Executive summary (TL;DR)

Cíl: rozsekat ~12 dashboard mockupů na LiveView komponenty napojené na reálný backend. Phase 0 měla zjistit, **kolik už máme** a **co schází**, aby Phase 1+ nestavěla na slepo.

**Klíčová zjištění:**

| Dimenze | Stav | Komentář |
|---------|------|----------|
| Komponenty | 🟢 **483 existujících**, ~92 % použitelných | `dashboard_cards.ex`, `analytics_charts.ex` (už Chart.js), `unified_table.ex` pokrývají většinu potřeb |
| Routing | 🟢 `:hub` live_session existuje | Kolize: 3 P0 routes mají předchůdce — vyžaduje rozhodnutí (replace/coexist) |
| Chart libs | 🟢 **všechny tři už npm-installed** | Chart.js 4.4.0, Cytoscape 3.30.1 + 6 layouts, p5 1.7.0 — bundling přes esbuild hotový |
| Hooks pattern | 🟢 23 hooks, proper destroy cleanup | Šablona ověřená; chart memory-leak risk LOW |
| Theme infra | 🟡 CSS variables ano, dashboard-specific NE | `PrismaticWeb.DashboardTheme` nutné založit |
| Backend (P0) | 🟢🟡🟡🟡🔴 | Agents ready · Orchestrate/Autoheal/Test partial · Commands needs backend |

**Pilot rekomendace (debate):** Backend audit favorizuje **Orchestrate** (lepší demo value, REST adapter existuje), Agents je technicky ready. Uživatel již rozhodl Orchestrate jako pilot v Phase 2 → držíme Orchestrate, ale s vědomím že potřebuje 1-2 dny backend prep work (metrics aggregator).

**Risk-adjusted critical path:**
1. Phase 1 (foundation): 2-3 dny
2. Phase 2 (Orchestrate pilot): 3-5 dnů (z toho 1-2 dny backend prep)
3. Phase 3 (P0 scale + P1 + P2): incremental, per-dashboard worktree

---

## 1. Phase 0 audit findings

### 1.1 Component inventory (CDUP compliance)

**Souhrn**: 483 public components / 67 souborů. Reuse rate ~92 %.

#### Klíčové existující moduly (top reuse candidates)

| Path | Module | Klíčové komponenty | Status pro dashboards |
|------|--------|---------------------|----------------------|
| `apps/prismatic_web/lib/prismatic_web/components/dashboard_cards.ex` | `PrismaticWeb.Components.DashboardCards` | `metric_card/1`, `stats_grid/1`, `trend_indicator/1`, `performance_gauge/1`, `activity_feed/1` | 🟢 **Drop-in**. Pokryje KPI strip kompletně. |
| `apps/prismatic_web/lib/prismatic_web/components/analytics_charts.ex` | `PrismaticWeb.Components.AnalyticsCharts` | `line_chart/1`, `bar_chart/1`, `pie_chart/1`, `area_chart/1`, `gauge_chart/1`, `progress_chart/1`, `heatmap/1` | 🟢 **Drop-in**. **Už Chart.js!** Nemusíme integrovat lib znovu. |
| `apps/prismatic_web/lib/prismatic_web/components/unified_table.ex` | `PrismaticWeb.Components.UnifiedTable` | `unified_page_header/1`, `unified_toolbar/1`, `unified_table_view/1` | 🟢 Drop-in pro recent events / top X / history tables. |
| `apps/prismatic_web/lib/prismatic_web/components/sidebar_components.ex` | `PrismaticWeb.Components.SidebarComponents` | `sidebar_section/1`, `sidebar_link/1`, `sidebar_dropdown/1`, `sidebar_sublink/1` | 🟢 Extend pro `/dashboards/*` nav group |
| `apps/prismatic_web/lib/prismatic_web/components/system_status_component.ex` | `PrismaticWeb.Components.SystemStatusComponent` | `status_indicator/1`, `metric_card/1` | 🟢 Status pills + KPI varianty |
| `apps/prismatic_web/lib/prismatic_web/components/heartbeat_indicator.ex` | `PrismaticWeb.Components.HeartbeatIndicator` | `heartbeat_indicator/1` | 🟢 Pulsing live status dot |
| `apps/prismatic_web/lib/prismatic_web/components/case_badges.ex` | `PrismaticWeb.Components.CaseBadges` | `status_badge_class/1`, `priority_badge_class/1`, `risk_badge_class/1` | 🟢 Centralized color mapping (CDUP enforcement!) |
| `apps/prismatic_web/lib/prismatic_web/components/typography_components.ex` | `PrismaticWeb.Components.TypographyComponents` | `heading/1`, `body_text/1`, `label/1` | 🟢 Drop-in |
| `apps/prismatic_ui/lib/prismatic_ui/components/charts.ex` | `PrismaticUI.Components.Charts` | `chart_container/1` (line/bar/pie/doughnut/radar) | 🟢 Sekundární wrapper |
| `apps/prismatic_ui/lib/prismatic_ui/components/status.ex` | `PrismaticUI.Components.Status` | `status_badge/1`, `health_indicator/1`, `activity_indicator/1`, `confidence_gauge/1`, `progress_bar/1` | 🟢 Drop-in (sekundární zdroj) |

#### Gaps (vyžaduje nové komponenty)

| Gap | Důvod | Priorita | Návrh |
|-----|-------|----------|-------|
| **Sparkline** (standalone inline mini chart v KPI kartě) | `dashboard_cards.ex` má mini chart přes `activity_feed/1`, ale ne dedikovaný sparkline. Mockupy ho mají v každé KPI kartě. | P0 | `PrismaticWeb.DashboardComponents.sparkline/1` — Chart.js variant `type: "line"` bez axes/legend |
| **PipelineStep + PipelineFlow** (numbered hexagon/circle + arrow connector) | Mockupy mají 4-7 step pipelines v každém druhém dashboardu (process flow). | P0 | `PrismaticWeb.DashboardComponents.pipeline_step/1` + `pipeline_flow/1` — čistě SVG + CSS |
| **NetworkGraph wrapper** (Cytoscape.js LiveComponent) | Existuje `PowerGraphCytoscape` hook (`hooks/power-graph-cytoscape.js`) — chce extrakci do generic dashboard component | P0 (Mycelial), P1 jinak | `PrismaticWeb.DashboardComponents.network_graph/1` + reuse hook |
| **DoctrineWatermark** ("NO MERCY, NO DOUBTS" stamp) | Brand element top-right v každém Prismatic-branded mockupu. | P1 | `PrismaticWeb.DashboardComponents.doctrine_watermark/1` |
| **HexagonalPipelineStep** (specific style — numbered hexagon) | Vidíme v IR/PVM, AIAD, autoheal dashboardech | P1 | Variant na `pipeline_step/1` (přes `variant: :hexagon`) |
| **VerticalTimeline** (events stacked vertically, contrast s `activity_feed/1` horizontal cards) | Investigate dashboard má KEY EVENTS sloupec | P1 | `PrismaticWeb.DashboardComponents.vertical_timeline/1` |
| **CodeBlock** (syntax highlighted Elixir/JSON) | AIAD, Command Registry, IR/PVM mockupy | P1 | Check `llm_components.ex` first; pokud neexistuje, založit přes Prism.js |
| **PillTag / Chip** (clickable filter tag) | Command Registry "discovery tags" | P1 | Extrakce z `unified_toolbar/1` |
| **GenerativeHero** (p5.js animated background) | Hero panely u IR/PVM, Mycelial NX | P2 | `PrismaticWeb.DashboardComponents.generative_hero/1` + p5 hook |

#### Auditní status — co NEBUDEME tvořit

KPI card, stats grid, line/bar/pie/area/gauge chart, status pill, progress bar, page header, sidebar nav, data table — **existuje, jen použijeme**. CDUP doctrine vyžaduje quoting existujícího komponentu před tvorbou nového.

---

### 1.2 Routing & LiveView patterns

**Router**: `apps/prismatic_web/lib/prismatic_web/router.ex` (L579 obsahuje `:hub` live_session — auth-gated).

#### Existující live_sessions

| Name | Layout | Použití |
|------|--------|---------|
| `:landing` | landing | Public landing |
| `:platform_pages` | app | Public platform pages |
| `:demo` | app | Agent demo |
| `:monitoring` | app | `/dashboard`, `/performance` (legacy) |
| **`:hub`** | app | **Authenticated dashboards — tady patří `/dashboards/*`** |
| `:dev_tools` | app | Dev-only |

#### Existující dashboard routes — KOLIZE WARNING

V `:hub` už existují routes, které kolidují s našimi plánovanými P0:

| Existující route | Modul | Plánovaný P0 route | Decision required |
|------------------|-------|---------------------|---------------------|
| `/orchestrator/dashboard` | `OrchestratorDashboardLive` | `/dashboards/orchestrate` | Replace / Coexist (NWB doctrine říká replace) |
| `/autoheal` | `AutohealDashboardLive` | `/dashboards/autoheal` | Replace / Coexist |
| `/mycelial/dashboard` | `MycelialDashboardLive` | `/dashboards/mycelial` (P1) | Replace / Coexist |
| `/dashboard` | `DashboardLive` (main hub) | `/dashboards` (hub) | Keep existující jako redirect → `/dashboards`? |
| `/telemetry/dashboard` | `TelemetryDashboardLive` | n/a (ne v P0/P1/P2) | No conflict |
| `/llm/dashboard`, `/ai/dashboard` | `LLM.DashboardLive`, `AI.DashboardLive` | n/a | No conflict |

**Recommendation**: Per NWB doctrine (no way back) — **replace, nečet sa staré modul**. Migrate funkcionalitu do nových `/dashboards/*` LiveViews; staré soubory označit `@deprecated` a po Phase 3 (validation) smazat. Toto je **architectural decision** vyžadující explicit user approval.

#### Mount pattern template (per memory `2026-05-08-landing-mount-blocking-io.md`)

```elixir
defmodule PrismaticWeb.Dashboards.OrchestrateDashboardLive do
  use PrismaticWeb, :live_view
  alias Phoenix.LiveView.AsyncResult
  alias Phoenix.PubSub

  @pubsub Prismatic.PubSub
  @topic_global "dashboards:orchestrate:global"
  @topic_metrics "dashboards:orchestrate:metrics"
  @refresh_ms 5_000

  @impl true
  def mount(_params, _session, socket) do
    if connected?(socket) do
      PubSub.subscribe(@pubsub, @topic_global)
      PubSub.subscribe(@pubsub, @topic_metrics)
      send(self(), :load_initial)
      :timer.send_interval(@refresh_ms, self(), :refresh_metrics)
    end

    {:ok,
     socket
     |> assign(:page_title, "Orchestrate")
     |> assign(:kpis, %AsyncResult{})
     |> assign(:pipeline_state, %AsyncResult{})
     |> stream_configure(:audit_events, dom_id: fn ev -> "ev-#{ev.id}" end)
     |> stream(:audit_events, [])}
  end

  @impl true
  def handle_info(:load_initial, socket) do
    socket =
      socket
      |> start_async(:kpis, fn -> Orchestrate.Dashboard.kpis() end)
      |> start_async(:pipeline_state, fn -> Orchestrate.Dashboard.pipeline_state() end)
    {:noreply, socket}
  end

  @impl true
  def handle_async(:kpis, {:ok, data}, socket), do: {:noreply, assign(socket, :kpis, data)}
  def handle_async(:pipeline_state, {:ok, data}, socket), do: {:noreply, assign(socket, :pipeline_state, data)}
end
```

#### PubSub naming convention (per `docs/pubsub/TOPIC_CONVENTIONS.md`)

- **Format**: `dashboards:<name>:<scope>[:<entity_id>]`
- **Examples**: `dashboards:orchestrate:global`, `dashboards:orchestrate:metrics`, `dashboards:agents:registry`
- **Server**: `Prismatic.PubSub` (single server, no multi-tenant split)

---

### 1.3 Asset pipeline & chart libraries

#### Build & bundling

- **Build tool**: esbuild (NOT Vite, NOT Webpack)
- **Entry**: `apps/prismatic_web/assets/js/app.js`
- **Output**: IIFE bundle, es2020 target
- **Mix tasks**: `assets.setup`, `assets.build`, `assets.deploy` (with `--minify` + `phx.digest`)

#### Chart library status (per chart-stack pin)

| Lib | Installed | Version | Load strategy | Bundle impact | Status |
|-----|-----------|---------|---------------|---------------|--------|
| **Chart.js** | ✅ npm | 4.4.0 | Dynamic import (`chart.js/auto`) → `window.Chart` | ~450KB deferred to first use | 🟢 USE |
| **Cytoscape.js** | ✅ npm | 3.30.1 | Static bundled | ~300KB | 🟢 USE |
| Cytoscape layouts | ✅ npm | various | Bundled with cytoscape | included | 🟢 USE (cise, cola, cose-bilkent, dagre, fcose, popper, spread) |
| **p5.js** | ✅ npm | 1.7.0 | Bundled, exposed `window.p5` | ~800KB ⚠️ | 🟡 USE SPARINGLY (only hero/background) |
| D3.js | ✅ npm | 7.9.0 | Dynamic import w/ MetaMask SES workaround | ~250KB deferred | 🟡 **LEGACY** — keep for `landing-platform-graph.js`, no new D3 |
| ECharts | ❌ | n/a | n/a | n/a | ⛔ BANNED |
| Contex | ❌ | n/a | n/a | n/a | ⛔ BANNED (per chart-stack pin) |
| Three.js | ⚠️ unclear (used by `landing-architecture-3d.js`) | n/a | n/a | unknown | 🟡 EXISTING — not in dashboard scope |

#### Existing chart/graph hooks (drop-in patterns)

`apps/prismatic_web/assets/js/hooks/` (23 hooks, all with proper `destroyed` cleanup):

| Hook | Lib | Pattern to copy for |
|------|-----|---------------------|
| `InvestigationTimelineChart` (`investigation-charts.js`) | Chart.js | Real-time line/area charts |
| `QueueMetricsChart` (`queue-charts.js`) | Chart.js | Queue / pipeline metrics |
| `AcademyConfidenceChart` (`academy-confidence-chart.js`) | Chart.js | Gauge / percentage viz |
| `HawkeyeVisitorChart` (`hawkeye-charts.js`) | Chart.js | Multi-dataset bar/column |
| `PowerGraphCytoscape` (`power-graph-cytoscape.js`) | Cytoscape | Network graph (Mycelial, agents, evidence) |
| `LandingArchitecture3D` (`landing-architecture-3d.js`) | Three.js | NOT for dashboards (out of stack) |
| `LandingPlatformGraph` (`landing-platform-graph.js`) | D3 | LEGACY — do not replicate in dashboard work |

**Canonical load strategy**: keep `npm + esbuild` pattern. No CDN, no vendor copies. Dynamic-import heavy libs (Chart.js, D3) per existing pattern.

#### CSS & theme infrastructure

- **Main CSS**: `apps/prismatic_web/assets/css/app.css`
- **Tailwind config**: `apps/prismatic_web/assets/tailwind.config.js` — `darkMode: 'class'`, Flowbite plugin enabled
- **Dark mode**: hardcoded `class="dark"` on `<html>` (no toggle by design)
- **Fonts**: Inter (sans), JetBrains Mono (mono)
- **Existing CSS variables**: `--primary-{50..950}`, `--success-*`, `--warning-*`, `--error-*` (Tailwind-aligned indigo + emerald + amber + red)
- **Dashboard-specific theme**: ❌ **DOES NOT EXIST** — needs to be founded

#### Theme decision (Phase 1 work)

**New layer**: `apps/prismatic_web/assets/css/dashboard-theme.css` + extension in `tailwind.config.js`. Sample tokens:

```css
:root {
  /* Dashboard background spectrum */
  --dashboard-bg-deep: #0A0E1A;
  --dashboard-bg-panel: #111827;
  --dashboard-bg-elevated: #1F2937;

  /* Neon accent palette (matches mockups) */
  --dashboard-neon-cyan: #00D4FF;
  --dashboard-neon-purple: #A855F7;
  --dashboard-neon-green: #22C55E;
  --dashboard-neon-orange: #FB923C;
  --dashboard-neon-red: #EF4444;
  --dashboard-neon-yellow: #FBBF24;

  /* Status semantics — pinned to neon palette */
  --status-healthy: var(--dashboard-neon-green);
  --status-warning: var(--dashboard-neon-yellow);
  --status-critical: var(--dashboard-neon-red);
  --status-info: var(--dashboard-neon-cyan);

  /* Chart palette (Chart.js consumes via JS bridge) */
  --chart-series-1: var(--dashboard-neon-cyan);
  --chart-series-2: var(--dashboard-neon-purple);
  --chart-series-3: var(--dashboard-neon-green);
  --chart-series-4: var(--dashboard-neon-orange);
  --chart-grid: rgba(255, 255, 255, 0.06);
  --chart-text: rgba(255, 255, 255, 0.6);
}
```

**Elixir-side token mirror**: `PrismaticWeb.DashboardTheme` module exposes same tokens for SVG/HEEx components:

```elixir
defmodule PrismaticWeb.DashboardTheme do
  @moduledoc "Single source of truth for dashboard color/spacing/radius tokens."
  def color(:neon_cyan), do: "#00D4FF"
  def color(:neon_purple), do: "#A855F7"
  # ...
  def status_color(:healthy), do: color(:neon_green)
  def status_color(:warning), do: color(:neon_yellow)
  def status_color(:critical), do: color(:neon_red)
  def chart_palette, do: [color(:neon_cyan), color(:neon_purple), color(:neon_green), color(:neon_orange)]
end
```

#### Vendor cleanup recommendations

| Item | Action | Effort |
|------|--------|--------|
| `assets/vendor/daisyui.js` (+ `daisyui-theme.js`) — **253KB, unused** | Delete (Flowbite is primary) | 5 min |
| Three.js usage in `landing-architecture-3d.js` | Document, NOT in dashboard scope | 0 — out of scope |
| D3 dynamic-load + MetaMask workaround | Document in CLAUDE.md if not already (memory says it's documented) | 0 — already done |

---

### 1.4 Backend data sources (P0)

#### Readiness matrix

| Dashboard | Readiness | Backend app | PubSub | Telemetry | Persistence | Mix task | Blockers |
|-----------|-----------|-------------|--------|-----------|-------------|----------|----------|
| **agents** | 🟢 READY | `prismatic_agents` | `agent:registered/unregistered/status_changed`, `telemetry:*` | ✅ comprehensive (`[:prismatic_agents, :agent, :*]`) | ETS `:agent_registry`, GenServer | `mix aiad.agents` | minor: mycelial links not pre-aggregated |
| **orchestrate** | 🟡 PARTIAL | `prismatic` (Orchestration ctx) | `orchestration:*`, `session:*` | ✅ partial | Postgres (investigations) + ETS | `mix orchestrate.demo` | no metrics aggregator (P50/P95/P99) |
| **test** | 🟡 PARTIAL | ExUnit + quality gates | ❌ no test events broadcast | ⚠️ `[:ex_unit, :test, :finished]` only | file-based (`cover/`), no history table | `mix test`, `mix quality.gates` | no persistent test run history, no flaky detection |
| **autoheal** | 🟡 PARTIAL | `prismatic` SEADF | ❌ no `autoheal:*` topic | ⚠️ incomplete | ETS `:error_patterns`, no aggregator | `mix autoheal` | no metrics table, no MTTR tracking, no 30-day trend |
| **commands** | 🔴 NEEDS BACKEND | `prismatic` (only `InvestigateCommand`, `MetaEvolveCommand`) | ❌ implicit only | ❌ missing | Postgres audit log only | ❌ none | **no command registry table, no taxonomy, no execution counter** |

#### Top 3 cross-cutting backend blockers

1. **No unified metrics aggregator** — pre-computed P50/P95/P99 latency, success rates over windows. All dashboards needing trends are slow without this. Proposed: `Prismatic.MetricsAggregator` GenServer + `metrics_summaries` table.

2. **No persistent event log** for non-audit events — Commands/Autoheal/Test cannot show historical trends. Proposed: `Prismatic.EventLog` append-only table.

3. **Missing registries** — Commands (228 claimed but not indexed), Tests (no categorization), Autoheal scopes (no taxonomy). Proposed: 3 dedicated registry tables.

**Estimated backend work to unblock ALL P0**: 3-4 weeks. Per user direction (start small, P0 subset, pilot first), we **do NOT block on these** — we build dashboards on top of partial data, mark unbacked KPIs as `:not_available` or fixture-only with explicit demo marker.

#### Pilot decision

Backend audit suggested Orchestrate (richer demo value despite 🟡). User pre-selected Orchestrate. **Confirmed: Orchestrate is pilot.**

Required Phase 2 backend prep (before/during pilot LiveView build):
- Define `Prismatic.Orchestrate.Dashboard` context module with 4-6 query functions
- Decide on P50/P95/P99 strategy: in-memory rolling window in GenServer (fast, lossy) vs Postgres aggregate query (slow but correct) — recommend rolling window for pilot, migrate to aggregator later

---

## 2. Decisions required (architectural forks)

These are pre-flight decisions for Phase 1+. Phase 0 cannot ship Phase 1 work without them.

| # | Decision | Options | Recommendation | Why |
|---|----------|---------|----------------|-----|
| D1 | Route collision strategy | (a) Replace existing `/orchestrator/dashboard` etc. (b) Coexist + deprecate old (c) Mount new under `/dashboards/v2/*` | **(a) Replace per NWB doctrine** | NWB pilier #3 says no backwards-compat shims. Old routes redirect → 410 or just rewire to new modules. |
| D2 | DashboardTheme location | (a) `apps/prismatic_web/lib/prismatic_web/dashboard_theme.ex` (b) `apps/prismatic_ui/lib/prismatic_ui/themes/dashboard.ex` (shared) | **(b) prismatic_ui** | Theme is reusable across apps; matches existing `prismatic_ui` ownership of design tokens. |
| D3 | Component module organization | (a) Single `DashboardComponents` module (b) Per-domain (Pipelines, Charts, Layout) modules under `PrismaticWeb.DashboardComponents.*` | **(b) Per-domain submodules** | Easier to find, smaller modules, better doctests. |
| D4 | Existing `analytics_charts.ex` reuse strategy | (a) Use as-is, don't touch (b) Refactor to consume `DashboardTheme` tokens (c) Wrap into new dashboard-specific component | **(b) Refactor to consume tokens** | Already Chart.js; just inject theme tokens via assigns. Avoids duplicate chart wrappers (CDUP). |
| D5 | Sparkline lib | (a) Chart.js without axes/legend (b) Custom SVG | **(a) Chart.js** | Reuses existing hook lifecycle, consistent theme application |
| D6 | Network graph for /dashboards/agents | (a) Add Cytoscape network (b) Skip — table only for P0, network in P1 | **(b) Skip for P0** | Per chart-stack pin "no Cytoscape unless pilot needs topology". Agents dashboard has tabular data sufficient. |
| D7 | Backend partial-data display | (a) Show `--` for missing KPIs (b) Mark fixture-only with explicit demo badge (c) Block dashboard until backend ready | **(a) + (b) combo** | Real data where available, `--` + tooltip "metric not yet instrumented" for gaps. NEVER fake data without `data-demo="true"` attribute (per user's "no fake backend data" rule). |
| D8 | Stylebook/preview route | (a) `/dashboards/_preview` (b) `/dev-tools/dashboard-stylebook` (c) Storybook-style separate page | **(a) `/dashboards/_preview` in `:dev_tools` live_session** | Co-located with dashboard code; only visible in dev. |
| D9 | Playwright fixture strategy | (a) Per-dashboard fixture file (b) Shared fixture with all dashboard variants | **(a) per-dashboard** | Better isolation, smaller fixtures, matches existing E2E pattern |

**These need user sign-off before Phase 1 begins.**

---

## 3. Risk register

| ID | Risk | Severity | Likelihood | Mitigation |
|----|------|----------|------------|------------|
| R1 | Route collision causes layout switching mid-session (per memory `feedback_sidebar_live_session_boundary.md`) | HIGH | MED | Confirm all new routes in `:hub` live_session via integration test before merge |
| R2 | esbuild bundle exceeds 2MB (p5 ~800KB + Chart.js + Cytoscape) | MED | MED | Dynamic-import p5 + Cytoscape (like Chart.js currently); measure bundle size before/after pilot |
| R3 | Backend partial data leads to UI ambiguity (is `--` "loading" or "not available"?) | MED | HIGH | Distinct UI states: skeleton (loading), `--` + tooltip (no data), error icon (load failed) |
| R4 | Theme tokens leak inline (per user "no inline colors") | HIGH | MED | Pre-commit grep for `#[0-9a-f]{6}` in HEEx files; doctrine-style enforcement |
| R5 | Hook memory leak — instances not destroyed on LV patch | HIGH | LOW (existing hooks all clean up) | Mandatory checklist: every new hook has `destroyed` callback + test that asserts cleanup |
| R6 | Streams (`Phoenix.LiveView.stream`) not used → large list re-renders | MED | MED | Use `stream/3` for audit_events, recent_X tables (>20 rows) |
| R7 | Metrics aggregator becomes single-point bottleneck | MED | LOW | Use ETS-backed sliding window in pilot, defer Postgres aggregation |
| R8 | Old dashboard modules deleted before users migrated | MED | LOW | Phase 3 includes 1-week soft-deprecation banner before deletion |
| R9 | Chart.js auto-imported globally collides with hook variant | LOW | LOW | Use `chart.js/auto` consistently; hook tests verify |
| R10 | Playwright fixtures break when chart rendering uses Canvas (not DOM) | MED | HIGH | Use `data-testid` on container + DOM-based assertions, NOT canvas pixel match |

---

## 4. Phase 1 — Foundation backlog (M5M steps)

Pravidla M5M per uživatelské zadání:
- max 5 minutes per step
- max 1 concern
- max 1 small diff cluster
- testable
- reversible

Po každém kroku: summarize diff, commands run, tests pass/fail, update plan, next step.

### Step 1.1 — Theme infrastructure (P1-001)

**Concern**: Establish single source of truth for dashboard color/spacing/radius tokens.

**Files** (target diff size):
- NEW: `apps/prismatic_ui/lib/prismatic_ui/themes/dashboard_theme.ex` (~80 LOC) — token getter functions
- NEW: `apps/prismatic_web/assets/css/dashboard-theme.css` (~60 LOC) — CSS variables matching Elixir module
- EDIT: `apps/prismatic_web/assets/css/app.css` (~+1 LOC) — `@import "dashboard-theme.css"`
- EDIT: `apps/prismatic_web/assets/tailwind.config.js` (~+15 LOC) — extend `theme.extend.colors.dashboard.{neon-*}`

**Test**: `apps/prismatic_ui/test/prismatic_ui/themes/dashboard_theme_test.exs` — asserts all status/chart colors return non-nil hex strings, palette is non-empty list.

**Validation commands**:
```
mix format --check-formatted
mix compile --warnings-as-errors --force
mix test apps/prismatic_ui/test/prismatic_ui/themes/dashboard_theme_test.exs
just credo apps/prismatic_ui/lib/prismatic_ui/themes/dashboard_theme.ex
```

**Reversible**: pure addition, delete to roll back.

### Step 1.2 — Dashboard preview/stylebook route (P1-002)

**Concern**: Add `/dashboards/_preview` LiveView (gated to dev) showing every atomic + molecular component rendered with theme tokens. Pre-flight visual check before pilot.

**Files**:
- NEW: `apps/prismatic_web/lib/prismatic_web/live/dashboards/preview_live.ex` (~150 LOC) — single LiveView, all components rendered statically
- EDIT: `apps/prismatic_web/lib/prismatic_web/router.ex` (~+3 LOC) — route in `:dev_tools` live_session
- NEW: `apps/prismatic_web/test/prismatic_web/live/dashboards/preview_live_test.exs` (~30 LOC) — smoke test render

**Test**: `mix test apps/prismatic_web/test/prismatic_web/live/dashboards/preview_live_test.exs` — `get(conn, "/dashboards/_preview")` returns 200 (in dev env), renders without exception.

**Reversible**: delete route + files.

### Step 1.3 — Sparkline component (P1-003) — GAP

**Concern**: First new dashboard-specific component. Wraps Chart.js for inline mini chart.

**Files**:
- NEW: `apps/prismatic_web/lib/prismatic_web/components/dashboards/sparkline.ex` (~60 LOC) — function component, takes `:series` (list of numbers), `:variant` (positive/negative/neutral)
- NEW: `apps/prismatic_web/assets/js/hooks/dashboard-sparkline.js` (~80 LOC) — `DashboardSparkline` hook, Chart.js, mounted/updated/destroyed
- EDIT: `apps/prismatic_web/assets/js/app.js` (~+2 LOC) — register hook
- EDIT: `apps/prismatic_web/lib/prismatic_web/live/dashboards/preview_live.ex` (~+10 LOC) — add to preview
- NEW: `apps/prismatic_web/test/prismatic_web/components/dashboards/sparkline_test.exs` (~25 LOC) — component renders with data-testid

**Test**: render component with `[1, 3, 2, 5, 4]` series, assert canvas element present, assert `phx-hook="DashboardSparkline"` attribute, assert color from theme tokens.

### Step 1.4 — PipelineStep + PipelineFlow components (P1-004) — GAP

**Concern**: Numbered step (circle/hexagon + title + status) + flow (steps connected by arrows). Pure SVG + CSS, no JS hook.

**Files**:
- NEW: `apps/prismatic_web/lib/prismatic_web/components/dashboards/pipeline.ex` (~120 LOC) — `pipeline_step/1` + `pipeline_flow/1` function components
- EDIT: `apps/prismatic_web/lib/prismatic_web/live/dashboards/preview_live.ex` (~+15 LOC)
- NEW: `apps/prismatic_web/test/prismatic_web/components/dashboards/pipeline_test.exs` (~40 LOC)

**Test**: render flow with 5 steps, assert 5 step elements, 4 connectors, correct status colors.

### Step 1.5 — DashboardComponents umbrella module (P1-005)

**Concern**: Aliasing module so dashboards can `import PrismaticWeb.DashboardComponents`.

**Files**:
- NEW: `apps/prismatic_web/lib/prismatic_web/components/dashboards.ex` (~30 LOC) — re-exports / `defdelegate` from submodules

**Test**: smoke test that `import` brings expected functions into scope.

### Step 1.6 — Theme bridge: Chart.js + theme tokens (P1-006)

**Concern**: Make existing `analytics_charts.ex` consume theme tokens instead of hardcoded colors (D4 decision).

**Files**:
- EDIT: `apps/prismatic_web/lib/prismatic_web/components/analytics_charts.ex` (~+20 LOC) — replace hardcoded palette with `DashboardTheme.chart_palette/0`
- EDIT: existing chart hooks (`investigation-charts.js` etc.) — read CSS variables via `getComputedStyle(document.documentElement).getPropertyValue('--chart-series-1')` instead of inline colors
- Add test for theme application

**Test**: render line chart, assert palette resolves to theme token values.

**Caveat**: this touches existing code → must run full quality gate (`just quality`) on touched files.

### Step 1.7 — Quality + Playwright baseline (P1-007)

**Concern**: Lock in current state before pilot.

**Files**:
- NEW: `e2e-playwright/tests/dashboards/preview.spec.mjs` (~30 LOC) — smoke test for `/dashboards/_preview`

**Commands**:
```
mix format --check-formatted
mix compile --warnings-as-errors --force
mix credo --mute-exit-status apps/prismatic_web/lib/prismatic_web/components/dashboards
mix test apps/prismatic_web/test/prismatic_web/components/dashboards
cd e2e-playwright && npx playwright test tests/dashboards/preview.spec.mjs
```

**Exit criteria**: all green; stylebook accessible; theme tokens visible.

**End of Phase 1.**

---

## 5. Phase 2 — Pilot backlog (M5M steps)

**Pilot**: `/dashboards/orchestrate`. Must prove: layout, component system, PubSub, stream updates, chart hooks, LiveView session boundary, responsive behavior, Playwright smoke.

### Step 2.1 — Backend prep: Orchestrate.Dashboard context (P2-001)

**Concern**: Define query API for pilot. Wraps existing Orchestration + investigations data; computes rolling P50/P95/P99 in-memory.

**Files**:
- NEW: `apps/prismatic/lib/prismatic/orchestrate/dashboard.ex` (~150 LOC) — context module
  - `kpis/0` — counts, success rate, score, system load
  - `latency_distribution/0` — rolling window from telemetry
  - `pipeline_state/0` — current orchestrator DAG state
  - `active_missions/1` — list with progress/eta
  - `audit_trail/1` — recent events (limit N)
- NEW: `apps/prismatic/lib/prismatic/orchestrate/dashboard/metrics_collector.ex` (~80 LOC) — GenServer subscribing to telemetry, sliding window in ETS
- EDIT: `apps/prismatic/lib/prismatic/application.ex` (~+1 LOC) — add MetricsCollector to supervision tree
- NEW: `apps/prismatic/test/prismatic/orchestrate/dashboard_test.exs` (~80 LOC)
- NEW: `apps/prismatic/test/prismatic/orchestrate/dashboard/metrics_collector_test.exs` (~60 LOC) — async test, verifies window cycle

**Test**: dashboard.kpis returns map with expected keys; metrics_collector handles telemetry attach + sliding window correctness.

**Risk gate**: do not proceed to LiveView until all backend tests green.

### Step 2.2 — Route + LiveView scaffold (P2-002)

**Concern**: Empty LiveView with skeleton mount, no data binding yet.

**Files**:
- EDIT: `apps/prismatic_web/lib/prismatic_web/router.ex` (~+1 LOC) — route in `:hub` live_session
- NEW: `apps/prismatic_web/lib/prismatic_web/live/dashboards/orchestrate_live.ex` (~80 LOC initially) — mount pattern from §1.2
- NEW: `apps/prismatic_web/lib/prismatic_web/live/dashboards/orchestrate_live.html.heex` (~30 LOC initially) — skeleton layout
- NEW: `apps/prismatic_web/test/prismatic_web/live/dashboards/orchestrate_live_test.exs` (~40 LOC)

**Test**: get conn `/dashboards/orchestrate` → 200, live_session is `:hub`, skeleton visible in dead-render.

### Step 2.3 — KPI strip (P2-003)

**Concern**: Top 6 KPI cards with delta + sparkline.

**Files**:
- EDIT: `orchestrate_live.html.heex` (~+40 LOC) — KPI strip
- EDIT: `orchestrate_live.ex` (~+15 LOC) — wire `kpis` async
- EDIT: test file (~+20 LOC)

**Test**: 6 KPI cards render with non-nil values; sparklines have correct phx-hook.

### Step 2.4 — Execution DAG + Parallel Lanes (P2-004)

**Concern**: Center pipeline visualization (PipelineFlow) + parallel task lanes.

**Files**:
- EDIT: `orchestrate_live.html.heex` (~+50 LOC)
- EDIT: `orchestrate_live.ex` (~+20 LOC)

**Test**: pipeline_state assigned correctly; rendering passes accessibility check.

### Step 2.5 — Audit trail stream (P2-005)

**Concern**: Live-updating recent events table via PubSub + LiveView stream.

**Files**:
- EDIT: `orchestrate_live.ex` (~+25 LOC) — handle_info for PubSub events, stream_insert
- EDIT: `orchestrate_live.html.heex` (~+20 LOC) — stream-bound table
- EDIT: test (~+30 LOC) — simulate PubSub broadcast, assert stream update

### Step 2.6 — Latency distribution chart (P2-006)

**Concern**: Real Chart.js histogram from rolling window.

**Files**:
- EDIT: `orchestrate_live.html.heex` (~+10 LOC)
- EDIT: `orchestrate_live.ex` (~+5 LOC)

**Test**: chart canvas present, data from metrics_collector.

### Step 2.7 — Playwright E2E (P2-007) — MANDATORY per memory

**Concern**: End-to-end smoke + golden path.

**Files**:
- NEW: `e2e-playwright/tests/dashboards/orchestrate.spec.mjs` (~60 LOC)
  - test 1: page loads, KPI count = 6
  - test 2: PubSub event causes stream update
  - test 3: chart canvas elements present

**Per memory `feedback_playwright_coverage_mandatory.md`**: cannot ship route without E2E.

### Step 2.8 — Performance gate (P2-008)

**Concern**: Verify PERF pillar (page <250ms, mount <150ms, render <100ms).

**Commands**:
```
just perf-gate /dashboards/orchestrate
```

**Exit criteria all green**: Phase 2 complete. Pilot signed off. Move to Phase 3.

---

## 6. Phase 3 — Scale strategy

Až po Phase 2 zelené:

1. **Per-dashboard worktree pattern**:
   ```
   just wt-new claude dashboard-agents
   just wt-new claude dashboard-test
   just wt-new claude dashboard-autoheal
   just wt-new claude dashboard-commands       # plus backend work
   ```

2. **Shared foundation lives in main** — Phase 1+2 merges first; per-dashboard worktrees rebase on top.

3. **P0 sequence** (cleanest backend → hardest):
   1. agents (🟢 ready — fastest follow-up)
   2. test (🟡 partial — needs persistent history table)
   3. autoheal (🟡 partial — needs metrics table)
   4. commands (🔴 needs full registry buildout)

4. **P1 sequence** (after P0):
   - mycelial (Cytoscape network graph — uses existing `PowerGraphCytoscape` pattern)
   - git-trees / git-worktrees
   - stack / context (filesystem watcher on `.claude/session-context/`)
   - investigate / seadf / blackboard

5. **P2 sequence**: meta-reports, comparison reports, IR/PVM (only after backend confirmed)

6. **Hub page**: `/dashboards` index — grid of all dashboards with thumbnail + last-updated, filterable by status.

---

## 7. Appendix — Component reuse cheat sheet

For Phase 1+ implementer: before creating any new component, check this list.

### KPI / Metrics
- KPI card → `PrismaticWeb.Components.DashboardCards.metric_card/1`
- Stats grid (multi-metric card) → `PrismaticWeb.Components.DashboardCards.stats_grid/1`
- Trend delta badge → `PrismaticWeb.Components.DashboardCards.trend_indicator/1`
- Sparkline → **NEW** `PrismaticWeb.DashboardComponents.Sparkline.sparkline/1` (P1-003)

### Charts
- Line chart → `PrismaticWeb.Components.AnalyticsCharts.line_chart/1` (Chart.js)
- Bar chart → `PrismaticWeb.Components.AnalyticsCharts.bar_chart/1`
- Pie / donut → `PrismaticWeb.Components.AnalyticsCharts.pie_chart/1`
- Area → `PrismaticWeb.Components.AnalyticsCharts.area_chart/1`
- Gauge → `PrismaticWeb.Components.AnalyticsCharts.gauge_chart/1`
- Progress list → `PrismaticWeb.Components.AnalyticsCharts.progress_chart/1`
- Heatmap → `PrismaticWeb.Components.AnalyticsCharts.heatmap/1` (PARTIAL — D3-based, prefer to wait)

### Status / State
- Status pill → `PrismaticWeb.Components.SystemStatusComponent.status_indicator/1` OR `PrismaticUI.Components.Status.status_badge/1`
- Health indicator → `PrismaticUI.Components.Status.health_indicator/1`
- Activity dot → `PrismaticUI.Components.Status.activity_indicator/1`
- Heartbeat (live pulsing) → `PrismaticWeb.Components.HeartbeatIndicator.heartbeat_indicator/1`
- Confidence gauge (circular SVG) → `PrismaticUI.Components.Status.confidence_gauge/1`
- Progress bar → `PrismaticWeb.Components.ProgressBar.progress_bar/1`

### Layout
- Page header → `PrismaticWeb.Components.PageHeader.page_header/1`
- Section heading → `PrismaticWeb.Components.TypographyComponents.heading/1`
- Sidebar nav → `PrismaticWeb.Components.SidebarComponents.{sidebar_section,sidebar_link,sidebar_dropdown,sidebar_sublink}/1`
- Hub layout → `PrismaticWeb.Components.HubLayout`
- App shell → `PrismaticWeb.Components.Layouts.app_shell/1`

### Tables
- Page header + count badge → `PrismaticWeb.Components.UnifiedTable.unified_page_header/1`
- Toolbar (search/filter/view modes) → `PrismaticWeb.Components.UnifiedTable.unified_toolbar/1`
- Table view (3 modes) → `PrismaticWeb.Components.UnifiedTable.unified_table_view/1`
- Advanced data table (sorting/pagination/export) → `PrismaticUI.Components.Tables.advanced_table/1` OR `PrismaticWeb.Components.DataTables.enhanced_table/1`

### Icons / Visuals
- Icon (Heroicons) → `PrismaticWeb.CoreComponents.icon/1`

### Hooks (drop-in chart patterns)
- `InvestigationTimelineChart` — real-time line/area
- `QueueMetricsChart` — pipeline metrics
- `AcademyConfidenceChart` — gauge
- `PowerGraphCytoscape` — Cytoscape network (extract for `/dashboards/mycelial`)

### NEW components needed (Phase 1)
- `Sparkline` — P1-003
- `PipelineStep` + `PipelineFlow` — P1-004
- `NetworkGraph` wrapper (extracted from `PowerGraphCytoscape`) — P1 if mycelial earlier, else P0 prep
- `DoctrineWatermark`, `VerticalTimeline`, `CodeBlock`, `PillTag`, `GenerativeHero` — P1/P2 deferred

---

## Document status

| Section | State |
|---------|-------|
| §0 TL;DR | ✅ draft |
| §1 Audit findings | ✅ draft (4 sub-audits synthesized) |
| §2 Decisions | ⏳ pending user sign-off (D1-D9) |
| §3 Risk register | ✅ draft |
| §4 Phase 1 backlog | ✅ draft (7 M5M steps) |
| §5 Phase 2 backlog | ✅ draft (8 M5M steps) |
| §6 Phase 3 strategy | ✅ draft (sequencing only) |
| §7 Reuse cheat sheet | ✅ draft |

**Next**: User reviews + signs off D1-D9. After approval, Phase 1.1 begins (theme infrastructure).

**Audit sources** (Explore agents, 2026-05-11, Haiku):
1. Components audit (483 components, 67 files inventoried)
2. Routing & LV patterns audit (`router.ex` L579 `:hub`, 25+ dashboard routes catalogued)
3. Asset pipeline audit (esbuild, Chart.js/Cytoscape/p5 all npm-installed, 23 hooks)
4. Backend data sources audit (5 P0 dashboards × readiness × backend matrix)

End of Phase 0 read-only audit. No app code modified.
