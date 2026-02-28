# Operations Navigation UI Components & Real-time Dashboard
## Comprehensive Architectural Design Document

### Executive Summary

This document outlines the comprehensive architecture for implementing Operations Navigation UI components and Real-time Dashboard for the Prismatic Platform Operations system. The design integrates with the existing 90-operation backend system while providing intuitive navigation, real-time monitoring, and comprehensive operational oversight.

---

## 1. Current System Analysis

### 1.1 Existing Backend Foundation ✅

**PrismaticWeb.Ops Context**: Complete 90-operation system with:
- [`PrismaticWeb.Ops`](apps/prismatic_web/lib/prismatic_web/ops.ex:1) - Main operations interface
- [`Operation`](apps/prismatic_web/lib/prismatic_web/ops/operation.ex:1) schema with comprehensive taxonomy
- [`Execution`](apps/prismatic_web/lib/prismatic_web/ops/execution.ex:1) tracking with audit trails
- [`Metric`](apps/prismatic_web/lib/prismatic_web/ops/metric.ex:1) collection system
- [`AuditStore`](apps/prismatic_web/lib/prismatic_web/ops/audit_store.ex:1) for compliance logging
- [`PubSub`](apps/prismatic_web/lib/prismatic_web/ops/pubsub.ex:1) for real-time updates

### 1.2 Current LiveView Implementation ✅

**Existing LiveViews**:
- [`BlackOpsLive`](apps/prismatic_web/lib/prismatic_web/live/ops/black_ops_live.ex:1) - Security-focused operations
- [`OperationsCenterLive`](apps/prismatic_web/lib/prismatic_web/live/operations_center_live.ex:1) - Main operations hub
- [`OperationLive`](apps/prismatic_web/lib/prismatic_web/live/ops/operation_live.ex:1) - Detailed operation view
- [`OpsDashboardLive`](apps/prismatic_web/lib/prismatic_web/live/ops_dashboard_live.ex:1) - Legacy dashboard

### 1.3 Chart.js Integration ✅

**Real-time Visualization**: [`operations-hooks.js`](apps/prismatic_web/assets/js/operations-hooks.js:1)
- `OperationsChart` - Multi-metric line charts
- `SystemHealthChart` - Doughnut charts for health status
- `OperationExecutionStatus` - Status transition animations
- `BlackOpsAuditTrail` - Security-enhanced indicators

### 1.4 RBAC & Security ✅

**Role-Based Access Control**:
- [`Permissions`](apps/prismatic_web/lib/prismatic_web/accounts/permissions.ex:1) - Permission matrix
- [`RBAC`](apps/prismatic_web/lib/prismatic_web/plugs/rbac.ex:1) plug for enforcement
- [`Authorization`](apps/prismatic_web/lib/prismatic_web/security/authorization.ex:1) - Access control
- [`Policy`](apps/prismatic_web/lib/prismatic_web/accounts/policy.ex:1) - User authorization logic

**Security Classifications**:
- Public, Internal, Confidential, Secret, Top Secret
- Taxonomy-based access (White, Gray, Tactical, Strategic, Psychological, Cognitive, Black)

---

## 2. Operations Navigator LiveView Architecture

### 2.1 Navigator Component Structure

```elixir
PrismaticWeb.Ops.NavigatorLive
├── mount/3 - Initialize navigator state
├── handle_params/3 - Route parameter handling
├── handle_event/3 - User interaction handlers
├── handle_info/3 - Real-time update handlers
└── render/1 - Main navigator template
```

### 2.2 Core Navigator Features

#### 2.2.1 Unified Ops Launcher
```elixir
# State Management
@impl true
def mount(_params, _session, socket) do
  if connected?(socket) do
    # Subscribe to operation updates
    Phoenix.PubSub.subscribe(Prismatic.PubSub, "ops:operations")
    Phoenix.PubSub.subscribe(Prismatic.PubSub, "ops:metrics")
    
    # Start real-time updates
    schedule_periodic_refresh()
  end
  
  socket =
    socket
    |> assign(:page_title, "Operations Navigator")
    |> assign(:search_query, "")
    |> assign(:favorite_operations, [])
    |> assign(:recent_operations, [])
    |> assign(:filtered_operations, [])
    |> assign(:active_categories, get_accessible_categories(user))
    |> assign(:quick_actions, get_quick_actions(user))
    |> load_navigator_data()
    
  {:ok, socket}
end
```

#### 2.2.2 Command Palette with Fuzzy Search
```heex
<!-- Command Palette Component -->
<div class="relative" phx-click-away="close_palette">
  <.form for={%{}} as={:search} phx-submit="execute_command" phx-change="filter_commands">
    <input
      type="text"
      name="query"
      value={@search_query}
      placeholder="Type to search operations... (⌘K to focus)"
      class="w-full px-4 py-3 text-lg border-2 border-gray-300 rounded-lg focus:border-indigo-500"
      phx-debounce="300"
      phx-hook="CommandPalette"
    />
  </.form>
  
  <!-- Search Results -->
  <div :if={@search_query != ""} class="absolute z-50 w-full mt-2 bg-white shadow-xl rounded-lg border">
    <%= for {category, operations} <- group_filtered_operations(@filtered_operations) do %>
      <div class="p-2">
        <h4 class="text-xs font-semibold text-gray-500 uppercase">{category}</h4>
        <%= for operation <- operations do %>
          <.command_result operation={operation} />
        <% end %>
      </div>
    <% end %>
  </div>
</div>
```

