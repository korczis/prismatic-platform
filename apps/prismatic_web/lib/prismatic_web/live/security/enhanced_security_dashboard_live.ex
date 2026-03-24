# TACH:EXEMPT - LiveView dashboard, helper-only change (safe_call/2)
defmodule PrismaticWeb.Security.EnhancedSecurityDashboardLive do
  @moduledoc """
  Enhanced security dashboard with real-time monitoring, incident management,
  and comprehensive security analytics.

  Features:
  - Real-time security metrics
  - Active threat monitoring
  - Incident response management
  - Security score tracking
  - Threat intelligence
  - Compliance status
  - Automated response controls
  """

  use PrismaticWeb, :live_view

  alias PrismaticWeb.Security.IncidentResponse
  alias PrismaticWeb.Security.SecurityMonitoring

  require Logger

  # 5 seconds
  @refresh_interval 5_000

  @impl true
  def mount(_params, _session, socket) do
    if connected?(socket) do
      # Subscribe to real-time security updates
      Phoenix.PubSub.subscribe(PrismaticWeb.PubSub, "security:monitoring")
      Phoenix.PubSub.subscribe(PrismaticWeb.PubSub, "security:incidents")

      # Schedule periodic refresh
      Process.send_after(self(), :refresh_data, @refresh_interval)
    end

    socket =
      socket
      |> assign(:page_title, "Enhanced Security Dashboard")
      |> assign(:loading, true)
      |> assign(:security_data, nil)
      |> assign(:active_incidents, [])
      |> assign(:recent_events, [])
      |> assign(:blocked_ips, [])
      |> assign(:security_score, 100)
      |> assign(:threat_level, :low)
      |> assign(:auto_response_enabled, true)
      |> assign(:selected_tab, "overview")
      |> assign(:last_refresh, DateTime.utc_now())
      |> load_dashboard_data()

    {:ok, socket}
  end

  @impl true
  def handle_info(:refresh_data, socket) do
    Process.send_after(self(), :refresh_data, @refresh_interval)
    {:noreply, load_dashboard_data(socket)}
  end

  @impl true
  def handle_info({:security_event, event}, socket) do
    # Handle real-time security events
    updated_events = Enum.take([event | socket.assigns.recent_events], 50)

    socket =
      socket
      |> assign(:recent_events, updated_events)
      |> update_security_score_from_event(event)
      |> maybe_update_threat_level(event)

    {:noreply, socket}
  end

  @impl true
  def handle_info({:incident_update, incident}, socket) do
    # Handle real-time incident updates
    updated_incidents = update_incident_in_list(socket.assigns.active_incidents, incident)

    {:noreply, assign(socket, :active_incidents, updated_incidents)}
  end

  @impl true
  def handle_event("refresh", _params, socket) do
    {:noreply, load_dashboard_data(socket)}
  end

  @impl true
  def handle_event("toggle_auto_response", _params, socket) do
    new_state = not socket.assigns.auto_response_enabled

    # This would update the configuration in SecurityMonitoring/IncidentResponse

    socket =
      socket
      |> assign(:auto_response_enabled, new_state)
      |> put_flash(:info, if(new_state, do: "Auto-response enabled", else: "Auto-response disabled"))

    {:noreply, socket}
  end

  @impl true
  def handle_event("block_ip", %{"ip" => ip}, socket) do
    case SecurityMonitoring.block_ip(ip, duration_minutes: 60, reason: "manual_block") do
      :ok ->
        socket =
          socket
          |> put_flash(:info, "IP #{ip} blocked successfully")
          |> load_blocked_ips()

        {:noreply, socket}

      {:error, reason} ->
        socket = put_flash(socket, :error, "Failed to block IP: #{reason}")
        {:noreply, socket}
    end
  end

  @impl true
  def handle_event("unblock_ip", %{"ip" => ip}, socket) do
    case SecurityMonitoring.unblock_ip(ip) do
      :ok ->
        socket =
          socket
          |> put_flash(:info, "IP #{ip} unblocked successfully")
          |> load_blocked_ips()

        {:noreply, socket}

      {:error, reason} ->
        socket = put_flash(socket, :error, "Failed to unblock IP: #{reason}")
        {:noreply, socket}
    end
  end

  @impl true
  def handle_event("resolve_incident", %{"incident_id" => incident_id, "notes" => notes}, socket) do
    case IncidentResponse.resolve_incident(incident_id, notes) do
      :ok ->
        socket =
          socket
          |> put_flash(:info, "Incident resolved successfully")
          |> load_active_incidents()

        {:noreply, socket}

      {:error, reason} ->
        socket = put_flash(socket, :error, "Failed to resolve incident: #{reason}")
        {:noreply, socket}
    end
  end

  @impl true
  def handle_event("change_tab", %{"tab" => tab}, socket) do
    {:noreply, assign(socket, :selected_tab, tab)}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-950 text-white">
      <!-- Header -->
      <div class="bg-white/[0.03] border-b border-white/10">
        <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-6">
          <div class="flex items-center justify-between">
            <div>
              <h1 class="text-2xl font-bold text-white">
                Enhanced Security Dashboard
              </h1>
              <p class="mt-1 text-sm text-gray-400">
                Real-time security monitoring and incident response
              </p>
            </div>
            <div class="flex items-center space-x-4">
              <div class="flex items-center space-x-2">
                <span class="text-sm text-gray-400">Auto-response:</span>
                <button
                  phx-click="toggle_auto_response"
                  class={[
                    "relative inline-flex h-6 w-11 items-center rounded-full transition-colors",
                    if(@auto_response_enabled, do: "bg-green-600", else: "bg-gray-600")
                  ]}
                >
                  <span class={[
                    "inline-block h-4 w-4 transform rounded-full bg-white transition-transform",
                    if(@auto_response_enabled, do: "translate-x-6", else: "translate-x-1")
                  ]}>
                  </span>
                </button>
              </div>
              <button
                phx-click="refresh"
                class="inline-flex items-center px-4 py-2 border border-white/10 rounded-md shadow-sm text-sm font-medium text-gray-300 bg-white/5 hover:bg-white/10"
              >
                <.icon name="hero-arrow-path" class="h-4 w-4 mr-2" /> Refresh
              </button>
            </div>
          </div>
        </div>
      </div>
      
    <!-- Security Score Banner -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-6">
        <div class={[
          "rounded-lg p-4 mb-8",
          security_score_class(@security_score)
        ]}>
          <div class="flex items-center justify-between">
            <div class="flex items-center">
              <div class="flex-shrink-0">
                {security_score_icon(@security_score)}
              </div>
              <div class="ml-3">
                <h3 class="text-sm font-medium">
                  Security Score: {@security_score}/100
                </h3>
                <div class="mt-1 text-sm opacity-90">
                  Threat Level: {String.upcase(to_string(@threat_level))}
                </div>
              </div>
            </div>
            <div class="text-right">
              <div class="text-lg font-bold">{format_timestamp(@last_refresh)}</div>
              <div class="text-xs text-gray-400">Last Updated</div>
            </div>
          </div>
        </div>
      </div>
      
    <!-- Tabs -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8">
        <div class="border-b border-white/10">
          <nav class="-mb-px flex space-x-8">
            <%= for {tab_key, tab_name} <- [
              {"overview", "Overview"},
              {"incidents", "Active Incidents"},
              {"monitoring", "Real-time Monitoring"},
              {"blocked", "Blocked IPs"},
              {"analytics", "Analytics"}
            ] do %>
              <button
                phx-click="change_tab"
                phx-value-tab={tab_key}
                class={[
                  "py-2 px-1 border-b-2 font-medium text-sm",
                  if(@selected_tab == tab_key,
                    do: "border-indigo-500 text-indigo-400",
                    else: "border-transparent text-gray-500 hover:text-gray-300 hover:border-gray-300"
                  )
                ]}
              >
                {tab_name}
              </button>
            <% end %>
          </nav>
        </div>
      </div>
      
    <!-- Tab Content -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-8">
        <%= case @selected_tab do %>
          <% "overview" -> %>
            {render_overview_tab(assigns)}
          <% "incidents" -> %>
            {render_incidents_tab(assigns)}
          <% "monitoring" -> %>
            {render_monitoring_tab(assigns)}
          <% "blocked" -> %>
            {render_blocked_ips_tab(assigns)}
          <% "analytics" -> %>
            {render_analytics_tab(assigns)}
        <% end %>
      </div>
    </div>
    """
  end

  # Tab Renderers

  defp render_overview_tab(assigns) do
    ~H"""
    <!-- Overview Grid -->
    <div class="grid grid-cols-1 gap-6 lg:grid-cols-3">
      <!-- Key Metrics -->
      <div class="lg:col-span-2">
        <div class="bg-white/[0.03] rounded-lg p-6">
          <h3 class="text-lg font-medium text-white mb-4">Security Metrics (Last 24h)</h3>
          <div class="grid grid-cols-1 sm:grid-cols-2 gap-4">
            <div class="bg-white/[0.03] rounded-lg p-4">
              <div class="text-2xl font-bold text-red-400">{length(@active_incidents)}</div>
              <div class="text-sm text-gray-400">Active Incidents</div>
            </div>
            <div class="bg-white/[0.03] rounded-lg p-4">
              <div class="text-2xl font-bold text-yellow-400">{length(@blocked_ips)}</div>
              <div class="text-sm text-gray-400">Blocked IPs</div>
            </div>
            <div class="bg-white/[0.03] rounded-lg p-4">
              <div class="text-2xl font-bold text-blue-400">{length(@recent_events)}</div>
              <div class="text-sm text-gray-400">Security Events</div>
            </div>
            <div class="bg-white/[0.03] rounded-lg p-4">
              <div class="text-2xl font-bold text-green-400">
                {if @auto_response_enabled, do: "ON", else: "OFF"}
              </div>
              <div class="text-sm text-gray-400">Auto Response</div>
            </div>
          </div>
        </div>
      </div>
      
    <!-- Recent Activity -->
      <div>
        <div class="bg-white/[0.03] rounded-lg p-6">
          <h3 class="text-lg font-medium text-white mb-4">Recent Activity</h3>
          <div class="space-y-3">
            <%= for event <- Enum.take(@recent_events, 5) do %>
              <div class="flex items-start space-x-3">
                <div class={[
                  "flex-shrink-0 w-2 h-2 rounded-full mt-2",
                  event_color(Map.get(event, :type, :unknown))
                ]}>
                </div>
                <div class="flex-1 min-w-0">
                  <p class="text-sm text-white truncate">
                    {event_description(event)}
                  </p>
                  <p class="text-xs text-gray-400">
                    {format_relative_time(Map.get(event, :timestamp, 0))}
                  </p>
                </div>
              </div>
            <% end %>
          </div>
        </div>
      </div>
    </div>
    """
  end

  defp render_incidents_tab(assigns) do
    ~H"""
    <div class="bg-white/[0.03] rounded-lg">
      <div class="px-6 py-4 border-b border-white/10">
        <h3 class="text-lg font-medium text-white">Active Security Incidents</h3>
      </div>
      <div class="p-6">
        <%= if Enum.empty?(@active_incidents) do %>
          <div class="text-center py-12">
            <.icon name="hero-shield-check" class="h-12 w-12 text-green-400 mx-auto mb-4" />
            <h3 class="text-lg font-medium text-white mb-2">No Active Incidents</h3>
            <p class="text-gray-400">All systems secure</p>
          </div>
        <% else %>
          <div class="space-y-4">
            <%= for incident <- @active_incidents do %>
              <div class="bg-white/[0.03] rounded-lg p-4 border-l-4 border-red-500">
                <div class="flex items-start justify-between">
                  <div class="flex-1">
                    <div class="flex items-center">
                      <h4 class="text-lg font-medium text-white">
                        {incident_title(incident)}
                      </h4>
                      <span class={[
                        "ml-2 px-2 py-1 text-xs font-medium rounded-full",
                        severity_class(incident[:severity] || Map.get(incident, :response_level))
                      ]}>
                        {severity_label(incident[:severity] || Map.get(incident, :response_level))}
                      </span>
                    </div>
                    <p class="text-sm text-gray-400 mt-1">
                      {incident_description(incident)}
                    </p>
                    <div class="mt-2 text-xs text-gray-500">
                      Incident ID: {Map.get(incident, :id)} • {format_timestamp(Map.get(incident, :timestamp))}
                    </div>
                  </div>
                  <div class="flex-shrink-0 ml-4">
                    <button
                      phx-click="resolve_incident"
                      phx-value-incident_id={Map.get(incident, :id)}
                      phx-value-notes="Resolved from dashboard"
                      class="px-3 py-1 text-sm bg-green-600 hover:bg-green-700 text-white rounded-md"
                    >
                      Resolve
                    </button>
                  </div>
                </div>
              </div>
            <% end %>
          </div>
        <% end %>
      </div>
    </div>
    """
  end

  defp render_monitoring_tab(assigns) do
    ~H"""
    <div class="space-y-6">
      <!-- Real-time Event Stream -->
      <div class="bg-white/[0.03] rounded-lg">
        <div class="px-6 py-4 border-b border-white/10">
          <h3 class="text-lg font-medium text-white">Live Security Events</h3>
        </div>
        <div class="p-6">
          <div class="space-y-3 max-h-96 overflow-y-auto">
            <%= for event <- Enum.take(@recent_events, 20) do %>
              <div class="flex items-center justify-between py-2 px-3 bg-white/[0.02] rounded">
                <div class="flex items-center space-x-3">
                  <div class={[
                    "w-3 h-3 rounded-full",
                    event_color(Map.get(event, :type, :unknown))
                  ]}>
                  </div>
                  <div>
                    <span class="text-sm text-white">{event_description(event)}</span>
                    <div class="text-xs text-gray-400">
                      {format_timestamp(Map.get(event, :timestamp, 0))}
                    </div>
                  </div>
                </div>
                <div class="text-xs">
                  <%= if event[:metadata][:ip] do %>
                    <span class="text-gray-400">IP: {event.metadata.ip}</span>
                  <% end %>
                </div>
              </div>
            <% end %>
          </div>
        </div>
      </div>
    </div>
    """
  end

  defp render_blocked_ips_tab(assigns) do
    ~H"""
    <div class="bg-white/[0.03] rounded-lg">
      <div class="px-6 py-4 border-b border-white/10">
        <h3 class="text-lg font-medium text-white">Blocked IP Addresses</h3>
      </div>
      <div class="p-6">
        <%= if Enum.empty?(@blocked_ips) do %>
          <div class="text-center py-12">
            <.icon name="hero-shield-exclamation" class="h-12 w-12 text-gray-400 mx-auto mb-4" />
            <h3 class="text-lg font-medium text-white mb-2">No Blocked IPs</h3>
            <p class="text-gray-400">No IP addresses are currently blocked</p>
          </div>
        <% else %>
          <div class="space-y-3">
            <%= for ip <- @blocked_ips do %>
              <div class="flex items-center justify-between py-3 px-4 bg-white/[0.02] rounded">
                <div>
                  <span class="text-white font-mono">{ip}</span>
                  <div class="text-xs text-gray-400">
                    Blocked automatically
                  </div>
                </div>
                <button
                  phx-click="unblock_ip"
                  phx-value-ip={ip}
                  class="px-3 py-1 text-sm bg-blue-600 hover:bg-blue-700 text-white rounded-md"
                >
                  Unblock
                </button>
              </div>
            <% end %>
          </div>
        <% end %>
      </div>
    </div>
    """
  end

  defp render_analytics_tab(assigns) do
    ~H"""
    <div class="grid grid-cols-1 lg:grid-cols-2 gap-6">
      <!-- Threat Trends -->
      <div class="bg-white/[0.03] rounded-lg p-6">
        <h3 class="text-lg font-medium text-white mb-4">Threat Trends (24h)</h3>
        <div class="space-y-4">
          <!-- This would integrate with Chart.js for real charts -->
          <div class="text-center text-gray-400 py-8">
            Chart placeholder - would show threat trends over time
          </div>
        </div>
      </div>
      
    <!-- Attack Sources -->
      <div class="bg-white/[0.03] rounded-lg p-6">
        <h3 class="text-lg font-medium text-white mb-4">Top Attack Sources</h3>
        <div class="space-y-3">
          <!-- This would show real data from SecurityMonitoring -->
          <div class="text-center text-gray-400 py-8">
            Geographic attack source visualization
          </div>
        </div>
      </div>
    </div>
    """
  end

  # Private helper functions

  defp load_dashboard_data(socket) do
    # Load data with defensive fallbacks for GenServer timeout/unavailability
    security_data = safe_call(fn -> SecurityMonitoring.get_dashboard_data() end, %{})
    active_incidents = safe_call(fn -> IncidentResponse.get_active_incidents() end, [])
    recent_events = safe_call(fn -> SecurityMonitoring.get_recent_events(limit: 50) end, [])
    blocked_ips = safe_call(fn -> SecurityMonitoring.get_blocked_ips() end, MapSet.new())

    socket
    |> assign(:loading, false)
    |> assign(:security_data, security_data)
    |> assign(:active_incidents, active_incidents)
    |> assign(:recent_events, recent_events)
    |> assign(:blocked_ips, blocked_ips)
    |> assign(:security_score, Map.get(security_data, :security_score, 100))
    |> assign(:threat_level, determine_threat_level(security_data, active_incidents))
    |> assign(:last_refresh, DateTime.utc_now())
  end

  defp safe_call(fun, default) do
    fun.()
  rescue
    e ->
      Logger.warning("[SecurityDashboard] Error: #{Exception.message(e)}")
      default
  catch
    :exit, reason ->
      Logger.warning("[SecurityDashboard] GenServer unavailable: #{inspect(reason)}")
      default
  end

  defp load_active_incidents(socket) do
    active_incidents = IncidentResponse.get_active_incidents()
    assign(socket, :active_incidents, active_incidents)
  rescue
    _ -> socket
  end

  defp load_blocked_ips(socket) do
    blocked_ips = SecurityMonitoring.get_blocked_ips()
    assign(socket, :blocked_ips, blocked_ips)
  rescue
    _ -> socket
  end

  defp update_security_score_from_event(socket, event) do
    current_score = socket.assigns.security_score

    new_score =
      case event[:severity] || Map.get(event, :type) do
        :critical -> max(0, current_score - 20)
        :high -> max(0, current_score - 10)
        :medium -> max(0, current_score - 3)
        :low -> max(0, current_score - 1)
        _ -> current_score
      end

    assign(socket, :security_score, new_score)
  end

  defp maybe_update_threat_level(socket, event) do
    current_level = socket.assigns.threat_level
    event_severity = Map.get(event, :severity, :low)

    new_level =
      case {current_level, event_severity} do
        {_, :critical} -> :critical
        {:low, :high} -> :high
        {:medium, :high} -> :high
        _ -> current_level
      end

    assign(socket, :threat_level, new_level)
  end

  defp update_incident_in_list(incidents, updated_incident) do
    Enum.map(incidents, fn incident ->
      if Map.get(incident, :id) == Map.get(updated_incident, :id) do
        updated_incident
      else
        incident
      end
    end)
  end

  defp determine_threat_level(_security_data, active_incidents) do
    critical_incidents = Enum.count(active_incidents, &(&1[:response_level] == 4))
    high_incidents = Enum.count(active_incidents, &(&1[:response_level] == 3))

    cond do
      critical_incidents > 0 -> :critical
      high_incidents > 2 -> :high
      high_incidents > 0 -> :medium
      true -> :low
    end
  end

  # UI Helper Functions

  defp security_score_class(score) when score >= 90, do: "bg-green-500/10 text-green-300 border border-green-500/20"
  defp security_score_class(score) when score >= 70, do: "bg-yellow-500/10 text-yellow-300 border border-yellow-500/20"
  defp security_score_class(score) when score >= 50, do: "bg-orange-500/10 text-orange-300 border border-orange-500/20"
  defp security_score_class(_), do: "bg-red-500/10 text-red-300 border border-red-500/20"

  defp security_score_icon(score) when score >= 90 do
    Phoenix.HTML.raw(~s(<svg class="h-5 w-5 text-green-400" fill="currentColor" viewBox="0 0 20 20">
      <path fill-rule="evenodd" d="M10 18a8 8 0 100-16 8 8 0 000 16zm3.707-9.293a1 1 0 00-1.414-1.414L9 10.586 7.707 9.293a1 1 0 00-1.414 1.414l2 2a1 1 0 001.414 0l4-4z" clip-rule="evenodd" />
    </svg>))
  end

  defp security_score_icon(score) when score >= 70 do
    Phoenix.HTML.raw(~s(<svg class="h-5 w-5 text-yellow-400" fill="currentColor" viewBox="0 0 20 20">
      <path fill-rule="evenodd" d="M8.257 3.099c.765-1.36 2.722-1.36 3.486 0l5.58 9.92c.75 1.334-.213 2.98-1.742 2.98H4.42c-1.53 0-2.493-1.646-1.743-2.98l5.58-9.92zM11 13a1 1 0 11-2 0 1 1 0 012 0zm-1-8a1 1 0 00-1 1v3a1 1 0 002 0V6a1 1 0 00-1-1z" clip-rule="evenodd" />
    </svg>))
  end

  defp security_score_icon(_) do
    Phoenix.HTML.raw(~s(<svg class="h-5 w-5 text-red-400" fill="currentColor" viewBox="0 0 20 20">
      <path fill-rule="evenodd" d="M10 18a8 8 0 100-16 8 8 0 000 16zM8.707 7.293a1 1 0 00-1.414 1.414L8.586 10l-1.293 1.293a1 1 0 101.414 1.414L10 11.414l1.293 1.293a1 1 0 001.414-1.414L11.414 10l1.293-1.293a1 1 0 00-1.414-1.414L10 8.586 8.707 7.293z" clip-rule="evenodd" />
    </svg>))
  end

  defp event_color(:failed_login), do: "bg-yellow-500"
  defp event_color(:injection_attempt), do: "bg-red-500"
  defp event_color(:privilege_escalation_attempt), do: "bg-red-600"
  defp event_color(:brute_force_attack), do: "bg-red-500"
  defp event_color(:suspicious_ip_activity), do: "bg-orange-500"
  defp event_color(_), do: "bg-blue-500"

  defp event_description(event) do
    case Map.get(event, :type) do
      :failed_login -> "Failed login attempt from #{event[:metadata][:ip] || "unknown IP"}"
      :injection_attempt -> "Injection attempt detected (#{event[:metadata][:type] || "unknown"})"
      :privilege_escalation_attempt -> "Privilege escalation attempt by user #{event[:metadata][:user_id] || "unknown"}"
      :brute_force_attack -> "Brute force attack from #{event[:metadata][:ip] || "unknown IP"}"
      :suspicious_ip_activity -> "Suspicious activity from #{event[:metadata][:ip] || "unknown IP"}"
      type -> "Security event: #{type}"
    end
  end

  defp incident_title(incident) do
    case Map.get(incident, :type) do
      :brute_force_attack ->
        "Brute Force Attack"

      :sql_injection_attempt ->
        "SQL Injection Attempt"

      :xss_attempt ->
        "Cross-Site Scripting Attempt"

      :privilege_escalation ->
        "Privilege Escalation"

      :data_exfiltration ->
        "Data Exfiltration Attempt"

      type ->
        type |> to_string() |> String.replace("_", " ") |> String.split() |> Enum.map_join(" ", &String.capitalize/1)
    end
  end

  defp incident_description(incident) do
    case incident[:metadata][:ip] do
      nil -> "Security incident detected"
      ip -> "Security incident from IP: #{ip}"
    end
  end

  defp severity_class(4), do: "bg-red-600 text-white"
  defp severity_class(3), do: "bg-orange-600 text-white"
  defp severity_class(2), do: "bg-yellow-600 text-white"
  defp severity_class(_), do: "bg-blue-600 text-white"

  defp severity_label(4), do: "CRITICAL"
  defp severity_label(3), do: "HIGH"
  defp severity_label(2), do: "MEDIUM"
  defp severity_label(_), do: "LOW"

  defp format_timestamp(timestamp) when is_integer(timestamp) do
    timestamp
    |> DateTime.from_unix!(:millisecond)
    |> Calendar.strftime("%H:%M:%S")
  end

  defp format_timestamp(_), do: "Unknown"

  defp format_relative_time(timestamp) when is_integer(timestamp) do
    now = System.system_time(:millisecond)
    diff_seconds = div(now - timestamp, 1000)

    cond do
      diff_seconds < 60 -> "#{diff_seconds}s ago"
      diff_seconds < 3600 -> "#{div(diff_seconds, 60)}m ago"
      diff_seconds < 86_400 -> "#{div(diff_seconds, 3600)}h ago"
      true -> "#{div(diff_seconds, 86_400)}d ago"
    end
  end

  defp format_relative_time(_), do: "Unknown"
end
