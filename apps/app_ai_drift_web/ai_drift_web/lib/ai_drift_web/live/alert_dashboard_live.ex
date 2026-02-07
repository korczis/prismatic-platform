defmodule AppAiDriftWeb.AlertDashboardLive do
  @moduledoc """
  Real-time alert monitoring dashboard with PubSub integration.
  """
  use Phoenix.LiveView
  use PhoenixHTMLHelpers

  @impl true
  def mount(_params, session, socket) do
    tenant_id = session["tenant_id"] || "default"

    if connected?(socket) do
      # Subscribe to alert-specific PubSub topics
      Phoenix.PubSub.subscribe(AppAiDriftWeb.PubSub, "alerts:#{tenant_id}")
      Phoenix.PubSub.subscribe(AppAiDriftWeb.PubSub, "drift:#{tenant_id}")

      # Periodic refresh for stats
      :timer.send_interval(10_000, self(), :refresh_stats)
    end

    {:ok,
     assign(socket,
       tenant_id: tenant_id,
       active_alerts: fetch_active_alerts(tenant_id),
       recent_alerts: fetch_recent_alerts(tenant_id),
       alert_stats: calculate_alert_stats(tenant_id),
       selected_severity: nil,
       filter_system: nil
     )}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="p-6 max-w-7xl mx-auto">
      <div class="mb-6">
        <h1 class="text-3xl font-bold text-gray-900">Alert Management Center</h1>
        <p class="text-gray-600 mt-1">Real-time monitoring of AI drift alerts</p>
      </div>

      <!-- Alert Statistics Cards -->
      <div class="grid grid-cols-1 md:grid-cols-4 gap-4 mb-8">
        <div class="bg-white rounded-lg shadow p-6">
          <div class="flex items-center">
            <div class="flex-shrink-0">
              <div class="rounded-md bg-blue-500 p-3">
                <svg class="h-6 w-6 text-white" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                  <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M15 17h5l-1.405-1.405A2.032 2.032 0 0118 14.158V11a6.002 6.002 0 00-4-5.659V5a2 2 0 10-4 0v.341C7.67 6.165 6 8.388 6 11v3.159c0 .538-.214 1.055-.595 1.436L4 17h5m6 0v1a3 3 0 11-6 0v-1m6 0H9" />
                </svg>
              </div>
            </div>
            <div class="ml-5">
              <p class="text-sm font-medium text-gray-500">Total Alerts</p>
              <p class="text-2xl font-semibold text-gray-900"><%= @alert_stats.total %></p>
            </div>
          </div>
        </div>

        <div class="bg-white rounded-lg shadow p-6">
          <div class="flex items-center">
            <div class="flex-shrink-0">
              <div class="rounded-md bg-red-500 p-3">
                <svg class="h-6 w-6 text-white" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                  <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M12 9v2m0 4h.01m-6.938 4h13.856c1.54 0 2.502-1.667 1.732-3L13.732 4c-.77-1.333-2.694-1.333-3.464 0L3.34 16c-.77 1.333.192 3 1.732 3z" />
                </svg>
              </div>
            </div>
            <div class="ml-5">
              <p class="text-sm font-medium text-gray-500">Critical</p>
              <p class="text-2xl font-semibold text-red-600"><%= @alert_stats.critical %></p>
            </div>
          </div>
        </div>

        <div class="bg-white rounded-lg shadow p-6">
          <div class="flex items-center">
            <div class="flex-shrink-0">
              <div class="rounded-md bg-yellow-500 p-3">
                <svg class="h-6 w-6 text-white" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                  <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M13 16h-1v-4h-1m1-4h.01M21 12a9 9 0 11-18 0 9 9 0 0118 0z" />
                </svg>
              </div>
            </div>
            <div class="ml-5">
              <p class="text-sm font-medium text-gray-500">Unacknowledged</p>
              <p class="text-2xl font-semibold text-yellow-600"><%= @alert_stats.unacknowledged %></p>
            </div>
          </div>
        </div>

        <div class="bg-white rounded-lg shadow p-6">
          <div class="flex items-center">
            <div class="flex-shrink-0">
              <div class="rounded-md bg-green-500 p-3">
                <svg class="h-6 w-6 text-white" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                  <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M9 12l2 2 4-4m6 2a9 9 0 11-18 0 9 9 0 0118 0z" />
                </svg>
              </div>
            </div>
            <div class="ml-5">
              <p class="text-sm font-medium text-gray-500">Resolved (24h)</p>
              <p class="text-2xl font-semibold text-green-600"><%= @alert_stats.resolved_24h %></p>
            </div>
          </div>
        </div>
      </div>

      <!-- Filters -->
      <div class="bg-white rounded-lg shadow p-4 mb-6">
        <div class="flex items-center space-x-4">
          <div>
            <label class="block text-sm font-medium text-gray-700 mb-1">Severity</label>
            <select phx-change="filter_severity" class="block w-full rounded-md border-gray-300 shadow-sm focus:border-blue-500 focus:ring-blue-500 sm:text-sm">
              <option value="">All Severities</option>
              <option value="critical">Critical</option>
              <option value="high">High</option>
              <option value="medium">Medium</option>
              <option value="low">Low</option>
            </select>
          </div>

          <div class="flex-1">
            <label class="block text-sm font-medium text-gray-700 mb-1">System</label>
            <input
              type="text"
              phx-change="filter_system"
              placeholder="Filter by system ID..."
              class="block w-full rounded-md border-gray-300 shadow-sm focus:border-blue-500 focus:ring-blue-500 sm:text-sm"
            />
          </div>

          <div class="pt-6">
            <button phx-click="clear_filters" class="px-4 py-2 border border-gray-300 rounded-md shadow-sm text-sm font-medium text-gray-700 bg-white hover:bg-gray-50">
              Clear Filters
            </button>
          </div>
        </div>
      </div>

      <!-- Active Alerts List -->
      <div class="bg-white rounded-lg shadow mb-8">
        <div class="px-4 py-5 sm:px-6 border-b border-gray-200">
          <h3 class="text-lg leading-6 font-medium text-gray-900">
            Active Alerts
            <span class="ml-2 inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium bg-red-100 text-red-800">
              <%= length(@active_alerts) %>
            </span>
          </h3>
        </div>
        <div class="max-h-96 overflow-y-auto">
          <%= if @active_alerts == [] do %>
            <div class="text-center py-12 text-gray-500">
              <svg class="mx-auto h-12 w-12 text-gray-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M9 12l2 2 4-4m6 2a9 9 0 11-18 0 9 9 0 0118 0z" />
              </svg>
              <p class="mt-2">No active alerts</p>
            </div>
          <% else %>
            <ul class="divide-y divide-gray-200">
              <%= for alert <- @active_alerts do %>
                <li class="px-4 py-4 hover:bg-gray-50 transition-colors">
                  <div class="flex items-start space-x-3">
                    <div class="flex-shrink-0">
                      <div class={"w-2 h-2 rounded-full mt-2 " <> severity_color(alert.severity)}></div>
                    </div>
                    <div class="min-w-0 flex-1">
                      <div class="flex items-start justify-between">
                        <div>
                          <p class="text-sm font-medium text-gray-900">
                            <%= alert.message %>
                          </p>
                          <p class="text-sm text-gray-500">
                            System: <%= alert.system_id %> · <%= format_time(alert.timestamp) %>
                          </p>
                        </div>
                        <div class="ml-4 flex-shrink-0">
                          <button
                            phx-click="acknowledge_alert"
                            phx-value-id={alert.id}
                            class="inline-flex items-center px-2.5 py-1.5 border border-gray-300 shadow-sm text-xs font-medium rounded text-gray-700 bg-white hover:bg-gray-50 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-blue-500"
                          >
                            Acknowledge
                          </button>
                        </div>
                      </div>
                    </div>
                  </div>
                </li>
              <% end %>
            </ul>
          <% end %>
        </div>
      </div>

      <!-- Recent Alerts History -->
      <div class="bg-white rounded-lg shadow">
        <div class="px-4 py-5 sm:px-6 border-b border-gray-200">
          <h3 class="text-lg leading-6 font-medium text-gray-900">Recent Alert History</h3>
        </div>
        <div class="overflow-hidden">
          <table class="min-w-full divide-y divide-gray-200">
            <thead class="bg-gray-50">
              <tr>
                <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase tracking-wider">
                  Alert
                </th>
                <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase tracking-wider">
                  System
                </th>
                <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase tracking-wider">
                  Severity
                </th>
                <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase tracking-wider">
                  Status
                </th>
                <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase tracking-wider">
                  Time
                </th>
              </tr>
            </thead>
            <tbody class="bg-white divide-y divide-gray-200">
              <%= for alert <- @recent_alerts do %>
                <tr>
                  <td class="px-6 py-4 whitespace-nowrap text-sm text-gray-900">
                    <%= alert.message %>
                  </td>
                  <td class="px-6 py-4 whitespace-nowrap text-sm text-gray-500">
                    <%= alert.system_id %>
                  </td>
                  <td class="px-6 py-4 whitespace-nowrap">
                    <span class={"px-2 inline-flex text-xs leading-5 font-semibold rounded-full " <> severity_badge_color(alert.severity)}>
                      <%= alert.severity %>
                    </span>
                  </td>
                  <td class="px-6 py-4 whitespace-nowrap">
                    <span class={"px-2 inline-flex text-xs leading-5 font-semibold rounded-full " <> status_badge_color(alert.status)}>
                      <%= alert.status %>
                    </span>
                  </td>
                  <td class="px-6 py-4 whitespace-nowrap text-sm text-gray-500">
                    <%= format_time(alert.timestamp) %>
                  </td>
                </tr>
              <% end %>
            </tbody>
          </table>
        </div>
      </div>
    </div>
    """
  end

  # Event Handlers

  @impl true
  def handle_event("filter_severity", %{"value" => severity}, socket) do
    severity_filter = if severity == "", do: nil, else: severity

    {:noreply,
     socket
     |> assign(:selected_severity, severity_filter)
     |> filter_alerts()}
  end

  @impl true
  def handle_event("filter_system", %{"value" => system}, socket) do
    system_filter = if system == "", do: nil, else: system

    {:noreply,
     socket
     |> assign(:filter_system, system_filter)
     |> filter_alerts()}
  end

  @impl true
  def handle_event("clear_filters", _params, socket) do
    {:noreply,
     socket
     |> assign(:selected_severity, nil)
     |> assign(:filter_system, nil)
     |> filter_alerts()}
  end

  @impl true
  def handle_event("acknowledge_alert", %{"id" => alert_id}, socket) do
    # In production, this would update the alert status in the database
    active_alerts =
      Enum.reject(socket.assigns.active_alerts, fn alert ->
        alert.id == alert_id
      end)

    {:noreply,
     socket
     |> assign(:active_alerts, active_alerts)
     |> recalculate_stats()
     |> put_flash(:info, "Alert acknowledged")}
  end

  # PubSub Message Handlers

  @impl true
  def handle_info({:alert_triggered, alert_data}, socket) do
    # Add new alert to active alerts list
    new_alert = %{
      id: alert_data[:alert_id] || Ecto.UUID.generate(),
      message: alert_data[:message] || "New alert",
      severity: alert_data[:severity] || :medium,
      system_id: alert_data[:system_id] || "unknown",
      timestamp: alert_data[:timestamp] || DateTime.utc_now(),
      status: "active"
    }

    active_alerts = [new_alert | socket.assigns.active_alerts] |> Enum.take(50)

    {:noreply,
     socket
     |> assign(:active_alerts, active_alerts)
     |> recalculate_stats()
     |> put_flash(:warning, "New alert: #{new_alert.message}")}
  end

  @impl true
  def handle_info({:alert_resolved, alert_id}, socket) do
    # Remove resolved alert from active list
    active_alerts =
      Enum.reject(socket.assigns.active_alerts, fn alert ->
        alert.id == alert_id
      end)

    {:noreply,
     socket
     |> assign(:active_alerts, active_alerts)
     |> recalculate_stats()}
  end

  @impl true
  def handle_info(:refresh_stats, socket) do
    {:noreply, recalculate_stats(socket)}
  end

  # Private Functions

  defp fetch_active_alerts(_tenant_id) do
    # In production, this would query the database
    []
  end

  defp fetch_recent_alerts(_tenant_id) do
    # In production, this would query the database
    []
  end

  defp calculate_alert_stats(_tenant_id) do
    %{
      total: 0,
      critical: 0,
      unacknowledged: 0,
      resolved_24h: 0
    }
  end

  defp filter_alerts(socket) do
    # Apply filters to alerts
    socket
  end

  defp recalculate_stats(socket) do
    stats = %{
      total: length(socket.assigns.active_alerts),
      critical: Enum.count(socket.assigns.active_alerts, &(&1.severity == :critical)),
      unacknowledged: Enum.count(socket.assigns.active_alerts, &(&1.status == "active")),
      resolved_24h: socket.assigns.alert_stats.resolved_24h
    }

    assign(socket, :alert_stats, stats)
  end

  defp severity_color(:critical), do: "bg-red-500"
  defp severity_color(:high), do: "bg-orange-500"
  defp severity_color(:medium), do: "bg-yellow-500"
  defp severity_color(:low), do: "bg-blue-500"
  defp severity_color(_), do: "bg-gray-500"

  defp severity_badge_color(:critical), do: "bg-red-100 text-red-800"
  defp severity_badge_color(:high), do: "bg-orange-100 text-orange-800"
  defp severity_badge_color(:medium), do: "bg-yellow-100 text-yellow-800"
  defp severity_badge_color(:low), do: "bg-blue-100 text-blue-800"
  defp severity_badge_color(_), do: "bg-gray-100 text-gray-800"

  defp status_badge_color("active"), do: "bg-red-100 text-red-800"
  defp status_badge_color("acknowledged"), do: "bg-yellow-100 text-yellow-800"
  defp status_badge_color("resolved"), do: "bg-green-100 text-green-800"
  defp status_badge_color(_), do: "bg-gray-100 text-gray-800"

  defp format_time(nil), do: "Unknown"

  defp format_time(datetime) do
    # Simple relative time formatting
    seconds_ago = DateTime.diff(DateTime.utc_now(), datetime)

    cond do
      seconds_ago < 60 -> "Just now"
      seconds_ago < 3600 -> "#{div(seconds_ago, 60)} minutes ago"
      seconds_ago < 86400 -> "#{div(seconds_ago, 3600)} hours ago"
      true -> "#{div(seconds_ago, 86400)} days ago"
    end
  end
end
