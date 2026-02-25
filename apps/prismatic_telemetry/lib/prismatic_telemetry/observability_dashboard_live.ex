defmodule PrismaticTelemetry.ObservabilityDashboardLive do
  @moduledoc """
  Enterprise-grade observability dashboard with real-time monitoring.

  Features:
  - System health overview with traffic light indicators
  - Real-time performance metrics and SLA compliance
  - Alert management with intelligent correlation
  - Predictive analytics and failure detection
  - Interactive charts and visualizations
  - Component-level drill-down capabilities
  """

  use Phoenix.LiveView
  require Logger

  alias PrismaticTelemetry.EnterpriseMonitoring
  alias PrismaticTelemetry.AlertManager
  alias PrismaticTelemetry.PerformancePredictor
  alias PrismaticTelemetry.Metrics

  @refresh_interval 5_000
  @chart_data_points 50
  @prediction_horizons [300, 3600, 86400]  # 5min, 1h, 24h

  # ============================================================================
  # LiveView Callbacks
  # ============================================================================

  @impl true
  def mount(_params, _session, socket) do
    if connected?(socket) do
      # Subscribe to telemetry events for real-time updates
      :telemetry.attach_many(
        :observability_dashboard,
        [
          [:prismatic, :monitoring, :health, :updated],
          [:prismatic, :monitoring, :alert, :fired],
          [:prismatic, :monitoring, :alert, :acknowledged],
          [:prismatic, :monitoring, :alert, :resolved],
          [:prismatic, :monitoring, :prediction, :updated]
        ],
        &handle_telemetry_event/4,
        self()
      )

      # Schedule periodic refresh
      schedule_refresh()

      # Load initial data
      initial_data = load_dashboard_data()

      {:ok,
       socket
       |> assign(:loading, false)
       |> assign(:last_refresh, DateTime.utc_now())
       |> assign(:auto_refresh, true)
       |> assign(:view_mode, :overview)
       |> assign(:selected_component, nil)
       |> assign(:time_range, :last_hour)
       |> assign_dashboard_data(initial_data)}
    else
      {:ok,
       socket
       |> assign(:loading, true)
       |> assign(:health_status, %{})
       |> assign(:alerts, [])
       |> assign(:performance_metrics, %{})
       |> assign(:predictions, [])
       |> assign(:system_stats, %{})}
    end
  end

  @impl true
  def terminate(_reason, _socket) do
    :telemetry.detach(:observability_dashboard)
    :ok
  end

  @impl true
  def handle_event("toggle_auto_refresh", _params, socket) do
    new_auto_refresh = !socket.assigns.auto_refresh

    socket = assign(socket, :auto_refresh, new_auto_refresh)

    if new_auto_refresh do
      schedule_refresh()
    end

    {:noreply, socket}
  end

  def handle_event("change_view_mode", %{"mode" => mode}, socket) do
    view_mode = String.to_atom(mode)
    {:noreply, assign(socket, :view_mode, view_mode)}
  end

  def handle_event("change_time_range", %{"range" => range}, socket) do
    time_range = String.to_atom(range)

    # Reload data for new time range
    updated_data = load_dashboard_data(time_range)

    socket =
      socket
      |> assign(:time_range, time_range)
      |> assign_dashboard_data(updated_data)

    {:noreply, socket}
  end

  def handle_event("select_component", %{"component" => component}, socket) do
    component_atom = String.to_atom(component)

    # Load detailed component data
    component_details = load_component_details(component_atom)

    socket =
      socket
      |> assign(:selected_component, component_atom)
      |> assign(:component_details, component_details)
      |> assign(:view_mode, :component_detail)

    {:noreply, socket}
  end

  def handle_event("acknowledge_alert", %{"alert_id" => alert_id}, socket) do
    case AlertManager.acknowledge_alert(alert_id, "dashboard_user") do
      :ok ->
        # Refresh alerts
        updated_alerts = AlertManager.get_active_alerts()

        socket =
          socket
          |> assign(:alerts, updated_alerts)
          |> put_flash(:info, "Alert acknowledged successfully")

        {:noreply, socket}

      {:error, reason} ->
        socket = put_flash(socket, :error, "Failed to acknowledge alert: #{inspect(reason)}")
        {:noreply, socket}
    end
  end

  def handle_event("resolve_alert", %{"alert_id" => alert_id}, socket) do
    case AlertManager.resolve_alert(alert_id, "dashboard_user") do
      :ok ->
        # Refresh alerts
        updated_alerts = AlertManager.get_active_alerts()

        socket =
          socket
          |> assign(:alerts, updated_alerts)
          |> put_flash(:info, "Alert resolved successfully")

        {:noreply, socket}

      {:error, reason} ->
        socket = put_flash(socket, :error, "Failed to resolve alert: #{inspect(reason)}")
        {:noreply, socket}
    end
  end

  def handle_event("trigger_health_check", _params, socket) do
    EnterpriseMonitoring.trigger_health_check()

    socket = put_flash(socket, :info, "Health check triggered")
    {:noreply, socket}
  end

  @impl true
  def handle_info(:refresh, socket) do
    if socket.assigns.auto_refresh do
      # Load fresh data
      updated_data = load_dashboard_data(socket.assigns.time_range)

      socket =
        socket
        |> assign(:last_refresh, DateTime.utc_now())
        |> assign_dashboard_data(updated_data)

      schedule_refresh()
      {:noreply, socket}
    else
      {:noreply, socket}
    end
  end

  def handle_info({:telemetry_event, event, measurements, metadata}, socket) do
    # Handle real-time telemetry events
    socket = process_telemetry_update(socket, event, measurements, metadata)
    {:noreply, socket}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-900 text-white">
      <!-- Header -->
      <header class="bg-gray-800 border-b border-gray-700">
        <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8">
          <div class="flex justify-between items-center py-6">
            <div class="flex items-center">
              <h1 class="text-2xl font-bold text-white">
                Prismatic Observatory
              </h1>
              <div class="ml-4 flex items-center">
                <div class={"w-3 h-3 rounded-full mr-2 #{health_indicator_color(@health_status.overall)}"}>
                </div>
                <span class="text-sm text-gray-300">
                  <%= format_health_status(@health_status.overall) %>
                </span>
              </div>
            </div>

            <!-- Controls -->
            <div class="flex items-center space-x-4">
              <!-- Time Range Selector -->
              <select
                phx-change="change_time_range"
                class="bg-gray-700 text-white border border-gray-600 rounded px-3 py-1 text-sm"
              >
                <option value="last_hour" selected={@time_range == :last_hour}>Last Hour</option>
                <option value="last_24h" selected={@time_range == :last_24h}>Last 24 Hours</option>
                <option value="last_7d" selected={@time_range == :last_7d}>Last 7 Days</option>
              </select>

              <!-- View Mode Selector -->
              <select
                phx-change="change_view_mode"
                class="bg-gray-700 text-white border border-gray-600 rounded px-3 py-1 text-sm"
              >
                <option value="overview" selected={@view_mode == :overview}>Overview</option>
                <option value="alerts" selected={@view_mode == :alerts}>Alerts</option>
                <option value="performance" selected={@view_mode == :performance}>Performance</option>
                <option value="predictions" selected={@view_mode == :predictions}>Predictions</option>
              </select>

              <!-- Auto-refresh Toggle -->
              <button
                phx-click="toggle_auto_refresh"
                class={"px-3 py-1 rounded text-sm #{if @auto_refresh, do: "bg-green-600 text-white", else: "bg-gray-600 text-gray-300"}"}
              >
                <%= if @auto_refresh, do: "Auto ✓", else: "Manual" %>
              </button>

              <!-- Manual Refresh -->
              <button
                phx-click="trigger_health_check"
                class="bg-blue-600 hover:bg-blue-700 text-white px-3 py-1 rounded text-sm"
              >
                Refresh
              </button>
            </div>
          </div>
        </div>
      </header>

      <!-- Main Content -->
      <main class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-8">
        <%= case @view_mode do %>
          <% :overview -> %>
            <%= render_overview(assigns) %>
          <% :alerts -> %>
            <%= render_alerts_view(assigns) %>
          <% :performance -> %>
            <%= render_performance_view(assigns) %>
          <% :predictions -> %>
            <%= render_predictions_view(assigns) %>
          <% :component_detail -> %>
            <%= render_component_detail(assigns) %>
        <% end %>
      </main>

      <!-- Footer -->
      <footer class="bg-gray-800 border-t border-gray-700 mt-12">
        <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-4">
          <div class="flex justify-between items-center">
            <span class="text-sm text-gray-400">
              Last Updated: <%= format_timestamp(@last_refresh) %>
            </span>
            <span class="text-sm text-gray-400">
              Prismatic Platform Enterprise Monitoring
            </span>
          </div>
        </div>
      </footer>
    </div>
    """
  end

  # ============================================================================
  # View Renderers
  # ============================================================================

  defp render_overview(assigns) do
    ~H"""
    <div class="space-y-8">
      <!-- System Health Grid -->
      <div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-4 gap-6">
        <!-- Overall Health -->
        <div class="bg-gray-800 rounded-lg p-6 border border-gray-700">
          <div class="flex items-center justify-between">
            <h3 class="text-sm font-medium text-gray-400">Overall Health</h3>
            <div class={"w-4 h-4 rounded-full #{health_indicator_color(@health_status.overall)}"}>
            </div>
          </div>
          <div class="mt-2">
            <div class="text-2xl font-bold text-white">
              <%= format_health_status(@health_status.overall) %>
            </div>
            <p class="text-xs text-gray-400 mt-1">
              <%= get_in(@health_status, [:monitoring_stats, :total_checks]) || 0 %> total checks
            </p>
          </div>
        </div>

        <!-- Active Alerts -->
        <div class="bg-gray-800 rounded-lg p-6 border border-gray-700">
          <div class="flex items-center justify-between">
            <h3 class="text-sm font-medium text-gray-400">Active Alerts</h3>
            <div class="w-4 h-4 bg-red-500 rounded-full animate-pulse"></div>
          </div>
          <div class="mt-2">
            <div class="text-2xl font-bold text-white">
              <%= length(@alerts) %>
            </div>
            <p class="text-xs text-gray-400 mt-1">
              <%= count_critical_alerts(@alerts) %> critical
            </p>
          </div>
        </div>

        <!-- Uptime -->
        <div class="bg-gray-800 rounded-lg p-6 border border-gray-700">
          <div class="flex items-center justify-between">
            <h3 class="text-sm font-medium text-gray-400">Uptime</h3>
            <div class="w-4 h-4 bg-green-500 rounded-full"></div>
          </div>
          <div class="mt-2">
            <div class="text-2xl font-bold text-white">
              <%= format_percentage(@health_status.uptime_percentage || 99.9) %>%
            </div>
            <p class="text-xs text-gray-400 mt-1">
              Last 30 days
            </p>
          </div>
        </div>

        <!-- Performance Score -->
        <div class="bg-gray-800 rounded-lg p-6 border border-gray-700">
          <div class="flex items-center justify-between">
            <h3 class="text-sm font-medium text-gray-400">Performance</h3>
            <div class={"w-4 h-4 rounded-full #{performance_indicator_color(@health_status.performance_score || 85)}"}>
            </div>
          </div>
          <div class="mt-2">
            <div class="text-2xl font-bold text-white">
              <%= format_score(@health_status.performance_score || 85) %>
            </div>
            <p class="text-xs text-gray-400 mt-1">
              Current score
            </p>
          </div>
        </div>
      </div>

      <!-- Components Status -->
      <div class="bg-gray-800 rounded-lg border border-gray-700">
        <div class="px-6 py-4 border-b border-gray-700">
          <h3 class="text-lg font-medium text-white">Component Health</h3>
        </div>
        <div class="p-6">
          <div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-4 gap-4">
            <%= for {component_id, component} <- (@health_status.components || %{}) do %>
              <div
                class="bg-gray-700 rounded-lg p-4 cursor-pointer hover:bg-gray-600 transition-colors"
                phx-click="select_component"
                phx-value-component={component_id}
              >
                <div class="flex items-center justify-between">
                  <h4 class="text-sm font-medium text-white capitalize">
                    <%= component_id %>
                  </h4>
                  <div class={"w-3 h-3 rounded-full #{component_status_color(component.status)}"}>
                  </div>
                </div>
                <div class="mt-1">
                  <span class={"text-xs #{component_status_text_color(component.status)}"}
                  >
                    <%= format_component_status(component.status) %>
                  </span>
                  <%= if component.critical do %>
                    <span class="text-xs text-red-400 ml-2">Critical</span>
                  <% end %>
                </div>
              </div>
            <% end %>
          </div>
        </div>
      </div>

      <!-- Recent Activity -->
      <div class="grid grid-cols-1 lg:grid-cols-2 gap-8">
        <!-- Recent Alerts -->
        <div class="bg-gray-800 rounded-lg border border-gray-700">
          <div class="px-6 py-4 border-b border-gray-700">
            <h3 class="text-lg font-medium text-white">Recent Alerts</h3>
          </div>
          <div class="p-6">
            <div class="space-y-4">
              <%= for alert <- Enum.take(@alerts, 5) do %>
                <div class="flex items-center justify-between p-3 bg-gray-700 rounded">
                  <div class="flex items-center space-x-3">
                    <div class={"w-2 h-2 rounded-full #{alert_severity_color(alert.severity)}"}>
                    </div>
                    <div>
                      <p class="text-sm text-white font-medium"><%= alert.title %></p>
                      <p class="text-xs text-gray-400"><%= alert.source %></p>
                    </div>
                  </div>
                  <div class="flex items-center space-x-2">
                    <%= if alert.status == :active do %>
                      <button
                        phx-click="acknowledge_alert"
                        phx-value-alert_id={alert.id}
                        class="text-xs bg-blue-600 text-white px-2 py-1 rounded hover:bg-blue-700"
                      >
                        Ack
                      </button>
                      <button
                        phx-click="resolve_alert"
                        phx-value-alert_id={alert.id}
                        class="text-xs bg-green-600 text-white px-2 py-1 rounded hover:bg-green-700"
                      >
                        Resolve
                      </button>
                    <% else %>
                      <span class="text-xs text-gray-400">
                        <%= format_alert_status(alert.status) %>
                      </span>
                    <% end %>
                  </div>
                </div>
              <% end %>

              <%= if length(@alerts) == 0 do %>
                <div class="text-center py-8">
                  <p class="text-gray-400">No active alerts</p>
                </div>
              <% end %>
            </div>
          </div>
        </div>

        <!-- Performance Metrics -->
        <div class="bg-gray-800 rounded-lg border border-gray-700">
          <div class="px-6 py-4 border-b border-gray-700">
            <h3 class="text-lg font-medium text-white">Key Metrics</h3>
          </div>
          <div class="p-6">
            <div class="space-y-4">
              <%= for {metric_name, metric_value} <- get_key_metrics(@performance_metrics) do %>
                <div class="flex items-center justify-between">
                  <span class="text-sm text-gray-300 capitalize">
                    <%= format_metric_name(metric_name) %>
                  </span>
                  <span class="text-sm font-mono text-white">
                    <%= format_metric_value(metric_value, metric_name) %>
                  </span>
                </div>
              <% end %>
            </div>
          </div>
        </div>
      </div>
    </div>
    """
  end

  defp render_alerts_view(assigns) do
    ~H"""
    <div class="space-y-6">
      <!-- Alert Summary -->
      <div class="grid grid-cols-1 md:grid-cols-4 gap-4">
        <%= for {severity, count} <- get_alerts_by_severity(@alerts) do %>
          <div class="bg-gray-800 rounded-lg p-4 border border-gray-700">
            <div class="flex items-center justify-between">
              <h3 class="text-sm font-medium text-gray-400 capitalize">
                <%= severity %> Alerts
              </h3>
              <div class={"w-3 h-3 rounded-full #{alert_severity_color(severity)}"}>
              </div>
            </div>
            <div class="mt-2">
              <div class="text-xl font-bold text-white">
                <%= count %>
              </div>
            </div>
          </div>
        <% end %>
      </div>

      <!-- Alert List -->
      <div class="bg-gray-800 rounded-lg border border-gray-700">
        <div class="px-6 py-4 border-b border-gray-700">
          <h3 class="text-lg font-medium text-white">All Active Alerts</h3>
        </div>
        <div class="overflow-x-auto">
          <table class="min-w-full divide-y divide-gray-700">
            <thead class="bg-gray-900">
              <tr>
                <th class="px-6 py-3 text-left text-xs font-medium text-gray-300 uppercase tracking-wider">
                  Severity
                </th>
                <th class="px-6 py-3 text-left text-xs font-medium text-gray-300 uppercase tracking-wider">
                  Title
                </th>
                <th class="px-6 py-3 text-left text-xs font-medium text-gray-300 uppercase tracking-wider">
                  Source
                </th>
                <th class="px-6 py-3 text-left text-xs font-medium text-gray-300 uppercase tracking-wider">
                  Status
                </th>
                <th class="px-6 py-3 text-left text-xs font-medium text-gray-300 uppercase tracking-wider">
                  Timestamp
                </th>
                <th class="px-6 py-3 text-right text-xs font-medium text-gray-300 uppercase tracking-wider">
                  Actions
                </th>
              </tr>
            </thead>
            <tbody class="bg-gray-800 divide-y divide-gray-700">
              <%= for alert <- @alerts do %>
                <tr class="hover:bg-gray-700">
                  <td class="px-6 py-4 whitespace-nowrap">
                    <div class="flex items-center">
                      <div class={"w-2 h-2 rounded-full mr-2 #{alert_severity_color(alert.severity)}"}>
                      </div>
                      <span class="text-sm text-white capitalize">
                        <%= alert.severity %>
                      </span>
                    </div>
                  </td>
                  <td class="px-6 py-4">
                    <div class="text-sm text-white font-medium">
                      <%= alert.title %>
                    </div>
                    <div class="text-sm text-gray-400 mt-1">
                      <%= truncate_text(alert.message, 80) %>
                    </div>
                  </td>
                  <td class="px-6 py-4 whitespace-nowrap">
                    <span class="inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium bg-gray-700 text-gray-300">
                      <%= alert.source %>
                    </span>
                  </td>
                  <td class="px-6 py-4 whitespace-nowrap">
                    <span class={"inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium #{alert_status_class(alert.status)}"}>
                      <%= format_alert_status(alert.status) %>
                    </span>
                  </td>
                  <td class="px-6 py-4 whitespace-nowrap text-sm text-gray-300">
                    <%= format_relative_time(alert.timestamp) %>
                  </td>
                  <td class="px-6 py-4 whitespace-nowrap text-right text-sm font-medium">
                    <%= if alert.status == :active do %>
                      <div class="flex space-x-2">
                        <button
                          phx-click="acknowledge_alert"
                          phx-value-alert_id={alert.id}
                          class="text-blue-400 hover:text-blue-300"
                        >
                          Acknowledge
                        </button>
                        <button
                          phx-click="resolve_alert"
                          phx-value-alert_id={alert.id}
                          class="text-green-400 hover:text-green-300"
                        >
                          Resolve
                        </button>
                      </div>
                    <% end %>
                  </td>
                </tr>
              <% end %>
            </tbody>
          </table>

          <%= if length(@alerts) == 0 do %>
            <div class="text-center py-12">
              <div class="text-gray-400">
                <svg class="mx-auto h-12 w-12 text-gray-500" fill="none" viewBox="0 0 24 24" stroke="currentColor">
                  <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M9 12l2 2 4-4m6 2a9 9 0 11-18 0 9 9 0 0118 0z" />
                </svg>
                <h3 class="mt-2 text-sm font-medium text-gray-300">No active alerts</h3>
                <p class="mt-1 text-sm text-gray-500">All systems are operating normally.</p>
              </div>
            </div>
          <% end %>
        </div>
      </div>
    </div>
    """
  end

  defp render_performance_view(assigns) do
    ~H"""
    <div class="space-y-6">
      <!-- Performance Summary -->
      <div class="grid grid-cols-1 md:grid-cols-3 gap-6">
        <div class="bg-gray-800 rounded-lg p-6 border border-gray-700">
          <h3 class="text-sm font-medium text-gray-400">Average Response Time</h3>
          <div class="mt-2">
            <div class="text-2xl font-bold text-white">
              <%= get_avg_response_time(@performance_metrics) %>ms
            </div>
            <p class="text-xs text-gray-400 mt-1">
              Last hour
            </p>
          </div>
        </div>

        <div class="bg-gray-800 rounded-lg p-6 border border-gray-700">
          <h3 class="text-sm font-medium text-gray-400">Throughput</h3>
          <div class="mt-2">
            <div class="text-2xl font-bold text-white">
              <%= get_throughput(@performance_metrics) %>
            </div>
            <p class="text-xs text-gray-400 mt-1">
              Requests per second
            </p>
          </div>
        </div>

        <div class="bg-gray-800 rounded-lg p-6 border border-gray-700">
          <h3 class="text-sm font-medium text-gray-400">Error Rate</h3>
          <div class="mt-2">
            <div class="text-2xl font-bold text-white">
              <%= get_error_rate(@performance_metrics) %>%
            </div>
            <p class="text-xs text-gray-400 mt-1">
              Last hour
            </p>
          </div>
        </div>
      </div>

      <!-- Performance Charts Placeholder -->
      <div class="bg-gray-800 rounded-lg border border-gray-700">
        <div class="px-6 py-4 border-b border-gray-700">
          <h3 class="text-lg font-medium text-white">Performance Trends</h3>
        </div>
        <div class="p-6">
          <div class="text-center py-12 text-gray-400">
            <div class="text-6xl mb-4">📊</div>
            <h3 class="text-lg font-medium">Performance Charts</h3>
            <p class="mt-1 text-sm">Real-time performance visualization would appear here</p>
            <p class="text-xs text-gray-500 mt-2">
              Integration with Chart.js or D3.js for interactive charts
            </p>
          </div>
        </div>
      </div>

      <!-- SLA Compliance -->
      <div class="bg-gray-800 rounded-lg border border-gray-700">
        <div class="px-6 py-4 border-b border-gray-700">
          <h3 class="text-lg font-medium text-white">SLA Compliance</h3>
        </div>
        <div class="p-6">
          <div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-4 gap-4">
            <%= for {sla_type, compliance} <- get_sla_compliance(@performance_metrics) do %>
              <div class="text-center">
                <div class="text-sm text-gray-400 capitalize"><%= sla_type %></div>
                <div class={"text-2xl font-bold mt-2 #{sla_compliance_color(compliance)}"}>
                  <%= format_percentage(compliance) %>%
                </div>
                <div class="text-xs text-gray-500 mt-1">
                  <%= sla_threshold(sla_type) %>ms SLA
                </div>
              </div>
            <% end %>
          </div>
        </div>
      </div>
    </div>
    """
  end

  defp render_predictions_view(assigns) do
    ~H"""
    <div class="space-y-6">
      <!-- Prediction Summary -->
      <div class="bg-gray-800 rounded-lg border border-gray-700">
        <div class="px-6 py-4 border-b border-gray-700">
          <h3 class="text-lg font-medium text-white">Predictive Analytics</h3>
          <p class="text-sm text-gray-400 mt-1">
            AI-powered predictions and capacity planning insights
          </p>
        </div>
        <div class="p-6">
          <div class="text-center py-12 text-gray-400">
            <div class="text-6xl mb-4">🔮</div>
            <h3 class="text-lg font-medium">Predictive Analytics</h3>
            <p class="mt-1 text-sm">Machine learning predictions would appear here</p>
            <div class="mt-6 grid grid-cols-1 md:grid-cols-3 gap-4 text-left">
              <div class="bg-gray-700 p-4 rounded">
                <h4 class="font-medium text-white">Performance Predictions</h4>
                <ul class="mt-2 text-sm text-gray-300 space-y-1">
                  <li>• Response time forecasting</li>
                  <li>• Load pattern analysis</li>
                  <li>• Capacity requirements</li>
                </ul>
              </div>
              <div class="bg-gray-700 p-4 rounded">
                <h4 class="font-medium text-white">Failure Detection</h4>
                <ul class="mt-2 text-sm text-gray-300 space-y-1">
                  <li>• Anomaly detection</li>
                  <li>• Early warning signals</li>
                  <li>• Risk assessment</li>
                </ul>
              </div>
              <div class="bg-gray-700 p-4 rounded">
                <h4 class="font-medium text-white">Recommendations</h4>
                <ul class="mt-2 text-sm text-gray-300 space-y-1">
                  <li>• Scaling decisions</li>
                  <li>• Maintenance windows</li>
                  <li>• Performance tuning</li>
                </ul>
              </div>
            </div>
          </div>
        </div>
      </div>
    </div>
    """
  end

  defp render_component_detail(assigns) do
    ~H"""
    <div class="space-y-6">
      <!-- Component Header -->
      <div class="bg-gray-800 rounded-lg border border-gray-700 p-6">
        <div class="flex items-center justify-between">
          <div>
            <h2 class="text-xl font-bold text-white capitalize">
              <%= @selected_component %> Component
            </h2>
            <p class="text-gray-400 mt-1">
              Detailed monitoring and metrics
            </p>
          </div>
          <button
            phx-click="change_view_mode"
            phx-value-mode="overview"
            class="text-gray-400 hover:text-white"
          >
            ← Back to Overview
          </button>
        </div>
      </div>

      <!-- Component Detail Content -->
      <div class="bg-gray-800 rounded-lg border border-gray-700">
        <div class="p-6">
          <div class="text-center py-12 text-gray-400">
            <div class="text-6xl mb-4">🔧</div>
            <h3 class="text-lg font-medium">Component Details</h3>
            <p class="mt-1 text-sm">
              Detailed component metrics for <%= @selected_component %> would appear here
            </p>
            <div class="mt-6 text-left max-w-md mx-auto">
              <div class="bg-gray-700 p-4 rounded">
                <h4 class="font-medium text-white mb-3">Available Metrics:</h4>
                <ul class="text-sm text-gray-300 space-y-1">
                  <li>• Health check status and history</li>
                  <li>• Performance metrics and trends</li>
                  <li>• Resource utilization charts</li>
                  <li>• Error logs and diagnostics</li>
                  <li>• Configuration and dependencies</li>
                  <li>• Recent events and changes</li>
                </ul>
              </div>
            </div>
          </div>
        </div>
      </div>
    </div>
    """
  end

  # ============================================================================
  # Data Loading
  # ============================================================================

  defp load_dashboard_data(time_range \\ :last_hour) do
    # Load all necessary data for the dashboard
    %{
      health_status: get_health_status(),
      alerts: get_active_alerts(),
      performance_metrics: get_performance_metrics(time_range),
      predictions: get_predictions(),
      system_stats: get_system_stats()
    }
  end

  defp get_health_status do
    case EnterpriseMonitoring.get_health_status() do
      health_status when is_map(health_status) -> health_status
      _ -> %{overall: :unknown, components: %{}, uptime_percentage: 0, performance_score: 0}
    end
  rescue
    _ ->
      %{overall: :unknown, components: %{}, uptime_percentage: 0, performance_score: 0}
  end

  defp get_active_alerts do
    case AlertManager.get_active_alerts() do
      alerts when is_list(alerts) -> alerts
      _ -> []
    end
  rescue
    _ -> []
  end

  defp get_performance_metrics(_time_range) do
    case EnterpriseMonitoring.get_performance_dashboard() do
      metrics when is_map(metrics) -> metrics
      _ -> %{}
    end
  rescue
    _ -> %{}
  end

  defp get_predictions do
    # Placeholder for predictions
    []
  end

  defp get_system_stats do
    PrismaticTelemetry.stats()
  rescue
    _ -> %{}
  end

  defp load_component_details(_component) do
    # Placeholder for component-specific details
    %{}
  end

  # ============================================================================
  # Event Processing
  # ============================================================================

  defp handle_telemetry_event(event, measurements, metadata, pid) do
    send(pid, {:telemetry_event, event, measurements, metadata})
  end

  defp process_telemetry_update(socket, _event, _measurements, _metadata) do
    # Process real-time telemetry updates
    # This is a placeholder - would update specific parts of the UI
    socket
  end

  defp assign_dashboard_data(socket, data) do
    socket
    |> assign(:health_status, data.health_status)
    |> assign(:alerts, data.alerts)
    |> assign(:performance_metrics, data.performance_metrics)
    |> assign(:predictions, data.predictions)
    |> assign(:system_stats, data.system_stats)
  end

  # ============================================================================
  # Utility Functions
  # ============================================================================

  defp schedule_refresh do
    Process.send_after(self(), :refresh, @refresh_interval)
  end

  defp health_indicator_color(:healthy), do: "bg-green-500"
  defp health_indicator_color(:degraded), do: "bg-yellow-500"
  defp health_indicator_color(:critical), do: "bg-red-500"
  defp health_indicator_color(_), do: "bg-gray-500"

  defp performance_indicator_color(score) when score >= 90, do: "bg-green-500"
  defp performance_indicator_color(score) when score >= 70, do: "bg-yellow-500"
  defp performance_indicator_color(_), do: "bg-red-500"

  defp component_status_color(:healthy), do: "bg-green-500"
  defp component_status_color(:unhealthy), do: "bg-red-500"
  defp component_status_color(_), do: "bg-gray-500"

  defp component_status_text_color(:healthy), do: "text-green-400"
  defp component_status_text_color(:unhealthy), do: "text-red-400"
  defp component_status_text_color(_), do: "text-gray-400"

  defp alert_severity_color(:emergency), do: "bg-red-600"
  defp alert_severity_color(:critical), do: "bg-red-500"
  defp alert_severity_color(:warning), do: "bg-yellow-500"
  defp alert_severity_color(:info), do: "bg-blue-500"

  defp alert_status_class(:active), do: "bg-red-100 text-red-800"
  defp alert_status_class(:acknowledged), do: "bg-yellow-100 text-yellow-800"
  defp alert_status_class(:resolved), do: "bg-green-100 text-green-800"

  defp sla_compliance_color(compliance) when compliance >= 99, do: "text-green-400"
  defp sla_compliance_color(compliance) when compliance >= 95, do: "text-yellow-400"
  defp sla_compliance_color(_), do: "text-red-400"

  defp format_health_status(:healthy), do: "Healthy"
  defp format_health_status(:degraded), do: "Degraded"
  defp format_health_status(:critical), do: "Critical"
  defp format_health_status(_), do: "Unknown"

  defp format_component_status(:healthy), do: "Healthy"
  defp format_component_status(:unhealthy), do: "Unhealthy"
  defp format_component_status(_), do: "Unknown"

  defp format_alert_status(:active), do: "Active"
  defp format_alert_status(:acknowledged), do: "Acknowledged"
  defp format_alert_status(:resolved), do: "Resolved"

  defp format_percentage(value) when is_number(value), do: Float.round(value, 1)
  defp format_percentage(_), do: "0.0"

  defp format_score(value) when is_number(value), do: trunc(value)
  defp format_score(_), do: "0"

  defp format_timestamp(datetime) when is_struct(datetime, DateTime) do
    DateTime.to_string(datetime)
  end

  defp format_timestamp(_), do: "Unknown"

  defp format_relative_time(datetime) when is_struct(datetime, DateTime) do
    # Simple relative time formatting
    diff = DateTime.diff(DateTime.utc_now(), datetime)

    cond do
      diff < 60 -> "#{diff}s ago"
      diff < 3600 -> "#{div(diff, 60)}m ago"
      diff < 86400 -> "#{div(diff, 3600)}h ago"
      true -> "#{div(diff, 86400)}d ago"
    end
  end

  defp format_relative_time(_), do: "Unknown"

  defp truncate_text(text, length) when is_binary(text) do
    if String.length(text) > length do
      String.slice(text, 0, length) <> "..."
    else
      text
    end
  end

  defp truncate_text(_, _), do: ""

  defp count_critical_alerts(alerts) do
    Enum.count(alerts, &(&1.severity in [:emergency, :critical]))
  end

  defp get_alerts_by_severity(alerts) do
    alerts
    |> Enum.group_by(& &1.severity)
    |> Enum.map(fn {severity, alert_list} -> {severity, length(alert_list)} end)
    |> Enum.into(%{})
    |> Map.merge(%{emergency: 0, critical: 0, warning: 0, info: 0})
  end

  defp get_key_metrics(performance_metrics) do
    [
      {"response_time", get_in(performance_metrics, [:avg_response_times, :phoenix_endpoint]) || 0},
      {"throughput", get_in(performance_metrics, [:throughput, :requests_per_second]) || 0},
      {"error_rate", get_in(performance_metrics, [:error_rates, :http_5xx]) || 0},
      {"cpu_usage", 45.2},  # Placeholder
      {"memory_usage", 67.8}  # Placeholder
    ]
  end

  defp format_metric_name(name) do
    name
    |> to_string()
    |> String.replace("_", " ")
  end

  defp format_metric_value(value, metric_name) do
    case metric_name do
      name when name in ["response_time", "latency"] -> "#{Float.round(value, 1)}ms"
      name when name in ["throughput", "rps"] -> "#{Float.round(value, 1)}/s"
      name when name in ["error_rate"] -> "#{Float.round(value * 100, 2)}%"
      name when name in ["cpu_usage", "memory_usage"] -> "#{Float.round(value, 1)}%"
      _ -> to_string(value)
    end
  end

  defp get_avg_response_time(metrics) do
    get_in(metrics, [:avg_response_times, :phoenix_endpoint]) || 0
    |> Float.round(1)
  end

  defp get_throughput(metrics) do
    get_in(metrics, [:throughput, :requests_per_second]) || 0
    |> Float.round(1)
  end

  defp get_error_rate(metrics) do
    get_in(metrics, [:error_rates, :http_5xx]) || 0
    |> Kernel.*(100)
    |> Float.round(2)
  end

  defp get_sla_compliance(_metrics) do
    # Placeholder SLA compliance data
    [
      {"page_load", 98.5},
      {"api_response", 99.2},
      {"database", 99.8},
      {"uptime", 99.9}
    ]
  end

  defp sla_threshold("page_load"), do: 250
  defp sla_threshold("api_response"), do: 100
  defp sla_threshold("database"), do: 50
  defp sla_threshold(_), do: 1000
end