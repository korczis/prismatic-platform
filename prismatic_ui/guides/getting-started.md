# Getting Started with PrismaticUI

PrismaticUI is a comprehensive Phoenix LiveView component library built on TailwindCSS and Flowbite. This guide will walk you through installation, configuration, and your first components.

## Prerequisites

Before getting started, ensure you have:

- **Phoenix 1.7+** with LiveView 0.20+
- **Node.js 18+** for JavaScript dependencies
- **TailwindCSS** configured in your Phoenix project
- **Elixir 1.16+** and **Erlang/OTP 26+**

## Installation

### 1. Add PrismaticUI to your dependencies

Add PrismaticUI to your `mix.exs`:

```elixir
def deps do
  [
    {:prismatic_ui, "~> 0.1.0"}
  ]
end
```

Then install the dependency:

```bash
mix deps.get
```

### 2. Install JavaScript dependencies

Install the required JavaScript packages:

```bash
cd assets
npm install chart.js flowbite
```

### 3. Configure TailwindCSS

Update your `tailwind.config.js` to include PrismaticUI components:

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
      colors: {
        primary: {
          50: '#eef2ff',
          100: '#e0e7ff',
          200: '#c7d2fe',
          300: '#a5b4fc',
          400: '#818cf8',
          500: '#6366f1',
          600: '#4f46e5',
          700: '#4338ca',
          800: '#3730a3',
          900: '#312e81',
        }
      }
    }
  },
  plugins: [
    require('flowbite/plugin')
  ]
}
```

### 4. Configure JavaScript hooks

Update your `assets/js/app.js` to include PrismaticUI hooks:

```javascript
import "phoenix_html"
import {Socket} from "phoenix"
import {LiveSocket} from "phoenix_live_view"
import topbar from "../vendor/topbar"

// Import PrismaticUI hooks
import {ChartHook, ModalHook, ToastHook, TableHook} from "prismatic-ui"

let csrfToken = document.querySelector("meta[name='csrf-token']").getAttribute("content")

let liveSocket = new LiveSocket("/live", Socket, {
  longPollFallbackMs: 2500,
  params: {_csrf_token: csrfToken},
  hooks: {
    Chart: ChartHook,
    Modal: ModalHook,
    Toast: ToastHook,
    Table: TableHook
  }
})

// Show progress bar on live navigation and form submits
topbar.config({barColors: {0: "#29d"}, shadowColor: "rgba(0, 0, 0, .3)"})
window.addEventListener("phx:page-loading-start", _info => topbar.show(300))
window.addEventListener("phx:page-loading-stop", _info => topbar.hide())

// Connect if there are any LiveViews on the page
liveSocket.connect()

// Expose liveSocket on window for web console debug logs and latency simulation
window.liveSocket = liveSocket
```

### 5. Configure your application layout

Update your `lib/my_app_web/components/layouts/app.html.heex` to include dark mode classes:

```heex
<!DOCTYPE html>
<html lang="en" class="dark">
  <head>
    <!-- ... existing head content ... -->
  </head>
  <body class="antialiased bg-gray-950 text-white">
    <%= @inner_content %>
  </body>
</html>
```

## Your First Components

### Basic Status Badge

Let's start with a simple status badge component:

```elixir
defmodule MyAppWeb.ExampleLive do
  use MyAppWeb, :live_view
  import PrismaticUI.Components

  def render(assigns) do
    ~H"""
    <div class="p-8">
      <h1 class="text-2xl font-bold mb-6">PrismaticUI Examples</h1>

      <!-- Status badges -->
      <div class="flex items-center space-x-4 mb-6">
        <.status_badge status={:active} />
        <.status_badge status={:error} />
        <.status_badge status={:pending} />
      </div>
    </div>
    """
  end
