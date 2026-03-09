# CLAUDE.md - Prismatic Release Web

**Version**: 1.0.0
**Status**: Production - Release Management Web Interface
**Created**: 2026-03-08
**Authority**: ARCHER SUPREME

---

## Navigation

| Link | Description |
|------|-------------|
| [Main Project](../../CLAUDE.md) | Platform overview |
| [Apps Overview](../README.md) | All applications |
| [Prismatic Release Management](../prismatic_release_management/CLAUDE.md) | Release management backend |
| [Prismatic Web](../prismatic_web/CLAUDE.md) | Main web application host |
| [Release Management Metrics](../../priv/release_management/metrics.json) | Release metrics and analytics |

---

## Overview

**Prismatic Release Web** provides the LiveView-based web interface for the platform's release management system. It offers an interactive, real-time dashboard for viewing, managing, and tracking software releases across the Prismatic Platform umbrella applications. The system builds on top of the Prismatic Release Management backend to provide comprehensive release visibility, pipeline visualization, and deployment coordination through modern web technologies.

### Core Principles

| Principle | Implementation |
|-----------|----------------|
| **Real-time Updates** | LiveView WebSocket connections for instant release status updates |
| **Interactive Dashboards** | Rich, interactive interfaces for release pipeline visualization |
| **Multi-Release Coordination** | Umbrella application release orchestration and dependency management |
| **Pipeline Visualization** | Visual representation of release stages, gates, and approvals |
| **Mobile Responsive** | Full functionality across desktop, tablet, and mobile devices |
| **Accessibility First** | WCAG 2.1 AA compliance with keyboard navigation and screen reader support |

### Key Features

- **Release Dashboard** - Interactive overview of all active releases with real-time status updates
- **Pipeline Visualization** - Visual representation of release stages, gates, and deployment progress
- **Multi-App Release Coordination** - Umbrella application release dependency management
- **Release History & Analytics** - Comprehensive release history with performance analytics
- **Interactive Controls** - Web-based release triggers, approvals, and rollback controls
- **Real-time Notifications** - Live notifications for release events and status changes
- **Mobile Optimization** - Responsive design optimized for mobile release monitoring

---

## Architecture

### System Composition

```
Prismatic Release Web System
├── PrismaticReleaseWeb (Application)        # OTP application and supervision
├── LiveView Pages                           # Real-time web interfaces
│   ├── Release Index Live                   # Main release dashboard
│   ├── Release Detail Live                  # Individual release details
│   ├── Pipeline Live                        # Release pipeline visualization
│   └── Analytics Live                       # Release analytics dashboard
├── Components                               # Reusable UI components
│   ├── Release Card                         # Release status card component
│   ├── Pipeline Graph                       # Pipeline visualization component
│   ├── Status Badge                         # Release status indicator
│   └── Progress Bar                         # Release progress visualization
├── Real-time Integration                    # Backend communication
│   ├── PubSub Subscriptions                # Real-time event handling
│   └── Release Management Bridge           # Backend API integration
└── Static Assets                           # CSS, JavaScript, and image assets
```

### OTP Supervision Tree

```elixir
PrismaticReleaseWeb.Application
└── PrismaticReleaseWeb.Endpoint            # Phoenix endpoint for web serving
```

### Core Modules

| Module | Purpose |
|--------|---------|
| `PrismaticReleaseWeb` | Main application module and router |
| `PrismaticReleaseWeb.Application` | OTP application supervisor |
| `PrismaticReleaseWeb.Live.Release.IndexLive` | Main release dashboard LiveView |
| `PrismaticReleaseWeb.Live.Release.DetailLive` | Individual release detail view |
| `PrismaticReleaseWeb.Live.Pipeline.PipelineLive` | Release pipeline visualization |
| `PrismaticReleaseWeb.Live.Analytics.AnalyticsLive` | Release analytics dashboard |
| `PrismaticReleaseWeb.Components.ReleaseCard` | Release status card component |
| `PrismaticReleaseWeb.Components.PipelineGraph` | Pipeline visualization component |

