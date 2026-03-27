# PageChrome Migration Guide

## Overview

`PageChrome` is the unified page chrome component that replaces ad-hoc breadcrumb,
header, tab, and sidebar composition across LiveView pages. It composes the existing
`breadcrumb/1` (from `PrismaticWeb.Components.Navigation`), `page_header/1` (from
`PrismaticWeb.Components.PageHeader`), and `tab_nav/1` / `tab_nav_links/1` (from
`PrismaticWeb.Components.Tabs`) into a single declarative wrapper.

**Current state of the platform:**

- **430 LiveView pages** in `prismatic_web`
- **46 pages** already use `<.auto_breadcrumb>` or `<.breadcrumb>`
- **16 pages** have hand-written inline `aria-label="Breadcrumb"` HTML
- **26 pages** define their own `defp tab_button/1`
- **2 domain layouts** (`dd_layout.ex`, `kernel_layout.ex`) duplicate breadcrumb + header + tab patterns
- **~340 pages** have no page chrome at all

## Before/After Examples

### Before: Ad-hoc composition

```heex
<div class="mb-4">
  <nav aria-label="Breadcrumb">
    <ol class="flex items-center space-x-2">
      <li><a href="/hub/dashboard">Home</a></li>
      <li>></li>
      <li><a href="/hub/osint">OSINT</a></li>
      <li>></li>
      <li>Sources</li>
    </ol>
  </nav>
</div>

<div class="bg-gray-900 rounded-lg p-6 mb-6">
  <h1 class="text-2xl font-bold text-white">OSINT Sources</h1>
  <p class="text-gray-400">128 self-registering adapters</p>
</div>

<div class="flex gap-2 mb-6">
  <button phx-click="switch_tab" phx-value-tab="all" class="...">All</button>
  <button phx-click="switch_tab" phx-value-tab="czech" class="...">Czech</button>
</div>

<div>
  Content here...
</div>
```

### After: PageChrome

```heex
<.page_chrome
  title="OSINT Sources"
  subtitle="128 self-registering adapters"
  breadcrumbs={[
    %{label: "OSINT", href: ~p"/hub/osint"},
    %{label: "Sources"}
  ]}
  tabs={[
    %{id: "all", label: "All"},
    %{id: "czech", label: "Czech"}
  ]}
  active_tab={@active_tab}
>
  Content here...
</.page_chrome>
```

### Before: Domain layout (dd_layout.ex pattern)

`dd_layout.ex` currently contains ~130 lines of hand-written breadcrumb SVG separators,
header markup, and tab navigation that duplicates the same patterns found in
`kernel_layout.ex`. Both layouts define their own private `dd_tab/1` / `kernel_tab/1`
helpers that are functionally identical to `tab_nav_links/1` in
`PrismaticWeb.Components.Tabs`.

### After: Domain layout delegates to PageChrome

```elixir
def dd_layout(assigns) do
  tabs = [
    %{id: "dashboard", label: "Dashboard", path: "/hub/dd", icon: "hero-chart-bar"},
    %{id: "cases",     label: "Cases",     path: "/hub/dd/cases", icon: "hero-briefcase"},
    %{id: "entities",  label: "Entities",  path: "/hub/dd/entities", icon: "hero-users"},
    %{id: "graph",     label: "Graph",     path: "/hub/dd/graph", icon: "hero-share"},
    %{id: "pipeline",  label: "Pipeline",  path: "/hub/dd/pipeline", icon: "hero-arrow-path"},
    %{id: "capital",   label: "Capital",   path: "/hub/dd/capital", icon: "hero-building-library"}
  ]

  assigns = assign(assigns, :tabs, tabs)

  ~H"""
  <.page_chrome
    title={@page_title}
    subtitle="Entity-centric investigations with graph exploration"
    breadcrumbs={[
      %{label: "DD", href: ~p"/hub/dd"},
      %{label: String.capitalize(@current_tab)}
    ]}
    tabs={@tabs}
    active_tab={@current_tab}
    tab_mode={:links}
  >
    {render_slot(@inner_block)}
  </.page_chrome>
  """
end
```

## Migration Priority

### Tier 1: Domain layouts (immediate -- highest ROI)

These already have shared layout wrappers. Refactoring them to delegate to
PageChrome eliminates ~260 lines of duplicated breadcrumb/header/tab HTML and
gives every page in the domain the new component for free.

| Layout | File | Pages affected |
|--------|------|---------------|
| `dd_layout.ex` | `live/dd/dd_layout.ex` | 7 DD pages (dashboard, cases, entities, graph, pipeline, capital, bulk) |
| `kernel_layout.ex` | `live/kernel_layout.ex` | 6 kernel pages (overview, blackboard, agents, llm, system) |