end
```

### Data Table with Real Data

Here's a more advanced example with a data table:

```elixir
defmodule MyAppWeb.UsersLive do
  use MyAppWeb, :live_view
  import PrismaticUI.Components

  def mount(_params, _session, socket) do
    users = [
      %{id: 1, name: "Alice Johnson", email: "alice@example.com", status: :active, progress: 85},
      %{id: 2, name: "Bob Smith", email: "bob@example.com", status: :pending, progress: 42},
      %{id: 3, name: "Carol Davis", email: "carol@example.com", status: :complete, progress: 100}
    ]

    socket =
      socket
      |> assign(:users, users)
      |> assign(:page, 1)
      |> assign(:per_page, 10)
      |> assign(:total_count, length(users))

    {:ok, socket}
  end

  def render(assigns) do
    ~H"""
    <div class="p-8">
      <.advanced_table
        id="users-table"
        rows={@users}
        page={@page}
        per_page={@per_page}
        total_count={@total_count}
        searchable
        exportable
      >
        <:col :let={user} label="Name" field="name" sortable>
          {user.name}
        </:col>
        <:col :let={user} label="Email" field="email" sortable>
          <a href={"mailto:#{user.email}"} class="text-blue-400 hover:text-blue-300">
            {user.email}
          </a>
        </:col>
        <:col :let={user} label="Status" field="status" sortable>
          <.status_badge status={user.status} />
        </:col>
        <:col :let={user} label="Progress">
          <.progress_bar value={user.progress} size={:sm} />
        </:col>
        <:action :let={user}>
          <button
            phx-click="edit_user"
            phx-value-id={user.id}
            class="px-3 py-1 bg-blue-600 hover:bg-blue-700 text-white rounded text-sm"
          >
            Edit
          </button>
        </:action>
      </.advanced_table>
    </div>
    """
  end

  def handle_event("search", %{"query" => query}, socket) do
    # Filter users based on search query
    filtered_users = Enum.filter(socket.assigns.users, fn user ->
      String.contains?(String.downcase(user.name), String.downcase(query)) ||
      String.contains?(String.downcase(user.email), String.downcase(query))
    end)

    {:noreply, assign(socket, :users, filtered_users)}
  end

  def handle_event("sort_table", %{"field" => field}, socket) do
    # Implement sorting logic
    sorted_users = Enum.sort_by(socket.assigns.users, &Map.get(&1, String.to_atom(field)))
    {:noreply, assign(socket, :users, sorted_users)}
  end

  def handle_event("edit_user", %{"id" => _user_id}, socket) do
    # Implement edit logic
    {:noreply, socket}
  end
end
```

### Interactive Charts

Add real-time charts to your dashboard:

```elixir
defmodule MyAppWeb.DashboardLive do
  use MyAppWeb, :live_view
  import PrismaticUI.Components

  def mount(_params, _session, socket) do
    # Subscribe to real-time updates
    if connected?(socket) do
      :timer.send_interval(1000, self(), :update_chart)
    end

    socket =
      socket
      |> assign(:chart_data, generate_chart_data())
      |> assign(:chart_labels, generate_time_labels())

    {:ok, socket}
  end

  def render(assigns) do
    ~H"""
    <div class="p-8">
      <.chart_container
        id="metrics-chart"
        type="line"
        title="System Metrics"
        data={@chart_data}
        labels={@chart_labels}
        height="h-96"
        realtime
      />
    </div>
    """
  end

  def handle_info(:update_chart, socket) do
    # Generate new data point
    new_data = socket.assigns.chart_data ++ [Enum.random(50..100)]
    new_labels = socket.assigns.chart_labels ++ [DateTime.utc_now() |> DateTime.to_time() |> Time.to_string()]

    # Keep only last 20 data points
    chart_data = Enum.take(new_data, -20)
    chart_labels = Enum.take(new_labels, -20)

    # Push update to client-side Chart.js
    socket =
      socket
      |> assign(:chart_data, chart_data)
      |> assign(:chart_labels, chart_labels)
      |> push_event("update_chart", %{
        data: chart_data,
        labels: chart_labels
      })

    {:noreply, socket}
  end

  defp generate_chart_data do
    1..10 |> Enum.map(fn _ -> Enum.random(30..100) end)
  end

  defp generate_time_labels do
    1..10
    |> Enum.map(fn i ->
      DateTime.utc_now()
      |> DateTime.add(-i * 60, :second)
      |> DateTime.to_time()
      |> Time.to_string()
    end)
    |> Enum.reverse()
  end