---

## LiveView Pages

### Release Index Dashboard (`PrismaticReleaseWeb.Live.Release.IndexLive`)

The main release dashboard provides comprehensive overview of all platform releases:

```elixir
defmodule PrismaticReleaseWeb.Live.Release.IndexLive do
  use PrismaticReleaseWeb, :live_view

  @impl true
  def mount(_params, _session, socket) do
    # Subscribe to real-time release updates
    Phoenix.PubSub.subscribe(PrismaticPlatform.PubSub, "releases:updates")

    socket =
      socket
      |> assign(:page_title, "Release Management Dashboard")
      |> assign(:releases, [])
      |> assign(:filter, :all)
      |> assign(:sort_by, :created_at)
      |> assign(:sort_order, :desc)
      |> load_releases()

    {:ok, socket}
  end

  @impl true
  def handle_info({:release_updated, release}, socket) do
    # Handle real-time release updates
    updated_releases = update_release_in_list(socket.assigns.releases, release)
    {:noreply, assign(socket, :releases, updated_releases)}
  end

  @impl true
  def handle_event("filter_releases", %{"filter" => filter}, socket) do
    socket =
      socket
      |> assign(:filter, String.to_atom(filter))
      |> load_releases()

    {:noreply, socket}
  end

  # Dashboard features:
  # - Real-time release status updates via PubSub
  # - Interactive filtering by status, app, or date range
  # - Sortable columns (name, status, version, created_at)
  # - Quick actions (approve, reject, rollback)
  # - Release metrics and statistics
  # - Multi-app release coordination view
end
```

**Dashboard Features**:
- **Real-time Status Updates** - Live release status changes via WebSocket
- **Interactive Filtering** - Filter by status (pending, in-progress, completed, failed)
- **Sortable Columns** - Sort by application, version, status, creation date
- **Quick Actions** - Approve, reject, pause, or rollback releases directly from dashboard
- **Release Statistics** - Success rate, average duration, deployment frequency
- **Multi-App View** - Coordinated umbrella application release visualization

### Release Detail View (`PrismaticReleaseWeb.Live.Release.DetailLive`)

Detailed view for individual releases with comprehensive information:

```elixir
defmodule PrismaticReleaseWeb.Live.Release.DetailLive do
  use PrismaticReleaseWeb, :live_view

  @impl true
  def mount(%{"id" => release_id}, _session, socket) do
    Phoenix.PubSub.subscribe(PrismaticPlatform.PubSub, "release:#{release_id}")

    case PrismaticReleaseManagement.get_release(release_id) do
      {:ok, release} ->
        socket =
          socket
          |> assign(:release, release)
          |> assign(:pipeline_stages, release.pipeline_stages)
          |> assign(:deployment_history, release.deployment_history)
          |> assign(:logs, release.logs)

        {:ok, socket}

      {:error, :not_found} ->
        {:ok, push_navigate(socket, to: "/releases")}
    end
  end

  # Detail view features:
  # - Complete release information and metadata
  # - Pipeline stage visualization with progress tracking
  # - Real-time deployment logs and status updates
  # - Release approval workflow interface
  # - Rollback and emergency controls
  # - Release metrics and performance data
end
```

**Detail View Features**:
- **Complete Release Information** - Version, changelog, deployment target, approvals
- **Pipeline Progress Visualization** - Visual progress through release stages
- **Real-time Deployment Logs** - Live streaming of deployment logs and events
- **Approval Workflow** - Interactive approval/rejection interface for release gates
- **Emergency Controls** - Rollback, pause, and emergency stop functionality
- **Release Metrics** - Duration, success rate, resource usage during deployment

### Pipeline Visualization (`PrismaticReleaseWeb.Live.Pipeline.PipelineLive`)