### Tier 2: Pages with auto_breadcrumb or breadcrumb (next -- 46 pages)

These already call `<.auto_breadcrumb>` and `<.page_header>` separately. Wrapping
them in `<.page_chrome>` is a direct substitution.

Key files:

- `adapter_live.ex` (8 instances of breadcrumb usage)
- `enterprise_*_live.ex` family (revenue, dependencies, financial, market, intelligence)
- `cognition_*_live.ex` family (dashboard, modalities, entity, traits)
- `kernel_*_live.ex` family (dashboard, diagnostics, settings, operations, ai_platform, adr)
- `dashboard_live.ex`, `analytics_live.ex`, `system_health_live.ex`
- `llm_hub_live.ex`, `mcp_dashboard_live.ex`, `mcp_monitoring_live.ex`

### Tier 3: Pages with inline breadcrumbs (16 pages)

These have hand-written `<nav aria-label="Breadcrumb">` HTML that should be replaced
with the `breadcrumbs` attribute on PageChrome.

- `dd/pipeline_live.ex`, `dd/bulk_live.ex`, `dd/dashboard_live.ex`
- `apps/app_live.ex`
- `archer_supreme/multi_agent_coordination_live.ex`, `archer_supreme/mission_orchestration_live.ex`
- `academy/cases_live.ex`, `academy/dashboard_live.ex`
- `investigation/report_detail_live.ex`, `investigation/case_detail_live.ex`, `investigation/run_progress_live.ex`
- `mcp/server_live.ex`
- `osint_analyze_live.ex`
- `labs/visitor_intelligence_detail_live.ex`
- `commits/commit_detail_live.ex`, `commits/commits_live.ex`

### Tier 4: Pages with custom tab_button (26 pages)

These define their own `defp tab_button/1`. Migrate them to PageChrome tabs,
which delegates to the shared `PrismaticWeb.Components.Tabs.tab_nav/1`.

- `auto_dashboard_live.ex`
- `kernel_diagnostics_enhanced_live.ex`
- `mcp/server_live.ex`
- `cognition_modalities_live.ex`, `cognition_entity_live.ex`, `cognition_dashboard_live.ex`, `cognition_traits_live.ex`
- `blackboard_frames_live.ex`, `blackboard_live.ex`, `blackboard_docs_live.ex`
- `autoevolve_dashboard_live.ex`, `autoheal_dashboard_live.ex`
- `releases_live.ex`, `mcp_dashboard_live.ex`
- `cer/cer_dashboard_live.ex`
- `admin/ops_live.ex`
- `lab/glossary_live.ex`
- `kernel_dashboard_enhanced_live.ex`
- `intelligence/debt_live.ex`
- `llm/dashboard_live.ex`
- `hawkeye/analytics_dashboard_live.ex`, `hawkeye/session_replay_live.ex`
- `social_intelligence_live.ex`
- `labs/sessions_live.ex`

### Tier 5: Pages without any chrome (~340 pages)

Add breadcrumbs to pages that should have them. Not every page needs chrome --
modals, embedded components, and utility LiveViews can be skipped.

## Step-by-Step Migration

### For a page with auto_breadcrumb + page_header

```diff
  def render(assigns) do
    ~H"""
-   <.auto_breadcrumb
-     current_page={:adapter}
-     current_path={@current_path}
-     page_title="Adapters"
-   />
-   <.page_header
-     title="Adapters"
-     subtitle="Manage storage adapters"
-   >
-     <:actions>
-       <.button phx-click="create">New Adapter</.button>
-     </:actions>
-   </.page_header>
-
-   <div class="mt-6">
-     Content here...
-   </div>
+   <.page_chrome
+     title="Adapters"
+     subtitle="Manage storage adapters"
+     breadcrumbs={[%{label: "Adapters"}]}
+   >
+     <:actions>
+       <.button phx-click="create">New Adapter</.button>
+     </:actions>
+     Content here...
+   </.page_chrome>
    """
  end
```

### For a page with inline breadcrumbs

1. Extract breadcrumb items into a list of maps
2. Remove the inline `<nav aria-label="Breadcrumb">` HTML block
3. Wrap content in `<.page_chrome>` with the breadcrumb list
4. Test: verify breadcrumb links still work

