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

  import PrismaticWeb.Components.HubLayout, only: [hub_layout: 1]

  @doc """
  Renders the DD layout with breadcrumb navigation and tab bar.

  Thin wrapper around `PrismaticWeb.Components.HubLayout.hub_layout/1` with
  `section: :dd`. Kept as a stable import path for existing DD LiveViews
  while the unified hub layout is the single source of truth for tab config.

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
  attr :page_title, :string, default: nil
  slot :inner_block, required: true

  @spec dd_layout(map()) :: Phoenix.LiveView.Rendered.t()
  def dd_layout(assigns) do
    ~H"""
    <.hub_layout
      section={:dd}
      current_tab={@current_tab}
      page_title={@page_title}
    >
      {render_slot(@inner_block)}
    </.hub_layout>
    """
  end
end