Interactive release pipeline visualization with real-time progress:

```elixir
defmodule PrismaticReleaseWeb.Live.Pipeline.PipelineLive do
  use PrismaticReleaseWeb, :live_view

  @impl true
  def mount(%{"release_id" => release_id}, _session, socket) do
    Phoenix.PubSub.subscribe(PrismaticPlatform.PubSub, "pipeline:#{release_id}")

    {:ok, release} = PrismaticReleaseManagement.get_release(release_id)
    {:ok, pipeline} = PrismaticReleaseManagement.get_pipeline(release_id)

    socket =
      socket
      |> assign(:release, release)
      |> assign(:pipeline, pipeline)
      |> assign(:current_stage, pipeline.current_stage)
      |> assign(:stage_progress, pipeline.stage_progress)

    {:ok, socket}
  end

  @impl true
  def handle_info({:stage_completed, stage, result}, socket) do
    # Handle pipeline stage completion
    updated_pipeline = update_pipeline_stage(socket.assigns.pipeline, stage, result)

    socket =
      socket
      |> assign(:pipeline, updated_pipeline)
      |> assign(:current_stage, updated_pipeline.current_stage)

    {:noreply, socket}
  end

  # Pipeline features:
  # - Visual pipeline flow diagram
  # - Real-time stage progress updates
  # - Stage-specific controls and information
  # - Dependency visualization between stages
  # - Historical pipeline performance metrics
end
```

**Pipeline Features**:
- **Visual Flow Diagram** - SVG-based pipeline visualization with stages and gates
- **Real-time Progress** - Live updates of stage completion and progress
- **Interactive Stage Control** - Approve, retry, or skip individual pipeline stages
- **Dependency Visualization** - Clear representation of stage dependencies
- **Performance Metrics** - Stage duration, success rates, and bottleneck identification

### Analytics Dashboard (`PrismaticReleaseWeb.Live.Analytics.AnalyticsLive`)

Comprehensive release analytics and performance metrics:

```elixir
defmodule PrismaticReleaseWeb.Live.Analytics.AnalyticsLive do
  use PrismaticReleaseWeb, :live_view

  @impl true
  def mount(_params, _session, socket) do
    analytics_data = load_analytics_data()

    socket =
      socket
      |> assign(:analytics, analytics_data)
      |> assign(:time_range, :last_30_days)
      |> assign(:selected_apps, :all)

    {:ok, socket}
  end

  defp load_analytics_data do
    %{
      release_frequency: get_release_frequency(),
      success_rate: get_success_rate(),
      average_duration: get_average_duration(),
      deployment_trends: get_deployment_trends(),
      failure_analysis: get_failure_analysis()
    }
  end

  # Analytics features:
  # - Release frequency and trends over time
  # - Success/failure rate analysis
  # - Average release duration and bottlenecks
  # - Deployment frequency by application
  # - Failure root cause analysis
end
```

**Analytics Features**:
- **Release Frequency Trends** - Historical release frequency with trend analysis
- **Success Rate Metrics** - Release success rates by application and time period
- **Duration Analysis** - Average release duration with bottleneck identification
- **Deployment Patterns** - Deployment frequency and timing patterns
- **Failure Analysis** - Root cause analysis for failed releases with recommendations

---

## UI Components

### Release Card Component (`PrismaticReleaseWeb.Components.ReleaseCard`)

Reusable release status card with real-time updates:

```elixir
defmodule PrismaticReleaseWeb.Components.ReleaseCard do
  use Phoenix.Component

  attr :release, :map, required: true
  attr :show_actions, :boolean, default: true
  attr :compact, :boolean, default: false

  def release_card(assigns) do
    ~H"""
    <div class="release-card bg-white dark:bg-gray-800 rounded-lg shadow-md p-6 border border-gray-200 dark:border-gray-700">
      <div class="flex items-start justify-between">
        <div class="flex-1">
          <h3 class="text-lg font-semibold text-gray-900 dark:text-white">
            <%= @release.application_name %>
            <span class="text-sm font-normal text-gray-600 dark:text-gray-400">
              v<%= @release.version %>
            </span>
          </h3>

          <.status_badge status={@release.status} />

          <div class="mt-2 text-sm text-gray-600 dark:text-gray-400">
            <div>Created: <%= format_datetime(@release.created_at) %></div>
            <div>Duration: <%= format_duration(@release.duration) %></div>
          </div>
        </div>

        <div :if={@show_actions} class="flex space-x-2">
          <.action_button
            :if={can_approve?(@release)}
            action="approve"
            release_id={@release.id}
            class="bg-green-600 hover:bg-green-700"
          >
            Approve
          </.action_button>

          <.action_button
            :if={can_rollback?(@release)}
            action="rollback"
            release_id={@release.id}
            class="bg-red-600 hover:bg-red-700"
          >
            Rollback
          </.action_button>
        </div>
      </div>

      <.progress_bar
        :if={@release.status == :in_progress}
        progress={@release.progress_percent}
        class="mt-4"
      />
    </div>
    """
  end

  # Additional component functions...
end
```

### Pipeline Graph Component (`PrismaticReleaseWeb.Components.PipelineGraph`)

SVG-based pipeline visualization with interactive elements:

```elixir
defmodule PrismaticReleaseWeb.Components.PipelineGraph do
  use Phoenix.Component

  attr :pipeline, :map, required: true
  attr :interactive, :boolean, default: true
  attr :height, :integer, default: 400

  def pipeline_graph(assigns) do
    ~H"""
    <div class="pipeline-graph">
      <svg width="100%" height={@height} viewBox="0 0 1000 400" class="border border-gray-200 dark:border-gray-700 rounded-lg bg-white dark:bg-gray-800">
        <!-- Pipeline stages -->
        <g class="stages">
          <.stage
            :for={{stage, index} <- Enum.with_index(@pipeline.stages)}
            stage={stage}
            position={calculate_stage_position(index, length(@pipeline.stages))}
            interactive={@interactive}
          />
        </g>

        <!-- Stage connections -->
        <g class="connections">
          <.stage_connection
            :for={connection <- @pipeline.connections}
            from={connection.from_position}
            to={connection.to_position}
            status={connection.status}
          />
        </g>

        <!-- Progress indicators -->
        <g class="progress">
          <.progress_indicator
            :if={@pipeline.current_stage}
            stage={@pipeline.current_stage}
            progress={@pipeline.current_progress}
          />
        </g>
      </svg>
    </div>
    """
  end

  # SVG stage visualization
  defp stage(assigns) do
    ~H"""
    <g class="stage" transform={"translate(#{@position.x}, #{@position.y})"}>
      <circle
        r="20"
        class={[
          "stage-circle",
          stage_class(@stage.status)
        ]}
        phx-click={@interactive && "stage_clicked"}
        phx-value-stage={@stage.id}
      />
      <text x="0" y="35" text-anchor="middle" class="stage-label text-sm">
        <%= @stage.name %>
      </text>
    </g>
    """
  end

  # Additional SVG components...
end
```

---

## Real-time Integration

### PubSub Event Handling

The web interface subscribes to real-time events from the release management backend:

```elixir
# Release-level events
Phoenix.PubSub.subscribe(PrismaticPlatform.PubSub, "releases:updates")
Phoenix.PubSub.subscribe(PrismaticPlatform.PubSub, "release:#{release_id}")

# Pipeline-level events
Phoenix.PubSub.subscribe(PrismaticPlatform.PubSub, "pipeline:#{release_id}")

# Application-level events
Phoenix.PubSub.subscribe(PrismaticPlatform.PubSub, "app:releases:#{app_name}")

# Event handling in LiveView
def handle_info({:release_status_changed, release_id, new_status}, socket) do
  # Update release status in real-time
  updated_releases = update_release_status(socket.assigns.releases, release_id, new_status)
  {:noreply, assign(socket, :releases, updated_releases)}
end

def handle_info({:pipeline_stage_completed, stage_id, result}, socket) do
  # Update pipeline visualization
  updated_pipeline = update_pipeline_stage(socket.assigns.pipeline, stage_id, result)
  {:noreply, assign(socket, :pipeline, updated_pipeline)}
end

def handle_info({:deployment_log, log_entry}, socket) do
  # Stream deployment logs in real-time
  updated_logs = [log_entry | socket.assigns.logs]
  {:noreply, assign(socket, :logs, updated_logs)}
end
```

### Release Management Backend Integration

The web interface integrates seamlessly with the release management backend:

```elixir
defmodule PrismaticReleaseWeb.ReleaseManagementBridge do
  @moduledoc """
  Bridge module for integrating with Prismatic Release Management backend.
  """

  # Fetch release data
  def get_releases(filters \\ []) do
    PrismaticReleaseManagement.list_releases(filters)
  end

  def get_release(release_id) do
    PrismaticReleaseManagement.get_release(release_id)
  end

  # Release actions
  def approve_release(release_id, approver_id) do
    PrismaticReleaseManagement.approve_release(release_id, approver_id)
  end

  def reject_release(release_id, reason) do
    PrismaticReleaseManagement.reject_release(release_id, reason)
  end

  def rollback_release(release_id) do
    PrismaticReleaseManagement.rollback_release(release_id)
  end

  # Pipeline management
  def get_pipeline_status(release_id) do
    PrismaticReleaseManagement.get_pipeline_status(release_id)
  end

  def trigger_pipeline_stage(release_id, stage_id) do
    PrismaticReleaseManagement.trigger_pipeline_stage(release_id, stage_id)
  end

  # Analytics data
  def get_release_analytics(time_range, filters) do
    PrismaticReleaseManagement.get_analytics(time_range, filters)
  end
end
```

---

## Responsive Design & Accessibility

### Mobile Optimization

The interface is fully responsive with mobile-first design principles:

```css
/* Release dashboard responsive styles */
.release-dashboard {
  @apply grid gap-6;
  grid-template-columns: repeat(auto-fit, minmax(300px, 1fr));
}

@media (max-width: 768px) {
  .release-dashboard {
    grid-template-columns: 1fr;
  }

  .release-card {
    @apply p-4;
  }

  .pipeline-graph svg {
    height: 300px;
  }
}

/* Mobile navigation */
.mobile-nav {
  @apply fixed bottom-0 left-0 right-0 bg-white dark:bg-gray-800 border-t border-gray-200 dark:border-gray-700 p-4;
  @apply flex justify-around items-center;
}

.mobile-nav-item {
  @apply flex flex-col items-center space-y-1 text-xs;
}
```

### Accessibility Features

Full WCAG 2.1 AA compliance with comprehensive accessibility support:

```elixir
# ARIA labels and roles
def release_card(assigns) do
  ~H"""
  <div
    class="release-card"
    role="article"
    aria-labelledby={"release-#{@release.id}-title"}
    aria-describedby={"release-#{@release.id}-status"}
  >
    <h3 id={"release-#{@release.id}-title"}>
      <%= @release.application_name %> v<%= @release.version %>
    </h3>

    <div
      id={"release-#{@release.id}-status"}
      aria-live="polite"
      aria-atomic="true"
    >
      <.status_badge status={@release.status} />
    </div>

    <button
      class="action-button"
      aria-label={"Approve release for #{@release.application_name}"}
      phx-click="approve_release"
      phx-value-id={@release.id}
    >
      Approve
    </button>
  </div>
  """
end

# Keyboard navigation support
def handle_event("keydown", %{"key" => "Enter"} = params, socket) do
  handle_event("click", params, socket)
end

def handle_event("keydown", %{"key" => " "} = params, socket) do
  handle_event("click", params, socket)
end
```

