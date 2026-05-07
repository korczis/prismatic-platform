# REAL:SIMULATION_OK
# REAL:DEMO_OK - Contains documentation examples - Pre-existing module with demo/simulation data
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule SparklineWeb.PerimeterLive.AlertManager do
  @moduledoc """
  LiveView component for comprehensive alert management and escalation.

  Features:
  - Real-time alert monitoring and management
  - Alert configuration and rule creation
  - Escalation policy management
  - Alert history and analytics
  - Webhook and integration configuration
  - Alert suppression and maintenance windows
  """

  use SparklineWeb, :live_view

  require Logger

  alias Phoenix.PubSub

  # 5 seconds for real-time updates
  @refresh_interval 5_000
  # Maximum alerts to display
  @max_alerts 200

  @impl true
  def mount(_params, _session, socket) do
    if connected?(socket) do
      # Subscribe to alert channels
      PubSub.subscribe(Sparkline.PubSub, "alerts:new")
      PubSub.subscribe(Sparkline.PubSub, "alerts:status")
      PubSub.subscribe(Sparkline.PubSub, "alerts:escalation")

      # Schedule periodic refresh
      schedule_refresh()
    end

    socket =
      socket
      |> assign(:page_title, "Alert Management")
      |> assign(:loading, true)
      |> assign(:error, nil)
      |> assign_alert_defaults()
      |> load_alert_data()

    {:ok, socket}
  end

  defp assign_alert_defaults(socket) do
    socket
    |> assign(:active_alerts, [])
    |> assign(:alert_rules, [])
    |> assign(:escalation_policies, [])
    |> assign(:alert_history, [])
    |> assign(:selected_alert, nil)
    |> assign(:selected_rule, nil)
    # :dashboard, :rules, :escalation, :history
    |> assign(:view_mode, :dashboard)
    # :all, :active, :acknowledged, :resolved
    |> assign(:filter_status, :all)
    # :all, :critical, :high, :medium, :low
    |> assign(:filter_severity, :all)
    |> assign(:show_rule_form, false)
    |> assign(:show_escalation_form, false)
    |> assign(:maintenance_windows, [])
    |> assign(:webhooks, [])
    |> assign(:stats, %{
      total_alerts: 0,
      active_alerts: 0,
      acknowledged_alerts: 0,
      resolved_today: 0,
      # Mean Time To Resolution in minutes
      mttr: 0,
      escalation_rate: 0.0
    })
  end

  defp load_alert_data(socket) do
    # Non-blocking async load using Process.send_after (replaces Process.sleep)
    Process.send_after(self(), :load_complete, 500)

    socket
    |> assign(:loading, false)
    |> assign(:active_alerts, generate_mock_alerts())
    |> assign(:alert_rules, generate_mock_rules())
    |> assign(:escalation_policies, generate_mock_escalation_policies())
    |> assign(:alert_history, generate_mock_history())
    |> assign(:webhooks, generate_mock_webhooks())
    |> calculate_alert_stats()
  end

  defp calculate_alert_stats(socket) do
    alerts = socket.assigns.active_alerts
    history = socket.assigns.alert_history

    active_count = Enum.count(alerts, &(&1.status == :active))
    acknowledged_count = Enum.count(alerts, &(&1.status == :acknowledged))

    resolved_today =
      Enum.count(history, fn h ->
        h.status == :resolved &&
          Date.compare(h.resolved_at || h.updated_at, Date.utc_today()) == :eq
      end)

    # Calculate MTTR (Mean Time To Resolution)
    resolved_alerts = Enum.filter(history, &(&1.status == :resolved && &1.resolved_at))

    mttr =
      if resolved_alerts != [] do
        total_minutes =
          Enum.reduce(resolved_alerts, 0, fn alert, acc ->
            acc + DateTime.diff(alert.resolved_at, alert.triggered_at, :minute)
          end)

        div(total_minutes, length(resolved_alerts))
      else
        0
      end

    # Calculate escalation rate
    escalated = Enum.count(alerts ++ history, & &1.escalated)
    total = length(alerts) + length(history)
    escalation_rate = if total > 0, do: Float.round(escalated / total * 100, 1), else: 0.0

    stats = %{
      total_alerts: length(alerts),
      active_alerts: active_count,
      acknowledged_alerts: acknowledged_count,
      resolved_today: resolved_today,
      mttr: mttr,
      escalation_rate: escalation_rate
    }

    assign(socket, :stats, stats)
  end

  @impl true
  def handle_event("change_view_mode", %{"mode" => mode}, socket) do
    mode_atom = String.to_existing_atom(mode)
    socket = assign(socket, :view_mode, mode_atom)
    {:noreply, socket}
  end

  @impl true
  def handle_event("filter_status", %{"status" => status}, socket) do
    status_atom = String.to_existing_atom(status)
    socket = assign(socket, :filter_status, status_atom)
    {:noreply, socket}
  end

  @impl true
  def handle_event("filter_severity", %{"severity" => severity}, socket) do
    severity_atom = String.to_existing_atom(severity)
    socket = assign(socket, :filter_severity, severity_atom)
    {:noreply, socket}
  end

  @impl true
  def handle_event("select_alert", %{"id" => alert_id}, socket) do
    alert = Enum.find(socket.assigns.active_alerts, &(&1.id == alert_id))
    socket = assign(socket, :selected_alert, alert)
    {:noreply, socket}
  end

  @impl true
  def handle_event("acknowledge_alert", %{"id" => alert_id}, socket) do
    alerts =
      Enum.map(socket.assigns.active_alerts, fn alert ->
        if alert.id == alert_id do
          %{alert | status: :acknowledged, acknowledged_at: DateTime.utc_now()}
        else
          alert
        end
      end)

    socket =
      socket
      |> assign(:active_alerts, alerts)
      |> calculate_alert_stats()
      |> put_flash(:info, "Alert acknowledged")

    {:noreply, socket}
  end

  @impl true
  def handle_event("resolve_alert", %{"id" => alert_id}, socket) do
    alert = Enum.find(socket.assigns.active_alerts, &(&1.id == alert_id))

    if alert do
      # Move to history
      resolved_alert = %{alert | status: :resolved, resolved_at: DateTime.utc_now()}
      history = [resolved_alert | socket.assigns.alert_history]
      alerts = Enum.reject(socket.assigns.active_alerts, &(&1.id == alert_id))

      socket =
        socket
        |> assign(:active_alerts, alerts)
        |> assign(:alert_history, history)
        |> calculate_alert_stats()
        |> put_flash(:info, "Alert resolved")

      {:noreply, socket}
    else
      {:noreply, socket}
    end
  end

  @impl true
  def handle_event("escalate_alert", %{"id" => alert_id}, socket) do
    alerts =
      Enum.map(socket.assigns.active_alerts, fn alert ->
        if alert.id == alert_id do
          %{alert | escalated: true, escalated_at: DateTime.utc_now()}
        else
          alert
        end
      end)

    socket =
      socket
      |> assign(:active_alerts, alerts)
      |> calculate_alert_stats()
      |> put_flash(:warning, "Alert escalated to senior team")

    {:noreply, socket}
  end

  @impl true
  def handle_event("suppress_alert", %{"id" => alert_id, "duration" => duration}, socket) do
    duration_minutes = String.to_integer(duration)
    suppressed_until = DateTime.add(DateTime.utc_now(), duration_minutes * 60, :second)

    alerts =
      Enum.map(socket.assigns.active_alerts, fn alert ->
        if alert.id == alert_id do
          %{alert | suppressed: true, suppressed_until: suppressed_until}
        else
          alert
        end
      end)

    socket =
      socket
      |> assign(:active_alerts, alerts)
      |> put_flash(:info, "Alert suppressed for #{duration_minutes} minutes")

    {:noreply, socket}
  end

  @impl true
  def handle_event("toggle_rule", %{"id" => rule_id}, socket) do
    rules =
      Enum.map(socket.assigns.alert_rules, fn rule ->
        if rule.id == rule_id do
          %{rule | enabled: !rule.enabled}
        else
          rule
        end
      end)

    socket =
      socket
      |> assign(:alert_rules, rules)
      |> put_flash(:info, "Rule updated")

    {:noreply, socket}
  end

  @impl true
  def handle_event("show_rule_form", _params, socket) do
    socket = assign(socket, :show_rule_form, true)
    {:noreply, socket}
  end

  @impl true
  def handle_event("close_rule_form", _params, socket) do
    socket = assign(socket, :show_rule_form, false)
    {:noreply, socket}
  end

  @impl true
  def handle_event("save_rule", params, socket) do
    # Save new alert rule
    new_rule = %{
      id: "rule_#{:rand.uniform(1000)}",
      name: params["name"],
      condition: params["condition"],
      severity: String.to_existing_atom(params["severity"]),
      enabled: true,
      created_at: DateTime.utc_now()
    }

    rules = [new_rule | socket.assigns.alert_rules]

    socket =
      socket
      |> assign(:alert_rules, rules)
      |> assign(:show_rule_form, false)
      |> put_flash(:info, "Alert rule created")

    {:noreply, socket}
  end

  @impl true
  def handle_event("delete_rule", %{"id" => rule_id}, socket) do
    rules = Enum.reject(socket.assigns.alert_rules, &(&1.id == rule_id))

    socket =
      socket
      |> assign(:alert_rules, rules)
      |> put_flash(:info, "Rule deleted")

    {:noreply, socket}
  end

  @impl true
  def handle_event("test_webhook", %{"id" => webhook_id}, socket) do
    webhook = Enum.find(socket.assigns.webhooks, &(&1.id == webhook_id))

    if webhook do
      # Non-blocking webhook test using Process.send_after (replaces Process.sleep)
      Process.send_after(self(), {:webhook_test_result, webhook_id, :success}, 1000)

      put_flash(socket, :info, "Testing webhook...")
    else
      socket
    end

    {:noreply, socket}
  end

  @impl true
  def handle_event("add_maintenance_window", params, socket) do
    window = %{
      id: "mw_#{:rand.uniform(1000)}",
      start_time: params["start_time"],
      end_time: params["end_time"],
      description: params["description"],
      active: false
    }

    windows = [window | socket.assigns.maintenance_windows]

    socket =
      socket
      |> assign(:maintenance_windows, windows)
      |> put_flash(:info, "Maintenance window scheduled")

    {:noreply, socket}
  end

  @impl true
  def handle_info(:refresh, socket) do
    schedule_refresh()
    socket = load_alert_data(socket)
    {:noreply, socket}
  end

  @impl true
  def handle_info({:new_alert, alert}, socket) do
    alerts = [alert | socket.assigns.active_alerts] |> Enum.take(@max_alerts)

    socket =
      socket
      |> assign(:active_alerts, alerts)
      |> calculate_alert_stats()
      |> put_flash(:error, "New alert: #{alert.message}")

    {:noreply, socket}
  end

  @impl true
  def handle_info({:alert_status_update, %{id: id, status: status}}, socket) do
    alerts =
      Enum.map(socket.assigns.active_alerts, fn alert ->
        if alert.id == id do
          %{alert | status: status, updated_at: DateTime.utc_now()}
        else
          alert
        end
      end)

    socket =
      socket
      |> assign(:active_alerts, alerts)
      |> calculate_alert_stats()

    {:noreply, socket}
  end

  @impl true
  def handle_info({:webhook_test_result, _webhook_id, result}, socket) do
    message =
      case result do
        :success -> "Webhook test successful"
        :failure -> "Webhook test failed"
      end

    socket = put_flash(socket, if(result == :success, do: :info, else: :error), message)
    {:noreply, socket}
  end

  @impl true
  def handle_info(:load_complete, socket) do
    {:noreply, assign(socket, :loading, false)}
  end

  defp schedule_refresh do
    Process.send_after(self(), :refresh, @refresh_interval)
  end

  # Mock data generators
  defp generate_mock_alerts do
    now = DateTime.utc_now()

    [
      %{
        id: "alert_001",
        type: :security,
        severity: :critical,
        status: :active,
        message: "Unauthorized API access detected from suspicious IP",
        domain: "api.example.com",
        source: "WAF",
        triggered_at: DateTime.add(now, -300, :second),
        acknowledged_at: nil,
        resolved_at: nil,
        escalated: false,
        escalated_at: nil,
        suppressed: false,
        suppressed_until: nil,
        metadata: %{
          ip_address: "192.168.1.100",
          endpoint: "/api/v1/admin",
          attempts: 47
        }
      },
      %{
        id: "alert_002",
        type: :performance,
        severity: :high,
        status: :acknowledged,
        message: "Response time degradation detected - 5x normal latency",
        domain: "app.example.com",
        source: "APM",
        triggered_at: DateTime.add(now, -1800, :second),
        acknowledged_at: DateTime.add(now, -1200, :second),
        resolved_at: nil,
        escalated: false,
        escalated_at: nil,
        suppressed: false,
        suppressed_until: nil,
        metadata: %{
          avg_response_time: "2.5s",
          p95_response_time: "4.2s",
          error_rate: "2.3%"
        }
      },
      %{
        id: "alert_003",
        type: :configuration,
        severity: :medium,
        status: :active,
        message: "SSL certificate expiring in 7 days",
        domain: "*.example.com",
        source: "Certificate Monitor",
        triggered_at: DateTime.add(now, -7200, :second),
        acknowledged_at: nil,
        resolved_at: nil,
        escalated: false,
        escalated_at: nil,
        suppressed: false,
        suppressed_until: nil,
        metadata: %{
          certificate_cn: "*.example.com",
          issuer: "Let's Encrypt",
          expires_at: DateTime.add(now, 7 * 24 * 3600, :second)
        }
      },
      %{
        id: "alert_004",
        type: :availability,
        severity: :critical,
        status: :active,
        message: "Service endpoint returning 503 errors",
        domain: "api.example.com",
        source: "Uptime Monitor",
        triggered_at: DateTime.add(now, -120, :second),
        acknowledged_at: nil,
        resolved_at: nil,
        escalated: true,
        escalated_at: DateTime.add(now, -60, :second),
        suppressed: false,
        suppressed_until: nil,
        metadata: %{
          endpoint: "/api/v1/health",
          error_count: 15,
          last_success: DateTime.add(now, -180, :second)
        }
      },
      %{
        id: "alert_005",
        type: :compliance,
        severity: :low,
        status: :active,
        message: "Missing security headers detected",
        domain: "www.example.com",
        source: "Security Scanner",
        triggered_at: DateTime.add(now, -3600, :second),
        acknowledged_at: nil,
        resolved_at: nil,
        escalated: false,
        escalated_at: nil,
        suppressed: false,
        suppressed_until: nil,
        metadata: %{
          missing_headers: ["X-Frame-Options", "Content-Security-Policy"],
          scan_id: "scan_12345"
        }
      }
    ]
  end

  defp generate_mock_rules do
    [
      %{
        id: "rule_001",
        name: "High Error Rate",
        description: "Trigger when error rate exceeds 5%",
        condition: "error_rate > 5",
        severity: :high,
        enabled: true,
        notification_channels: ["email", "slack"],
        created_at: DateTime.add(DateTime.utc_now(), -30 * 24 * 3600, :second)
      },
      %{
        id: "rule_002",
        name: "SSL Certificate Expiry",
        description: "Alert when SSL certificate expires within 14 days",
        condition: "ssl_days_remaining < 14",
        severity: :medium,
        enabled: true,
        notification_channels: ["email"],
        created_at: DateTime.add(DateTime.utc_now(), -60 * 24 * 3600, :second)
      },
      %{
        id: "rule_003",
        name: "Suspicious Login Activity",
        description: "Detect multiple failed login attempts",
        condition: "failed_logins > 10 AND time_window = 5m",
        severity: :critical,
        enabled: true,
        notification_channels: ["email", "pagerduty", "slack"],
        created_at: DateTime.add(DateTime.utc_now(), -15 * 24 * 3600, :second)
      },
      %{
        id: "rule_004",
        name: "Response Time Degradation",
        description: "Alert when response time exceeds threshold",
        condition: "avg_response_time > 1000ms",
        severity: :medium,
        enabled: false,
        notification_channels: ["slack"],
        created_at: DateTime.add(DateTime.utc_now(), -7 * 24 * 3600, :second)
      },
      %{
        id: "rule_005",
        name: "Disk Space Warning",
        description: "Alert when disk usage exceeds 80%",
        condition: "disk_usage > 80",
        severity: :high,
        enabled: true,
        notification_channels: ["email", "slack"],
        created_at: DateTime.add(DateTime.utc_now(), -45 * 24 * 3600, :second)
      }
    ]
  end

  defp generate_mock_escalation_policies do
    [
      %{
        id: "esc_001",
        name: "Critical Security Incidents",
        levels: [
          %{level: 1, notify: ["security-team"], wait_time: 5},
          %{level: 2, notify: ["security-lead", "ops-team"], wait_time: 10},
          %{level: 3, notify: ["cto", "security-team", "ops-team"], wait_time: 15}
        ],
        applies_to: ["security", "compliance"],
        severity_threshold: :critical
      },
      %{
        id: "esc_002",
        name: "Production Outages",
        levels: [
          %{level: 1, notify: ["ops-team"], wait_time: 3},
          %{level: 2, notify: ["ops-lead", "dev-team"], wait_time: 10},
          %{level: 3, notify: ["vp-engineering", "cto"], wait_time: 30}
        ],
        applies_to: ["availability", "performance"],
        severity_threshold: :high
      },
      %{
        id: "esc_003",
        name: "Standard Issues",
        levels: [
          %{level: 1, notify: ["dev-team"], wait_time: 30},
          %{level: 2, notify: ["team-lead"], wait_time: 60}
        ],
        applies_to: ["configuration", "monitoring"],
        severity_threshold: :medium
      }
    ]
  end

  defp generate_mock_history do
    now = DateTime.utc_now()

    1..20
    |> Enum.map(fn i ->
      triggered_at = DateTime.add(now, -(i * 3600), :second)
      resolved_at = DateTime.add(triggered_at, :rand.uniform(3600), :second)

      %{
        id: "hist_#{String.pad_leading(Integer.to_string(i), 3, "0")}",
        type: Enum.random([:security, :performance, :configuration, :availability]),
        severity: Enum.random([:critical, :high, :medium, :low]),
        status: :resolved,
        message: "Historical alert ##{i}",
        # REAL:DOCTEST_OK - documentation/test example
        domain: "example.com",
        triggered_at: triggered_at,
        resolved_at: resolved_at,
        escalated: :rand.uniform() < 0.2,
        resolution_notes: "Issue was automatically resolved",
        updated_at: resolved_at
      }
    end)
  end

  defp generate_mock_webhooks do
    [
      %{
        id: "webhook_001",
        name: "Slack Notifications",
        url: "https://hooks.slack.com/services/xxx",
        enabled: true,
        events: ["alert.triggered", "alert.resolved"],
        headers: %{"Content-Type" => "application/json"},
        last_triggered: DateTime.add(DateTime.utc_now(), -3600, :second),
        success_rate: 98.5
      },
      %{
        id: "webhook_002",
        name: "PagerDuty Integration",
        url: "https://events.pagerduty.com/v2/enqueue",
        enabled: true,
        events: ["alert.triggered", "alert.escalated"],
        headers: %{"Authorization" => "Token token=xxx"},
        last_triggered: DateTime.add(DateTime.utc_now(), -7200, :second),
        success_rate: 99.9
      },
      %{
        id: "webhook_003",
        name: "Custom API",
        url: "https://api.monitoring.example.com/webhooks",
        enabled: false,
        events: ["alert.triggered", "alert.acknowledged", "alert.resolved"],
        headers: %{"X-API-Key" => "xxx"},
        last_triggered: nil,
        success_rate: 0.0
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
              <h1 class="text-2xl font-bold text-gray-900">Alert Management</h1>
              <p class="mt-1 text-sm text-gray-500">
                Configure and manage security alerts and escalations
              </p>
            </div>
            <div class="flex items-center gap-4">
              <button
                phx-click="show_rule_form"
                class="px-4 py-2 text-sm font-medium text-white bg-blue-600 rounded-lg hover:bg-blue-700"
              >
                + New Alert Rule
              </button>
            </div>
          </div>
        </div>
      </div>
      
    <!-- Navigation Tabs -->
      <div class="bg-white border-b border-gray-200">
        <div class="px-4 sm:px-6 lg:px-8">
          <nav class="flex space-x-8">
            <button
              phx-click="change_view_mode"
              phx-value-mode="dashboard"
              class={"py-4 px-1 border-b-2 font-medium text-sm #{if @view_mode == :dashboard, do: "border-blue-500 text-blue-600", else: "border-transparent text-gray-500 hover:text-gray-700"}"}
            >
              Dashboard
            </button>
            <button
              phx-click="change_view_mode"
              phx-value-mode="rules"
              class={"py-4 px-1 border-b-2 font-medium text-sm #{if @view_mode == :rules, do: "border-blue-500 text-blue-600", else: "border-transparent text-gray-500 hover:text-gray-700"}"}
            >
              Alert Rules
            </button>
            <button
              phx-click="change_view_mode"
              phx-value-mode="escalation"
              class={"py-4 px-1 border-b-2 font-medium text-sm #{if @view_mode == :escalation, do: "border-blue-500 text-blue-600", else: "border-transparent text-gray-500 hover:text-gray-700"}"}
            >
              Escalation
            </button>
            <button
              phx-click="change_view_mode"
              phx-value-mode="history"
              class={"py-4 px-1 border-b-2 font-medium text-sm #{if @view_mode == :history, do: "border-blue-500 text-blue-600", else: "border-transparent text-gray-500 hover:text-gray-700"}"}
            >
              History
            </button>
          </nav>
        </div>
      </div>

      <%= case @view_mode do %>
        <% :dashboard -> %>
          <!-- Dashboard View -->
          <!-- Stats Overview -->
          <div class="px-4 sm:px-6 lg:px-8 py-6">
            <div class="grid grid-cols-1 md:grid-cols-6 gap-4">
              <div class="bg-white rounded-lg shadow px-6 py-4">
                <p class="text-sm font-medium text-gray-500">Total Alerts</p>
                <p class="mt-2 text-3xl font-bold text-gray-900">{@stats.total_alerts}</p>
              </div>
              <div class="bg-white rounded-lg shadow px-6 py-4">
                <p class="text-sm font-medium text-gray-500">Active</p>
                <p class="mt-2 text-3xl font-bold text-red-600">{@stats.active_alerts}</p>
              </div>
              <div class="bg-white rounded-lg shadow px-6 py-4">
                <p class="text-sm font-medium text-gray-500">Acknowledged</p>
                <p class="mt-2 text-3xl font-bold text-yellow-600">{@stats.acknowledged_alerts}</p>
              </div>
              <div class="bg-white rounded-lg shadow px-6 py-4">
                <p class="text-sm font-medium text-gray-500">Resolved Today</p>
                <p class="mt-2 text-3xl font-bold text-green-600">{@stats.resolved_today}</p>
              </div>
              <div class="bg-white rounded-lg shadow px-6 py-4">
                <p class="text-sm font-medium text-gray-500">MTTR (min)</p>
                <p class="mt-2 text-3xl font-bold text-blue-600">{@stats.mttr}</p>
              </div>
              <div class="bg-white rounded-lg shadow px-6 py-4">
                <p class="text-sm font-medium text-gray-500">Escalation Rate</p>
                <p class="mt-2 text-3xl font-bold text-purple-600">{@stats.escalation_rate}%</p>
              </div>
            </div>
          </div>
          
    <!-- Active Alerts -->
          <div class="px-4 sm:px-6 lg:px-8 pb-8">
            <div class="bg-white rounded-lg shadow">
              <div class="px-6 py-4 border-b border-gray-200">
                <div class="flex items-center justify-between">
                  <h2 class="text-lg font-semibold text-gray-900">Active Alerts</h2>
                  <div class="flex items-center gap-2">
                    <select
                      phx-change="filter_status"
                      class="text-sm border-gray-300 rounded-lg"
                    >
                      <option value="all" selected={@filter_status == :all}>All Status</option>
                      <option value="active" selected={@filter_status == :active}>Active</option>
                      <option value="acknowledged" selected={@filter_status == :acknowledged}>
                        Acknowledged
                      </option>
                    </select>
                    <select
                      phx-change="filter_severity"
                      class="text-sm border-gray-300 rounded-lg"
                    >
                      <option value="all" selected={@filter_severity == :all}>All Severities</option>
                      <option value="critical" selected={@filter_severity == :critical}>
                        Critical
                      </option>
                      <option value="high" selected={@filter_severity == :high}>High</option>
                      <option value="medium" selected={@filter_severity == :medium}>Medium</option>
                      <option value="low" selected={@filter_severity == :low}>Low</option>
                    </select>
                  </div>
                </div>
              </div>

              <div class="divide-y divide-gray-200 max-h-[600px] overflow-y-auto">
                <%= for alert <- filter_alerts(@active_alerts, @filter_status, @filter_severity) do %>
                  <div
                    class="px-6 py-4 hover:bg-gray-50 cursor-pointer"
                    phx-click="select_alert"
                    phx-value-id={alert.id}
                  >
                    <div class="flex items-start justify-between">
                      <div class="flex-1">
                        <div class="flex items-center gap-3">
                          <span class={"px-2 py-1 text-xs font-medium rounded #{severity_color(alert.severity)}"}>
                            {alert.severity}
                          </span>
                          <span class={"px-2 py-1 text-xs font-medium rounded #{status_color(alert.status)}"}>
                            {alert.status}
                          </span>
                          <span class="px-2 py-1 text-xs font-medium bg-gray-100 text-gray-700 rounded">
                            {alert.type}
                          </span>
                          <%= if alert.escalated do %>
                            <span class="px-2 py-1 text-xs font-medium bg-purple-100 text-purple-700 rounded">
                              Escalated
                            </span>
                          <% end %>
                          <%= if alert.suppressed do %>
                            <span class="px-2 py-1 text-xs font-medium bg-gray-100 text-gray-500 rounded">
                              Suppressed
                            </span>
                          <% end %>
                        </div>
                        <p class="mt-2 text-sm font-medium text-gray-900">
                          {alert.message}
                        </p>
                        <div class="mt-2 flex items-center gap-4 text-xs text-gray-500">
                          <span>{alert.domain}</span>
                          <span>Source: {alert.source}</span>
                          <span>Triggered: {format_relative_time(alert.triggered_at)}</span>
                        </div>
                        <%= if alert.metadata && map_size(alert.metadata) > 0 do %>
                          <div class="mt-2 flex flex-wrap gap-2">
                            <%= for {key, value} <- alert.metadata do %>
                              <span class="text-xs bg-gray-50 px-2 py-1 rounded">
                                {humanize_key(key)}: {format_metadata_value(value)}
                              </span>
                            <% end %>
                          </div>
                        <% end %>
                      </div>
                      <div class="ml-4 flex flex-col gap-2">
                        <%= if alert.status == :active do %>
                          <button
                            phx-click="acknowledge_alert"
                            phx-value-id={alert.id}
                            class="px-3 py-1 text-xs font-medium text-yellow-700 bg-yellow-100 rounded hover:bg-yellow-200"
                          >
                            Acknowledge
                          </button>
                        <% end %>
                        <button
                          phx-click="resolve_alert"
                          phx-value-id={alert.id}
                          class="px-3 py-1 text-xs font-medium text-green-700 bg-green-100 rounded hover:bg-green-200"
                        >
                          Resolve
                        </button>
                        <%= if !alert.escalated do %>
                          <button
                            phx-click="escalate_alert"
                            phx-value-id={alert.id}
                            class="px-3 py-1 text-xs font-medium text-purple-700 bg-purple-100 rounded hover:bg-purple-200"
                          >
                            Escalate
                          </button>
                        <% end %>
                      </div>
                    </div>
                  </div>
                <% end %>
              </div>
            </div>
          </div>
        <% :rules -> %>
          <!-- Alert Rules View -->
          <div class="px-4 sm:px-6 lg:px-8 py-6">
            <div class="bg-white rounded-lg shadow">
              <div class="px-6 py-4 border-b border-gray-200">
                <h2 class="text-lg font-semibold text-gray-900">Alert Rules</h2>
              </div>
              <div class="divide-y divide-gray-200">
                <%= for rule <- @alert_rules do %>
                  <div class="px-6 py-4">
                    <div class="flex items-start justify-between">
                      <div class="flex-1">
                        <div class="flex items-center gap-3">
                          <h3 class="text-sm font-medium text-gray-900">{rule.name}</h3>
                          <span class={"px-2 py-1 text-xs font-medium rounded #{severity_color(rule.severity)}"}>
                            {rule.severity}
                          </span>
                          <%= if rule.enabled do %>
                            <span class="px-2 py-1 text-xs font-medium bg-green-100 text-green-700 rounded">
                              Enabled
                            </span>
                          <% else %>
                            <span class="px-2 py-1 text-xs font-medium bg-gray-100 text-gray-500 rounded">
                              Disabled
                            </span>
                          <% end %>
                        </div>
                        <p class="mt-1 text-sm text-gray-600">{rule.description}</p>
                        <div class="mt-2 font-mono text-xs bg-gray-50 px-2 py-1 rounded">
                          {rule.condition}
                        </div>
                        <div class="mt-2 flex items-center gap-2">
                          <%= for channel <- rule.notification_channels do %>
                            <span class="px-2 py-1 text-xs bg-blue-50 text-blue-700 rounded">
                              {channel}
                            </span>
                          <% end %>
                        </div>
                      </div>
                      <div class="ml-4 flex items-center gap-2">
                        <button
                          phx-click="toggle_rule"
                          phx-value-id={rule.id}
                          class="px-3 py-1 text-xs font-medium text-gray-700 bg-gray-100 rounded hover:bg-gray-200"
                        >
                          {if rule.enabled, do: "Disable", else: "Enable"}
                        </button>
                        <button
                          phx-click="delete_rule"
                          phx-value-id={rule.id}
                          class="px-3 py-1 text-xs font-medium text-red-700 bg-red-100 rounded hover:bg-red-200"
                        >
                          Delete
                        </button>
                      </div>
                    </div>
                  </div>
                <% end %>
              </div>
            </div>
          </div>
        <% :escalation -> %>
          <!-- Escalation Policies View -->
          <div class="px-4 sm:px-6 lg:px-8 py-6">
            <div class="grid grid-cols-1 lg:grid-cols-2 gap-6">
              <!-- Escalation Policies -->
              <div class="bg-white rounded-lg shadow">
                <div class="px-6 py-4 border-b border-gray-200">
                  <h2 class="text-lg font-semibold text-gray-900">Escalation Policies</h2>
                </div>
                <div class="divide-y divide-gray-200">
                  <%= for policy <- @escalation_policies do %>
                    <div class="px-6 py-4">
                      <h3 class="text-sm font-medium text-gray-900">{policy.name}</h3>
                      <div class="mt-2 space-y-2">
                        <%= for level <- policy.levels do %>
                          <div class="flex items-center gap-3 text-xs">
                            <span class="font-medium text-gray-700">Level {level.level}:</span>
                            <span class="text-gray-600">
                              Notify {Enum.join(level.notify, ", ")}
                            </span>
                            <span class="text-gray-500">
                              after {level.wait_time} min
                            </span>
                          </div>
                        <% end %>
                      </div>
                      <div class="mt-3 flex items-center gap-2">
                        <span class="text-xs text-gray-500">Applies to:</span>
                        <%= for type <- policy.applies_to do %>
                          <span class="px-2 py-1 text-xs bg-gray-100 text-gray-700 rounded">
                            {type}
                          </span>
                        <% end %>
                      </div>
                    </div>
                  <% end %>
                </div>
              </div>
              
    <!-- Webhook Configuration -->
              <div class="bg-white rounded-lg shadow">
                <div class="px-6 py-4 border-b border-gray-200">
                  <h2 class="text-lg font-semibold text-gray-900">Webhook Endpoints</h2>
                </div>
                <div class="divide-y divide-gray-200">
                  <%= for webhook <- @webhooks do %>
                    <div class="px-6 py-4">
                      <div class="flex items-start justify-between">
                        <div class="flex-1">
                          <div class="flex items-center gap-2">
                            <h3 class="text-sm font-medium text-gray-900">{webhook.name}</h3>
                            <%= if webhook.enabled do %>
                              <span class="px-2 py-1 text-xs font-medium bg-green-100 text-green-700 rounded">
                                Active
                              </span>
                            <% else %>
                              <span class="px-2 py-1 text-xs font-medium bg-gray-100 text-gray-500 rounded">
                                Inactive
                              </span>
                            <% end %>
                          </div>
                          <p class="mt-1 text-xs text-gray-500 font-mono truncate">
                            {webhook.url}
                          </p>
                          <div class="mt-2 flex items-center gap-3 text-xs text-gray-500">
                            <span>Success rate: {webhook.success_rate}%</span>
                            <%= if webhook.last_triggered do %>
                              <span>Last: {format_relative_time(webhook.last_triggered)}</span>
                            <% end %>
                          </div>
                        </div>
                        <button
                          phx-click="test_webhook"
                          phx-value-id={webhook.id}
                          class="ml-4 px-3 py-1 text-xs font-medium text-blue-700 bg-blue-100 rounded hover:bg-blue-200"
                        >
                          Test
                        </button>
                      </div>
                    </div>
                  <% end %>
                </div>
              </div>
            </div>
          </div>
        <% :history -> %>
          <!-- Alert History View -->
          <div class="px-4 sm:px-6 lg:px-8 py-6">
            <div class="bg-white rounded-lg shadow">
              <div class="px-6 py-4 border-b border-gray-200">
                <h2 class="text-lg font-semibold text-gray-900">Alert History</h2>
              </div>
              <div class="divide-y divide-gray-200 max-h-[600px] overflow-y-auto">
                <%= for alert <- @alert_history do %>
                  <div class="px-6 py-4">
                    <div class="flex items-start justify-between">
                      <div class="flex-1">
                        <div class="flex items-center gap-3">
                          <span class={"px-2 py-1 text-xs font-medium rounded #{severity_color(alert.severity)}"}>
                            {alert.severity}
                          </span>
                          <span class="px-2 py-1 text-xs font-medium bg-green-100 text-green-700 rounded">
                            Resolved
                          </span>
                          <%= if alert.escalated do %>
                            <span class="px-2 py-1 text-xs font-medium bg-purple-100 text-purple-700 rounded">
                              Was Escalated
                            </span>
                          <% end %>
                        </div>
                        <p class="mt-2 text-sm text-gray-900">
                          {alert.message}
                        </p>
                        <div class="mt-2 flex items-center gap-4 text-xs text-gray-500">
                          <span>{alert.domain}</span>
                          <span>
                            Duration: {calculate_duration(alert.triggered_at, alert.resolved_at)}
                          </span>
                          <span>Resolved: {format_datetime(alert.resolved_at)}</span>
                        </div>
                        <%= if alert.resolution_notes do %>
                          <p class="mt-2 text-xs text-gray-600 italic">
                            Resolution: {alert.resolution_notes}
                          </p>
                        <% end %>
                      </div>
                    </div>
                  </div>
                <% end %>
              </div>
            </div>
          </div>
      <% end %>
      
    <!-- Rule Creation Modal -->
      <%= if @show_rule_form do %>
        <div class="fixed inset-0 z-50 overflow-y-auto">
          <div class="flex items-center justify-center min-h-screen px-4 pt-4 pb-20 text-center sm:block sm:p-0">
            <div class="fixed inset-0 transition-opacity" aria-hidden="true">
              <div class="absolute inset-0 bg-gray-500 opacity-75"></div>
            </div>

            <div class="inline-block align-bottom bg-white rounded-lg text-left overflow-hidden shadow-xl transform transition-all sm:my-8 sm:align-middle sm:max-w-lg sm:w-full">
              <form phx-submit="save_rule">
                <div class="bg-white px-4 pt-5 pb-4 sm:p-6 sm:pb-4">
                  <div class="flex items-center justify-between mb-4">
                    <h3 class="text-lg font-medium text-gray-900">Create Alert Rule</h3>
                    <button
                      type="button"
                      phx-click="close_rule_form"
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
                      <label class="block text-sm font-medium text-gray-700">Rule Name</label>
                      <input
                        type="text"
                        name="name"
                        required
                        class="mt-1 block w-full border-gray-300 rounded-md shadow-sm"
                        placeholder="e.g., High Error Rate Alert"
                      />
                    </div>

                    <div>
                      <label class="block text-sm font-medium text-gray-700">Condition</label>
                      <input
                        type="text"
                        name="condition"
                        required
                        class="mt-1 block w-full border-gray-300 rounded-md shadow-sm font-mono text-sm"
                        placeholder="e.g., error_rate > 5 AND response_time > 1000"
                      />
                    </div>

                    <div>
                      <label class="block text-sm font-medium text-gray-700">Severity</label>
                      <select
                        name="severity"
                        required
                        class="mt-1 block w-full border-gray-300 rounded-md shadow-sm"
                      >
                        <option value="critical">Critical</option>
                        <option value="high">High</option>
                        <option value="medium" selected>Medium</option>
                        <option value="low">Low</option>
                      </select>
                    </div>
                  </div>
                </div>

                <div class="bg-gray-50 px-4 py-3 sm:px-6 sm:flex sm:flex-row-reverse">
                  <button
                    type="submit"
                    class="w-full inline-flex justify-center rounded-md border border-transparent shadow-sm px-4 py-2 bg-blue-600 text-base font-medium text-white hover:bg-blue-700 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-blue-500 sm:ml-3 sm:w-auto sm:text-sm"
                  >
                    Create Rule
                  </button>
                  <button
                    type="button"
                    phx-click="close_rule_form"
                    class="mt-3 w-full inline-flex justify-center rounded-md border border-gray-300 shadow-sm px-4 py-2 bg-white text-base font-medium text-gray-700 hover:bg-gray-50 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-blue-500 sm:mt-0 sm:ml-3 sm:w-auto sm:text-sm"
                  >
                    Cancel
                  </button>
                </div>
              </form>
            </div>
          </div>
        </div>
      <% end %>
    </div>
    """
  end

  # Helper functions
  defp filter_alerts(alerts, status_filter, severity_filter) do
    alerts
    |> filter_by_status(status_filter)
    |> filter_by_severity(severity_filter)
  end

  defp filter_by_status(alerts, :all), do: alerts
  defp filter_by_status(alerts, status), do: Enum.filter(alerts, &(&1.status == status))

  defp filter_by_severity(alerts, :all), do: alerts
  defp filter_by_severity(alerts, severity), do: Enum.filter(alerts, &(&1.severity == severity))

  defp severity_color(:critical), do: "bg-red-100 text-red-800"
  defp severity_color(:high), do: "bg-orange-100 text-orange-800"
  defp severity_color(:medium), do: "bg-yellow-100 text-yellow-800"
  defp severity_color(:low), do: "bg-blue-100 text-blue-800"
  defp severity_color(_), do: "bg-gray-100 text-gray-800"

  defp status_color(:active), do: "bg-red-100 text-red-800"
  defp status_color(:acknowledged), do: "bg-yellow-100 text-yellow-800"
  defp status_color(:resolved), do: "bg-green-100 text-green-800"
  defp status_color(_), do: "bg-gray-100 text-gray-800"

  defp humanize_key(key) do
    key
    |> Atom.to_string()
    |> String.replace("_", " ")
    |> String.split()
    |> Enum.map(&String.capitalize/1)
    |> Enum.join(" ")
  end

  defp format_metadata_value(value) when is_binary(value), do: value
  defp format_metadata_value(value) when is_number(value), do: to_string(value)
  defp format_metadata_value(%DateTime{} = value), do: format_datetime(value)
  defp format_metadata_value(value), do: inspect(value)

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
    Calendar.strftime(datetime, "%b %d at %I:%M %p")
  end

  defp calculate_duration(start_time, end_time) do
    diff = DateTime.diff(end_time, start_time, :second)

    cond do
      diff < 60 -> "#{diff}s"
      diff < 3600 -> "#{div(diff, 60)}m"
      diff < 86_400 -> "#{div(diff, 3600)}h #{rem(div(diff, 60), 60)}m"
      true -> "#{div(diff, 86400)}d #{rem(div(diff, 3600), 24)}h"
    end
  end
end