#### 2.2.3 Favorites/Shortcuts Management
```elixir
# Favorites State Management
def handle_event("add_favorite", %{"operation_id" => op_id}, socket) do
  user = socket.assigns.current_user
  
  case Ops.add_user_favorite(user, op_id) do
    {:ok, _favorite} ->
      updated_favorites = [op_id | socket.assigns.favorite_operations]
      socket = assign(socket, :favorite_operations, updated_favorites)
      {:noreply, put_flash(socket, :info, "Added to favorites")}
    
    {:error, reason} ->
      {:noreply, put_flash(socket, :error, "Failed to add favorite: #{reason}")}
  end
end
```

#### 2.2.4 Historical Operations Viewer (Last 10 Runs)
```heex
<!-- Recent Operations Panel -->
<div class="bg-white rounded-lg shadow p-6">
  <h3 class="text-lg font-semibold mb-4">Recent Operations</h3>
  <div class="space-y-3">
    <%= for execution <- @recent_operations do %>
      <div class="flex items-center justify-between p-3 bg-gray-50 rounded-lg">
        <div class="flex items-center space-x-3">
          <.operation_status_badge status={execution.status} />
          <div>
            <div class="font-medium">{execution.operation.name}</div>
            <div class="text-sm text-gray-500">{format_datetime(execution.started_at)}</div>
          </div>
        </div>
        <button
          phx-click="rerun_operation"
          phx-value-execution_id={execution.id}
          class="text-indigo-600 hover:text-indigo-800"
        >
          <.icon name="hero-arrow-path" class="h-4 w-4" />
        </button>
      </div>
    <% end %>
  </div>
</div>
```

### 2.3 Navigator Integration Points

#### 2.3.1 Backend Integration
```elixir
# Navigator Context Functions
defmodule PrismaticWeb.Ops.Navigator do
  alias PrismaticWeb.Ops
  
  def get_user_favorites(user) do
    # Get user's favorited operations
    Ops.list_user_favorites(user)
  end
  
  def get_recent_operations(user, limit \\ 10) do
    # Get last N operations executed by user
    Ops.list_recent_executions(user, limit: limit)
  end
  
  def search_operations(user, query) do
    # Fuzzy search with permission filtering
    Ops.search_operations(user, query, fuzzy: true)
  end
  
  def get_quick_actions(user) do
    # Get role-based quick actions
    role = get_user_role(user)
    build_quick_actions_for_role(role)
  end
end
```

#### 2.3.2 Real-time Updates
```elixir
# PubSub Integration
@impl true
def handle_info({:operation_completed, execution}, socket) do
  # Update recent operations list
  recent_ops = [execution | Enum.take(socket.assigns.recent_operations, 9)]
  
  socket = 
    socket
    |> assign(:recent_operations, recent_ops)
    |> maybe_show_completion_notification(execution)
    
  {:noreply, socket}
end

@impl true
def handle_info({:metric_recorded, metric}, socket) do
  # Update real-time metrics
  {:noreply, update_navigator_metrics(socket, metric)}
end
```

---

## 3. Operations Dashboard LiveView Architecture

### 3.1 Dashboard Component Structure

```elixir
PrismaticWeb.Ops.DashboardLive
├── mount/3 - Dashboard initialization
├── handle_params/3 - View state management
├── handle_event/3 - Dashboard interactions
├── handle_info/3 - Real-time data updates
├── render/1 - Main dashboard layout
├── Components/
│   ├── system_health_heatmap/1
│   ├── active_incidents_panel/1
│   ├── kpi_widgets/1
│   ├── ops_queue_viewer/1
│   ├── resource_allocation_console/1
│   ├── cost_quota_monitor/1
│   └── compliance_snapshot/1
└── Hooks/
    ├── DashboardChart (JavaScript)
    ├── SystemHealthHeatmap (JavaScript)
    └── RealTimeMetrics (JavaScript)
```

### 3.2 Dashboard Core Features