```diff
  def render(assigns) do
    ~H"""
-   <nav aria-label="Breadcrumb" class="mb-4">
-     <ol class="flex items-center space-x-2 text-sm text-gray-400">
-       <li><.link navigate="/hub/academy">Academy</.link></li>
-       <li><span class="text-gray-600">/</span></li>
-       <li class="text-white">Dashboard</li>
-     </ol>
-   </nav>
-   <h1 class="text-2xl font-bold text-white mb-6">Academy Dashboard</h1>
-   <div>Content...</div>
+   <.page_chrome
+     title="Academy Dashboard"
+     breadcrumbs={[
+       %{label: "Academy", href: ~p"/hub/academy"},
+       %{label: "Dashboard"}
+     ]}
+   >
+     Content...
+   </.page_chrome>
    """
  end
```

### For a page with custom tabs

1. Extract tab definitions into a list of maps
2. Remove the custom `defp tab_button/1` function
3. Add `tabs` and `active_tab` to `<.page_chrome>`
4. Keep the existing `handle_event("switch_tab", ...)` handler unchanged

```diff
  def render(assigns) do
    ~H"""
-   <.auto_breadcrumb current_page={:glossary} current_path={@current_path} page_title="Glossary" />
-   <.page_header title="Glossary" subtitle="Platform terminology" />
-   <div class="flex gap-2 mb-6">
-     <.tab_button id="terms" label="Terms" active={@active_tab} />
-     <.tab_button id="search" label="Search" active={@active_tab} />
-   </div>
-   <div>Tab content...</div>
+   <.page_chrome
+     title="Glossary"
+     subtitle="Platform terminology"
+     breadcrumbs={[%{label: "Glossary"}]}
+     tabs={[
+       %{id: "terms", label: "Terms"},
+       %{id: "search", label: "Search"}
+     ]}
+     active_tab={@active_tab}
+   >
+     Tab content...
+   </.page_chrome>
    """
  end

- defp tab_button(assigns) do
-   # ... 15-30 lines of custom tab rendering
- end
```

### For domain layout wrappers (dd_layout, kernel_layout)

1. Replace internal breadcrumb + header + tabs HTML with `<.page_chrome>`
2. Pass through the tab configuration as data
3. Keep the wrapper function -- it provides domain-specific defaults (subtitle, tab list)
4. Delete the private `dd_tab/1` or `kernel_tab/1` helper
5. Test: verify all pages in the domain still render correctly

## Data Structures

### Breadcrumb item

```elixir
%{label: "Page Name", href: "/path"}  # navigable crumb
%{label: "Current Page"}              # terminal crumb (last item, no href)
```

The last item in the list is rendered as plain text (current page). All preceding
items are rendered as links. This matches the existing behavior of the `breadcrumb/1`
component in `PrismaticWeb.Components.Navigation`.

### Tab item

```elixir
# Basic tab (button-based, emits "switch_tab" event)
%{id: "all", label: "All"}

# Tab with Heroicon
%{id: "settings", label: "Settings", icon: "hero-cog-6-tooth"}

# Tab with badge count
%{id: "alerts", label: "Alerts", count: 42}

# Link-based tab (navigates to URL, used in domain layouts)
%{id: "cases", label: "Cases", path: "/hub/dd/cases", icon: "hero-briefcase"}
```

Button tabs use `PrismaticWeb.Components.Tabs.tab_nav/1` (emits `phx-click="switch_tab"`).
Link tabs use `PrismaticWeb.Components.Tabs.tab_nav_links/1` (emits `navigate`).
PageChrome selects the variant based on the `tab_mode` attribute (`:buttons` default,
`:links` for domain layouts).

## Common Patterns

### Dashboard page (minimal chrome)

```heex
<.page_chrome title="Dashboard" breadcrumbs={[%{label: "Dashboard"}]}>
  <:actions>
    <.button phx-click="refresh">Refresh</.button>
  </:actions>
  Dashboard widgets...
</.page_chrome>
```

### List page with tabs

```heex
<.page_chrome
  title="OSINT Toolbox"
  subtitle="157 self-registering adapters"
  breadcrumbs={[
    %{label: "OSINT", href: ~p"/hub/osint"},
    %{label: "Toolbox"}
  ]}
  tabs={[
    %{id: "all", label: "All"},
    %{id: "czech", label: "Czech"},
    %{id: "global", label: "Global"},
    %{id: "sanctions", label: "Sanctions"}
  ]}
  active_tab={@active_tab}
>
  <:actions>
    <.button phx-click="refresh" variant={:outline}>Refresh</.button>
  </:actions>
  Tool grid...
</.page_chrome>
```

### Detail page with sidebar

```heex
<.page_chrome
  title={@entity.name}
  subtitle={"ID: #{@entity.id}"}
  breadcrumbs={[
    %{label: "Entities", href: ~p"/hub/entities"},
    %{label: @entity.name}
  ]}
>
  <:sidebar_content>
    <.sidebar_card title="Properties">
      ...
    </.sidebar_card>
  </:sidebar_content>
  Entity details...
</.page_chrome>
```