end
```

## Event Handling

PrismaticUI components communicate with your LiveView through standard Phoenix events:

### Table Events

```elixir
def handle_event("search", %{"query" => query}, socket) do
  # Handle table search
  filtered_data = MyApp.filter_data(query)
  {:noreply, assign(socket, :data, filtered_data)}
end

def handle_event("sort_table", %{"field" => field}, socket) do
  # Handle column sorting
  {sort_by, sort_order} = determine_sort_direction(socket.assigns, field)
  sorted_data = MyApp.sort_data(socket.assigns.data, sort_by, sort_order)
  {:noreply, assign(socket, data: sorted_data, sort_by: sort_by, sort_order: sort_order)}
end

def handle_event("change_page", %{"page" => page}, socket) do
  # Handle pagination
  page_num = String.to_integer(page)
  paginated_data = MyApp.paginate(socket.assigns.data, page_num, 20)
  {:noreply, assign(socket, data: paginated_data, current_page: page_num)}
end
```

### Chart Events

```elixir
def handle_event("export_chart", %{"id" => chart_id}, socket) do
  # Chart export is handled client-side
  {:noreply, socket}
end

def handle_event("refresh_chart", %{"id" => chart_id}, socket) do
  # Refresh chart data
  new_data = MyApp.get_fresh_chart_data()
  {:noreply, push_event(socket, "update_chart", %{data: new_data})}
end
```

### Modal Events

```elixir
def handle_event("show_modal", _params, socket) do
  {:noreply, push_event(socket, "show_modal", %{})}
end

def handle_event("hide_modal", _params, socket) do
  {:noreply, push_event(socket, "hide_modal", %{})}
end
```

## Styling and Theming

PrismaticUI components are built with TailwindCSS and support full customization:

### Custom Colors

```javascript
// tailwind.config.js
theme: {
  extend: {
    colors: {
      brand: {
        50: '#f0f9ff',
        500: '#0ea5e9',
        900: '#0c4a6e',
      }
    }
  }
}
```

### Component Customization

```elixir
# Override default classes
<.status_badge status={:active} class="bg-brand-500 text-brand-50" />

# Custom progress colors
<.progress_bar value={75} color={:purple} />

# Custom chart colors
<.chart_container
  colors={["#3B82F6", "#10B981", "#F59E0B"]}
  data={@data}
/>
```

## What's Next?

Now that you have PrismaticUI set up, explore:

1. **[Component Reference](components.md)** - Detailed documentation for all components
2. **[Theming Guide](theming.md)** - Advanced styling and customization
3. **[JavaScript Hooks](javascript-hooks.md)** - Understanding the JavaScript integration
4. **[Examples](examples.md)** - Complete application examples

## Troubleshooting

### Components not rendering correctly

1. Ensure TailwindCSS includes PrismaticUI in the `content` array
2. Check that Flowbite plugin is installed and configured
3. Verify dark mode is enabled with `class="dark"` on your `<html>` element

### Charts not displaying

1. Verify Chart.js is installed: `npm list chart.js`
2. Check that the Chart hook is properly registered in `app.js`
3. Ensure the canvas element has proper dimensions

### JavaScript hooks not working

1. Check browser console for JavaScript errors
2. Verify all required JavaScript dependencies are installed
3. Ensure Phoenix LiveView version is 0.20+

### Getting Help

- **GitHub Issues**: [Report bugs or request features](https://github.com/korczis/prismatic-ui/issues)
- **Discussions**: [Community discussions and questions](https://github.com/korczis/prismatic-ui/discussions)
- **Documentation**: [Full component documentation](https://hexdocs.pm/prismatic_ui)