#### 3.2.1 System Health Heatmap
```heex
<!-- System Health Heatmap Component -->
<div class="bg-white rounded-lg shadow-lg p-6">
  <div class="flex items-center justify-between mb-6">
    <h3 class="text-lg font-semibold">System Health Heatmap</h3>
    <div class="flex space-x-2">
      <span class="px-2 py-1 text-xs bg-green-100 text-green-800 rounded">Healthy</span>
      <span class="px-2 py-1 text-xs bg-yellow-100 text-yellow-800 rounded">Warning</span>
      <span class="px-2 py-1 text-xs bg-red-100 text-red-800 rounded">Critical</span>
    </div>
  </div>
  
  <div class="grid grid-cols-8 gap-1" id="health-heatmap" phx-hook="SystemHealthHeatmap">
    <%= for {service, status} <- @system_health_data do %>
      <div
        class={["w-8 h-8 rounded", health_color_class(status.health)]}
        title={service}
        data-health={status.health}
        data-service={service}
      >
      </div>
    <% end %>
  </div>
  
  <!-- Detailed Health Metrics -->
  <div class="mt-6 grid grid-cols-3 gap-4">
    <div class="text-center">
      <div class="text-2xl font-bold text-green-600">{@health_summary.healthy_count}</div>
      <div class="text-sm text-gray-500">Healthy Services</div>
    </div>
    <div class="text-center">
      <div class="text-2xl font-bold text-yellow-600">{@health_summary.warning_count}</div>
      <div class="text-sm text-gray-500">Warning Services</div>
    </div>
    <div class="text-center">
      <div class="text-2xl font-bold text-red-600">{@health_summary.critical_count}</div>
      <div class="text-sm text-gray-500">Critical Services</div>
    </div>
  </div>
</div>
```

#### 3.2.2 Active Incidents Panel
```elixir
# Incidents Management
defmodule PrismaticWeb.Ops.Dashboard.IncidentsPanel do
  def render(assigns) do
    ~H"""
    <div class="bg-white rounded-lg shadow-lg p-6">
      <div class="flex items-center justify-between mb-6">
        <h3 class="text-lg font-semibold flex items-center">
          <.icon name="hero-exclamation-triangle" class="h-5 w-5 mr-2 text-red-600" />
          Active Incidents
        </h3>
        <span class="px-2 py-1 text-xs bg-red-100 text-red-800 rounded">
          {length(@active_incidents)} Active
        </span>
      </div>
      
      <div class="space-y-4 max-h-96 overflow-y-auto">
        <%= for incident <- @active_incidents do %>
          <.incident_card incident={incident} />
        <% end %>
        
        <%= if @active_incidents == [] do %>
          <div class="text-center text-gray-500 py-8">
            <.icon name="hero-check-circle" class="h-12 w-12 mx-auto mb-4 text-green-500" />
            <p>No active incidents</p>
          </div>
        <% end %>
      </div>
    </div>
    """
  end
end
```

#### 3.2.3 KPI Widgets
```heex
<!-- KPI Widgets Grid -->
<div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-4 gap-6">
  <%= for kpi <- @kpi_metrics do %>
    <div class="bg-white rounded-lg shadow-lg p-6">
      <div class="flex items-center justify-between">
        <div>
          <p class="text-sm text-gray-600">{kpi.label}</p>
          <p class="text-2xl font-bold text-gray-900">{format_kpi_value(kpi)}</p>
        </div>
        <div class={["p-3 rounded-full", kpi_background_color(kpi.trend)]}>
          <.icon name={kpi.icon} class="h-6 w-6 text-white" />
        </div>
      </div>
      
      <div class="mt-4 flex items-center">
        <.trend_indicator trend={kpi.trend} />
        <span class="text-sm text-gray-600 ml-2">
          {kpi.change_description}
        </span>
      </div>
    </div>
  <% end %>
</div>
```

#### 3.2.4 Ops Queue Viewer
```elixir
# Operations Queue Component
def handle_event("pause_queue", _params, socket) do
  case Ops.pause_execution_queue() do
    :ok ->
      socket = 
        socket
        |> assign(:queue_status, :paused)
        |> put_flash(:info, "Operations queue paused")
      {:noreply, socket}
    
    {:error, reason} ->
      {:noreply, put_flash(socket, :error, "Failed to pause queue: #{reason}")}
  end
end

def handle_event("resume_queue", _params, socket) do
  case Ops.resume_execution_queue() do
    :ok ->
      socket = 
        socket
        |> assign(:queue_status, :active)
        |> put_flash(:info, "Operations queue resumed")
      {:noreply, socket}
    
    {:error, reason} ->
      {:noreply, put_flash(socket, :error, "Failed to resume queue: #{reason}")}
  end
end
```

#### 3.2.5 Resource Allocation Console
```heex
<!-- Resource Allocation Console -->
<div class="bg-white rounded-lg shadow-lg p-6">
  <h3 class="text-lg font-semibold mb-6">Resource Allocation</h3>
  
  <div class="space-y-6">
    <!-- CPU Allocation -->
    <div>
      <div class="flex justify-between mb-2">
        <span class="text-sm font-medium text-gray-700">CPU Allocation</span>
        <span class="text-sm text-gray-500">{@resource_usage.cpu_used}/{@resource_usage.cpu_total} cores</span>
      </div>
      <div class="w-full bg-gray-200 rounded-full h-2">
        <div
          class="bg-blue-600 h-2 rounded-full transition-all duration-300"
          style={"width: #{@resource_usage.cpu_percentage}%"}
        >
        </div>
      </div>
    </div>
    
    <!-- Memory Allocation -->
    <div>
      <div class="flex justify-between mb-2">
        <span class="text-sm font-medium text-gray-700">Memory Allocation</span>
        <span class="text-sm text-gray-500">{format_bytes(@resource_usage.memory_used)}/{format_bytes(@resource_usage.memory_total)}</span>
      </div>
      <div class="w-full bg-gray-200 rounded-full h-2">
        <div
          class="bg-green-600 h-2 rounded-full transition-all duration-300"
          style={"width: #{@resource_usage.memory_percentage}%"}
        >
        </div>
      </div>
    </div>
    
    <!-- Active Operations by Category -->
    <div>
      <h4 class="text-sm font-medium text-gray-700 mb-3">Active Operations by Category</h4>
      <div class="grid grid-cols-3 gap-4">
        <%= for {category, count} <- @active_operations_by_category do %>
          <div class="text-center p-3 bg-gray-50 rounded-lg">
            <div class="text-lg font-bold text-gray-900">{count}</div>
            <div class="text-xs text-gray-500">{String.replace(to_string(category), "_", " ") |> String.capitalize()}</div>
          </div>
        <% end %>
      </div>
    </div>
  </div>
</div>
```