### Domain layout wrapper

```heex
<%!-- In a LiveView that uses the DD domain --%>
<.dd_layout current_tab="cases" page_title="DD Cases">
  Case list content...
</.dd_layout>
```

The domain layout internally calls `<.page_chrome>`. Individual pages do not need
to know about PageChrome -- they keep using `<.dd_layout>` or `<.kernel_layout>`.

## Testing Migrated Pages

After migrating a page, verify:

1. **Breadcrumb rendering**: The correct trail appears with clickable links.
   Use `render_component/2` or `live/2` in tests and assert on the breadcrumb text.

```elixir
{:ok, _view, html} = live(conn, ~p"/hub/osint/toolbox")
assert html =~ "OSINT"        # parent breadcrumb
assert html =~ "Toolbox"      # current breadcrumb
assert html =~ ~s(href="/hub/osint")  # parent link
```

2. **Header rendering**: Title and subtitle appear in the correct elements.

```elixir
assert html =~ "OSINT Toolbox"
assert html =~ "157 self-registering adapters"
```

3. **Tab switching**: Click a tab and verify the event fires and content updates.

```elixir
{:ok, view, _html} = live(conn, ~p"/hub/osint/toolbox")
view |> element("button[phx-value-tab='czech']") |> render_click()
assert render(view) =~ "Czech sources"
```

4. **Actions slot**: Verify action buttons render in the header area.

```elixir
assert html =~ "Refresh"
```

5. **Accessibility**: Verify `aria-label="Breadcrumb"`, `role="tablist"`,
   `aria-selected`, and `aria-current` attributes are present.

6. **Visual regression**: If you have Playwright E2E tests for the page, run them
   and compare screenshots. The layout should be visually identical.

## Rollback Strategy

PageChrome composes existing components (`breadcrumb/1`, `page_header/1`, `tab_nav/1`).
If a migration causes issues on a specific page:

1. Revert the page's `render/1` to use the individual components directly.
2. This always works because PageChrome does not replace the underlying components --
   it wraps them.
3. The individual components (`<.breadcrumb>`, `<.page_header>`, `<.tab_nav>`)
   remain available and unchanged.

There is no platform-wide rollback concern. Each page is migrated independently and
can be reverted independently.

## FAQ

### Can I still use `<.hero_section>` for landing pages?

Yes. PageChrome is for **app pages** inside the hub layout (authenticated, sidebar
visible). Landing pages, marketing pages, and the root `/` page use `<.hero_section>`
and are not candidates for PageChrome.

### What about pages that only need breadcrumbs and no header?

Pass `title` as `nil` or omit it. PageChrome will render only the breadcrumb
trail and skip the header block.

### Do I need to remove the `import PrismaticWeb.Components.PageHeader` line?

Only if the page no longer calls `<.page_header>` directly. If you migrated to
PageChrome, the import is unused and should be removed to keep the module clean.

### What if my page has a custom header layout (not just title + subtitle)?

Use the `:title_content` slot on PageChrome for rich header markup, the same way
`page_header/1` supports it today:

```heex
<.page_chrome breadcrumbs={[%{label: "LLM Hub"}]}>
  <:title_content>
    <.icon name="hero-cpu-chip" class="w-6 h-6 inline-block mr-2" /> LLM Hub
  </:title_content>
  Content...
</.page_chrome>
```

### What if my tabs need badge counts?

Include a `:count` key in the tab map. PageChrome renders it as a small badge
next to the label:

```elixir
%{id: "alerts", label: "Alerts", count: @alert_count}
```

### Does PageChrome handle the `show_sync` button from page_header?

Yes. Pass `show_sync={true}`, `syncing={@syncing}`, and `sync_progress={@sync_progress}`
as attributes. They are forwarded to the internal `page_header/1` call.

### How do I handle pages in both Tier 2 and Tier 4 (breadcrumbs AND custom tabs)?

Migrate both at once. Replace the breadcrumb call, the header call, and the custom
tab_button with a single `<.page_chrome>` that has `breadcrumbs`, `title`, and `tabs`.

### What order should I migrate in?

1. Start with Tier 1 (domain layouts) -- biggest bang for buck, fewest files to change.
2. Then Tier 4 (custom tab pages) -- these have the most duplication to eliminate.
3. Then Tier 3 (inline breadcrumbs) -- straightforward find-and-replace.
4. Then Tier 2 (auto_breadcrumb pages) -- already well-structured, easy swap.
5. Tier 5 is ongoing and can be done opportunistically when touching a page.
