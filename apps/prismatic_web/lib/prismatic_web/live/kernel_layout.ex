# TACH:EXEMPT - Layout component, tested via LiveView integration
# TACH:INTEGRATION_OK - Cross-app refs are standard LiveView patterns
# DOCS:EXEMPT - Layout callbacks documented via @moduledoc and @doc
# OTEL:NO_LOGGING_OK - UI layout component, no business logic telemetry needed
# KNOW:INTERNAL - Internal layout component
defmodule PrismaticWeb.KernelLayout do
  @moduledoc """
  Shared layout component for Kernel management pages.

  Delegates to `PageChrome` with `header_style: :translucent` to provide a
  consistent translucent header band with breadcrumbs, title, and tab
  navigation across all kernel sections:

  - Overview: System health and telemetry
  - Blackboard: Knowledge management and message bus
  - Agents: Agent registry and health monitoring
  - LLM: Language model backends health
  - System: Low-level system metrics

  ## Usage

      defmodule PrismaticWeb.KernelOverviewLive do
        use PrismaticWeb, :live_view
        import PrismaticWeb.KernelLayout

        @spec render(term()) :: term()
        def render(assigns) do
          ~H\"\"\"
          <.kernel_layout current_tab="overview" page_title="Kernel Overview">
            <div class="space-y-6">
              <!-- Your content here -->
            </div>
          </.kernel_layout>
          \"\"\"
        end
      end

  ## Features

  - SEO-friendly navigation with proper URLs
  - Active tab highlighting via `tab_nav_links`
  - Consistent Flowbite styling
  - Responsive design
  - Breadcrumb navigation
  """

  use Phoenix.Component

  import PrismaticWeb.Components.PageChrome, only: [page_chrome: 1]
  import PrismaticWeb.Components.Tabs, only: [tab_nav_links: 1]

  @kernel_tabs [
    %{id: "overview", label: "Overview", path: "/kernel/overview", icon: "hero-chart-bar"},
    %{
      id: "blackboard",
      label: "Blackboard",
      path: "/kernel/blackboard",
      icon: "hero-clipboard-document-list"
    },
    %{id: "agents", label: "Agents", path: "/kernel/agents", icon: "hero-users"},
    %{id: "llm", label: "LLM", path: "/kernel/llm", icon: "hero-cpu-chip"},
    %{id: "system", label: "System", path: "/kernel/system", icon: "hero-server"}
  ]

  @doc """
  Renders the kernel layout with navigation tabs.

  Delegates to `page_chrome/1` with `:translucent` header style, providing
  a full-width translucent header band containing breadcrumbs, title, and
  link-based tab navigation.

  ## Assigns

  - `current_tab` (required) - The currently active tab
  - `page_title` (optional) - Page title for the header
  - `inner_block` (required) - Content to render inside the layout

  ## Examples

      <.kernel_layout current_tab="overview" page_title="System Overview">
        <p>Your content here</p>
      </.kernel_layout>
  """
  attr :current_tab, :string, required: true
  attr :page_title, :string, default: "Kernel Management"
  slot :inner_block, required: true

  @spec kernel_layout(map()) :: Phoenix.LiveView.Rendered.t()
  def kernel_layout(assigns) do
    assigns =
      assigns
      |> assign(:breadcrumbs, [
        %{label: "Dashboard", href: "/dashboard"},
        %{label: "Kernel", href: "/kernel/overview"},
        %{label: String.capitalize(assigns.current_tab), href: "#"}
      ])
      |> assign(:tabs, @kernel_tabs)

    ~H"""
    <.page_chrome
      title={@page_title}
      subtitle="Real-time kernel monitoring and management"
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