#### 3.2.6 Cost & Quota Monitor
```elixir
# Cost Monitoring Component
defmodule PrismaticWeb.Ops.Dashboard.CostMonitor do
  def get_cost_data(user, time_period) do
    %{
      current_spend: get_current_spend(user, time_period),
      budget_limit: get_user_budget_limit(user),
      spend_by_category: get_spend_by_category(user, time_period),
      quota_usage: get_quota_usage(user),
      projected_spend: calculate_projected_spend(user, time_period)
    }
  end
  
  def render(assigns) do
    ~H"""
    <div class="bg-white rounded-lg shadow-lg p-6">
      <h3 class="text-lg font-semibold mb-6">Cost & Quota Monitor</h3>
      
      <!-- Budget Overview -->
      <div class="mb-6">
        <div class="flex justify-between mb-2">
          <span class="text-sm font-medium text-gray-700">Monthly Budget</span>
          <span class="text-sm text-gray-500">
            ${@cost_data.current_spend} / ${@cost_data.budget_limit}
          </span>
        </div>
        <div class="w-full bg-gray-200 rounded-full h-3">
          <div
            class={[
              "h-3 rounded-full transition-all duration-300",
              budget_usage_color(@cost_data.usage_percentage)
            ]}
            style={"width: #{@cost_data.usage_percentage}%"}
          >
          </div>
        </div>
        
        <%= if @cost_data.usage_percentage > 80 do %>
          <div class="mt-2 p-2 bg-yellow-50 border border-yellow-200 rounded text-sm text-yellow-800">
            ⚠️ Warning: Approaching budget limit
          </div>
        <% end %>
      </div>
      
      <!-- Quota Usage -->
      <div class="grid grid-cols-2 gap-4">
        <%= for {quota_type, usage} <- @cost_data.quota_usage do %>
          <div class="p-3 bg-gray-50 rounded-lg">
            <div class="text-sm font-medium text-gray-700">{String.capitalize(to_string(quota_type))}</div>
            <div class="text-lg font-bold text-gray-900">{usage.used}/{usage.limit}</div>
            <div class="text-xs text-gray-500">{Float.round(usage.percentage, 1)}% used</div>
          </div>
        <% end %>
      </div>
    </div>
    """
  end
end
```

#### 3.2.7 Compliance Snapshot
```heex
<!-- Compliance Snapshot -->
<div class="bg-white rounded-lg shadow-lg p-6">
  <h3 class="text-lg font-semibold mb-6">Compliance Snapshot</h3>
  
  <div class="space-y-4">
    <!-- Overall Compliance Score -->
    <div class="text-center p-4 bg-gray-50 rounded-lg">
      <div class="text-3xl font-bold text-green-600">{@compliance_data.overall_score}%</div>
      <div class="text-sm text-gray-600">Overall Compliance Score</div>
    </div>
    
    <!-- Compliance Categories -->
    <div class="space-y-3">
      <%= for category <- @compliance_data.categories do %>
        <div class="flex items-center justify-between p-3 border rounded-lg">
          <div class="flex items-center space-x-3">
            <.compliance_status_icon status={category.status} />
            <div>
              <div class="font-medium text-gray-900">{category.name}</div>
              <div class="text-sm text-gray-500">{category.description}</div>
            </div>
          </div>
          <div class="text-right">
            <div class="text-sm font-medium text-gray-900">{category.score}%</div>
            <div class="text-xs text-gray-500">{category.last_audit}</div>
          </div>
        </div>
      <% end %>
    </div>
    
    <!-- Recent Audit Events -->
    <div>
      <h4 class="text-sm font-medium text-gray-700 mb-2">Recent Audit Events</h4>
      <div class="space-y-2 max-h-32 overflow-y-auto">
        <%= for audit_event <- @compliance_data.recent_events do %>
          <div class="flex items-center justify-between p-2 bg-gray-50 rounded">
            <div class="flex items-center space-x-2">
              <.audit_event_icon type={audit_event.type} />
              <span class="text-sm text-gray-700">{audit_event.description}</span>
            </div>
            <span class="text-xs text-gray-500">{format_relative_time(audit_event.timestamp)}</span>
          </div>
        <% end %>
      </div>
    </div>
  </div>
</div>
```

