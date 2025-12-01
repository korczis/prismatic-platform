defmodule PrismaticWeb.Ops.OperationsDashboardLive do
  @moduledoc """
  Operations Dashboard LiveView - Comprehensive real-time monitoring dashboard.

  Features:
  - System Health Heatmap with color-coded service status
  - Active Incidents Panel with SLA tracking and escalation
  - KPI Widgets with trend visualizations (ops/sec, success rate, latency)
  - Ops Queue Viewer with drag-and-drop reordering
  - Resource Allocation Console (CPU, Memory, Storage)
  - Cost & Quota Monitor with budget tracking
  - Compliance Snapshot Dashboard with RBAC compliance
  - Real-time updates via PubSub
  - Responsive design with Flowbite components
  """

  use PrismaticWeb, :live_view

  alias Phoenix.LiveView.Socket

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    if connected?(socket) do
      # Subscribe to real-time updates
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "ops:system_health")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "ops:incidents")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "ops:metrics")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "ops:queue")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "ops:resources")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "ops:audit_events")

      # Start periodic refresh for real-time updates
      schedule_periodic_refresh()
    end

    # Test user (following Navigator pattern)
    user = %{
      id: "test_user_id",
      email: "test@example.com",
      name: "Tomas Korcak",
      role: "admin",
      clearance_level: "top_secret"
    }

    socket =
      socket
      |> assign(:current_user, user)
      |> assign(:page_title, "Operations Dashboard")
      |> assign(:loading, false)
      |> assign(:dashboard_view, :overview)
      |> assign(:auto_refresh, true)
      |> assign(:refresh_interval, 5000)
      |> assign(:last_updated, DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second))
      |> load_dashboard_data()

    {:ok, socket}
  end

  @impl true
  @spec handle_params(term(), term(), term()) :: term()
  def handle_params(params, _url, socket) do
    view =
      case Map.get(params, "view") do
        nil ->
          :overview

        view when view in ["overview", "health", "incidents", "metrics", "queue", "resources", "compliance"] ->
          # Safe: guard validates against whitelist, using to_existing_atom for compliance
          String.to_existing_atom(view)

        _ ->
          :overview
      end

    socket = assign(socket, :dashboard_view, view)
    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("toggle_auto_refresh", _params, socket) do
    new_state = !socket.assigns.auto_refresh
    {:noreply, assign(socket, :auto_refresh, new_state)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("set_refresh_interval", %{"interval" => interval}, socket) do
    interval_ms = String.to_integer(interval) * 1000
    {:noreply, assign(socket, :refresh_interval, interval_ms)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("refresh_dashboard", _params, socket) do
    socket =
      socket
      |> assign(:loading, true)
      |> load_dashboard_data()
      |> assign(:loading, false)
      |> assign(:last_updated, DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second))

    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("acknowledge_incident", %{"incident_id" => incident_id}, socket) do
    case acknowledge_incident(socket.assigns.current_user, incident_id) do
      {:ok, updated_incident} ->
        # Update incidents list
        incidents = update_incident_in_list(socket.assigns.active_incidents, updated_incident)

        socket =
          socket
          |> assign(:active_incidents, incidents)
          |> put_flash(:info, "🔒 Incident acknowledged")

        {:noreply, socket}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "❌ Failed to acknowledge incident: #{reason}")}
    end
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("escalate_incident", %{"incident_id" => incident_id}, socket) do
    case escalate_incident(socket.assigns.current_user, incident_id) do
      {:ok, updated_incident} ->
        incidents = update_incident_in_list(socket.assigns.active_incidents, updated_incident)

        socket =
          socket
          |> assign(:active_incidents, incidents)
          |> put_flash(:info, "⚡ Incident escalated")

        {:noreply, socket}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "❌ Failed to escalate incident: #{reason}")}
    end
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("resolve_incident", %{"incident_id" => incident_id}, socket) do
    case resolve_incident(socket.assigns.current_user, incident_id) do
      {:ok, _resolved_incident} ->
        # Remove from active incidents
        incidents = Enum.reject(socket.assigns.active_incidents, &(&1.id == incident_id))

        socket =
          socket
          |> assign(:active_incidents, incidents)
          |> put_flash(:info, "✅ Incident resolved")

        {:noreply, socket}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "❌ Failed to resolve incident: #{reason}")}
    end
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("pause_queue", _params, socket) do
    case pause_operations_queue(socket.assigns.current_user) do
      {:ok, _queue} ->
        socket =
          socket
          |> assign(:queue_status, :paused)
          |> put_flash(:info, "⏸️ Operations queue paused")

        {:noreply, socket}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "❌ Failed to pause queue: #{reason}")}
    end
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("resume_queue", _params, socket) do
    case resume_operations_queue(socket.assigns.current_user) do
      {:ok, _queue} ->
        socket =
          socket
          |> assign(:queue_status, :active)
          |> put_flash(:info, "▶️ Operations queue resumed")

        {:noreply, socket}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "❌ Failed to resume queue: #{reason}")}
    end
  end

  @impl true
  @spec handle_event(String.t(), map(), Socket.t()) :: {:noreply, Socket.t()}
  def handle_event("reorder_queue", %{"old_index" => old_idx, "new_index" => new_idx}, socket) do
    case reorder_queue_item(socket.assigns.current_user, old_idx, new_idx) do
      {:ok, updated_queue} ->
        socket =
          socket
          |> assign(:ops_queue, updated_queue)
          |> put_flash(:info, "🔄 Queue reordered")

        {:noreply, socket}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "❌ Failed to reorder queue: #{reason}")}
    end
  end

  # Real-time updates via PubSub
  @impl true
  def handle_info({:system_health_updated, health_data}, socket) do
    socket =
      socket
      |> assign(:system_health, health_data)
      |> assign(:last_updated, DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second))

    {:noreply, socket}
  end

  @impl true
  def handle_info({:incident_created, incident}, socket) do
    incidents = [incident | socket.assigns.active_incidents]

    socket =
      socket
      |> assign(:active_incidents, incidents)
      |> put_flash(:error, "🚨 New incident: #{incident.title}")

    {:noreply, socket}
  end

  @impl true
  def handle_info({:incident_updated, incident}, socket) do
    incidents = update_incident_in_list(socket.assigns.active_incidents, incident)
    socket = assign(socket, :active_incidents, incidents)
    {:noreply, socket}
  end

  @impl true
  def handle_info({:metrics_updated, metrics}, socket) do
    socket =
      socket
      |> assign(:kpi_metrics, metrics)
      |> assign(:last_updated, DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second))

    {:noreply, socket}
  end

  @impl true
  def handle_info({:queue_updated, queue}, socket) do
    socket = assign(socket, :ops_queue, queue)
    {:noreply, socket}
  end

  @impl true
  def handle_info({:resources_updated, resources}, socket) do
    socket = assign(socket, :resource_usage, resources)
    {:noreply, socket}
  end

  @impl true
  def handle_info({:audit_event, event}, socket) do
    events = [event | Enum.take(socket.assigns.recent_audit_events, 49)]
    socket = assign(socket, :recent_audit_events, events)
    {:noreply, socket}
  end

  @impl true
  def handle_info(:refresh_dashboard, socket) do
    if socket.assigns.auto_refresh do
      schedule_periodic_refresh()

      socket =
        socket
        |> load_dashboard_data()
        |> assign(:last_updated, DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second))

      {:noreply, socket}
    else
      {:noreply, socket}
    end
  end

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash} current_scope={assigns[:current_scope]} current_user={@current_user}>
      <div class="min-h-screen bg-gradient-to-br from-slate-50 to-blue-50 dark:from-gray-900 dark:to-slate-900">
        <!-- Header with Real-time Status -->
        <div class="bg-white dark:bg-gray-800 shadow-lg border-b border-gray-200 dark:border-gray-700">
          <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8">
            <div class="flex items-center justify-between h-16">
              <div class="flex items-center space-x-4">
                <.link
                  navigate="/ops"
                  class="text-gray-500 hover:text-gray-700 dark:text-gray-400 dark:hover:text-gray-200"
                >
                  <.icon name="hero-arrow-left" class="h-5 w-5" />
                </.link>
                <div class="flex items-center space-x-3">
                  <.icon
                    name="hero-chart-bar-square"
                    class="h-8 w-8 text-blue-600 dark:text-blue-400"
                  />
                  <h1 class="text-2xl font-bold text-gray-900 dark:text-white">
                    Operations Dashboard
                  </h1>
                  <div class="flex items-center space-x-2">
                    <div class={[
                      "w-3 h-3 rounded-full",
                      if(@auto_refresh, do: "bg-green-500 animate-pulse", else: "bg-gray-400")
                    ]}>
                    </div>
                    <span class="text-sm text-gray-500 dark:text-gray-400">
                      {if @auto_refresh, do: "Live", else: "Paused"}
                    </span>
                  </div>
                </div>
              </div>
              
    <!-- Dashboard Controls -->
              <div class="flex items-center space-x-4">
                <div class="text-xs text-gray-500 dark:text-gray-400">
                  Last updated: {format_datetime(@last_updated)}
                </div>

                <button
                  phx-click="toggle_auto_refresh"
                  class={[
                    "inline-flex items-center px-3 py-2 border text-sm font-medium rounded-md transition-colors",
                    if(@auto_refresh,
                      do:
                        "border-green-300 text-green-700 bg-green-50 hover:bg-green-100 dark:bg-green-900 dark:text-green-200 dark:border-green-700",
                      else:
                        "border-gray-300 text-gray-700 bg-gray-50 hover:bg-gray-100 dark:bg-gray-700 dark:text-gray-300 dark:border-gray-600"
                    )
                  ]}
                >
                  <.icon
                    name={if @auto_refresh, do: "hero-pause", else: "hero-play"}
                    class="h-4 w-4 mr-2"
                  />
                  {if @auto_refresh, do: "Pause", else: "Resume"}
                </button>

                <button
                  phx-click="refresh_dashboard"
                  class="inline-flex items-center px-3 py-2 border border-transparent text-sm font-medium rounded-md text-white bg-blue-600 hover:bg-blue-700 dark:bg-blue-500 dark:hover:bg-blue-600"
                >
                  <.icon name="hero-arrow-path" class="h-4 w-4 mr-2" /> Refresh
                </button>
              </div>
            </div>
          </div>
        </div>

        <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-8">
          <!-- Dashboard Grid Layout -->
          <div class="grid grid-cols-1 lg:grid-cols-12 gap-6">
            <!-- Top Row: System Health + Active Incidents -->
            <div class="lg:col-span-8">
              <.system_health_heatmap system_health={@system_health} />
            </div>
            <div class="lg:col-span-4">
              <.active_incidents_panel
                incidents={@active_incidents}
                current_user={@current_user}
              />
            </div>
            
    <!-- Second Row: KPI Widgets -->
            <div class="lg:col-span-12">
              <.kpi_widgets_row kpi_metrics={@kpi_metrics} />
            </div>
            
    <!-- Third Row: Queue Viewer + Resource Console -->
            <div class="lg:col-span-6">
              <.ops_queue_viewer
                queue={@ops_queue}
                queue_status={@queue_status}
                current_user={@current_user}
              />
            </div>
            <div class="lg:col-span-6">
              <.resource_allocation_console
                resource_usage={@resource_usage}
                active_operations={@active_operations_by_category}
              />
            </div>
            
    <!-- Bottom Row: Cost Monitor + Compliance -->
            <div class="lg:col-span-6">
              <.cost_quota_monitor
                cost_data={@cost_data}
                current_user={@current_user}
              />
            </div>
            <div class="lg:col-span-6">
              <.compliance_snapshot
                compliance_data={@compliance_data}
                recent_events={@recent_audit_events}
              />
            </div>
          </div>
        </div>
      </div>
    </Layouts.app>
    """
  end

  # Dashboard Component: System Health Heatmap
  defp system_health_heatmap(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-800 rounded-lg shadow-lg border border-gray-200 dark:border-gray-700 h-full">
      <div class="p-6">
        <div class="flex items-center justify-between mb-6">
          <h3 class="text-lg font-semibold text-gray-900 dark:text-white flex items-center">
            <.icon name="hero-heart" class="h-5 w-5 mr-2 text-red-500" /> System Health Heatmap
          </h3>
          <div class="flex space-x-2">
            <div class="flex items-center space-x-1">
              <div class="w-3 h-3 bg-green-500 rounded"></div>
              <span class="text-xs text-gray-600 dark:text-gray-400">Healthy</span>
            </div>
            <div class="flex items-center space-x-1">
              <div class="w-3 h-3 bg-yellow-500 rounded"></div>
              <span class="text-xs text-gray-600 dark:text-gray-400">Warning</span>
            </div>
            <div class="flex items-center space-x-1">
              <div class="w-3 h-3 bg-red-500 rounded"></div>
              <span class="text-xs text-gray-600 dark:text-gray-400">Critical</span>
            </div>
          </div>
        </div>
        
    <!-- Health Heatmap Grid -->
        <div
          id="health-heatmap"
          phx-hook="SystemHealthHeatmap"
          class="grid grid-cols-8 gap-2 mb-6"
        >
          <%= for {service, status} <- @system_health do %>
            <div
              class={[
                "w-12 h-12 rounded-lg border-2 border-white dark:border-gray-700 cursor-pointer transition-all duration-200 hover:scale-105",
                health_status_color(status.health)
              ]}
              title={"#{service}: #{status.health}"}
              data-service={service}
              data-health={status.health}
              data-metrics={Jason.encode!(status.metrics || %{})}
            >
              <div class="w-full h-full flex items-center justify-center">
                <.icon
                  name={service_icon(service)}
                  class="h-6 w-6 text-white"
                />
              </div>
            </div>
          <% end %>
        </div>
        
    <!-- Health Summary Stats -->
        <div class="grid grid-cols-3 gap-4 pt-4 border-t border-gray-200 dark:border-gray-600">
          <div class="text-center">
            <div class="text-2xl font-bold text-green-600">
              {@system_health |> Enum.count(fn {_, s} -> s.health == :healthy end)}
            </div>
            <div class="text-sm text-gray-500 dark:text-gray-400">Healthy Services</div>
          </div>
          <div class="text-center">
            <div class="text-2xl font-bold text-yellow-600">
              {@system_health |> Enum.count(fn {_, s} -> s.health == :warning end)}
            </div>
            <div class="text-sm text-gray-500 dark:text-gray-400">Warning Services</div>
          </div>
          <div class="text-center">
            <div class="text-2xl font-bold text-red-600">
              {@system_health |> Enum.count(fn {_, s} -> s.health == :critical end)}
            </div>
            <div class="text-sm text-gray-500 dark:text-gray-400">Critical Services</div>
          </div>
        </div>
      </div>
    </div>
    """
  end

  # Dashboard Component: Active Incidents Panel
  defp active_incidents_panel(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-800 rounded-lg shadow-lg border border-gray-200 dark:border-gray-700 h-full">
      <div class="p-6">
        <div class="flex items-center justify-between mb-6">
          <h3 class="text-lg font-semibold text-gray-900 dark:text-white flex items-center">
            <.icon name="hero-exclamation-triangle" class="h-5 w-5 mr-2 text-red-600" /> Active Incidents
          </h3>
          <span class={[
            "px-3 py-1 text-xs font-medium rounded-full",
            if(length(@incidents) > 0,
              do: "bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-200",
              else: "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-200"
            )
          ]}>
            {length(@incidents)} Active
          </span>
        </div>

        <div class="space-y-4 max-h-80 overflow-y-auto">
          <%= if @incidents != [] do %>
            <%= for incident <- @incidents do %>
              <.incident_card incident={incident} current_user={@current_user} />
            <% end %>
          <% else %>
            <div class="text-center py-8">
              <.icon name="hero-check-circle" class="h-12 w-12 mx-auto mb-4 text-green-500" />
              <p class="text-gray-500 dark:text-gray-400">No active incidents</p>
              <p class="text-sm text-gray-400 dark:text-gray-500 mt-1">All systems operational</p>
            </div>
          <% end %>
        </div>
      </div>
    </div>
    """
  end

  # Dashboard Component: KPI Widgets Row
  defp kpi_widgets_row(assigns) do
    ~H"""
    <div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-4 gap-6">
      <%= for kpi <- @kpi_metrics do %>
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow-lg border border-gray-200 dark:border-gray-700 p-6">
          <div class="flex items-center justify-between">
            <div>
              <p class="text-sm font-medium text-gray-600 dark:text-gray-400">{kpi.label}</p>
              <p class="text-2xl font-bold text-gray-900 dark:text-white">{format_kpi_value(kpi)}</p>
            </div>
            <div class={["p-3 rounded-full", kpi_background_color(kpi.trend)]}>
              <.icon name={kpi.icon} class="h-6 w-6 text-white" />
            </div>
          </div>

          <div class="mt-4 flex items-center">
            <.trend_indicator trend={kpi.trend} />
            <span class="text-sm text-gray-600 dark:text-gray-400 ml-2">
              {kpi.change_description}
            </span>
          </div>
          
    <!-- Mini Chart for KPI Trend -->
          <div class="mt-4">
            <canvas
              id={"kpi-chart-#{kpi.id}"}
              phx-hook="KPITrendChart"
              data-kpi-id={kpi.id}
              data-trend-data={Jason.encode!(kpi.trend_data || [])}
              class="w-full h-16"
            >
            </canvas>
          </div>
        </div>
      <% end %>
    </div>
    """
  end

  # Dashboard Component: Operations Queue Viewer
  defp ops_queue_viewer(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-800 rounded-lg shadow-lg border border-gray-200 dark:border-gray-700">
      <div class="p-6">
        <div class="flex items-center justify-between mb-6">
          <h3 class="text-lg font-semibold text-gray-900 dark:text-white flex items-center">
            <.icon name="hero-queue-list" class="h-5 w-5 mr-2 text-blue-600" /> Operations Queue
          </h3>
          <div class="flex items-center space-x-3">
            <span class={[
              "px-3 py-1 text-xs font-medium rounded-full",
              queue_status_color(@queue_status)
            ]}>
              {String.capitalize(to_string(@queue_status))}
            </span>
            <button
              phx-click={if @queue_status == :active, do: "pause_queue", else: "resume_queue"}
              class="p-2 text-gray-400 hover:text-gray-600 dark:hover:text-gray-300"
            >
              <.icon
                name={if @queue_status == :active, do: "hero-pause", else: "hero-play"}
                class="h-4 w-4"
              />
            </button>
          </div>
        </div>

        <div
          id="ops-queue"
          phx-hook="OpsQueueManager"
          class="space-y-3 max-h-96 overflow-y-auto"
        >
          <%= for {operation, index} <- Enum.with_index(@queue) do %>
            <div
              class="flex items-center justify-between p-4 bg-gray-50 dark:bg-gray-700 rounded-lg border-l-4 border-blue-500"
              data-operation-id={operation.id}
              data-index={index}
              draggable="true"
            >
              <div class="flex items-center space-x-3">
                <div class="text-sm font-mono text-gray-500 dark:text-gray-400">
                  #{index + 1}
                </div>
                <.icon name={operation.icon} class="h-5 w-5 text-blue-600 dark:text-blue-400" />
                <div>
                  <div class="font-medium text-gray-900 dark:text-white">{operation.name}</div>
                  <div class="text-sm text-gray-500 dark:text-gray-400">{operation.description}</div>
                </div>
              </div>

              <div class="flex items-center space-x-3">
                <.operation_status_badge status={operation.status} />
                <div class="text-xs text-gray-500 dark:text-gray-400">
                  ETA: {operation.estimated_duration || "~"}
                </div>
                <.icon name="hero-bars-3" class="h-4 w-4 text-gray-400 cursor-move" />
              </div>
            </div>
          <% end %>
        </div>
      </div>
    </div>
    """
  end

  # Dashboard Component: Resource Allocation Console
  defp resource_allocation_console(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-800 rounded-lg shadow-lg border border-gray-200 dark:border-gray-700">
      <div class="p-6">
        <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-6 flex items-center">
          <.icon name="hero-cpu-chip" class="h-5 w-5 mr-2 text-purple-600" /> Resource Allocation
        </h3>

        <div class="space-y-6">
          <!-- CPU Allocation -->
          <div>
            <div class="flex justify-between mb-2">
              <span class="text-sm font-medium text-gray-700 dark:text-gray-300">CPU Usage</span>
              <span class="text-sm text-gray-500 dark:text-gray-400">
                {format_percentage(@resource_usage.cpu_percentage)}%
              </span>
            </div>
            <div class="w-full bg-gray-200 dark:bg-gray-600 rounded-full h-3">
              <div
                class="bg-blue-600 h-3 rounded-full transition-all duration-300"
                style={"width: #{@resource_usage.cpu_percentage}%"}
              >
              </div>
            </div>
          </div>
          
    <!-- Memory Allocation -->
          <div>
            <div class="flex justify-between mb-2">
              <span class="text-sm font-medium text-gray-700 dark:text-gray-300">Memory Usage</span>
              <span class="text-sm text-gray-500 dark:text-gray-400">
                {format_bytes(@resource_usage.memory_used)} / {format_bytes(@resource_usage.memory_total)}
              </span>
            </div>
            <div class="w-full bg-gray-200 dark:bg-gray-600 rounded-full h-3">
              <div
                class="bg-green-600 h-3 rounded-full transition-all duration-300"
                style={"width: #{@resource_usage.memory_percentage}%"}
              >
              </div>
            </div>
          </div>
          
    <!-- Storage Usage -->
          <div>
            <div class="flex justify-between mb-2">
              <span class="text-sm font-medium text-gray-700 dark:text-gray-300">Storage Usage</span>
              <span class="text-sm text-gray-500 dark:text-gray-400">
                {format_percentage(@resource_usage.storage_percentage)}%
              </span>
            </div>
            <div class="w-full bg-gray-200 dark:bg-gray-600 rounded-full h-3">
              <div
                class="bg-yellow-600 h-3 rounded-full transition-all duration-300"
                style={"width: #{@resource_usage.storage_percentage}%"}
              >
              </div>
            </div>
          </div>
          
    <!-- Resource Allocation Chart -->
          <div class="mt-6">
            <h4 class="text-sm font-medium text-gray-700 dark:text-gray-300 mb-3">
              Resource Distribution
            </h4>
            <canvas
              id="resource-allocation-chart"
              phx-hook="ResourceAllocationChart"
              data-resources={Jason.encode!(@resource_usage)}
              class="w-full h-48"
            >
            </canvas>
          </div>
          
    <!-- Active Operations by Category -->
          <div>
            <h4 class="text-sm font-medium text-gray-700 dark:text-gray-300 mb-3">
              Active Operations by Category
            </h4>
            <div class="grid grid-cols-2 gap-3">
              <%= for {category, count} <- @active_operations do %>
                <div class="text-center p-3 bg-gray-50 dark:bg-gray-700 rounded-lg">
                  <div class="text-lg font-bold text-gray-900 dark:text-white">{count}</div>
                  <div class="text-xs text-gray-500 dark:text-gray-400">
                    {category |> to_string() |> String.replace("_", " ") |> String.capitalize()}
                  </div>
                </div>
              <% end %>
            </div>
          </div>
        </div>
      </div>
    </div>
    """
  end

  # Dashboard Component: Cost & Quota Monitor
  defp cost_quota_monitor(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-800 rounded-lg shadow-lg border border-gray-200 dark:border-gray-700">
      <div class="p-6">
        <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-6 flex items-center">
          <.icon name="hero-currency-dollar" class="h-5 w-5 mr-2 text-green-600" /> Cost & Quota Monitor
        </h3>
        
    <!-- Budget Overview -->
        <div class="mb-6">
          <div class="flex justify-between mb-2">
            <span class="text-sm font-medium text-gray-700 dark:text-gray-300">Monthly Budget</span>
            <span class="text-sm text-gray-500 dark:text-gray-400">
              ${@cost_data.current_spend} / ${@cost_data.budget_limit}
            </span>
          </div>
          <div class="w-full bg-gray-200 dark:bg-gray-600 rounded-full h-4">
            <div
              class={[
                "h-4 rounded-full transition-all duration-300",
                budget_usage_color(@cost_data.usage_percentage)
              ]}
              style={"width: #{min(@cost_data.usage_percentage, 100)}%"}
            >
            </div>
          </div>

          <%= if @cost_data.usage_percentage > 80 do %>
            <div class="mt-3 p-3 bg-yellow-50 dark:bg-yellow-900 border border-yellow-200 dark:border-yellow-700 rounded-lg">
              <div class="flex items-start">
                <.icon name="hero-exclamation-triangle" class="h-5 w-5 text-yellow-600 mt-0.5 mr-3" />
                <div>
                  <p class="text-sm font-medium text-yellow-800 dark:text-yellow-200">
                    Budget Alert
                  </p>
                  <p class="text-xs text-yellow-700 dark:text-yellow-300 mt-1">
                    You've used {format_percentage(@cost_data.usage_percentage)}% of your monthly budget
                  </p>
                </div>
              </div>
            </div>
          <% end %>
        </div>
        
    <!-- Cost Breakdown Chart -->
        <div class="mb-6">
          <h4 class="text-sm font-medium text-gray-700 dark:text-gray-300 mb-3">Cost Breakdown</h4>
          <canvas
            id="cost-breakdown-chart"
            phx-hook="CostTrendChart"
            data-cost-data={Jason.encode!(@cost_data.spend_by_category)}
            class="w-full h-40"
          >
          </canvas>
        </div>
        
    <!-- Quota Usage -->
        <div>
          <h4 class="text-sm font-medium text-gray-700 dark:text-gray-300 mb-3">Quota Usage</h4>
          <div class="grid grid-cols-2 gap-4">
            <%= for {quota_type, usage} <- @cost_data.quota_usage do %>
              <div class="p-3 bg-gray-50 dark:bg-gray-700 rounded-lg">
                <div class="flex items-center justify-between mb-2">
                  <span class="text-sm font-medium text-gray-700 dark:text-gray-300">
                    {quota_type |> to_string() |> String.capitalize()}
                  </span>
                  <span class="text-xs text-gray-500 dark:text-gray-400">
                    {format_percentage(usage.percentage)}%
                  </span>
                </div>
                <div class="w-full bg-gray-200 dark:bg-gray-600 rounded-full h-2">
                  <div
                    class={[
                      "h-2 rounded-full transition-all duration-300",
                      quota_usage_color(usage.percentage)
                    ]}
                    style={"width: #{usage.percentage}%"}
                  >
                  </div>
                </div>
                <div class="text-xs text-gray-500 dark:text-gray-400 mt-1">
                  {usage.used} / {usage.limit}
                </div>
              </div>
            <% end %>
          </div>
        </div>
      </div>
    </div>
    """
  end

  # Dashboard Component: Compliance Snapshot
  defp compliance_snapshot(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-800 rounded-lg shadow-lg border border-gray-200 dark:border-gray-700">
      <div class="p-6">
        <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-6 flex items-center">
          <.icon name="hero-shield-check" class="h-5 w-5 mr-2 text-green-600" /> Compliance Snapshot
        </h3>
        
    <!-- Overall Compliance Score -->
        <div class="text-center p-6 bg-gray-50 dark:bg-gray-700 rounded-lg mb-6">
          <div class="text-4xl font-bold text-green-600">{@compliance_data.overall_score}%</div>
          <div class="text-sm text-gray-600 dark:text-gray-400">Overall Compliance Score</div>
          <canvas
            id="compliance-gauge"
            phx-hook="ComplianceGauge"
            data-score={@compliance_data.overall_score}
            class="w-full h-24 mt-3"
          >
          </canvas>
        </div>
        
    <!-- Compliance Categories -->
        <div class="space-y-3 mb-6">
          <%= for category <- @compliance_data.categories do %>
            <div class="flex items-center justify-between p-3 border border-gray-200 dark:border-gray-600 rounded-lg">
              <div class="flex items-center space-x-3">
                <.compliance_status_icon status={category.status} />
                <div>
                  <div class="font-medium text-gray-900 dark:text-white">{category.name}</div>
                  <div class="text-sm text-gray-500 dark:text-gray-400">{category.description}</div>
                </div>
              </div>
              <div class="text-right">
                <div class="text-sm font-medium text-gray-900 dark:text-white">{category.score}%</div>
                <div class="text-xs text-gray-500 dark:text-gray-400">{category.last_audit}</div>
              </div>
            </div>
          <% end %>
        </div>
        
    <!-- Recent Audit Events -->
        <div>
          <h4 class="text-sm font-medium text-gray-700 dark:text-gray-300 mb-3">
            Recent Audit Events
          </h4>
          <div class="space-y-2 max-h-40 overflow-y-auto">
            <%= for event <- Enum.take(@recent_events, 5) do %>
              <div class="flex items-center justify-between p-2 bg-gray-50 dark:bg-gray-700 rounded">
                <div class="flex items-center space-x-2">
                  <.audit_event_icon type={event.event_type} />
                  <span class="text-sm text-gray-700 dark:text-gray-300">{event.description}</span>
                </div>
                <span class="text-xs text-gray-500 dark:text-gray-400">
                  {format_relative_time(event.timestamp)}
                </span>
              </div>
            <% end %>
          </div>
        </div>
      </div>
    </div>
    """
  end

  # Helper Components
  defp incident_card(assigns) do
    ~H"""
    <div class={[
      "border rounded-lg p-4 transition-all duration-200",
      incident_border_color(@incident.severity)
    ]}>
      <div class="flex items-start justify-between mb-3">
        <div class="flex-1">
          <div class="flex items-center space-x-2 mb-2">
            <.severity_badge severity={@incident.severity} />
            <span class="text-xs text-gray-500 dark:text-gray-400">#{@incident.id}</span>
          </div>
          <h4 class="font-medium text-gray-900 dark:text-white text-sm">{@incident.title}</h4>
          <p class="text-xs text-gray-600 dark:text-gray-400 mt-1">{@incident.description}</p>
        </div>
        <div class="text-xs text-gray-500 dark:text-gray-400">
          {format_relative_time(@incident.created_at)}
        </div>
      </div>
      
    <!-- SLA Countdown -->
      <%= if @incident.sla_deadline do %>
        <div class="mb-3">
          <div class="flex items-center justify-between text-xs">
            <span class="text-gray-500 dark:text-gray-400">SLA Deadline:</span>
            <span class={[
              "font-medium",
              sla_status_color(@incident.sla_status)
            ]}>
              {format_sla_countdown(@incident.sla_deadline)}
            </span>
          </div>
          <div class="w-full bg-gray-200 dark:bg-gray-600 rounded-full h-1 mt-1">
            <div
              class={[
                "h-1 rounded-full transition-all duration-300",
                sla_progress_color(@incident.sla_status)
              ]}
              style={"width: #{@incident.sla_progress}%"}
            >
            </div>
          </div>
        </div>
      <% end %>
      
    <!-- Action Buttons -->
      <div class="flex items-center justify-end space-x-2">
        <button
          phx-click="acknowledge_incident"
          phx-value-incident_id={@incident.id}
          class="px-2 py-1 text-xs bg-blue-100 text-blue-800 rounded hover:bg-blue-200 dark:bg-blue-900 dark:text-blue-200"
        >
          Acknowledge
        </button>
        <button
          phx-click="escalate_incident"
          phx-value-incident_id={@incident.id}
          class="px-2 py-1 text-xs bg-yellow-100 text-yellow-800 rounded hover:bg-yellow-200 dark:bg-yellow-900 dark:text-yellow-200"
        >
          Escalate
        </button>
        <button
          phx-click="resolve_incident"
          phx-value-incident_id={@incident.id}
          class="px-2 py-1 text-xs bg-green-100 text-green-800 rounded hover:bg-green-200 dark:bg-green-900 dark:text-green-200"
        >
          Resolve
        </button>
      </div>
    </div>
    """
  end

  defp severity_badge(assigns) do
    ~H"""
    <span class={[
      "inline-flex items-center px-2 py-0.5 rounded-full text-xs font-medium",
      case @severity do
        :critical -> "bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-200"
        :high -> "bg-orange-100 text-orange-800 dark:bg-orange-900 dark:text-orange-200"
        :medium -> "bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-200"
        :low -> "bg-blue-100 text-blue-800 dark:bg-blue-900 dark:text-blue-200"
        _ -> "bg-gray-100 text-gray-800 dark:bg-gray-900 dark:text-gray-200"
      end
    ]}>
      <.icon name={severity_icon(@severity)} class="h-3 w-3 mr-1" />
      {String.capitalize(to_string(@severity))}
    </span>
    """
  end

  defp operation_status_badge(assigns) do
    ~H"""
    <span class={[
      "inline-flex items-center px-2 py-0.5 rounded-full text-xs font-medium",
      case @status do
        :completed ->
          "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-200"

        :in_progress ->
          "bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-200 animate-pulse"

        :failed ->
          "bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-200"

        :pending ->
          "bg-gray-100 text-gray-800 dark:bg-gray-900 dark:text-gray-200"

        _ ->
          "bg-gray-100 text-gray-800 dark:bg-gray-900 dark:text-gray-200"
      end
    ]}>
      {String.capitalize(to_string(@status))}
    </span>
    """
  end

  defp trend_indicator(assigns) do
    ~H"""
    <div class={[
      "flex items-center space-x-1",
      case @trend do
        :up -> "text-green-600"
        :down -> "text-red-600"
        :stable -> "text-gray-500"
        _ -> "text-gray-500"
      end
    ]}>
      <.icon
        name={
          case @trend do
            :up -> "hero-arrow-trending-up"
            :down -> "hero-arrow-trending-down"
            :stable -> "hero-minus"
            _ -> "hero-minus"
          end
        }
        class="h-4 w-4"
      />
    </div>
    """
  end

  defp compliance_status_icon(assigns) do
    color_class =
      case assigns.status do
        :compliant -> "text-green-500"
        :warning -> "text-yellow-500"
        :violation -> "text-red-500"
        _ -> "text-gray-500"
      end

    assigns = assign(assigns, :color_class, color_class)

    ~H"""
    <.icon
      name={
        case @status do
          :compliant -> "hero-check-circle"
          :warning -> "hero-exclamation-triangle"
          :violation -> "hero-x-circle"
          _ -> "hero-question-mark-circle"
        end
      }
      class={"h-5 w-5 #{@color_class}"}
    />
    """
  end

  defp audit_event_icon(assigns) do
    ~H"""
    <.icon
      name={
        case @type do
          "security_violation" -> "hero-shield-exclamation"
          "access_granted" -> "hero-key"
          "permission_denied" -> "hero-lock-closed"
          "black_ops_execution" -> "hero-eye-slash"
          _ -> "hero-document-text"
        end
      }
      class="h-4 w-4 text-blue-600"
    />
    """
  end

  # Helper Functions
  defp load_dashboard_data(socket) do
    user = socket.assigns.current_user

    socket
    |> assign(:system_health, get_system_health_data())
    |> assign(:active_incidents, get_active_incidents())
    |> assign(:kpi_metrics, get_kpi_metrics(user))
    |> assign(:ops_queue, get_operations_queue())
    |> assign(:queue_status, get_queue_status())
    |> assign(:resource_usage, get_resource_usage())
    |> assign(:active_operations_by_category, get_active_operations_by_category())
    |> assign(:cost_data, get_cost_data(user))
    |> assign(:compliance_data, get_compliance_data(user))
    |> assign(:recent_audit_events, get_recent_audit_events(user))
  end

  defp get_system_health_data do
    # Mock system health data - in real implementation, fetch from monitoring system
    %{
      "Phoenix Endpoints" => %{health: :healthy, metrics: %{response_time: 45, uptime: 99.9}},
      "PostgreSQL" => %{health: :healthy, metrics: %{connections: 25, query_time: 12}},
      "Storage Adapters" => %{health: :warning, metrics: %{utilization: 85, errors: 2}},
      "LLM Services" => %{health: :healthy, metrics: %{requests_per_sec: 120, latency: 250}},
      "Background Jobs" => %{health: :healthy, metrics: %{queued: 15, processing: 8}},
      "External APIs" => %{health: :critical, metrics: %{failures: 15, timeout_rate: 12}},
      "Cache Layer" => %{health: :healthy, metrics: %{hit_rate: 94.5, size: 1.2}},
      "Message Queue" => %{health: :healthy, metrics: %{throughput: 1500, lag: 0}}
    }
  end

  defp get_active_incidents do
    # Mock incident data - in real implementation, fetch from incident management system
    [
      %{
        id: "INC-001",
        title: "External API Timeout Rate High",
        description: "Multiple external API endpoints experiencing increased timeout rates",
        severity: :critical,
        status: :open,
        created_at:
          DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second) |> DateTime.add(-3600, :second),
        sla_deadline:
          DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second) |> DateTime.add(7200, :second),
        sla_status: :at_risk,
        sla_progress: 65
      },
      %{
        id: "INC-002",
        title: "Storage Utilization Warning",
        description: "Storage adapter utilization above 80% threshold",
        severity: :medium,
        status: :investigating,
        created_at:
          DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second) |> DateTime.add(-1800, :second),
        sla_deadline:
          DateTime.utc_now()
          |> DateTime.truncate(:second)
          |> DateTime.truncate(:second)
          |> DateTime.add(14_400, :second),
        sla_status: :on_track,
        sla_progress: 25
      }
    ]
  end

  defp get_kpi_metrics(_user) do
    # Mock KPI data - in real implementation, calculate from operations metrics
    [
      %{
        id: "ops_per_second",
        label: "Operations/sec",
        value: 1250,
        unit: "ops/s",
        trend: :up,
        change_description: "↑12% from last hour",
        icon: "hero-bolt",
        trend_data: [1100, 1150, 1200, 1180, 1220, 1250]
      },
      %{
        id: "success_rate",
        label: "Success Rate",
        value: 94.8,
        unit: "%",
        trend: :stable,
        change_description: "Stable over 24h",
        icon: "hero-check-circle",
        trend_data: [94.2, 94.5, 94.3, 94.7, 94.6, 94.8]
      },
      %{
        id: "avg_latency",
        label: "Avg Response Time",
        value: 245,
        unit: "ms",
        trend: :down,
        change_description: "↓8% improvement",
        icon: "hero-clock",
        trend_data: [280, 275, 265, 255, 250, 245]
      },
      %{
        id: "active_users",
        label: "Active Users",
        value: 142,
        unit: "users",
        trend: :up,
        change_description: "↑15% from yesterday",
        icon: "hero-users",
        trend_data: [118, 125, 132, 138, 140, 142]
      }
    ]
  end

  defp get_operations_queue do
    # Mock queue data - in real implementation, fetch from queue system
    [
      %{
        id: "op_001",
        name: "System Health Check",
        description: "Comprehensive system health validation",
        icon: "hero-heart",
        status: :in_progress,
        estimated_duration: "2m"
      },
      %{
        id: "op_002",
        name: "Data Backup Verification",
        description: "Verify integrity of backup operations",
        icon: "hero-cloud-arrow-down",
        status: :pending,
        estimated_duration: "5m"
      },
      %{
        id: "op_003",
        name: "Security Audit Scan",
        description: "Automated security vulnerability scan",
        icon: "hero-shield-check",
        status: :pending,
        estimated_duration: "8m"
      }
    ]
  end

  defp get_queue_status, do: :active

  defp get_resource_usage do
    %{
      cpu_percentage: 67.5,
      # 8GB
      memory_used: 8_589_934_592,
      # 16GB
      memory_total: 17_179_869_184,
      memory_percentage: 50.0,
      storage_percentage: 73.2
    }
  end

  defp get_active_operations_by_category do
    [
      {:navigation, 3},
      {:dashboard, 2},
      {:white_ops, 5},
      {:black_ops, 1},
      {:tactical_ops, 2},
      {:strategic_ops, 1}
    ]
  end

  defp get_cost_data(_user) do
    %{
      current_spend: 1247.83,
      budget_limit: 2000.00,
      usage_percentage: 62.4,
      spend_by_category: %{
        "LLM Services" => 685.50,
        "Storage" => 234.12,
        "Compute" => 182.75,
        "Network" => 145.46
      },
      quota_usage: %{
        api_calls: %{used: 45_230, limit: 100_000, percentage: 45.2},
        storage: %{used: 147, limit: 200, percentage: 73.5},
        compute_hours: %{used: 1650, limit: 3000, percentage: 55.0}
      }
    }
  end

  defp get_compliance_data(_user) do
    %{
      overall_score: 87.5,
      categories: [
        %{
          name: "RBAC Compliance",
          description: "Role-based access control adherence",
          status: :compliant,
          score: 92.3,
          last_audit: "2 hours ago"
        },
        %{
          name: "Security Classifications",
          description: "Data classification enforcement",
          status: :compliant,
          score: 89.7,
          last_audit: "6 hours ago"
        },
        %{
          name: "Audit Trail Integrity",
          description: "Complete audit event logging",
          status: :warning,
          score: 81.2,
          last_audit: "12 hours ago"
        }
      ]
    }
  end

  defp get_recent_audit_events(_user) do
    [
      %{
        event_type: "access_granted",
        description: "Admin access granted to Black Ops module",
        timestamp:
          DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second) |> DateTime.add(-300, :second)
      },
      %{
        event_type: "black_ops_execution",
        description: "Authorized Red Team Campaign initiated",
        timestamp:
          DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second) |> DateTime.add(-900, :second)
      },
      %{
        event_type: "permission_denied",
        description: "User attempted access to classified operation",
        timestamp:
          DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second) |> DateTime.add(-1800, :second)
      }
    ]
  end

  # Mock operations for incidents
  defp acknowledge_incident(_user, incident_id) do
    if is_binary(incident_id) and String.length(incident_id) > 0 do
      {:ok, %{id: incident_id, status: :acknowledged}}
    else
      {:error, :invalid_incident_id}
    end
  rescue
    error ->
      require Logger

      Logger.error("Failed to acknowledge incident: #{inspect(error)}")
      {:error, :operation_failed}
  end

  defp escalate_incident(_user, incident_id) do
    if is_binary(incident_id) and String.length(incident_id) > 0 do
      {:ok, %{id: incident_id, status: :escalated}}
    else
      {:error, :invalid_incident_id}
    end
  rescue
    error ->
      require Logger

      Logger.error("Failed to escalate incident: #{inspect(error)}")
      {:error, :operation_failed}
  end

  defp resolve_incident(_user, incident_id) do
    if is_binary(incident_id) and String.length(incident_id) > 0 do
      {:ok, %{id: incident_id, status: :resolved}}
    else
      {:error, :invalid_incident_id}
    end
  rescue
    error ->
      require Logger

      Logger.error("Failed to resolve incident: #{inspect(error)}")
      {:error, :operation_failed}
  end

  # Mock operations for queue management
  defp pause_operations_queue(_user) do
    {:ok, %{status: :paused}}
  rescue
    error ->
      require Logger

      Logger.error("Failed to pause operations queue: #{inspect(error)}")
      {:error, :operation_failed}
  end

  defp resume_operations_queue(_user) do
    {:ok, %{status: :active}}
  rescue
    error ->
      require Logger

      Logger.error("Failed to resume operations queue: #{inspect(error)}")
      {:error, :operation_failed}
  end

  defp reorder_queue_item(_user, old_index, new_index) do
    # Validate indices
    if is_binary(old_index) and is_binary(new_index) do
      {:ok, []}
    else
      {:error, :invalid_indices}
    end
  rescue
    error ->
      require Logger

      Logger.error("Failed to reorder queue: #{inspect(error)}")
      {:error, :operation_failed}
  end

  defp update_incident_in_list(incidents, updated_incident) do
    Enum.map(incidents, fn incident ->
      if incident.id == updated_incident.id, do: updated_incident, else: incident
    end)
  end

  # Utility Functions
  defp schedule_periodic_refresh do
    Process.send_after(self(), :refresh_dashboard, 30_000)
  end

  defp format_datetime(datetime) do
    datetime
    |> DateTime.to_naive()
    |> NaiveDateTime.to_string()
    |> String.slice(0, 19)
    |> String.replace("T", " ")
  end

  defp format_relative_time(datetime) do
    diff =
      DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second) |> DateTime.diff(datetime, :second)

    cond do
      diff < 60 -> "#{diff}s ago"
      diff < 3600 -> "#{div(diff, 60)}m ago"
      diff < 86_400 -> "#{div(diff, 3600)}h ago"
      true -> "#{div(diff, 86_400)}d ago"
    end
  end

  defp format_sla_countdown(deadline) do
    diff =
      DateTime.diff(deadline, DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second), :second)

    cond do
      diff <= 0 -> "OVERDUE"
      diff < 60 -> "#{diff}s left"
      diff < 3600 -> "#{div(diff, 60)}m left"
      diff < 86_400 -> "#{div(diff, 3600)}h left"
      true -> "#{div(diff, 86_400)}d left"
    end
  end

  defp format_kpi_value(kpi) do
    case kpi.unit do
      "%" -> "#{kpi.value}%"
      "ms" -> "#{kpi.value}ms"
      "ops/s" -> "#{kpi.value}"
      "users" -> "#{kpi.value}"
      _ -> "#{kpi.value}"
    end
  end

  defp format_percentage(value) do
    Float.round(value, 1)
  end

  defp format_bytes(bytes) do
    cond do
      bytes >= 1_099_511_627_776 -> "#{Float.round(bytes / 1_099_511_627_776, 1)}TB"
      bytes >= 1_073_741_824 -> "#{Float.round(bytes / 1_073_741_824, 1)}GB"
      bytes >= 1_048_576 -> "#{Float.round(bytes / 1_048_576, 1)}MB"
      bytes >= 1024 -> "#{Float.round(bytes / 1024, 1)}KB"
      true -> "#{bytes}B"
    end
  end

  # Styling Helper Functions
  defp health_status_color(status) do
    case status do
      :healthy -> "bg-green-500 hover:bg-green-600"
      :warning -> "bg-yellow-500 hover:bg-yellow-600"
      :critical -> "bg-red-500 hover:bg-red-600"
      _ -> "bg-gray-400 hover:bg-gray-500"
    end
  end

  defp service_icon(service) do
    case service do
      "Phoenix Endpoints" -> "hero-globe-alt"
      "PostgreSQL" -> "hero-circle-stack"
      "Storage Adapters" -> "hero-server-stack"
      "LLM Services" -> "hero-cpu-chip"
      "Background Jobs" -> "hero-queue-list"
      "External APIs" -> "hero-link"
      "Cache Layer" -> "hero-squares-2x2"
      "Message Queue" -> "hero-inbox-stack"
      _ -> "hero-server"
    end
  end

  defp incident_border_color(severity) do
    case severity do
      :critical -> "border-red-500 bg-red-50 dark:bg-red-900"
      :high -> "border-orange-500 bg-orange-50 dark:bg-orange-900"
      :medium -> "border-yellow-500 bg-yellow-50 dark:bg-yellow-900"
      :low -> "border-blue-500 bg-blue-50 dark:bg-blue-900"
      _ -> "border-gray-300 bg-gray-50 dark:bg-gray-700"
    end
  end

  defp severity_icon(severity) do
    case severity do
      :critical -> "hero-fire"
      :high -> "hero-exclamation-triangle"
      :medium -> "hero-exclamation-circle"
      :low -> "hero-information-circle"
      _ -> "hero-question-mark-circle"
    end
  end

  defp sla_status_color(status) do
    case status do
      :on_track -> "text-green-600"
      :at_risk -> "text-yellow-600"
      :overdue -> "text-red-600"
      _ -> "text-gray-500"
    end
  end

  defp sla_progress_color(status) do
    case status do
      :on_track -> "bg-green-500"
      :at_risk -> "bg-yellow-500"
      :overdue -> "bg-red-500"
      _ -> "bg-gray-400"
    end
  end

  defp queue_status_color(status) do
    case status do
      :active -> "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-200"
      :paused -> "bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-200"
      :error -> "bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-200"
      _ -> "bg-gray-100 text-gray-800 dark:bg-gray-900 dark:text-gray-200"
    end
  end

  defp kpi_background_color(trend) do
    case trend do
      :up -> "bg-green-500"
      :down -> "bg-red-500"
      :stable -> "bg-blue-500"
      _ -> "bg-gray-500"
    end
  end

  defp budget_usage_color(percentage) do
    cond do
      percentage >= 90 -> "bg-red-500"
      percentage >= 80 -> "bg-yellow-500"
      true -> "bg-green-500"
    end
  end

  defp quota_usage_color(percentage) do
    cond do
      percentage >= 90 -> "bg-red-500"
      percentage >= 75 -> "bg-yellow-500"
      true -> "bg-blue-500"
    end
  end
end
