defmodule PrismaticUI do
  @moduledoc """
  PrismaticUI - A comprehensive Phoenix LiveView component library built on TailwindCSS + Flowbite.

  Extracted from the Prismatic Platform for community use, this library provides
  production-ready components for data-rich applications, investigation platforms,
  and business intelligence dashboards.

  ## Component Categories

  ### Data Visualization
  - `PrismaticUI.Charts` - Interactive Chart.js components with real-time updates
  - `PrismaticUI.Tables` - Advanced data tables with sorting, filtering, pagination
  - `PrismaticUI.Timelines` - Investigation and event timeline components
  - `PrismaticUI.Gauges` - Risk scoring and progress visualization

  ### Forms & Input
  - `PrismaticUI.Forms` - Enhanced form components with validation
  - `PrismaticUI.Search` - Search interfaces with filters and facets
  - `PrismaticUI.Filters` - Multi-select, date range, and category filters

  ### Navigation
  - `PrismaticUI.Navigation` - Breadcrumbs, tabs, sidebar navigation
  - `PrismaticUI.Breadcrumbs` - Hierarchical navigation components
  - `PrismaticUI.Sidebar` - Collapsible sidebars with channels and agents

  ### Feedback & Status
  - `PrismaticUI.Feedback` - Toast notifications, loading states, progress bars
  - `PrismaticUI.Status` - Health indicators, badges, agent status components
  - `PrismaticUI.Loading` - Skeleton loaders and loading overlays

  ### Overlays & Modals
  - `PrismaticUI.Modals` - Modal dialogs, confirmation dialogs, drawers
  - `PrismaticUI.Drawers` - Slide-in panels for detailed views

  ### Intelligence & Investigation
  - `PrismaticUI.Investigation` - Specialized components for OSINT and investigation workflows
  - `PrismaticUI.Agents` - Agent avatars, status indicators, and collaboration UI
  - `PrismaticUI.Evidence` - Evidence cards, source verification, confidence scoring

  ## Quick Start

      # Add to your Phoenix project
      def deps do
        [
          {:prismatic_ui, "~> 0.1.0"}
        ]
      end

      # Import components in your LiveView
      defmodule MyAppWeb.MyLive do
        use MyAppWeb, :live_view
        import PrismaticUI.Components

        def render(assigns) do
          ~H\"\"\"
          <.advanced_table
            id="data-table"
            rows={@data}
            page={@page}
            per_page={20}
            total_count={@total_count}
            searchable
            exportable
          >
            <:col :let={row} label="Name" field="name" sortable>
              <%= row.name %>
            </:col>
            <:col :let={row} label="Status" field="status" sortable>
              <.status_badge status={row.status} />
            </:col>
          </.advanced_table>
          \"\"\"
        end
      end

  ## Configuration

      # config/config.exs
      config :prismatic_ui,
        # Chart.js CDN or local path
        chart_js_url: "https://cdn.jsdelivr.net/npm/chart.js",
        # Flowbite CDN or local path
        flowbite_url: "https://cdnjs.cloudflare.com/ajax/libs/flowbite/2.2.1/flowbite.min.js",
        # Default theme
        theme: :dark

  ## JavaScript Setup

  Add the required JavaScript hooks to your `app.js`:

      import {ChartHook, ToastHook, ModalHook} from "prismatic-ui"

      let liveSocket = new LiveSocket("/live", Socket, {
        hooks: {
          Chart: ChartHook,
          Toast: ToastHook,
          Modal: ModalHook
        },
        params: {_csrf_token: csrfToken}
      })

  ## TailwindCSS Configuration

  Add PrismaticUI to your `tailwind.config.js`:

      module.exports = {
        content: [
          "./js/**/*.js",
          "../lib/*_web.ex",
          "../lib/*_web/**/*.*ex",
          "../deps/prismatic_ui/lib/**/*.ex", // Add this line
          "./node_modules/flowbite/**/*.js"
        ],
        darkMode: 'class',
        theme: {
          extend: PrismaticUI.Tailwind.theme_extensions()
        },
        plugins: [
          require('flowbite/plugin')
        ]
      }

  ## Features

  - **Real-time Updates**: All components support Phoenix LiveView real-time streaming
  - **Dark Mode**: Built-in dark mode support with Flowbite best practices
  - **Accessibility**: WCAG 2.1 AA compliant with proper ARIA attributes
  - **Mobile Responsive**: Mobile-first design with responsive breakpoints
  - **TypeScript Support**: Full TypeScript definitions for JavaScript hooks
  - **Chart.js Integration**: Advanced charting with interactive features
  - **Performance Optimized**: Lazy loading, efficient re-rendering, minimal JS footprint

  ## Examples

  See the `examples/` directory for complete Phoenix applications demonstrating
  various component usage patterns and integration techniques.

  ## License

  MIT License - See LICENSE file for details.

  ## Contributing

  Contributions welcome! Please see CONTRIBUTING.md for guidelines.
  """

  @doc """
  Returns the current version of PrismaticUI.
  """
  @spec version() :: String.t()
  def version, do: "0.1.0"

  @doc """
  Returns the default configuration for PrismaticUI.
  """
  @spec default_config() :: map()
  def default_config do
    %{
      chart_js_url: "https://cdn.jsdelivr.net/npm/chart.js",
      flowbite_url: "https://cdnjs.cloudflare.com/ajax/libs/flowbite/2.2.1/flowbite.min.js",
      theme: :dark,
      enable_tooltips: true,
      enable_animations: true,
      mobile_breakpoint: 768
    }
  end

  @doc """
  Returns required JavaScript dependencies for PrismaticUI components.
  """
  @spec javascript_dependencies() :: [String.t()]
  def javascript_dependencies do
    [
      "chart.js",
      "flowbite"
    ]
  end

  @doc """
  Returns CSS classes that should be added to the application layout.
  """
  @spec layout_classes() :: String.t()
  def layout_classes do
    "antialiased bg-gray-950 text-white"
  end

  @doc """
  Returns a list of all available component modules.
  """
  @spec component_modules() :: [module()]
  def component_modules do
    [
      PrismaticUI.Components.Charts,
      PrismaticUI.Components.Tables,
      PrismaticUI.Components.Timelines,
      PrismaticUI.Components.Gauges,
      PrismaticUI.Components.Forms,
      PrismaticUI.Components.Search,
      PrismaticUI.Components.Filters,
      PrismaticUI.Components.Navigation,
      PrismaticUI.Components.Breadcrumbs,
      PrismaticUI.Components.Sidebar,
      PrismaticUI.Components.Feedback,
      PrismaticUI.Components.Status,
      PrismaticUI.Components.Loading,
      PrismaticUI.Components.Modals,
      PrismaticUI.Components.Drawers,
      PrismaticUI.Components.Investigation,
      PrismaticUI.Components.Agents,
      PrismaticUI.Components.Evidence
    ]
  end
end