---

## 4. Integration Strategy

### 4.1 Backend Integration Points

#### 4.1.1 Existing Context Enhancement
```elixir
# Extend PrismaticWeb.Ops with Navigator/Dashboard functions
defmodule PrismaticWeb.Ops do
  # ... existing functions ...
  
  # Navigator-specific functions
  def get_user_favorites(user) do
    # Implementation for user favorites
  end
  
  def search_operations_fuzzy(user, query) do
    # Fuzzy search implementation
  end
  
  def get_recent_user_operations(user, opts \\ []) do
    # Recent operations with filtering
  end
  
  # Dashboard-specific functions  
  def get_system_health_summary() do
    # System health aggregation
  end
  
  def get_active_incidents() do
    # Active incident detection
  end
  
  def get_resource_allocation_data() do
    # Resource usage calculation
  end
  
  def get_compliance_snapshot() do
    # Compliance status aggregation
  end
end
```

#### 4.1.2 Database Schema Extensions
```elixir
# Add user preferences table
defmodule PrismaticWeb.Ops.UserPreferences do
  use Ecto.Schema
  
  schema "ops_user_preferences" do
    field :user_id, :string
    field :favorite_operations, {:array, :string}, default: []
    field :dashboard_layout, :map, default: %{}
    field :notification_settings, :map, default: %{}
    
    timestamps()
  end
end

# Add system health tracking
defmodule PrismaticWeb.Ops.SystemHealth do
  use Ecto.Schema
  
  schema "ops_system_health" do
    field :service_name, :string
    field :health_status, Ecto.Enum, values: [:healthy, :warning, :critical]
    field :metrics, :map
    field :last_check, :utc_datetime_usec
    
    timestamps()
  end
end
```

### 4.2 Real-time Integration

#### 4.2.1 Enhanced PubSub Topics
```elixir
# Extended PubSub topics for Navigator/Dashboard
defmodule PrismaticWeb.Ops.PubSub do
  # ... existing functions ...
  
  # Navigator-specific broadcasts
  def broadcast_favorites_updated(user_id, favorites) do
    PubSub.broadcast(@pubsub_name, "ops:user:#{user_id}:favorites", {:favorites_updated, favorites})
  end
  
  def broadcast_quick_action_executed(user_id, action) do
    PubSub.broadcast(@pubsub_name, "ops:user:#{user_id}:actions", {:quick_action_executed, action})
  end
  
  # Dashboard-specific broadcasts
  def broadcast_system_health_updated(health_data) do
    PubSub.broadcast(@pubsub_name, "ops:system_health", {:health_updated, health_data})
  end
  
  def broadcast_incident_created(incident) do
    PubSub.broadcast(@pubsub_name, "ops:incidents", {:incident_created, incident})
  end
  
  def broadcast_resource_usage_updated(usage_data) do
    PubSub.broadcast(@pubsub_name, "ops:resources", {:usage_updated, usage_data})
  end
end
```

#### 4.2.2 JavaScript Hooks Enhancement
```javascript
// Enhanced operations-hooks.js
const NavigatorHooks = {
  CommandPalette: {
    mounted() {
      // Implement keyboard shortcuts
      document.addEventListener('keydown', (e) => {
        if ((e.metaKey || e.ctrlKey) && e.key === 'k') {
          e.preventDefault();
          this.el.focus();
        }
      });
    }
  },
  
  FavoritesManager: {
    mounted() {
      // Drag and drop functionality for favorites
      this.initializeDragDrop();
    },
    
    initializeDragDrop() {
      // Implementation for reordering favorites
    }
  }
};

const DashboardHooks = {
  SystemHealthHeatmap: {
    mounted() {
      this.initializeHeatmap();
      this.startRealTimeUpdates();
    },
    
    initializeHeatmap() {
      // D3.js or Canvas-based heatmap
    },
    
    startRealTimeUpdates() {
      setInterval(() => {
        this.updateHeatmapData();
      }, 5000);
    }
  },
  
  RealTimeMetrics: {
    mounted() {
      this.charts = {};
      this.initializeCharts();
      this.subscribeToUpdates();
    },
    
    initializeCharts() {
      // Initialize multiple Chart.js instances
    }
  }
};

// Export combined hooks
window.OperationsHooks = {
  ...window.OperationsHooks,
  ...NavigatorHooks,
  ...DashboardHooks
};
```

### 4.3 Route Integration

