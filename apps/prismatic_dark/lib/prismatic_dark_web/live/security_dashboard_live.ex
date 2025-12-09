defmodule PrismaticDarkWeb.SecurityDashboardLive do
  @moduledoc """
  Security monitoring dashboard for PrismaticDark.

  Provides comprehensive security monitoring including:
  - Isolation system monitoring
  - Network activity tracking
  - Data integrity scanning
  - Educational constraint enforcement
  - Real-time threat assessment
  """
  use PrismaticDarkWeb, :live_view

  alias PrismaticDark.Sandbox
  alias PrismaticDark.Sandbox.NetworkIsolation
  alias PrismaticDark.Ethics.DataIntegrityScanner

  @refresh_interval 3_000  # 3 seconds for security monitoring

  def mount(_params, _session, socket) do
    # Subscribe to security events
    if connected?(socket) do
      Phoenix.PubSub.subscribe(PrismaticDark.PubSub, "security_events")
      Phoenix.PubSub.subscribe(PrismaticDark.PubSub, "network_isolation")
      Phoenix.PubSub.subscribe(PrismaticDark.PubSub, "data_integrity")

      # Schedule periodic refresh for security monitoring
      :timer.send_interval(@refresh_interval, :refresh_security)
    end

    socket =
      socket
      |> assign(:loading, true)
      |> assign(:page_title, "Security Dashboard - PrismaticDark")
      |> assign(:security_alerts, [])
      |> assign(:network_activities, [])
      |> assign(:blocked_attempts, [])
      |> load_security_data()

    {:ok, socket}
  end

  def handle_info(:refresh_security, socket) do
    {:noreply, load_security_data(socket)}
  end

  def handle_info({:security_alert, alert}, socket) do
    socket =
      socket
      |> put_flash(:error, "Security Alert: #{alert.type}")
      |> update(:security_alerts, &[alert | Enum.take(&1, 99)])

    {:noreply, socket}
  end

  def handle_info({:network_blocked, attempt}, socket) do
    socket =
      socket
      |> update(:blocked_attempts, &[attempt | Enum.take(&1, 49)])
      |> put_flash(:warning, "Network access blocked: #{attempt.destination}")

    {:noreply, socket}
  end

  def handle_info({:data_integrity_violation, violation}, socket) do
    socket =
      socket
      |> put_flash(:error, "Data integrity violation: #{violation.type}")
      |> update(:integrity_violations, &[violation | Enum.take(&1, 99)])

    {:noreply, socket}
  end

  def handle_event("toggle_isolation_mode", %{"mode" => mode}, socket) do
    mode_atom = String.to_existing_atom(mode)

    case Sandbox.set_isolation_level(mode_atom) do
      :ok ->
        socket =
          socket
          |> put_flash(:info, "Isolation mode set to #{mode}")
          |> load_security_data()
        {:noreply, socket}

      {:error, reason} ->
        socket = put_flash(socket, :error, "Failed to set isolation mode: #{reason}")
        {:noreply, socket}
    end
  end

  def handle_event("clear_alerts", _params, socket) do
    {:noreply, assign(socket, :security_alerts, [])}
  end

  def handle_event("clear_blocked_attempts", _params, socket) do
    {:noreply, assign(socket, :blocked_attempts, [])}
  end

  def handle_event("force_network_scan", _params, socket) do
    NetworkIsolation.force_scan()

    socket =
      socket
      |> put_flash(:info, "Network scan initiated")
      |> load_security_data()

    {:noreply, socket}
  end

  def handle_event("emergency_lockdown", _params, socket) do
    case Sandbox.emergency_lockdown() do
      :ok ->
        socket =
          socket
          |> put_flash(:warning, "Emergency lockdown activated")
          |> load_security_data()
        {:noreply, socket}

      {:error, reason} ->
        socket = put_flash(socket, :error, "Lockdown failed: #{reason}")
        {:noreply, socket}
    end
  end

  defp load_security_data(socket) do
    # Load isolation status with detailed information
    isolation_status = Sandbox.get_isolation_status()

    # Load network activity
    network_activity = NetworkIsolation.get_activity_log(24) # Last 24 hours

    # Load integrity scan results
    integrity_results = DataIntegrityScanner.get_scan_results()

    # Calculate security metrics
    security_metrics = calculate_security_metrics(isolation_status, network_activity, integrity_results)

    # Load threat assessment
    threat_assessment = assess_current_threats(socket.assigns[:security_alerts] || [])

    socket
    |> assign(:isolation_status, isolation_status)
    |> assign(:network_activity, network_activity)
    |> assign(:integrity_results, integrity_results)
    |> assign(:security_metrics, security_metrics)
    |> assign(:threat_assessment, threat_assessment)
    |> assign(:integrity_violations, socket.assigns[:integrity_violations] || [])
    |> assign(:loading, false)
  end

  defp calculate_security_metrics(isolation_status, network_activity, integrity_results) do
    %{
      security_level: determine_security_level(isolation_status, integrity_results),
      blocked_connections: count_blocked_connections(network_activity),
      active_scans: count_active_scans(),
      integrity_score: calculate_integrity_score(integrity_results),
      threat_level: determine_threat_level(network_activity)
    }
  end

  defp determine_security_level(isolation_status, integrity_results) do
    case {isolation_status.level, integrity_results.status} do
      {:strict, :clean} -> :maximum
      {:strict, :warnings} -> :high
      {:moderate, :clean} -> :medium
      {:moderate, :warnings} -> :medium
      {:educational, :clean} -> :low
      {:educational, :warnings} -> :low
      {_, :violations} -> :critical
    end
  end

  defp count_blocked_connections(network_activity) do
    network_activity
    |> Enum.filter(& &1.action == :blocked)
    |> length()
  end

  defp count_active_scans do
    # This would interface with actual scanner processes
    3 # Placeholder
  end

  defp calculate_integrity_score(integrity_results) do
    case integrity_results.status do
      :clean -> 100
      :warnings -> 75
      :violations -> 25
      _ -> 0
    end
  end

  defp determine_threat_level(network_activity) do
    blocked_count = count_blocked_connections(network_activity)

    cond do
      blocked_count > 50 -> :critical
      blocked_count > 20 -> :high
      blocked_count > 5 -> :medium
      blocked_count > 0 -> :low
      true -> :none
    end
  end

  defp assess_current_threats(security_alerts) do
    recent_alerts = Enum.take(security_alerts, 10)

    %{
      total_alerts: length(security_alerts),
      critical_alerts: Enum.count(recent_alerts, & &1.severity == :critical),
      recent_alerts: recent_alerts,
      trend: determine_alert_trend(security_alerts)
    }
  end

  defp determine_alert_trend(alerts) when length(alerts) < 10, do: :stable
  defp determine_alert_trend(alerts) do
    {recent, older} = Enum.split(alerts, 5)

    cond do
      length(recent) > length(older) * 1.5 -> :increasing
      length(recent) < length(older) * 0.5 -> :decreasing
      true -> :stable
    end
  end

  defp security_level_color(:maximum), do: "text-blue-600"
  defp security_level_color(:high), do: "text-green-600"
  defp security_level_color(:medium), do: "text-yellow-600"
  defp security_level_color(:low), do: "text-orange-600"
  defp security_level_color(:critical), do: "text-red-600"

  defp security_level_bg(:maximum), do: "bg-blue-50 border-blue-200"
  defp security_level_bg(:high), do: "bg-green-50 border-green-200"
  defp security_level_bg(:medium), do: "bg-yellow-50 border-yellow-200"
  defp security_level_bg(:low), do: "bg-orange-50 border-orange-200"
  defp security_level_bg(:critical), do: "bg-red-50 border-red-200"

  defp threat_level_color(:none), do: "text-green-600"
  defp threat_level_color(:low), do: "text-yellow-600"
  defp threat_level_color(:medium), do: "text-orange-600"
  defp threat_level_color(:high), do: "text-red-600"
  defp threat_level_color(:critical), do: "text-red-800"

  defp isolation_mode_color(:strict), do: "text-blue-600"
  defp isolation_mode_color(:moderate), do: "text-green-600"
  defp isolation_mode_color(:educational), do: "text-yellow-600"

  defp format_timestamp(timestamp) when is_struct(timestamp, DateTime) do
    Calendar.strftime(timestamp, "%H:%M:%S")
  end
  defp format_timestamp(_), do: "Unknown"

  def render(assigns) do
    ~H"""
    <div class="p-6 max-w-7xl mx-auto">
      <!-- Header -->
      <div class="mb-8">
        <h1 class="text-3xl font-bold text-gray-900 mb-2">
          Security Dashboard
        </h1>
        <p class="text-lg text-gray-600">
          Real-time security monitoring and threat assessment for PrismaticDark
        </p>
      </div>

      <!-- Security Status Overview -->
      <div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-4 gap-6 mb-8">
        <!-- Security Level -->
        <div class={"p-6 rounded-lg border-2 #{security_level_bg(@security_metrics.security_level)}"}>
          <div class="flex items-center justify-between">
            <div>
              <p class="text-sm font-medium text-gray-600">Security Level</p>
              <p class={"text-2xl font-bold #{security_level_color(@security_metrics.security_level)}"}>
                <%= @security_metrics.security_level |> to_string() |> String.capitalize() %>
              </p>
            </div>
            <svg class={"w-8 h-8 #{security_level_color(@security_metrics.security_level)}"} fill="none" stroke="currentColor" viewBox="0 0 24 24">
              <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M9 12l2 2 4-4m5.618-4.016A11.955 11.955 0 0112 2.944a11.955 11.955 0 01-8.618 3.04A12.02 12.02 0 003 9c0 5.591 3.824 10.29 9 11.622 5.176-1.332 9-6.03 9-11.622 0-1.042-.133-2.052-.382-3.016z"></path>
            </svg>
          </div>
        </div>

        <!-- Threat Level -->
        <div class="p-6 bg-white rounded-lg border-2 border-gray-200">
          <div class="flex items-center justify-between">
            <div>
              <p class="text-sm font-medium text-gray-600">Threat Level</p>
              <p class={"text-2xl font-bold #{threat_level_color(@security_metrics.threat_level)}"}>
                <%= @security_metrics.threat_level |> to_string() |> String.capitalize() %>
              </p>
            </div>
            <svg class={"w-8 h-8 #{threat_level_color(@security_metrics.threat_level)}"} fill="none" stroke="currentColor" viewBox="0 0 24 24">
              <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M12 9v2m0 4h.01m-6.938 4h13.856c1.54 0 2.502-1.667 1.732-2.5L13.732 4c-.77-.833-1.964-.833-2.732 0L3.732 16.5c-.77.833.192 2.5 1.732 2.5z"></path>
            </svg>
          </div>
        </div>

        <!-- Blocked Connections -->
        <div class="p-6 bg-white rounded-lg border-2 border-gray-200">
          <div class="flex items-center justify-between">
            <div>
              <p class="text-sm font-medium text-gray-600">Blocked Connections</p>
              <p class="text-2xl font-bold text-red-600"><%= @security_metrics.blocked_connections %></p>
            </div>
            <svg class="w-8 h-8 text-red-500" fill="none" stroke="currentColor" viewBox="0 0 24 24">
              <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M18.364 18.364A9 9 0 005.636 5.636m12.728 12.728L5.636 5.636m12.728 12.728L18.364 5.636M5.636 18.364l12.728-12.728"></path>
            </svg>
          </div>
        </div>

        <!-- Integrity Score -->
        <div class="p-6 bg-white rounded-lg border-2 border-gray-200">
          <div class="flex items-center justify-between">
            <div>
              <p class="text-sm font-medium text-gray-600">Integrity Score</p>
              <p class="text-2xl font-bold text-green-600"><%= @security_metrics.integrity_score %>%</p>
            </div>
            <svg class="w-8 h-8 text-green-500" fill="none" stroke="currentColor" viewBox="0 0 24 24">
              <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M9 12l2 2 4-4m6 2a9 9 0 11-18 0 9 9 0 0118 0z"></path>
            </svg>
          </div>
        </div>
      </div>

      <!-- Isolation Controls -->
      <div class="bg-white rounded-lg border border-gray-200 p-6 mb-8">
        <h2 class="text-xl font-bold text-gray-900 mb-4">Isolation Controls</h2>
        <div class="flex flex-wrap items-center gap-4 mb-4">
          <div class="flex items-center">
            <span class="text-sm font-medium text-gray-700 mr-2">Current Mode:</span>
            <span class={"text-lg font-bold #{isolation_mode_color(@isolation_status.level)}"}>
              <%= @isolation_status.level |> to_string() |> String.capitalize() %>
            </span>
          </div>
        </div>

        <div class="flex flex-wrap gap-4">
          <button
            type="button"
            phx-click="toggle_isolation_mode"
            phx-value-mode="strict"
            class="inline-flex items-center px-4 py-2 border border-transparent text-sm font-medium rounded-md text-white bg-blue-600 hover:bg-blue-700 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-blue-500"
          >
            <svg class="w-4 h-4 mr-2" fill="none" stroke="currentColor" viewBox="0 0 24 24">
              <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M12 15v2m-6 4h12a2 2 0 002-2v-6a2 2 0 00-2-2H6a2 2 0 00-2 2v6a2 2 0 002 2zm10-10V7a4 4 0 00-8 0v4h8z"></path>
            </svg>
            Strict Mode
          </button>

          <button
            type="button"
            phx-click="toggle_isolation_mode"
            phx-value-mode="moderate"
            class="inline-flex items-center px-4 py-2 border border-transparent text-sm font-medium rounded-md text-white bg-green-600 hover:bg-green-700 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-green-500"
          >
            <svg class="w-4 h-4 mr-2" fill="none" stroke="currentColor" viewBox="0 0 24 24">
              <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M8 11V7a4 4 0 118 0m-4 8v2m-6 4h12a2 2 0 002-2v-6a2 2 0 00-2-2H6a2 2 0 00-2 2v6a2 2 0 002 2z"></path>
            </svg>
            Moderate Mode
          </button>

          <button
            type="button"
            phx-click="toggle_isolation_mode"
            phx-value-mode="educational"
            class="inline-flex items-center px-4 py-2 border border-transparent text-sm font-medium rounded-md text-white bg-yellow-600 hover:bg-yellow-700 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-yellow-500"
          >
            <svg class="w-4 h-4 mr-2" fill="none" stroke="currentColor" viewBox="0 0 24 24">
              <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M12 6.253v13m0-13C10.832 5.477 9.246 5 7.5 5S4.168 5.477 3 6.253v13C4.168 18.477 5.754 18 7.5 18s3.332.477 4.5 1.253m0-13C13.168 5.477 14.754 5 16.5 5c1.747 0 3.332.477 4.5 1.253v13C19.832 18.477 18.247 18 16.5 18c-1.746 0-3.332.477-4.5 1.253"></path>
            </svg>
            Educational Mode
          </button>

          <button
            type="button"
            phx-click="emergency_lockdown"
            class="inline-flex items-center px-4 py-2 border border-transparent text-sm font-medium rounded-md text-white bg-red-600 hover:bg-red-700 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-red-500"
          >
            <svg class="w-4 h-4 mr-2" fill="none" stroke="currentColor" viewBox="0 0 24 24">
              <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M12 9v2m0 4h.01m-6.938 4h13.856c1.54 0 2.502-1.667 1.732-2.5L13.732 4c-.77-.833-1.964-.833-2.732 0L3.732 16.5c-.77.833.192 2.5 1.732 2.5z"></path>
            </svg>
            Emergency Lockdown
          </button>

          <button
            type="button"
            phx-click="force_network_scan"
            class="inline-flex items-center px-4 py-2 border border-gray-300 text-sm font-medium rounded-md text-gray-700 bg-white hover:bg-gray-50 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-indigo-500"
          >
            <svg class="w-4 h-4 mr-2" fill="none" stroke="currentColor" viewBox="0 0 24 24">
              <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M21 21l-6-6m2-5a7 7 0 11-14 0 7 7 0 0114 0z"></path>
            </svg>
            Network Scan
          </button>
        </div>
      </div>

      <!-- Security Events -->
      <div class="grid grid-cols-1 lg:grid-cols-2 gap-8 mb-8">
        <!-- Security Alerts -->
        <div class="bg-white rounded-lg border border-gray-200 p-6">
          <div class="flex items-center justify-between mb-4">
            <h2 class="text-xl font-bold text-gray-900">Security Alerts</h2>
            <button
              type="button"
              phx-click="clear_alerts"
              class="text-sm text-gray-600 hover:text-gray-900"
            >
              Clear All
            </button>
          </div>
          <div class="space-y-3 max-h-96 overflow-y-auto">
            <%= for alert <- Enum.take(@security_alerts, 8) do %>
              <div class="flex items-start space-x-3 p-3 bg-red-50 border border-red-200 rounded-lg">
                <div class="flex-shrink-0">
                  <svg class="w-5 h-5 text-red-400 mt-0.5" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                    <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M12 9v2m0 4h.01m-6.938 4h13.856c1.54 0 2.502-1.667 1.732-2.5L13.732 4c-.77-.833-1.964-.833-2.732 0L3.732 16.5c-.77.833.192 2.5 1.732 2.5z"></path>
                  </svg>
                </div>
                <div class="min-w-0 flex-1">
                  <p class="text-sm font-medium text-red-900">
                    <%= alert.type %>
                  </p>
                  <p class="text-sm text-red-700">
                    <%= alert.message %>
                  </p>
                  <p class="text-xs text-red-500 mt-1">
                    <%= format_timestamp(alert.timestamp) %>
                  </p>
                </div>
              </div>
            <% end %>
            <%= if length(@security_alerts) == 0 do %>
              <div class="text-center py-8">
                <svg class="mx-auto h-12 w-12 text-green-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                  <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M9 12l2 2 4-4m6 2a9 9 0 11-18 0 9 9 0 0118 0z"></path>
                </svg>
                <h3 class="mt-2 text-sm font-medium text-gray-900">No Security Alerts</h3>
                <p class="mt-1 text-sm text-gray-500">All security checks are passing.</p>
              </div>
            <% end %>
          </div>
        </div>

        <!-- Blocked Network Attempts -->
        <div class="bg-white rounded-lg border border-gray-200 p-6">
          <div class="flex items-center justify-between mb-4">
            <h2 class="text-xl font-bold text-gray-900">Blocked Network Attempts</h2>
            <button
              type="button"
              phx-click="clear_blocked_attempts"
              class="text-sm text-gray-600 hover:text-gray-900"
            >
              Clear All
            </button>
          </div>
          <div class="space-y-3 max-h-96 overflow-y-auto">
            <%= for attempt <- Enum.take(@blocked_attempts, 8) do %>
              <div class="flex items-start space-x-3 p-3 bg-yellow-50 border border-yellow-200 rounded-lg">
                <div class="flex-shrink-0">
                  <svg class="w-5 h-5 text-yellow-400 mt-0.5" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                    <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M18.364 18.364A9 9 0 005.636 5.636m12.728 12.728L5.636 5.636m12.728 12.728L18.364 5.636M5.636 18.364l12.728-12.728"></path>
                  </svg>
                </div>
                <div class="min-w-0 flex-1">
                  <p class="text-sm font-medium text-yellow-900">
                    <%= attempt.destination %>
                  </p>
                  <p class="text-sm text-yellow-700">
                    <%= attempt.reason %>
                  </p>
                  <p class="text-xs text-yellow-600 mt-1">
                    <%= format_timestamp(attempt.timestamp) %>
                  </p>
                </div>
              </div>
            <% end %>
            <%= if length(@blocked_attempts) == 0 do %>
              <div class="text-center py-8">
                <svg class="mx-auto h-12 w-12 text-blue-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                  <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M9 12l2 2 4-4m5.618-4.016A11.955 11.955 0 0112 2.944a11.955 11.955 0 01-8.618 3.04A12.02 12.02 0 003 9c0 5.591 3.824 10.29 9 11.622 5.176-1.332 9-6.03 9-11.622 0-1.042-.133-2.052-.382-3.016z"></path>
                </svg>
                <h3 class="mt-2 text-sm font-medium text-gray-900">No Blocked Attempts</h3>
                <p class="mt-1 text-sm text-gray-500">All network access is properly contained.</p>
              </div>
            <% end %>
          </div>
        </div>
      </div>

      <!-- Real-time refresh indicator -->
      <div class="text-center">
        <p class="text-sm text-gray-500">
          <svg class="inline w-4 h-4 mr-1 animate-ping" fill="currentColor" viewBox="0 0 20 20">
            <circle cx="10" cy="10" r="2"></circle>
          </svg>
          Real-time security monitoring active (refreshing every <%= div(@refresh_interval, 1000) %> seconds)
        </p>
      </div>
    </div>
    """
  end
end