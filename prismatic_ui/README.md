# PrismaticUI

A comprehensive Phoenix LiveView component library built on TailwindCSS and Flowbite, extracted from the Prismatic Platform for community use.

[![Hex.pm](https://img.shields.io/hexpm/v/prismatic_ui.svg)](https://hex.pm/packages/prismatic_ui)
[![Documentation](https://img.shields.io/badge/hex-docs-blue.svg)](https://hexdocs.pm/prismatic_ui)
[![CI](https://github.com/korczis/prismatic-ui/workflows/CI/badge.svg)](https://github.com/korczis/prismatic-ui/actions)
[![Coverage](https://coveralls.io/repos/github/korczis/prismatic-ui/badge.svg?branch=main)](https://coveralls.io/github/korczis/prismatic-ui?branch=main)

PrismaticUI provides production-ready components for data-rich applications, investigation platforms, and business intelligence dashboards. All components are built with accessibility, performance, and dark mode support in mind.

## Features

- **Advanced Data Tables** - Sortable columns, filtering, pagination, row selection, export functionality
- **Interactive Charts** - Chart.js integration with real-time data streaming via Phoenix LiveView
- **Investigation Components** - Timeline components, evidence cards, agent collaboration interfaces
- **Status & Monitoring** - Health indicators, progress bars, confidence gauges, activity monitors
- **Navigation** - Sidebar navigation, breadcrumbs, tab components
- **Forms & Input** - Enhanced form components with validation and search interfaces
- **Modals & Overlays** - Modal dialogs, confirmation modals, slide-in drawers
- **Loading States** - Skeleton loaders, shimmer effects, loading spinners

## Quick Start

### Installation

Add PrismaticUI to your Phoenix project:

```elixir
def deps do
  [
    {:prismatic_ui, "~> 0.1.0"}
  ]
end
```

### TailwindCSS Configuration

Add PrismaticUI to your `tailwind.config.js`:

```javascript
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
    extend: {
      // PrismaticUI theme extensions will be added here
    }
  },
  plugins: [
    require('flowbite/plugin')
  ]
}
```

### JavaScript Setup

Install required JavaScript dependencies:

```bash
npm install chart.js flowbite
```

Add JavaScript hooks to your `app.js`:

```javascript
import {ChartHook, ModalHook, ToastHook} from "prismatic-ui"

let liveSocket = new LiveSocket("/live", Socket, {
  hooks: {
    Chart: ChartHook,
    Modal: ModalHook,
    Toast: ToastHook
  },
  params: {_csrf_token: csrfToken}
})
```

### Basic Usage

Import components in your LiveView:

```elixir
defmodule MyAppWeb.DashboardLive do
  use MyAppWeb, :live_view
  import PrismaticUI.Components

  def render(assigns) do
    ~H"""
    <!-- Advanced Data Table -->
    <.advanced_table
      id="users-table"
      rows={@users}
      page={@page}
      per_page={20}
      total_count={@total_count}
      searchable
      exportable
      selectable
    >
      <:col :let={user} label="Name" field="name" sortable>
        <%= user.name %>
      </:col>
      <:col :let={user} label="Status" field="status" sortable>
        <.status_badge status={user.status} />
      </:col>
      <:action :let={user}>
        <.button phx-click="edit" phx-value-id={user.id}>Edit</.button>
      </:action>
    </.advanced_table>

    <!-- Real-time Chart -->
    <.chart_container
      id="metrics-chart"
      type="line"
      title="System Metrics"
      data={@chart_data}
      labels={@chart_labels}
      realtime
    />

    <!-- Status Indicators -->
    <.health_indicator status={:healthy} show_text />
    <.progress_bar value={85} label="Processing..." />
    <.confidence_gauge score={0.89} size={:lg} />
    """
  end
end
```

## Component Categories

### Data Visualization

- **Charts** - Line, bar, pie charts with Chart.js integration
- **Tables** - Advanced data tables with sorting, filtering, pagination
- **Timelines** - Investigation timelines, event sequences
- **Gauges** - Progress, confidence, and risk scoring visualizations

### Navigation & Layout

- **Sidebar** - Collapsible sidebar with channels and agent status
- **Breadcrumbs** - Hierarchical navigation
- **Tabs** - Tab navigation components

### Status & Feedback

- **Status Badges** - Colored status indicators
- **Health Indicators** - System health with dot indicators
- **Progress Bars** - Animated progress tracking
- **Activity Indicators** - Pulse animations for active states

### Forms & Input

- **Enhanced Inputs** - Form inputs with validation
- **Search Components** - Search interfaces with filters
- **Filter Components** - Multi-select and date range filters

### Modals & Overlays

- **Modals** - Modal dialogs with backdrop
- **Confirmation Modals** - Confirmation dialogs
- **Drawers** - Slide-in panels for detailed views

### Investigation & Intelligence

- **Investigation Cards** - Case and evidence cards
- **Agent Components** - Agent avatars and collaboration UI
- **Evidence Components** - Source verification and confidence scoring

### Loading States

- **Skeleton Loaders** - Content placeholders while loading
- **Loading Spinners** - Animated loading indicators
- **Shimmer Effects** - Subtle loading animations

## Advanced Usage

### Real-time Chart Updates

```elixir
def handle_info({:metrics_update, metrics}, socket) do
  # Push update to client-side Chart.js
  {:noreply, push_event(socket, "update_chart", %{
    data: metrics.values,
    labels: metrics.timestamps
  })}
end
```

### Table Event Handling

```elixir
def handle_event("search", %{"query" => query}, socket) do
  filtered_data = MyApp.filter_users(query)
  {:noreply, assign(socket, :users, filtered_data)}
end

def handle_event("sort_table", %{"field" => field}, socket) do
  {sort_by, sort_order} = determine_sort(socket.assigns, field)
  sorted_data = MyApp.sort_users(socket.assigns.users, sort_by, sort_order)

  {:noreply, assign(socket,
    users: sorted_data,
    sort_by: sort_by,
    sort_order: sort_order
  )}
end
```

### Custom Status Indicators

```elixir
# Custom status mapping
def render(assigns) do
  ~H"""
  <.status_badge status={custom_status(@user.state)} />
  """
end

defp custom_status(:processing), do: :running
defp custom_status(:verified), do: :complete
defp custom_status(:failed), do: :error
```

## Theming

PrismaticUI supports extensive theming through TailwindCSS variables:

```javascript
// tailwind.config.js
module.exports = {
  theme: {
    extend: {
      colors: {
        primary: {
          50: '#eef2ff',
          // ... your brand colors
          900: '#312e81',
        }
      }
    }
  }
}
```

All components automatically support dark mode when configured:

```javascript
module.exports = {
  darkMode: 'class', // or 'media'
  // ...
}
```

## Accessibility

All PrismaticUI components follow WCAG 2.1 AA accessibility guidelines:

- ✅ Proper ARIA attributes
- ✅ Keyboard navigation support
- ✅ Screen reader friendly
- ✅ Focus management
- ✅ Color contrast compliance
- ✅ Semantic HTML structure

## Performance

PrismaticUI components are optimized for performance:

- **Lazy Loading** - Components load only when needed
- **Efficient Re-rendering** - Optimized for Phoenix LiveView streams
- **Minimal JavaScript** - Only essential JavaScript for interactivity
- **Tree Shaking** - Import only the components you use

## Examples

See the `/examples` directory for complete Phoenix applications demonstrating:

- **Dashboard App** - Business intelligence dashboard with charts and tables
- **Investigation Platform** - OSINT-style investigation interface
- **Admin Panel** - User management with advanced tables
- **Monitoring Dashboard** - System health and metrics visualization

## Contributing

Contributions are welcome! Please see [CONTRIBUTING.md](CONTRIBUTING.md) for guidelines.

## Development Setup

```bash
git clone https://github.com/korczis/prismatic-ui.git
cd prismatic-ui
mix deps.get
mix test

# Run examples
cd examples/dashboard
mix phx.server
```

## License

MIT License. See [LICENSE](LICENSE) for details.

## Changelog

See [CHANGELOG.md](CHANGELOG.md) for version history.

---

Built with ❤️ by the [Prismatic Platform](https://prismatic-platform.com) team.