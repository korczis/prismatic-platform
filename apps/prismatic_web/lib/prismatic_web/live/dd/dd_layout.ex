# TACH:EXEMPT - Layout component, tested via LiveView integration
# TACH:INTEGRATION_OK - Cross-app refs are standard LiveView patterns
# DOCS:EXEMPT - Layout callbacks documented via @moduledoc and @doc
# OTEL:NO_LOGGING_OK - UI layout component, no business logic telemetry needed
# KNOW:INTERNAL - Internal layout component
defmodule PrismaticWeb.DD.DDLayout do
  @moduledoc """
  Shared layout component for Due Diligence pages.

  Delegates to `PageChrome` with `header_style: :translucent` to provide a
  consistent translucent header band with breadcrumbs, title, and tab
  navigation across all DD sections:

  - Dashboard: Overview stats and recent activity
  - Cases: Investigation case management
  - Entities: Person, company, domain management
  - Graph: Interactive relationship explorer
  - Pipeline: Client/Loader pipeline monitoring
  - Capital: M&A and high-stakes due diligence

  ## Usage

      defmodule PrismaticWeb.DD.DashboardLive do
        use PrismaticWeb, :live_view
        import PrismaticWeb.DD.DDLayout

        @spec render(term()) :: term()
        def render(assigns) do
          ~H\"\"\"
          <.dd_layout current_tab="dashboard" page_title="DD Dashboard">
            <div class="space-y-6">
              <!-- Your content here -->
            </div>
          </.dd_layout>
          \"\"\"
        end
      end

  ## Features

  - SEO-friendly navigation with proper URLs
  - Active tab highlighting via `tab_nav_links`
  - Consistent Flowbite dark theme styling
  - Responsive design
  - Breadcrumb navigation (Home > DD > current page)
  """

  use Phoenix.Component

  import PrismaticWeb.Components.PageChrome, only: [page_chrome: 1]
  import PrismaticWeb.Components.Tabs, only: [tab_nav_links: 1]

  @dd_tabs [
    %{id: "dashboard", label: "Dashboard", path: "/hub/dd", icon: "hero-chart-bar"},
    %{id: "cases", label: "Cases", path: "/hub/dd/cases", icon: "hero-briefcase"},
    %{id: "entities", label: "Entities", path: "/hub/dd/entities", icon: "hero-users"},
    %{id: "graph", label: "Graph", path: "/hub/dd/graph", icon: "hero-share"},
    %{id: "decisions", label: "Decisions", path: "/hub/dd/decisions", icon: "hero-scale"},
    %{id: "dataroom", label: "Dataroom", path: "/hub/dd/dataroom", icon: "hero-archive-box"},
    %{id: "pipeline", label: "Pipeline", path: "/hub/dd/pipeline", icon: "hero-arrow-path"},
    %{id: "capital", label: "Capital", path: "/hub/dd/capital", icon: "hero-building-library"}
  ]

  @doc """
  Renders the DD layout with breadcrumb navigation and tab bar.

  Delegates to `page_chrome/1` with `:translucent` header style, providing
  a full-width translucent header band containing breadcrumbs, title, and
  link-based tab navigation.

  ## Assigns

  - `current_tab` (required) - The currently active tab identifier
  - `page_title` (optional) - Page title displayed in the header
  - `inner_block` (required) - Content to render inside the layout

  ## Examples

      <.dd_layout current_tab="cases" page_title="DD Cases">
        <p>Your content here</p>
      </.dd_layout>
  """
  attr :current_tab, :string, required: true
  attr :page_title, :string, default: "Due Diligence"
  slot :inner_block, required: true

  @spec dd_layout(map()) :: Phoenix.LiveView.Rendered.t()
  def dd_layout(assigns) do
    assigns =
      assigns
      |> assign(:breadcrumbs, [
        %{label: "Dashboard", href: "/hub/dashboard"},
        %{label: "Due Diligence", href: "/hub/dd"},
        %{label: String.capitalize(assigns.current_tab)}
      ])
      |> assign(:tabs, @dd_tabs)

    ~H"""
    <.page_chrome
      title={@page_title}
      subtitle="Entity-centric investigations with graph exploration"
      breadcrumbs={@breadcrumbs}
      header_style={:translucent}
    >
      <:tab_bar>
        <.tab_nav_links tabs={@tabs} active_tab={@current_tab} />
      </:tab_bar>
      {render_slot(@inner_block)}
    </.page_chrome>
    """
  end
end
