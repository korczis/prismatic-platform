# TACH:EXEMPT - Layout component, tested via LiveView integration
# DOCS:EXEMPT - @doc present but attr declarations push >5 lines from def
# OTEL:NO_LOGGING_OK - UI layout component, no business logic telemetry needed
# KNOW:INTERNAL - Internal UI composition component, not a domain concept
# FLLM:CUSTOM_CSS_OK - delegates to PageChrome / Tabs / UnifiedTable.sidebar_card
defmodule PrismaticWeb.Components.HubLayout do
  @moduledoc """
  Unified hub page layout — single source of truth for header, breadcrumbs,
  tab navigation, and right context sidebar across every `/hub/*` cluster.

  Replaces ad-hoc per-cluster layouts (`DDLayout`, hand-rolled headers in
  Analytics/Manipulation/Perimeter/OSINT) with one declarative wrapper that
  delegates to the existing `PageChrome` (translucent header band) and
  `tab_nav_links` (routable, SEO-friendly URLs) building blocks.

  ## Sections

  Tab bars are configured per cluster (`:dd`, `:osint`, `:perimeter`,
  `:analytics`, `:manipulation`, `:intelligence`, `:billing`). Each entry
  in `@sections` defines:

    * `title` -- displayed in the page header (h1)
    * `subtitle` -- below the title (gray-400)
    * `breadcrumb_label` -- middle breadcrumb between Dashboard > _ > current
    * `tabs` -- list of `%{id, label, path, icon}` consumed by `tab_nav_links`

  ## Usage

      defmodule PrismaticWeb.Perimeter.DashboardLive do
        use PrismaticWeb, :live_view
        import PrismaticWeb.Components.HubLayout

        def render(assigns) do
          ~H\"\"\"
          <.hub_layout section={:perimeter} current_tab="dashboard">
            <div class="space-y-6">
              <!-- page content -->
            </div>
          </.hub_layout>
          \"\"\"
        end
      end

  Override title/subtitle per page (e.g. for detail pages):

      <.hub_layout
        section={:dd}
        current_tab="cases"
        page_title="Case ABC-123"
        page_subtitle="Investigation case detail"
      >
        ...
      </.hub_layout>

  Add right context sidebar (canonical pattern uses
  `PrismaticWeb.Components.UnifiedTable.sidebar_card/1` per CDUP doctrine):

      <.hub_layout section={:osint} current_tab="tools">
        <:sidebar>
          <UnifiedTable.sidebar_card title="Quick Stats" icon="hero-sparkles">
            ...
          </UnifiedTable.sidebar_card>
        </:sidebar>
        Main content...
      </.hub_layout>
  """

  use Phoenix.Component

  import PrismaticWeb.Components.PageChrome, only: [page_chrome: 1]
  import PrismaticWeb.Components.Tabs, only: [tab_nav_links: 1]

  alias Phoenix.LiveView.Rendered

  @sections %{
    dd: %{
      title: "Due Diligence",
      subtitle: "Entity-centric investigations with graph exploration",
      breadcrumb_label: "Due Diligence",
      breadcrumb_href: "/hub/dd",
      tabs: [
        %{id: "dashboard", label: "Dashboard", path: "/hub/dd", icon: "hero-chart-bar"},
        %{id: "cases", label: "Cases", path: "/hub/dd/cases", icon: "hero-briefcase"},
        %{id: "entities", label: "Entities", path: "/hub/dd/entities", icon: "hero-users"},
        %{id: "graph", label: "Graph", path: "/hub/dd/graph", icon: "hero-share"},
        %{id: "perimeter", label: "Perimeter", path: "/hub/perimeter", icon: "hero-shield-check"},
        %{id: "pipeline", label: "Pipeline", path: "/hub/dd/pipeline", icon: "hero-arrow-path"},
        %{id: "dataroom", label: "Dataroom", path: "/hub/dd/dataroom", icon: "hero-archive-box"},
        %{id: "capital", label: "Capital", path: "/hub/dd/capital", icon: "hero-building-library"}
      ]
    },
    osint: %{
      title: "OSINT Intelligence",
      subtitle: "Self-registering intelligence tools and investigations",
      breadcrumb_label: "OSINT",
      breadcrumb_href: "/hub/osint",
      tabs: [
        %{
          id: "dashboard",
          label: "Dashboard",
          path: "/hub/osint",
          icon: "hero-chart-bar"
        },
        %{
          id: "investigations",
          label: "Investigations",
          path: "/hub/osint/investigations",
          icon: "hero-magnifying-glass"
        },
        %{
          id: "cases",
          label: "Cases",
          path: "/hub/osint/cases",
          icon: "hero-briefcase"
        },
        %{
          id: "tools",
          label: "Toolbox",
          path: "/hub/osint/tools",
          icon: "hero-wrench-screwdriver"
        },
        %{
          id: "graph",
          label: "Graph",
          path: "/hub/osint/graph",
          icon: "hero-share"
        },
        %{
          id: "reports",
          label: "Reports",
          path: "/hub/osint/reports",
          icon: "hero-document-text"
        },
        %{
          id: "health",
          label: "Source Health",
          path: "/hub/osint/health",
          icon: "hero-heart"
        },
        %{
          id: "settings",
          label: "Settings",
          path: "/hub/osint/settings",
          icon: "hero-cog-6-tooth"
        }
      ]
    },
    perimeter: %{
      title: "Perimeter Defense",
      subtitle: "External attack surface management and security ratings",
      breadcrumb_label: "Perimeter",
      breadcrumb_href: "/hub/perimeter",
      tabs: [
        %{
          id: "dashboard",
          label: "Dashboard",
          path: "/hub/perimeter",
          icon: "hero-chart-bar"
        },
        %{
          id: "assets",
          label: "Assets",
          path: "/hub/perimeter/assets",
          icon: "hero-server-stack"
        },
        %{
          id: "compliance",
          label: "Compliance",
          path: "/hub/perimeter/compliance",
          icon: "hero-document-check"
        },
        %{
          id: "easm",
          label: "EASM",
          path: "/hub/perimeter/easm",
          icon: "hero-shield-exclamation"
        }
      ]
    },
    analytics: %{
      title: "Analytics Dashboard",
      subtitle: "ML-powered platform intelligence and trend analysis",
      breadcrumb_label: "Analytics",
      breadcrumb_href: "/hub/analytics/dashboard",
      tabs: [
        %{
          id: "overview",
          label: "Overview",
          path: "/hub/analytics/dashboard",
          icon: "hero-chart-bar"
        },
        %{
          id: "sessions",
          label: "Sessions",
          path: "/hub/analytics/dashboard/sessions",
          icon: "hero-clock"
        },
        %{
          id: "agents",
          label: "Agents",
          path: "/hub/analytics/dashboard/agents",
          icon: "hero-users"
        },
        %{
          id: "quality",
          label: "Quality",
          path: "/hub/analytics/dashboard/quality",
          icon: "hero-shield-check"
        },
        %{
          id: "forecasts",
          label: "Forecasts",
          path: "/hub/analytics/dashboard/forecasts",
          icon: "hero-chart-bar-square"
        },
        %{
          id: "insights",
          label: "Insights",
          path: "/hub/analytics/dashboard/insights",
          icon: "hero-light-bulb"
        }
      ]
    },
    manipulation: %{
      title: "Manipulation Detection",
      subtitle: "Defensive manipulation detection, protection, and alerting",
      breadcrumb_label: "Manipulation Detection",
      breadcrumb_href: "/hub/manipulation/dashboard",
      tabs: [
        %{
          id: "overview",
          label: "Overview",
          path: "/hub/manipulation/dashboard",
          icon: "hero-chart-pie"
        },
        %{
          id: "alerts",
          label: "Alerts",
          path: "/hub/manipulation/dashboard/alerts",
          icon: "hero-bell-alert"
        },
        %{
          id: "techniques",
          label: "Techniques",
          path: "/hub/manipulation/dashboard/techniques",
          icon: "hero-book-open"
        },
        %{
          id: "analytics",
          label: "Analytics",
          path: "/hub/manipulation/dashboard/analytics",
          icon: "hero-chart-bar"
        },
        %{
          id: "settings",
          label: "Settings",
          path: "/hub/manipulation/dashboard/settings",
          icon: "hero-cog-6-tooth"
        }
      ]
    },
    intelligence: %{
      title: "Intelligence Dashboards",
      subtitle: "Quality prediction, debt monitor, integration health, self-healing",
      breadcrumb_label: "Intelligence",
      breadcrumb_href: "/hub/intelligence/fusion",
      tabs: [
        %{
          id: "fusion",
          label: "Fusion",
          path: "/hub/intelligence/fusion",
          icon: "hero-sparkles"
        },
        %{
          id: "quality",
          label: "Quality",
          path: "/hub/intelligence/quality",
          icon: "hero-shield-check"
        },
        %{
          id: "debt",
          label: "Tech Debt",
          path: "/hub/intelligence/debt",
          icon: "hero-scale"
        },
        %{
          id: "integration",
          label: "Integration",
          path: "/hub/intelligence/integration",
          icon: "hero-puzzle-piece"
        },
        %{
          id: "healing",
          label: "Self-Healing",
          path: "/hub/intelligence/healing",
          icon: "hero-heart"
        }
      ]
    },
    billing: %{
      title: "Billing & Subscriptions",
      subtitle: "Subscription, invoicing, and billing analytics",
      breadcrumb_label: "Billing",
      breadcrumb_href: "/hub/billing",
      tabs: [
        %{
          id: "overview",
          label: "Overview",
          path: "/hub/billing",
          icon: "hero-credit-card"
        },
        %{
          id: "analytics",
          label: "Analytics",
          path: "/hub/billing/analytics",
          icon: "hero-chart-bar"
        },
        %{
          id: "pricing",
          label: "Pricing",
          path: "/hub/pricing",
          icon: "hero-tag"
        }
      ]
    }
  }

  @sections_with_tabs Map.keys(@sections)

  @doc """
  Returns the static section configuration map.

  Exposed so other modules (tests, breadcrumb helpers, sidebar generators)
  can introspect tab definitions without re-importing the layout component.
  """
  @spec sections() :: map()
  def sections, do: @sections

  @doc """
  Returns the configuration for a single section, or `nil` if unknown.

  ## Examples

      iex> PrismaticWeb.Components.HubLayout.section(:dd).breadcrumb_label
      "Due Diligence"

      iex> PrismaticWeb.Components.HubLayout.section(:unknown)
      nil
  """
  @spec section(atom()) :: map() | nil
  def section(section_id) when is_atom(section_id), do: Map.get(@sections, section_id)

  @doc """
  Renders a unified hub layout with breadcrumbs, translucent header band,
  routable tab navigation, and optional right context sidebar.

  Delegates to `PrismaticWeb.Components.PageChrome.page_chrome/1` with
  `header_style: :translucent` and `PrismaticWeb.Components.Tabs.tab_nav_links/1`
  for SEO/bookmarking-friendly URL-based tab switching.

  ## Attributes

  - `section` (required) -- atom identifying the cluster
    (`:dd | :osint | :perimeter | :analytics | :manipulation | :intelligence | :billing`).
  - `current_tab` (required) -- the `id` of the currently active tab.
  - `page_title` -- override the default section title (e.g. for detail pages).
  - `page_subtitle` -- override the default subtitle.
  - `breadcrumb_extra` -- optional extra breadcrumb segment appended after the
    section breadcrumb (e.g. case slug, asset domain).

  ## Slots

  - `:inner_block` (required) -- main page content rendered below the header.
  - `:actions` -- buttons/links rendered in the header's right-hand area.
  - `:sidebar` -- right context sidebar content (rendered as `<aside>` on
    `lg+` breakpoints, hidden on mobile).

  ## Examples

      <.hub_layout section={:perimeter} current_tab="dashboard">
        <p>Perimeter dashboard content...</p>
      </.hub_layout>

      <.hub_layout
        section={:dd}
        current_tab="cases"
        page_title="Case #1234"
        page_subtitle="In review"
      >
        <:actions>
          <button class="btn">Export</button>
        </:actions>
        Case detail...
      </.hub_layout>
  """
  attr :section, :atom, required: true, values: @sections_with_tabs
  attr :current_tab, :string, required: true
  attr :page_title, :string, default: nil
  attr :page_subtitle, :string, default: nil
  attr :breadcrumb_extra, :string, default: nil

  slot :inner_block, required: true
  slot :actions
  slot :sidebar

  @spec hub_layout(map()) :: Rendered.t()
  def hub_layout(assigns) do
    config = Map.fetch!(@sections, assigns.section)

    assigns =
      assigns
      |> assign(:config, config)
      |> assign(:resolved_title, assigns.page_title || config.title)
      |> assign(:resolved_subtitle, assigns.page_subtitle || config.subtitle)
      |> assign(:breadcrumbs, build_breadcrumbs(config, assigns.current_tab, assigns.breadcrumb_extra))
      |> assign(:has_sidebar, assigns.sidebar != [])

    ~H"""
    <.page_chrome
      title={@resolved_title}
      subtitle={@resolved_subtitle}
      breadcrumbs={@breadcrumbs}
      header_style={:translucent}
    >
      <:actions :if={@actions != []}>
        {render_slot(@actions)}
      </:actions>
      <:tab_bar>
        <.tab_nav_links tabs={@config.tabs} active_tab={@current_tab} />
      </:tab_bar>
      <%= if @has_sidebar do %>
        <div class="grid grid-cols-1 lg:grid-cols-4 gap-6">
          <div class="lg:col-span-3 min-w-0">
            {render_slot(@inner_block)}
          </div>
          <div class="lg:col-span-1">
            {render_slot(@sidebar)}
          </div>
        </div>
      <% else %>
        {render_slot(@inner_block)}
      <% end %>
    </.page_chrome>
    """
  end

  @spec build_breadcrumbs(map(), String.t(), String.t() | nil) :: list(map())
  defp build_breadcrumbs(config, current_tab, extra) do
    base = [
      %{label: "Dashboard", href: "/hub/dashboard"},
      %{label: config.breadcrumb_label, href: config.breadcrumb_href}
    ]

    tab_label = lookup_tab_label(config.tabs, current_tab)
    tab_segment = if tab_label, do: [%{label: tab_label}], else: []
    extra_segment = if extra, do: [%{label: extra}], else: []

    Enum.concat([base, tab_segment, extra_segment])
  end

  @spec lookup_tab_label(list(map()), String.t()) :: String.t() | nil
  defp lookup_tab_label(tabs, current_tab) do
    Enum.find_value(tabs, fn tab ->
      if tab.id == current_tab, do: tab.label
    end)
  end
end