**Accessibility Features**:
- **Screen Reader Support** - Complete ARIA labels, roles, and live regions
- **Keyboard Navigation** - Full keyboard accessibility for all interactive elements
- **High Contrast Support** - Dark mode with sufficient color contrast ratios
- **Focus Management** - Proper focus handling for dynamic content updates
- **Alternative Text** - Comprehensive alt text for all visual elements

---

## Configuration

### Application Configuration

```elixir
config :prismatic_release_web,
  # Web server configuration
  http: [port: 4005],
  url: [host: "localhost", port: 4005],
  secret_key_base: {:system, "RELEASE_WEB_SECRET_KEY_BASE"},
  live_view: [signing_salt: {:system, "RELEASE_WEB_SIGNING_SALT"}],

  # Release management integration
  release_backend: PrismaticReleaseManagement,
  real_time_updates: true,
  update_interval: 5000,  # 5 seconds

  # Dashboard configuration
  dashboard: %{
    default_page_size: 25,
    max_page_size: 100,
    auto_refresh_interval: 30000,  # 30 seconds
    show_completed_releases_days: 7,
    enable_quick_actions: true
  },

  # Pipeline visualization
  pipeline_visualization: %{
    max_stages: 20,
    stage_animation_duration: 300,  # milliseconds
    progress_update_interval: 2000,  # 2 seconds
    enable_interactive_controls: true
  },

  # Analytics configuration
  analytics: %{
    default_time_range: :last_30_days,
    available_time_ranges: [:last_7_days, :last_30_days, :last_90_days, :last_year],
    chart_refresh_interval: 60000,  # 1 minute
    enable_export: true
  },

  # Mobile and accessibility
  responsive: %{
    enable_mobile_navigation: true,
    mobile_breakpoint: 768,
    enable_touch_gestures: true
  },

  accessibility: %{
    enable_high_contrast: true,
    enable_reduced_motion: true,
    keyboard_navigation: true,
    screen_reader_announcements: true
  }
```

### Environment Variables

```bash
# Web server configuration
export RELEASE_WEB_SECRET_KEY_BASE="your_secret_key_base_here"
export RELEASE_WEB_SIGNING_SALT="your_signing_salt_here"
export RELEASE_WEB_PORT=4005

# Feature toggles
export RELEASE_WEB_REAL_TIME_UPDATES=true
export RELEASE_WEB_ENABLE_ANALYTICS=true
export RELEASE_WEB_ENABLE_MOBILE_NAV=true

# Performance tuning
export RELEASE_WEB_AUTO_REFRESH_INTERVAL=30000
export RELEASE_WEB_PAGE_SIZE=25
```

---

## Testing

### Test Structure

```
test/
├── prismatic_release_web_test.exs                      # Main application tests
├── prismatic_release_web/
│   ├── live/
│   │   ├── release/
│   │   │   ├── index_live_test.exs                     # Release dashboard tests
│   │   │   └── detail_live_test.exs                    # Release detail view tests
│   │   ├── pipeline/
│   │   │   └── pipeline_live_test.exs                  # Pipeline visualization tests
│   │   └── analytics/
│   │       └── analytics_live_test.exs                 # Analytics dashboard tests
│   ├── components/
│   │   ├── release_card_test.exs                       # Release card component tests
│   │   ├── pipeline_graph_test.exs                     # Pipeline graph component tests
│   │   └── status_badge_test.exs                       # Status badge component tests
│   └── integration/
│       ├── real_time_updates_test.exs                  # Real-time update integration
│       ├── release_actions_test.exs                    # Release action integration
│       └── accessibility_test.exs                      # Accessibility compliance tests
└── support/
    ├── live_view_helpers.ex                           # LiveView test utilities
    ├── release_fixtures.ex                            # Test release data
    └── accessibility_helpers.ex                       # Accessibility test utilities
```