#### 4.3.1 Router Extensions
```elixir
# Enhanced router for Navigator/Dashboard
scope "/ops", PrismaticWeb.Ops do
  pipe_through :secure_authenticated_browser
  
  # Enhanced Navigation
  live "/navigator", NavigatorLive, :index
  live "/navigator/search", NavigatorLive, :search
  live "/navigator/favorites", NavigatorLive, :favorites
  live "/navigator/history", NavigatorLive, :history
  
  # Enhanced Dashboard
  live "/dashboard-v2", DashboardLive, :index
  live "/dashboard-v2/health", DashboardLive, :health
  live "/dashboard-v2/incidents", DashboardLive, :incidents
  live "/dashboard-v2/resources", DashboardLive, :resources
  live "/dashboard-v2/compliance", DashboardLive, :compliance
  
  # Existing routes remain unchanged for backwards compatibility
  live "/", OperationsCenterLive, :index  # Legacy
  live "/legacy-dashboard", OpsDashboardLive, :index  # Legacy
end
```

---

## 5. Technical Specifications

### 5.1 Component Hierarchy

```mermaid
graph TD
    A[Ops Root Layout] --> B[Navigator LiveView]
    A --> C[Dashboard LiveView]
    
    B --> D[Command Palette]
    B --> E[Favorites Panel]
    B --> F[Recent Operations]
    B --> G[Quick Actions]
    
    C --> H[System Health Heatmap]
    C --> I[Active Incidents]
    C --> J[KPI Widgets]
    C --> K[Ops Queue Viewer]
    C --> L[Resource Console]
    C --> M[Cost Monitor]
    C --> N[Compliance Panel]
    
    D --> O[Search Results]
    D --> P[Command History]
    
    H --> Q[Health Grid]
    H --> R[Service Details]
    
    I --> S[Incident Cards]
    I --> T[Escalation Panel]
```

### 5.2 Database Requirements

#### 5.2.1 New Tables
```sql
-- User preferences for Navigator
CREATE TABLE ops_user_preferences (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id VARCHAR NOT NULL,
    favorite_operations TEXT[] DEFAULT '{}',
    dashboard_layout JSONB DEFAULT '{}',
    notification_settings JSONB DEFAULT '{}',
    inserted_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- System health tracking
CREATE TABLE ops_system_health (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    service_name VARCHAR NOT NULL,
    health_status VARCHAR CHECK (health_status IN ('healthy', 'warning', 'critical')),
    metrics JSONB DEFAULT '{}',
    last_check TIMESTAMP WITH TIME ZONE,
    inserted_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Incident tracking
CREATE TABLE ops_incidents (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    title VARCHAR NOT NULL,
    description TEXT,
    severity VARCHAR CHECK (severity IN ('low', 'medium', 'high', 'critical')),
    status VARCHAR CHECK (status IN ('open', 'investigating', 'resolved')),
    assigned_to UUID REFERENCES users(id),
    created_by UUID REFERENCES users(id),
    metadata JSONB DEFAULT '{}',
    inserted_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Command history for palette
CREATE TABLE ops_command_history (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id VARCHAR NOT NULL,
    command VARCHAR NOT NULL,
    operation_id VARCHAR,
    executed_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    execution_time_ms INTEGER,
    status VARCHAR
);
```

#### 5.2.2 Indexes for Performance
```sql
-- Navigator performance indexes
CREATE INDEX idx_user_preferences_user_id ON ops_user_preferences(user_id);
CREATE INDEX idx_command_history_user_id ON ops_command_history(user_id);
CREATE INDEX idx_command_history_executed_at ON ops_command_history(executed_at);

-- Dashboard performance indexes  
CREATE INDEX idx_system_health_service_name ON ops_system_health(service_name);
CREATE INDEX idx_system_health_last_check ON ops_system_health(last_check);
CREATE INDEX idx_incidents_status ON ops_incidents(status);
CREATE INDEX idx_incidents_severity ON ops_incidents(severity);

-- Existing table enhancements
CREATE INDEX idx_ops_operations_taxonomy_classification ON ops_operations(taxonomy, classification_level);
CREATE INDEX idx_ops_executions_started_at ON ops_executions(started_at);
CREATE INDEX idx_ops_metrics_recorded_at ON ops_metrics(recorded_at);
```

### 5.3 Performance Specifications

#### 5.3.1 Real-time Update Frequencies
- **Navigator**: Command palette search results < 100ms
- **Dashboard**: System health updates every 5 seconds
- **Metrics**: KPI updates every 30 seconds  
- **Incidents**: Real-time incident broadcasts
- **Resources**: Usage updates every 10 seconds

#### 5.3.2 Caching Strategy
```elixir
# Implement caching for expensive queries
defmodule PrismaticWeb.Ops.Cache do
  use Nebulex.Cache,
    otp_app: :prismatic_web,
    adapter: Nebulex.Adapters.Local
    
  # Cache system health data for 30 seconds
  def get_system_health() do
    get_or_store("system_health", &compute_system_health/0, ttl: :timer.seconds(30))
  end
  
  # Cache KPI data for 5 minutes
  def get_kpi_metrics() do
    get_or_store("kpi_metrics", &compute_kpi_metrics/0, ttl: :timer.minutes(5))
  end
  
  # Cache compliance data for 1 hour
  def get_compliance_data() do
    get_or_store("compliance_data", &compute_compliance_data/0, ttl: :timer.hours(1))
  end
end
```

### 5.4 Security Specifications

