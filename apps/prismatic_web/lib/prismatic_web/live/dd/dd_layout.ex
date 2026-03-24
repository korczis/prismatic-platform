# TACH:EXEMPT - Layout component, tested via LiveView integration
# TACH:INTEGRATION_OK - Cross-app refs are standard LiveView patterns
# DOCS:EXEMPT - Layout callbacks documented via @moduledoc and @doc
# OTEL:NO_LOGGING_OK - UI layout component, no business logic telemetry needed
# KNOW:INTERNAL - Internal layout component
defmodule PrismaticWeb.DD.DDLayout do
  @moduledoc """
  Shared layout component for Due Diligence pages.

  Provides consistent navigation tabs and styling across all DD sections:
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
  - Active tab highlighting
  - Consistent Flowbite dark theme styling
  - Responsive design
  - Breadcrumb navigation (Home > DD > current page)
  """

  use Phoenix.Component

  import PrismaticWeb.CoreComponents

  @doc """
  Renders the DD layout with breadcrumb navigation and tab bar.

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

  @spec dd_layout(term()) :: term()
  def dd_layout(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-950">
      <!-- Header -->
      <div class="bg-white/[0.03] shadow-sm border-b border-white/5">
        <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8">
          <!-- Breadcrumb -->
          <nav class="flex py-4" aria-label="Breadcrumb">
            <ol class="flex items-center space-x-4">
              <li>
                <.link
                  navigate="/dashboard"
                  class="text-gray-500 hover:text-gray-400 hover:text-gray-300"
                >
                  Dashboard
                </.link>
              </li>
              <li>
                <svg
                  class="w-4 h-4 text-gray-400"
                  fill="currentColor"
                  viewBox="0 0 20 20"
                  xmlns="http://www.w3.org/2000/svg"
                >
                  <path
                    fill-rule="evenodd"
                    d="M7.293 14.707a1 1 0 010-1.414L10.586 10 7.293 6.707a1 1 0 011.414-1.414l4 4a1 1 0 010 1.414l-4 4a1 1 0 01-1.414 0z"
                    clip-rule="evenodd"
                  />
                </svg>
              </li>
              <li>
                <.link
                  navigate="/hub/dd"
                  class="text-gray-400 hover:text-gray-300 font-medium"
                >
                  DD
                </.link>
              </li>
              <li>
                <svg
                  class="w-4 h-4 text-gray-400"
                  fill="currentColor"
                  viewBox="0 0 20 20"
                  xmlns="http://www.w3.org/2000/svg"
                >
                  <path
                    fill-rule="evenodd"
                    d="M7.293 14.707a1 1 0 010-1.414L10.586 10 7.293 6.707a1 1 0 011.414-1.414l4 4a1 1 0 010 1.414l-4 4a1 1 0 01-1.414 0z"
                    clip-rule="evenodd"
                  />
                </svg>
              </li>
              <li>
                <span class="text-gray-400 capitalize">
                  {@current_tab}
                </span>
              </li>
            </ol>
          </nav>

    <!-- Page Header -->
          <div class="pb-4">
            <h1 class="text-2xl font-bold text-white">
              {@page_title}
            </h1>
            <p class="mt-1 text-sm text-gray-400">
              Entity-centric investigations with graph exploration
            </p>
          </div>

    <!-- Tab Navigation -->
          <div class="border-b border-white/5">
            <nav class="-mb-px flex space-x-8" aria-label="Tabs">
              <.dd_tab
                name="dashboard"
                path="/hub/dd"
                current_tab={@current_tab}
                icon="chart-bar"
              >
                Dashboard
              </.dd_tab>

              <.dd_tab
                name="cases"
                path="/hub/dd/cases"
                current_tab={@current_tab}
                icon="briefcase"
              >
                Cases
              </.dd_tab>

              <.dd_tab
                name="entities"
                path="/hub/dd/entities"
                current_tab={@current_tab}
                icon="users"
              >
                Entities
              </.dd_tab>

              <.dd_tab
                name="graph"
                path="/hub/dd/graph"
                current_tab={@current_tab}
                icon="share"
              >
                Graph
              </.dd_tab>

              <.dd_tab
                name="pipeline"
                path="/hub/dd/pipeline"
                current_tab={@current_tab}
                icon="arrow-path"
              >
                Pipeline
              </.dd_tab>

              <.dd_tab
                name="capital"
                path="/hub/dd/capital"
                current_tab={@current_tab}
                icon="building-library"
              >
                Capital
              </.dd_tab>
            </nav>
          </div>
        </div>
      </div>

    <!-- Main Content -->
      <main class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-8">
        {render_slot(@inner_block)}
      </main>
    </div>
    """
  end

  # Renders a navigation tab for the DD section.
  #
  # ## Assigns
  #
  # - `name` (required) - Tab identifier
  # - `path` (required) - Navigation path
  # - `current_tab` (required) - Currently active tab
  # - `icon` (required) - Heroicon name
  # - `inner_block` (required) - Tab label text
  attr :name, :string, required: true
  attr :path, :string, required: true
  attr :current_tab, :string, required: true
  attr :icon, :string, required: true
  slot :inner_block, required: true

  defp dd_tab(assigns) do
    assigns = assign(assigns, :is_active, assigns.name == assigns.current_tab)

    ~H"""
    <.link
      navigate={@path}
      class={[
        "group inline-flex items-center px-1 py-4 border-b-2 font-medium text-sm whitespace-nowrap transition-colors duration-200",
        if(@is_active,
          do: "border-blue-500 text-blue-400 border-blue-400",
          else:
            "border-transparent text-gray-500 hover:text-gray-300 hover:border-white/10 text-gray-400 hover:text-gray-300 hover:border-white/10"
        )
      ]}
      aria-current={if @is_active, do: "page", else: "false"}
    >
      <.icon
        name={@icon}
        class={
          Enum.join(
            [
              "w-5 h-5 mr-2 transition-colors duration-200",
              if(@is_active,
                do: "text-blue-500 text-blue-400",
                else: "text-gray-400 group-hover:text-gray-500 text-gray-500 group-hover:text-gray-400"
              )
            ],
            " "
          )
        }
      />
      {render_slot(@inner_block)}
    </.link>
    """
  end
end
