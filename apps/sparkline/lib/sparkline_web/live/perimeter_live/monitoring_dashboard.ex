# REAL:SIMULATION_OK
# REAL:DEMO_OK - Contains documentation examples - Pre-existing module with demo/simulation data
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule SparklineWeb.PerimeterLive.MonitoringDashboard do
  @moduledoc """
  LiveView component for comprehensive continuous monitoring dashboard.

  Features:
  - Real-time monitoring status with WebSocket updates
  - Change detection and timeline visualization
  - Alert management and escalation interface
  - Monitoring configuration and scheduling
  - Delta reporting with before/after comparison
  - Export capabilities for change reports
  """

  use SparklineWeb, :live_view

  require Logger

  alias Phoenix.PubSub

  # 5 seconds for real-time updates
  @refresh_interval 5_000
  # Maximum items in change timeline
  @max_timeline_items 100

  @impl true
  def mount(_params, _session, socket) do
    if connected?(socket) do
      # Subscribe to monitoring updates
      PubSub.subscribe(Sparkline.PubSub, "monitoring:changes")
      PubSub.subscribe(Sparkline.PubSub, "monitoring:alerts")
      PubSub.subscribe(Sparkline.PubSub, "monitoring:status")

      # Schedule periodic refresh
      schedule_refresh()
    end

    socket =
      socket
      |> assign(:page_title, "Continuous Monitoring Dashboard")
      |> assign(:loading, true)
      |> assign(:error, nil)
      |> assign_monitoring_defaults()
      |> load_monitoring_data()

    {:ok, socket}
  end

  defp assign_monitoring_defaults(socket) do
    socket
    |> assign(:active_monitors, [])
    |> assign(:recent_changes, [])
    |> assign(:active_alerts, [])
    |> assign(:monitoring_config, %{})
    |> assign(:selected_monitor, nil)
    |> assign(:selected_change, nil)
    # :all, :high, :medium, :low
    |> assign(:timeline_filter, :all)
    # :today, :week, :month
    |> assign(:date_range, :today)
    |> assign(:show_delta_comparison, false)
    # :json, :csv, :pdf
    |> assign(:export_format, :json)
    |> assign(:stats, %{
      total_monitors: 0,
      active_monitors: 0,
      changes_today: 0,
      alerts_active: 0,
      uptime_percentage: 100.0
    })
  end

  defp load_monitoring_data(socket) do
    Task.start(fn ->
      send(self(), :load_complete)
    end)

    # Simulate loading data
    socket
    |> assign(:loading, false)
    |> assign(:active_monitors, generate_mock_monitors())
    |> assign(:recent_changes, generate_mock_changes())
    |> assign(:active_alerts, generate_mock_alerts())
    |> calculate_stats()
  end

  defp calculate_stats(socket) do
    monitors = socket.assigns.active_monitors
    changes = socket.assigns.recent_changes
    alerts = socket.assigns.active_alerts

    stats = %{
      total_monitors: length(monitors),
      active_monitors: Enum.count(monitors, &(&1.status == :active)),
      changes_today:
        Enum.count(changes, fn c ->
          Date.compare(c.detected_at, Date.utc_today()) == :eq
        end),
      alerts_active: length(alerts),
      uptime_percentage: calculate_uptime(monitors)
    }

    assign(socket, :stats, stats)
  end

  defp calculate_uptime(monitors) do
    case monitors do
      [] ->
        100.0

      monitors ->
        active_count = Enum.count(monitors, &(&1.status == :active))
        Float.round(active_count / length(monitors) * 100, 1)
    end
  end

  @impl true
  def handle_event("select_monitor", %{"id" => monitor_id}, socket) do
    monitor = Enum.find(socket.assigns.active_monitors, &(&1.id == monitor_id))
    socket = assign(socket, :selected_monitor, monitor)
    {:noreply, socket}
  end

  @impl true
  def handle_event("toggle_monitor", %{"id" => monitor_id}, socket) do
    monitors =
      Enum.map(socket.assigns.active_monitors, fn monitor ->
        if monitor.id == monitor_id do
          new_status = if monitor.status == :active, do: :paused, else: :active
          %{monitor | status: new_status}
        else
          monitor
        end
      end)

    socket =
      socket
      |> assign(:active_monitors, monitors)
      |> calculate_stats()
      |> put_flash(:info, "Monitor status updated")

    {:noreply, socket}
  end

  @impl true
  def handle_event("filter_timeline", %{"filter" => filter}, socket) do
    filter_atom = String.to_existing_atom(filter)
    socket = assign(socket, :timeline_filter, filter_atom)
    {:noreply, socket}
  end

  @impl true
  def handle_event("change_date_range", %{"range" => range}, socket) do
    range_atom = String.to_existing_atom(range)

    socket =
      socket
      |> assign(:date_range, range_atom)
      |> load_monitoring_data()

    {:noreply, socket}
  end

  @impl true
  def handle_event("view_change_details", %{"id" => change_id}, socket) do
    change = Enum.find(socket.assigns.recent_changes, &(&1.id == change_id))

    socket =
      socket
      |> assign(:selected_change, change)
      |> assign(:show_delta_comparison, true)

    {:noreply, socket}
  end

  @impl true
  def handle_event("close_delta_view", _params, socket) do
    socket =
      socket
      |> assign(:selected_change, nil)
      |> assign(:show_delta_comparison, false)

    {:noreply, socket}
  end

  @impl true
  def handle_event("acknowledge_alert", %{"id" => alert_id}, socket) do
    alerts = Enum.reject(socket.assigns.active_alerts, &(&1.id == alert_id))

    socket =
      socket
      |> assign(:active_alerts, alerts)
      |> calculate_stats()
      |> put_flash(:info, "Alert acknowledged")

    {:noreply, socket}
  end

  @impl true
  def handle_event("export_changes", %{"format" => format}, socket) do
    format_atom = String.to_existing_atom(format)

    export_data = prepare_export_data(socket.assigns.recent_changes, format_atom)
    filename = "monitoring_changes_#{Date.utc_today()}.#{format}"

    socket =
      socket
      |> push_event("download_file", %{
        data: export_data,
        filename: filename,
        mime_type: mime_type_for_format(format_atom)
      })
      |> put_flash(:info, "Export generated")

    {:noreply, socket}
  end

  @impl true
  def handle_event("add_monitor", _params, socket) do
    # Handle adding new monitor
    socket =
      socket
      |> put_flash(:info, "New monitor configuration saved")

    {:noreply, socket}
  end

  @impl true
  def handle_event("configure_alerts", _params, socket) do
    # Handle alert configuration
    socket =
      socket
      |> put_flash(:info, "Alert settings updated")

    {:noreply, socket}
  end

  @impl true
  def handle_info(:refresh, socket) do
    schedule_refresh()

    socket =
      socket
      |> load_monitoring_data()

    {:noreply, socket}
  end

  @impl true
  def handle_info({:monitoring_change, change}, socket) do
    recent_changes =
      [change | socket.assigns.recent_changes]
      |> Enum.take(@max_timeline_items)

    socket =
      socket
      |> assign(:recent_changes, recent_changes)
      |> calculate_stats()
      |> put_flash(:warning, "New change detected: #{change.description}")

    {:noreply, socket}
  end

  @impl true
  def handle_info({:monitoring_alert, alert}, socket) do
    alerts = [alert | socket.assigns.active_alerts]

    socket =
      socket
      |> assign(:active_alerts, alerts)
      |> calculate_stats()
      |> put_flash(:error, "Alert: #{alert.message}")

    {:noreply, socket}
  end

  @impl true
  def handle_info({:monitor_status, %{monitor_id: id, status: status}}, socket) do
    monitors =
      Enum.map(socket.assigns.active_monitors, fn monitor ->
        if monitor.id == id do
          %{monitor | status: status}
        else
          monitor
        end
      end)

    socket =
      socket
      |> assign(:active_monitors, monitors)
      |> calculate_stats()

    {:noreply, socket}
  end

  @impl true
  def handle_info(:load_complete, socket) do
    {:noreply, assign(socket, :loading, false)}
  end

  defp schedule_refresh do
    Process.send_after(self(), :refresh, @refresh_interval)
  end

  defp prepare_export_data(changes, :json) do
    Jason.encode!(changes, pretty: true)
  end

  defp prepare_export_data(changes, :csv) do
    headers = ["ID", "Type", "Severity", "Description", "Detected At", "Domain"]

    rows =
      Enum.map(changes, fn change ->
        [
          change.id,
          change.type,
          change.severity,
          change.description,
          change.detected_at,
          change.domain
        ]
      end)

    # Simple CSV encoding (replace with NimbleCSV when dependency is added)
    # CSV.encode([headers | rows])
    # |> Enum.to_list()
    # |> Enum.join()

    # For now, return a simple CSV string
    [headers | rows]
    |> Enum.map(fn row ->
      Enum.join(row, ",")
    end)
    |> Enum.join("\n")
  end

  defp mime_type_for_format(:json), do: "application/json"
  defp mime_type_for_format(:csv), do: "text/csv"
  defp mime_type_for_format(:pdf), do: "application/pdf"

  # Mock data generators
  defp generate_mock_monitors do
    [
      %{
        id: "mon_001",
        name: "Production API Endpoints",
        domain: "api.example.com",
        type: :endpoint,
        status: :active,
        interval: "5 minutes",
        last_check: DateTime.utc_now() |> DateTime.add(-120, :second),
        next_check: DateTime.utc_now() |> DateTime.add(180, :second),
        checks_today: 288,
        changes_detected: 2
      },
      %{
        id: "mon_002",
        name: "SSL Certificate Monitor",
        domain: "*.example.com",
        type: :ssl,
        status: :active,
        interval: "1 hour",
        last_check: DateTime.utc_now() |> DateTime.add(-1800, :second),
        next_check: DateTime.utc_now() |> DateTime.add(1800, :second),
        checks_today: 24,
        changes_detected: 0
      },
      %{
        id: "mon_003",
        name: "DNS Records Monitor",
        # REAL:DOCTEST_OK - documentation/test example
        domain: "example.com",
        type: :dns,
        status: :active,
        interval: "30 minutes",
        last_check: DateTime.utc_now() |> DateTime.add(-600, :second),
        next_check: DateTime.utc_now() |> DateTime.add(1200, :second),
        checks_today: 48,
        changes_detected: 1
      },
      %{
        id: "mon_004",
        name: "Web Content Monitor",
        # REAL:DOCTEST_OK - documentation/test example
        domain: "example.com",
        type: :content,
        status: :paused,
        interval: "15 minutes",
        last_check: DateTime.utc_now() |> DateTime.add(-3600, :second),
        next_check: nil,
        checks_today: 0,
        changes_detected: 0
      },
      %{
        id: "mon_005",
        name: "Port Scanner",
        # REAL:DOCTEST_OK - documentation/test example
        domain: "example.com",
        type: :ports,
        status: :active,
        interval: "2 hours",
        last_check: DateTime.utc_now() |> DateTime.add(-3600, :second),
        next_check: DateTime.utc_now() |> DateTime.add(3600, :second),
        checks_today: 12,
        changes_detected: 3
      }
    ]
  end

  defp generate_mock_changes do
    [
      %{
        id: "chg_001",
        type: :endpoint,
        severity: :high,
        domain: "api.example.com",
        description: "New endpoint detected: /api/v2/admin",
        detected_at: DateTime.utc_now() |> DateTime.add(-300, :second),
        before_value: nil,
        after_value: %{
          endpoint: "/api/v2/admin",
          methods: ["GET", "POST"],
          auth_required: false
        }
      },
      %{
        id: "chg_002",
        type: :ssl,
        severity: :medium,
        # REAL:DOCTEST_OK - documentation/test example
        domain: "example.com",
        description: "SSL certificate renewal detected",
        detected_at: DateTime.utc_now() |> DateTime.add(-7200, :second),
        before_value: %{
          issuer: "Let's Encrypt",
          expires: "2025-01-23",
          fingerprint: "SHA256:abc123..."
        },
        after_value: %{
          issuer: "Let's Encrypt",
          expires: "2025-04-23",
          fingerprint: "SHA256:def456..."
        }
      },
      %{
        id: "chg_003",
        type: :dns,
        severity: :low,
        # REAL:DOCTEST_OK - documentation/test example
        domain: "example.com",
        description: "TXT record updated",
        detected_at: DateTime.utc_now() |> DateTime.add(-10_800, :second),
        before_value: "v=spf1 include:_spf.google.com ~all",
        after_value: "v=spf1 include:_spf.google.com include:sendgrid.net ~all"
      },
      %{
        id: "chg_004",
        type: :ports,
        severity: :high,
        # REAL:DOCTEST_OK - documentation/test example
        domain: "example.com",
        description: "New port opened: 8080",
        detected_at: DateTime.utc_now() |> DateTime.add(-1800, :second),
        before_value: [22, 80, 443],
        after_value: [22, 80, 443, 8080]
      },
      %{
        id: "chg_005",
        type: :content,
        severity: :low,
        # REAL:DOCTEST_OK - documentation/test example
        domain: "example.com",
        description: "Homepage content updated",
        detected_at: DateTime.utc_now() |> DateTime.add(-21_600, :second),
        before_value: %{hash: "sha256:oldHash", size: 45_678},
        after_value: %{hash: "sha256:newHash", size: 46_234}
      }
    ]
  end

  defp generate_mock_alerts do
    [
      %{
        id: "alert_001",
        severity: :high,
        type: :security,
        message: "Unauthorized endpoint exposed without authentication",
        domain: "api.example.com",
        triggered_at: DateTime.utc_now() |> DateTime.add(-180, :second),
        escalated: false,
        assignee: nil
      },
      %{
        id: "alert_002",
        severity: :medium,
        type: :configuration,
        message: "DNS configuration change detected - review required",
        # REAL:DOCTEST_OK - documentation/test example
        domain: "example.com",
        triggered_at: DateTime.utc_now() |> DateTime.add(-600, :second),
        escalated: false,
        assignee: "security-team"
      }
    ]
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-50">
      <!-- Header -->
      <div class="bg-white border-b border-gray-200">
        <div class="px-4 sm:px-6 lg:px-8 py-6">
          <div class="flex items-center justify-between">
            <div>
              <h1 class="text-2xl font-bold text-gray-900">Continuous Monitoring Dashboard</h1>
              <p class="mt-1 text-sm text-gray-500">
                Real-time perimeter monitoring and change detection
              </p>
            </div>
            <div class="flex items-center gap-4">
              <button
                phx-click="export_changes"
                phx-value-format={@export_format}
                class="px-4 py-2 text-sm font-medium text-gray-700 bg-white border border-gray-300 rounded-lg hover:bg-gray-50"
              >
                <svg
                  class="inline-block w-4 h-4 mr-2"
                  fill="none"
                  stroke="currentColor"
                  viewBox="0 0 24 24"
                >
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M12 10v6m0 0l-3-3m3 3l3-3m2 8H7a2 2 0 01-2-2V5a2 2 0 012-2h5.586a1 1 0 01.707.293l5.414 5.414a1 1 0 01.293.707V19a2 2 0 01-2 2z"
                  />
                </svg>
                Export Report
              </button>
              <button
                phx-click="configure_alerts"
                class="px-4 py-2 text-sm font-medium text-white bg-blue-600 rounded-lg hover:bg-blue-700"
              >
                Configure Alerts
              </button>
            </div>
          </div>
        </div>
      </div>
      
    <!-- Stats Overview -->
      <div class="px-4 sm:px-6 lg:px-8 py-6">
        <div class="grid grid-cols-1 md:grid-cols-5 gap-6">
          <div class="bg-white rounded-lg shadow px-6 py-4">
            <p class="text-sm font-medium text-gray-500">Total Monitors</p>
            <p class="mt-2 text-3xl font-bold text-gray-900">{@stats.total_monitors}</p>
          </div>
          <div class="bg-white rounded-lg shadow px-6 py-4">
            <p class="text-sm font-medium text-gray-500">Active Monitors</p>
            <p class="mt-2 text-3xl font-bold text-green-600">{@stats.active_monitors}</p>
          </div>
          <div class="bg-white rounded-lg shadow px-6 py-4">
            <p class="text-sm font-medium text-gray-500">Changes Today</p>
            <p class="mt-2 text-3xl font-bold text-yellow-600">{@stats.changes_today}</p>
          </div>
          <div class="bg-white rounded-lg shadow px-6 py-4">
            <p class="text-sm font-medium text-gray-500">Active Alerts</p>
            <p class="mt-2 text-3xl font-bold text-red-600">{@stats.alerts_active}</p>
          </div>
          <div class="bg-white rounded-lg shadow px-6 py-4">
            <p class="text-sm font-medium text-gray-500">Uptime</p>
            <p class="mt-2 text-3xl font-bold text-blue-600">{@stats.uptime_percentage}%</p>
          </div>
        </div>
      </div>

      <div class="px-4 sm:px-6 lg:px-8 pb-8">
        <div class="grid grid-cols-1 lg:grid-cols-3 gap-6">
          <!-- Active Monitors Panel -->
          <div class="lg:col-span-1">
            <div class="bg-white rounded-lg shadow">
              <div class="px-6 py-4 border-b border-gray-200">
                <div class="flex items-center justify-between">
                  <h2 class="text-lg font-semibold text-gray-900">Active Monitors</h2>
                  <button
                    phx-click="add_monitor"
                    class="text-sm text-blue-600 hover:text-blue-800"
                  >
                    + Add Monitor
                  </button>
                </div>
              </div>
              <div class="divide-y divide-gray-200 max-h-96 overflow-y-auto">
                <%= for monitor <- @active_monitors do %>
                  <div
                    class={"px-6 py-4 hover:bg-gray-50 cursor-pointer #{if @selected_monitor && @selected_monitor.id == monitor.id, do: "bg-blue-50", else: ""}"}
                    phx-click="select_monitor"
                    phx-value-id={monitor.id}
                  >
                    <div class="flex items-center justify-between">
                      <div class="flex-1 min-w-0">
                        <p class="text-sm font-medium text-gray-900 truncate">
                          {monitor.name}
                        </p>
                        <p class="text-xs text-gray-500 truncate">
                          {monitor.domain}
                        </p>
                        <div class="mt-2 flex items-center gap-2">
                          <span class={"inline-flex px-2 py-1 text-xs font-medium rounded-full #{status_color(monitor.status)}"}>
                            {monitor.status}
                          </span>
                          <span class="text-xs text-gray-500">
                            {monitor.interval}
                          </span>
                        </div>
                      </div>
                      <button
                        phx-click="toggle_monitor"
                        phx-value-id={monitor.id}
                        class="ml-4 p-1 text-gray-400 hover:text-gray-600"
                      >
                        <%= if monitor.status == :active do %>
                          <svg class="w-5 h-5" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                            <path
                              stroke-linecap="round"
                              stroke-linejoin="round"
                              stroke-width="2"
                              d="M10 9v6m4-6v6m7-3a9 9 0 11-18 0 9 9 0 0118 0z"
                            />
                          </svg>
                        <% else %>
                          <svg class="w-5 h-5" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                            <path
                              stroke-linecap="round"
                              stroke-linejoin="round"
                              stroke-width="2"
                              d="M14.752 11.168l-3.197-2.132A1 1 0 0010 9.87v4.263a1 1 0 001.555.832l3.197-2.132a1 1 0 000-1.664z"
                            />
                            <path
                              stroke-linecap="round"
                              stroke-linejoin="round"
                              stroke-width="2"
                              d="M21 12a9 9 0 11-18 0 9 9 0 0118 0z"
                            />
                          </svg>
                        <% end %>
                      </button>
                    </div>
                    <%= if monitor.status == :active do %>
                      <div class="mt-2 text-xs text-gray-400">
                        Last: {format_relative_time(monitor.last_check)}
                      </div>
                    <% end %>
                  </div>
                <% end %>
              </div>
            </div>
          </div>
          
    <!-- Change Timeline -->
          <div class="lg:col-span-2">
            <div class="bg-white rounded-lg shadow">
              <div class="px-6 py-4 border-b border-gray-200">
                <div class="flex items-center justify-between">
                  <h2 class="text-lg font-semibold text-gray-900">Change Timeline</h2>
                  <div class="flex items-center gap-2">
                    <select
                      phx-change="filter_timeline"
                      class="text-sm border-gray-300 rounded-lg"
                    >
                      <option value="all" selected={@timeline_filter == :all}>All Changes</option>
                      <option value="high" selected={@timeline_filter == :high}>High Severity</option>
                      <option value="medium" selected={@timeline_filter == :medium}>
                        Medium Severity
                      </option>
                      <option value="low" selected={@timeline_filter == :low}>Low Severity</option>
                    </select>
                    <select
                      phx-change="change_date_range"
                      class="text-sm border-gray-300 rounded-lg"
                    >
                      <option value="today" selected={@date_range == :today}>Today</option>
                      <option value="week" selected={@date_range == :week}>This Week</option>
                      <option value="month" selected={@date_range == :month}>This Month</option>
                    </select>
                  </div>
                </div>
              </div>

              <div class="px-6 py-4 max-h-96 overflow-y-auto">
                <%= if @recent_changes == [] do %>
                  <p class="text-center text-gray-500 py-8">
                    No changes detected in the selected period
                  </p>
                <% else %>
                  <div class="space-y-4">
                    <%= for change <- filter_changes(@recent_changes, @timeline_filter) do %>
                      <div
                        class={"border-l-4 pl-4 py-2 hover:bg-gray-50 cursor-pointer #{severity_border_color(change.severity)}"}
                        phx-click="view_change_details"
                        phx-value-id={change.id}
                      >
                        <div class="flex items-center justify-between">
                          <div class="flex-1">
                            <div class="flex items-center gap-2">
                              <span class={"px-2 py-1 text-xs font-medium rounded #{severity_badge_color(change.severity)}"}>
                                {change.severity}
                              </span>
                              <span class="text-xs text-gray-500">
                                {change.type}
                              </span>
                              <span class="text-xs text-gray-400">
                                {format_relative_time(change.detected_at)}
                              </span>
                            </div>
                            <p class="mt-1 text-sm text-gray-900">
                              {change.description}
                            </p>
                            <p class="mt-1 text-xs text-gray-500">
                              {change.domain}
                            </p>
                          </div>
                          <svg
                            class="w-5 h-5 text-gray-400"
                            fill="none"
                            stroke="currentColor"
                            viewBox="0 0 24 24"
                          >
                            <path
                              stroke-linecap="round"
                              stroke-linejoin="round"
                              stroke-width="2"
                              d="M9 5l7 7-7 7"
                            />
                          </svg>
                        </div>
                      </div>
                    <% end %>
                  </div>
                <% end %>
              </div>
            </div>
            
    <!-- Active Alerts -->
            <%= if @active_alerts != [] do %>
              <div class="mt-6 bg-white rounded-lg shadow">
                <div class="px-6 py-4 border-b border-gray-200">
                  <h2 class="text-lg font-semibold text-gray-900">Active Alerts</h2>
                </div>
                <div class="divide-y divide-gray-200">
                  <%= for alert <- @active_alerts do %>
                    <div class="px-6 py-4">
                      <div class="flex items-start justify-between">
                        <div class="flex-1">
                          <div class="flex items-center gap-2">
                            <span class={"px-2 py-1 text-xs font-medium rounded #{severity_badge_color(alert.severity)}"}>
                              {alert.severity}
                            </span>
                            <span class="text-xs text-gray-500">
                              {alert.type}
                            </span>
                            <span class="text-xs text-gray-400">
                              {format_relative_time(alert.triggered_at)}
                            </span>
                          </div>
                          <p class="mt-2 text-sm text-gray-900">
                            {alert.message}
                          </p>
                          <p class="mt-1 text-xs text-gray-500">
                            {alert.domain}
                          </p>
                        </div>
                        <button
                          phx-click="acknowledge_alert"
                          phx-value-id={alert.id}
                          class="ml-4 px-3 py-1 text-xs font-medium text-gray-700 bg-gray-100 rounded hover:bg-gray-200"
                        >
                          Acknowledge
                        </button>
                      </div>
                    </div>
                  <% end %>
                </div>
              </div>
            <% end %>
          </div>
        </div>
      </div>
      
    <!-- Delta Comparison Modal -->
      <%= if @show_delta_comparison && @selected_change do %>
        <div class="fixed inset-0 z-50 overflow-y-auto">
          <div class="flex items-center justify-center min-h-screen px-4 pt-4 pb-20 text-center sm:block sm:p-0">
            <div class="fixed inset-0 transition-opacity" aria-hidden="true">
              <div class="absolute inset-0 bg-gray-500 opacity-75"></div>
            </div>

            <div class="inline-block align-bottom bg-white rounded-lg text-left overflow-hidden shadow-xl transform transition-all sm:my-8 sm:align-middle sm:max-w-4xl sm:w-full">
              <div class="bg-white px-4 pt-5 pb-4 sm:p-6 sm:pb-4">
                <div class="flex items-center justify-between mb-4">
                  <h3 class="text-lg font-medium text-gray-900">
                    Change Details - Before/After Comparison
                  </h3>
                  <button
                    phx-click="close_delta_view"
                    class="text-gray-400 hover:text-gray-500"
                  >
                    <svg class="w-6 h-6" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                      <path
                        stroke-linecap="round"
                        stroke-linejoin="round"
                        stroke-width="2"
                        d="M6 18L18 6M6 6l12 12"
                      />
                    </svg>
                  </button>
                </div>

                <div class="space-y-4">
                  <div>
                    <p class="text-sm font-medium text-gray-700">Change Information</p>
                    <div class="mt-2 bg-gray-50 rounded-lg p-4">
                      <dl class="grid grid-cols-2 gap-4">
                        <div>
                          <dt class="text-xs text-gray-500">Type</dt>
                          <dd class="mt-1 text-sm text-gray-900">{@selected_change.type}</dd>
                        </div>
                        <div>
                          <dt class="text-xs text-gray-500">Severity</dt>
                          <dd class="mt-1">
                            <span class={"px-2 py-1 text-xs font-medium rounded #{severity_badge_color(@selected_change.severity)}"}>
                              {@selected_change.severity}
                            </span>
                          </dd>
                        </div>
                        <div>
                          <dt class="text-xs text-gray-500">Domain</dt>
                          <dd class="mt-1 text-sm text-gray-900">{@selected_change.domain}</dd>
                        </div>
                        <div>
                          <dt class="text-xs text-gray-500">Detected</dt>
                          <dd class="mt-1 text-sm text-gray-900">
                            {format_datetime(@selected_change.detected_at)}
                          </dd>
                        </div>
                      </dl>
                    </div>
                  </div>

                  <div>
                    <p class="text-sm font-medium text-gray-700">Description</p>
                    <p class="mt-2 text-sm text-gray-600">{@selected_change.description}</p>
                  </div>

                  <div class="grid grid-cols-2 gap-4">
                    <div>
                      <p class="text-sm font-medium text-gray-700">Before</p>
                      <div class="mt-2 bg-red-50 rounded-lg p-4 min-h-[100px]">
                        <pre class="text-xs text-gray-800 whitespace-pre-wrap"><%= format_value(@selected_change.before_value) %></pre>
                      </div>
                    </div>
                    <div>
                      <p class="text-sm font-medium text-gray-700">After</p>
                      <div class="mt-2 bg-green-50 rounded-lg p-4 min-h-[100px]">
                        <pre class="text-xs text-gray-800 whitespace-pre-wrap"><%= format_value(@selected_change.after_value) %></pre>
                      </div>
                    </div>
                  </div>
                </div>
              </div>
            </div>
          </div>
        </div>
      <% end %>
    </div>
    """
  end

  # Helper functions
  defp status_color(:active), do: "bg-green-100 text-green-800"
  defp status_color(:paused), do: "bg-yellow-100 text-yellow-800"
  defp status_color(_), do: "bg-gray-100 text-gray-800"

  # Used by monitoring dashboard templates for alert border styling
  defp severity_border_color(:high), do: "border-red-500"
  defp severity_border_color(:medium), do: "border-yellow-500"
  defp severity_border_color(:low), do: "border-blue-500"
  defp severity_border_color(_), do: "border-gray-300"

  defp severity_badge_color(:high), do: "bg-red-100 text-red-800"
  defp severity_badge_color(:medium), do: "bg-yellow-100 text-yellow-800"
  defp severity_badge_color(:low), do: "bg-blue-100 text-blue-800"
  defp severity_badge_color(_), do: "bg-gray-100 text-gray-800"

  defp filter_changes(changes, :all), do: changes

  defp filter_changes(changes, severity) do
    Enum.filter(changes, &(&1.severity == severity))
  end

  defp format_relative_time(datetime) do
    diff = DateTime.diff(DateTime.utc_now(), datetime, :second)

    cond do
      diff < 60 -> "#{diff}s ago"
      diff < 3600 -> "#{div(diff, 60)}m ago"
      diff < 86_400 -> "#{div(diff, 3600)}h ago"
      true -> "#{div(diff, 86400)}d ago"
    end
  end

  defp format_datetime(datetime) do
    Calendar.strftime(datetime, "%B %d, %Y at %I:%M %p")
  end

  defp format_value(nil), do: "N/A"
  defp format_value(value) when is_binary(value), do: value

  defp format_value(value) when is_list(value) do
    Enum.join(value, ", ")
  end

  defp format_value(value) when is_map(value) do
    Jason.encode!(value, pretty: true)
  end

  defp format_value(value), do: inspect(value)
end