#### 5.4.1 RBAC Integration
```elixir
# Enhanced permissions for Navigator/Dashboard
defmodule PrismaticWeb.Accounts.Permissions do
  @permissions %{
    admin: [
      # ... existing permissions ...
      :ops_navigator_full,
      :ops_dashboard_full,
      :ops_system_health_view,
      :ops_incidents_manage,
      :ops_resources_manage,
      :ops_compliance_view
    ],
    analyst: [
      # ... existing permissions ...
      :ops_navigator_limited,
      :ops_dashboard_metrics,
      :ops_system_health_view,
      :ops_incidents_view
    ],
    viewer: [
      # ... existing permissions ...
      :ops_navigator_basic,
      :ops_dashboard_read
    ]
  }
  
  # Navigator-specific permissions
  def can_use_command_palette?(role), do: role in [:admin, :analyst, :agent]
  def can_manage_favorites?(role), do: role in [:admin, :analyst, :agent, :viewer]
  def can_view_execution_history?(role), do: role in [:admin, :analyst, :agent]
  
  # Dashboard-specific permissions  
  def can_view_system_health?(role), do: has_capability?(role, :ops_system_health_view)
  def can_manage_incidents?(role), do: has_capability?(role, :ops_incidents_manage)
  def can_view_resource_allocation?(role), do: role in [:admin, :analyst]
  def can_view_compliance_data?(role), do: has_capability?(role, :ops_compliance_view)
end
```

#### 5.4.2 Data Classification Security
```elixir
# Ensure data is filtered by classification level
defmodule PrismaticWeb.Ops.Security do
  def filter_operations_by_clearance(operations, user) do
    role = get_user_role(user)
    accessible_levels = Permissions.accessible_classification_levels(role)
    
    Enum.filter(operations, fn op ->
      op.classification_level in accessible_levels
    end)
  end
  
  def filter_metrics_by_clearance(metrics, user) do
    role = get_user_role(user)
    accessible_levels = Permissions.accessible_classification_levels(role)
    
    Enum.filter(metrics, fn metric ->
      metric.classification_level in accessible_levels
    end)
  end
end
```

---

## 6. Performance & Security Considerations

### 6.1 Performance Optimization

#### 6.1.1 LiveView Optimization
- **Selective Updates**: Use `phx-update="stream"` for large operation lists
- **Debounced Search**: 300ms debounce on search input to prevent excessive queries
- **Pagination**: Implement virtual scrolling for large datasets
- **Caching**: Cache expensive calculations with TTL-based invalidation

#### 6.1.2 Database Optimization
- **Connection Pooling**: Optimize database connection pools for concurrent users
- **Query Optimization**: Use prepared statements and proper indexing
- **Read Replicas**: Consider read replicas for dashboard queries
- **Materialized Views**: For complex aggregations in dashboard

#### 6.1.3 Real-time Performance
- **PubSub Channels**: Minimize subscription overhead with targeted channels
- **Batch Updates**: Group related updates to reduce message frequency
- **Client-side Caching**: Cache static data in JavaScript to reduce server requests

### 6.2 Security Hardening

#### 6.2.1 Authentication & Authorization
- **Multi-factor Authentication**: Required for privileged operations
- **Session Management**: Secure session handling with proper timeout
- **Role-based Access**: Granular permissions with principle of least privilege
- **Audit Logging**: Comprehensive audit trails for all actions

#### 6.2.2 Data Protection
- **Classification Enforcement**: Strict enforcement of classification levels
- **Data Encryption**: Encrypt sensitive data at rest and in transit
- **PII Protection**: Mask/redact personally identifiable information
- **Cross-site Protection**: CSRF tokens and proper CORS configuration

#### 6.2.3 Operational Security
- **Rate Limiting**: Prevent abuse with request rate limiting
- **Input Validation**: Comprehensive input sanitization and validation
- **Error Handling**: Secure error messages that don't leak information
- **Monitoring**: Security event monitoring and alerting

---

## 7. Implementation Phases

### Phase 1: Navigator Foundation (2 weeks)
1. **Week 1**: Basic Navigator LiveView with search functionality
2. **Week 2**: Command palette, favorites, and recent operations

**Deliverables**:
- [`NavigatorLive`](apps/prismatic_web/lib/prismatic_web/live/ops/navigator_live.ex) with basic functionality
- Command palette with fuzzy search
- Favorites management system
- Recent operations viewer

### Phase 2: Dashboard Core (2 weeks)  
1. **Week 1**: Dashboard structure and system health heatmap
2. **Week 2**: KPI widgets and incidents panel

**Deliverables**:
- [`DashboardLive`](apps/prismatic_web/lib/prismatic_web/live/ops/dashboard_live.ex) with core components
- System health visualization
- Real-time KPI monitoring
- Active incidents management

### Phase 3: Advanced Features (2 weeks)
1. **Week 1**: Resource allocation and cost monitoring
2. **Week 2**: Compliance tracking and advanced visualizations

**Deliverables**:
- Resource allocation console
- Cost and quota monitoring
- Compliance snapshot dashboard
- Enhanced Chart.js integrations