### Running Tests

```bash
# Run all release web tests
mix test apps/prismatic_release_web/test/

# Run specific LiveView tests
mix test apps/prismatic_release_web/test/prismatic_release_web/live/

# Run component tests
mix test apps/prismatic_release_web/test/prismatic_release_web/components/

# Run integration tests
mix test apps/prismatic_release_web/test/prismatic_release_web/integration/

# Run accessibility tests
mix test apps/prismatic_release_web/test/ --include accessibility

# Run with coverage
mix test --cover
```

### LiveView Testing Examples

```elixir
# Test real-time updates
test "updates release status in real-time", %{conn: conn} do
  {:ok, view, _html} = live(conn, "/releases")

  # Simulate release status update
  release = insert(:release, status: :pending)
  Phoenix.PubSub.broadcast!(PrismaticPlatform.PubSub, "releases:updates",
    {:release_updated, %{release | status: :approved}})

  # Verify UI updates
  assert has_element?(view, "[data-testid='release-#{release.id}'] .status-approved")
end

# Test interactive controls
test "approves release when approve button clicked", %{conn: conn, release: release} do
  {:ok, view, _html} = live(conn, "/releases/#{release.id}")

  view
  |> element("[data-testid='approve-button']")
  |> render_click()

  assert_patch(view, "/releases/#{release.id}")
  assert has_element?(view, ".status-approved")
end

# Test accessibility
test "provides proper ARIA labels for screen readers", %{conn: conn, release: release} do
  {:ok, view, html} = live(conn, "/releases")

  assert html =~ ~r/aria-label=".*#{release.application_name}.*"/
  assert html =~ ~r/role="article"/
  assert has_element?(view, "[aria-live='polite']")
end
```

---

## Performance Optimization

### LiveView Optimization

```elixir
# Efficient real-time updates with selective rendering
defmodule PrismaticReleaseWeb.Live.Release.IndexLive do
  use PrismaticReleaseWeb, :live_view

  # Optimize assigns with temporary assigns
  def mount(_params, _session, socket) do
    socket =
      socket
      |> assign(:releases, load_releases())
      |> assign(:temp_assigns, [releases: []])  # Don't keep in memory

    {:ok, socket, temporary_assigns: [releases: []]}
  end

  # Selective updates for individual releases
  def handle_info({:release_updated, release}, socket) do
    send_update(PrismaticReleaseWeb.Components.ReleaseCard,
      id: "release-#{release.id}",
      release: release)

    {:noreply, socket}
  end
end

# Component-level updates to avoid full page rerenders
defmodule PrismaticReleaseWeb.Components.ReleaseCard do
  use PrismaticReleaseWeb, :live_component

  def update(assigns, socket) do
    # Only update if release data actually changed
    if release_changed?(assigns.release, socket.assigns[:release]) do
      {:ok, assign(socket, :release, assigns.release)}
    else
      {:ok, socket}
    end
  end
end
```

### Asset Optimization

```elixir
# CSS and JavaScript optimization
config :prismatic_release_web, PrismaticReleaseWeb.Endpoint,
  http: [port: 4005],
  debug_errors: false,
  check_origin: false,
  watchers: [
    # CSS optimization
    sass: {
      Sass.Engine,
      :compile,
      ["priv/static/css/app.scss", "priv/static/css/app.css", [compressed: true]]
    },
    # JavaScript optimization with esbuild
    esbuild: {Esbuild, :install_and_run, [:default, ~w(--minify --sourcemap=external)]}
  ]

# Image optimization
config :prismatic_release_web, :static_url, [
  path: "/static",
  compress: true,
  cache_control: "public, max-age=31536000"  # 1 year cache
]
```

---

## Deployment Integration

### Prismatic Web Integration

The release web interface is integrated into the main Prismatic Web application:

```elixir
# In PrismaticWeb router
scope "/releases", PrismaticReleaseWeb do
  pipe_through :browser

  live "/", Live.Release.IndexLive, :index
  live "/:id", Live.Release.DetailLive, :show
  live "/pipeline/:release_id", Live.Pipeline.PipelineLive, :show
  live "/analytics", Live.Analytics.AnalyticsLive, :index
end

# Navigation integration
def render("app.html", assigns) do
  ~H"""
  <nav class="main-navigation">
    <%= live_redirect "Dashboard", to: "/", class: "nav-link" %>
    <%= live_redirect "Releases", to: "/releases", class: "nav-link" %>
    <%= live_redirect "Analytics", to: "/releases/analytics", class: "nav-link" %>
  </nav>
  """
end
```

### Production Deployment

```elixir
# Production configuration
config :prismatic_release_web, PrismaticReleaseWeb.Endpoint,
  http: [port: {:system, "RELEASE_WEB_PORT"}],
  url: [scheme: "https", host: "releases.prismatic.example.com", port: 443],
  force_ssl: [rewrite_on: [:x_forwarded_proto]],
  cache_static_manifest: "priv/static/cache_manifest.json",
  server: true

# Load balancer health check
def health_check(conn, _params) do
  case PrismaticReleaseManagement.health_check() do
    {:ok, :healthy} ->
      json(conn, %{status: "healthy", timestamp: DateTime.utc_now()})
    {:error, reason} ->
      conn
      |> put_status(503)
      |> json(%{status: "unhealthy", reason: reason})
  end
end
```

---

## Links

| Category | Link | Description |
|----------|------|-------------|
| **Platform** | [Main CLAUDE.md](../../CLAUDE.md) | Platform overview and navigation |
| **Backend** | [Release Management](../prismatic_release_management/CLAUDE.md) | Release management backend |
| **Web Platform** | [Prismatic Web](../prismatic_web/CLAUDE.md) | Main web application host |
| **Metrics** | [Release Metrics](../../priv/release_management/metrics.json) | Release analytics data |
| **Development** | [AIAD Standard](../../.aiad/README.md) | AI-Assisted Development framework |

---

## Troubleshooting

### Common Issues

#### LiveView Connection Issues
```elixir
# Check WebSocket connection
config :prismatic_release_web, PrismaticReleaseWeb.Endpoint,
  live_view: [
    signing_salt: "your_signing_salt",
    # Increase timeout for slow connections
    timeout: 60_000
  ]

# Debug real-time updates
def handle_info(message, socket) do
  Logger.debug("Received message: #{inspect(message)}")
  # Handle message...
end
```

#### Performance Issues
```elixir
# Monitor LiveView performance
def handle_event("slow_operation", _params, socket) do
  start_time = System.monotonic_time(:millisecond)

  result = perform_slow_operation()

  end_time = System.monotonic_time(:millisecond)
  Logger.info("Operation took #{end_time - start_time}ms")

  {:noreply, assign(socket, :result, result)}
end

# Optimize real-time updates
def handle_info({:bulk_release_update, releases}, socket) do
  # Batch updates instead of individual updates
  {:noreply, assign(socket, :releases, releases)}
end
```

#### Real-time Update Failures
```elixir
# Check PubSub subscription status
def mount(_params, _session, socket) do
  case Phoenix.PubSub.subscribe(PrismaticPlatform.PubSub, "releases:updates") do
    :ok ->
      Logger.info("Successfully subscribed to release updates")
    {:error, reason} ->
      Logger.error("Failed to subscribe to release updates: #{inspect(reason)}")
  end

  {:ok, socket}
end
```

---

**Built with precision. Interactive by design. Real-time release excellence.**

**ARCHER SUPREME Mission: Prismatic Release Web v1.0 - Interactive Release Management**
*Version 1.0.0 | LiveView Real-time | Mobile Responsive | 2026-03-08*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)