### Phase 4: Integration & Polish (1 week)
1. **Performance optimization and caching**
2. **Security hardening and RBAC integration**
3. **Mobile responsiveness and accessibility**
4. **Documentation and testing**

**Deliverables**:
- Complete Navigator/Dashboard integration
- Performance optimizations
- Security audit and hardening
- Comprehensive documentation

---

## 8. Migration Strategy

### 8.1 Backwards Compatibility
- Maintain existing routes and LiveViews during transition
- Gradual migration with feature flags
- User preference-based opt-in to new interface

### 8.2 Data Migration
```elixir
# Migration script for new tables
defmodule PrismaticWeb.Repo.Migrations.AddNavigatorDashboardTables do
  use Ecto.Migration
  
  def up do
    # Create user preferences table
    create table(:ops_user_preferences, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :user_id, :string, null: false
      add :favorite_operations, {:array, :string}, default: []
      add :dashboard_layout, :map, default: %{}
      add :notification_settings, :map, default: %{}
      
      timestamps(type: :utc_datetime_usec)
    end
    
    # Add indexes and constraints...
  end
  
  def down do
    drop table(:ops_user_preferences)
    # ... other rollback operations
  end
end
```

### 8.3 Feature Toggle Strategy
```elixir
# Feature flag implementation
defmodule PrismaticWeb.FeatureFlags do
  def navigator_enabled?(user) do
    # Check user preferences or admin configuration
    get_user_feature_flag(user, :ops_navigator_v2) || 
      Application.get_env(:prismatic_web, :enable_ops_navigator_v2, false)
  end
  
  def dashboard_v2_enabled?(user) do
    get_user_feature_flag(user, :ops_dashboard_v2) ||
      Application.get_env(:prismatic_web, :enable_ops_dashboard_v2, false)
  end
end
```

---

## 9. Testing Strategy

### 9.1 Unit Testing
```elixir
# Test coverage for core functionality
defmodule PrismaticWeb.Ops.NavigatorTest do
  use PrismaticWeb.ConnCase
  
  describe "search_operations/2" do
    test "returns fuzzy search results" do
      # Test fuzzy search functionality
    end
    
    test "filters by user permissions" do
      # Test RBAC integration
    end
  end
  
  describe "manage_favorites/3" do
    test "adds operation to favorites" do
      # Test favorites management
    end
  end
end
```

### 9.2 Integration Testing
```elixir
# LiveView integration tests
defmodule PrismaticWeb.Ops.NavigatorLiveTest do
  use PrismaticWeb.ConnCase
  import Phoenix.LiveViewTest
  
  test "navigator renders correctly", %{conn: conn} do
    {:ok, view, html} = live(conn, "/ops/navigator")
    
    assert html =~ "Operations Navigator"
    assert has_element?(view, "#command-palette")
    assert has_element?(view, "#favorites-panel")
  end
  
  test "command palette search works", %{conn: conn} do
    {:ok, view, _html} = live(conn, "/ops/navigator")
    
    view
    |> form("#search-form", search: %{query: "health"})
    |> render_change()
    
    assert has_element?(view, "[data-operation-id='dash_001']")
  end
end
```

### 9.3 Performance Testing
```elixir
# Load testing for real-time updates
defmodule PrismaticWeb.Ops.PerformanceTest do
  use ExUnit.Case
  
  test "dashboard handles concurrent users" do
    # Simulate multiple concurrent dashboard users
    tasks = for i <- 1..100 do
      Task.async(fn ->
        # Connect to dashboard and measure response times
      end)
    end
    
    results = Task.await_many(tasks, 10_000)
    # Assert performance requirements
  end
end
```

---

## 10. Conclusion

This comprehensive architectural design provides a robust foundation for implementing the Operations Navigation UI components and Real-time Dashboard. The design leverages the existing 90-operation backend system while introducing modern, intuitive interfaces for operational oversight.

### Key Architectural Benefits:

1. **Seamless Integration**: Builds upon existing [`PrismaticWeb.Ops`](apps/prismatic_web/lib/prismatic_web/ops.ex:1) infrastructure
2. **Real-time Capabilities**: Leverages existing [`PubSub`](apps/prismatic_web/lib/prismatic_web/ops/pubsub.ex:1) system for live updates  
3. **Security-First**: Integrates with existing [`RBAC`](apps/prismatic_web/lib/prismatic_web/plugs/rbac.ex:1) and [`Permissions`](apps/prismatic_web/lib/prismatic_web/accounts/permissions.ex:1) systems
4. **Performance Optimized**: Implements caching, pagination, and efficient real-time updates
5. **Backwards Compatible**: Maintains existing functionality while introducing new features

### Next Steps for Implementation:

1. **Frontend Specialists** can use this architectural document to implement the Navigator and Dashboard LiveViews
2. **Backend Engineers** can extend the existing Ops context with the specified functions
3. **DevOps Teams** can prepare the database migrations and infrastructure requirements
4. **Security Teams** can review and validate the RBAC integration approach

The architecture ensures scalability, maintainability, and security while providing an exceptional user experience for operational oversight and management.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
