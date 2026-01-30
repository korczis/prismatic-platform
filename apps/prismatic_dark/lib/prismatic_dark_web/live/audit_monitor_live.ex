defmodule PrismaticDarkWeb.AuditMonitorLive do
  @moduledoc """
  Real-time audit and constraint monitoring interface for PrismaticDark.

  Provides comprehensive real-time monitoring of:
  - Ethical constraint violations
  - System audit logs
  - Educational activity tracking
  - Isolation system status
  - Data integrity scanning results
  """
  use PrismaticDarkWeb, :live_view

  alias PrismaticDark.{Ethics, Sandbox}
  alias PrismaticDark.Ethics.{AuditLogger, ConstraintMonitor, DataIntegrityScanner}

  @refresh_interval 5_000  # 5 seconds

  def mount(_params, _session, socket) do
    # Subscribe to real-time updates from constraint monitor
    if connected?(socket) do
      Phoenix.PubSub.subscribe(PrismaticDark.PubSub, "constraint_monitor")
      Phoenix.PubSub.subscribe(PrismaticDark.PubSub, "audit_logger")
      Phoenix.PubSub.subscribe(PrismaticDark.PubSub, "data_integrity")

      # Schedule periodic refresh
      :timer.send_interval(@refresh_interval, :refresh)
    end

    socket =
      socket
      |> assign(:loading, true)
      |> assign(:page_title, "Audit Monitor - PrismaticDark")
      |> load_initial_data()

    {:ok, socket}
  end

  def handle_info(:refresh, socket) do
    {:noreply, load_monitoring_data(socket)}
  end

  def handle_info({:constraint_violation, violation}, socket) do
    socket =
      socket
      |> put_flash(:error, "Constraint violation: #{violation.type}")
      |> update(:constraint_violations, &[violation | &1])
      |> update(:violations_count, &(&1 + 1))

    {:noreply, socket}
  end

  def handle_info({:audit_log, entry}, socket) do
    socket =
      socket
      |> update(:recent_activities, &[entry | Enum.take(&1, 99)])

    {:noreply, socket}
  end

  def handle_info({:data_integrity_alert, alert}, socket) do
    socket =
      socket
      |> put_flash(:warning, "Data integrity alert: #{alert.message}")
      |> update(:integrity_alerts, &[alert | &1])

    {:noreply, socket}
  end

  def handle_event("clear_alerts", _params, socket) do
    {:noreply, assign(socket, :integrity_alerts, [])}
  end

  def handle_event("clear_violations", _params, socket) do
    {:noreply, assign(socket, :constraint_violations, [])}
  end

  def handle_event("force_constraint_check", _params, socket) do
    # Trigger immediate constraint check
    ConstraintMonitor.force_check()

    socket =
      socket
      |> put_flash(:info, "Constraint check initiated")
      |> load_monitoring_data()

    {:noreply, socket}
  end

  def handle_event("force_integrity_scan", _params, socket) do
    # Trigger immediate integrity scan
    DataIntegrityScanner.force_scan()

    socket =
      socket
      |> put_flash(:info, "Data integrity scan initiated")
      |> load_monitoring_data()

    {:noreply, socket}
  end

  def handle_event("export_audit_log", _params, socket) do
    case AuditLogger.export_audit_log() do
      {:ok, path} ->
        socket = put_flash(socket, :info, "Audit log exported to #{path}")
        {:noreply, socket}

      {:error, reason} ->
        socket = put_flash(socket, :error, "Export failed: #{reason}")
        {:noreply, socket}
    end
  end

  defp load_initial_data(socket) do
    socket
    |> assign(:loading, true)
    |> load_monitoring_data()
    |> assign(:loading, false)
  end

  defp load_monitoring_data(socket) do
    # Load constraint status
    constraint_status = case Ethics.validate_all_constraints() do
      :ok -> :healthy
      {:error, :ethical_violation, reason} -> {:violation, reason}
    end

    # Load isolation status
    isolation_status = Sandbox.get_isolation_status()

    # Load recent audit activities
    recent_activities = AuditLogger.get_recent_activities(50)

    # Load integrity scan results
    integrity_results = DataIntegrityScanner.get_scan_results()

    # Load system metrics
    system_metrics = get_system_metrics()

    socket
    |> assign(:constraint_status, constraint_status)
    |> assign(:isolation_status, isolation_status)
    |> assign(:recent_activities, recent_activities)
    |> assign(:integrity_results, integrity_results)
    |> assign(:system_metrics, system_metrics)
    |> assign(:violations_count, length(socket.assigns[:constraint_violations] || []))
    |> assign(:constraint_violations, socket.assigns[:constraint_violations] || [])
    |> assign(:integrity_alerts, socket.assigns[:integrity_alerts] || [])
    |> assign(:uptime, calculate_uptime())
  end

  defp get_system_metrics do
    {{:input, io_in}, {:output, io_out}} = :erlang.statistics(:io)
    {reductions, _} = :erlang.statistics(:reductions)

    %{
      memory_usage: :erlang.memory(:total),
      process_count: :erlang.system_info(:process_count),
      run_queue: :erlang.statistics(:run_queue),
      io_input: io_in,
      io_output: io_out,
      reductions: reductions
    }
  end

  defp calculate_uptime do
    {uptime_ms, _} = :erlang.statistics(:wall_clock)
    uptime_seconds = div(uptime_ms, 1000)

    hours = div(uptime_seconds, 3600)
    minutes = div(rem(uptime_seconds, 3600), 60)
    seconds = rem(uptime_seconds, 60)

    "#{hours}h #{minutes}m #{seconds}s"
  end

  defp format_memory(bytes) when is_integer(bytes) do
    cond do
      bytes >= 1_073_741_824 -> "#{Float.round(bytes / 1_073_741_824, 1)} GB"
      bytes >= 1_048_576 -> "#{Float.round(bytes / 1_048_576, 1)} MB"
      bytes >= 1024 -> "#{Float.round(bytes / 1024, 1)} KB"
      true -> "#{bytes} B"
    end
  end

  defp format_activity_type(type) do
    case type do
      :simulation_started -> "Simulation Started"
      :simulation_completed -> "Simulation Completed"
      :synthetic_data_generated -> "Synthetic Data Generated"
      :constraint_violation -> "Constraint Violation"
      :educational_access -> "Educational Access"
      _ -> to_string(type) |> String.replace("_", " ") |> String.capitalize()
    end
  end

  defp status_color(:healthy), do: "text-green-600"
  defp status_color({:violation, _}), do: "text-red-600"
  defp status_color(:warning), do: "text-yellow-600"
  defp status_color(:error), do: "text-red-600"
  defp status_color(_), do: "text-gray-600"

  defp status_bg(:healthy), do: "bg-green-50 border-green-200"
  defp status_bg({:violation, _}), do: "bg-red-50 border-red-200"
  defp status_bg(:warning), do: "bg-yellow-50 border-yellow-200"
  defp status_bg(:error), do: "bg-red-50 border-red-200"
  defp status_bg(_), do: "bg-gray-50 border-gray-200"

  defp format_timestamp(timestamp) when is_struct(timestamp, DateTime) do
    Calendar.strftime(timestamp, "%Y-%m-%d %H:%M:%S UTC")
  end
  defp format_timestamp(_), do: "Unknown"

  def render(assigns) do
    ~H"""
    <div class="p-6 max-w-7xl mx-auto">
      <!-- Header -->
      <div class="mb-8">
        <h1 class="text-3xl font-bold text-gray-900 mb-2">
          Audit & Constraint Monitor
        </h1>
        <p class="text-lg text-gray-600">
          Real-time monitoring of ethical constraints, audit logs, and system integrity
        </p>
      </div>

      <!-- Status Overview -->
      <div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-4 gap-6 mb-8">
        <!-- Constraint Status -->
        <div class={"p-6 rounded-lg border-2 #{status_bg(@constraint_status)}"}>
          <div class="flex items-center justify-between">
            <div>
              <p class="text-sm font-medium text-gray-600">Constraint Status</p>
              <p class={"text-2xl font-bold #{status_color(@constraint_status)}"}>
                <%= case @constraint_status do %>
                  <% :healthy -> %>Healthy
                  <% {:violation, _reason} -> %>Violation
                  <% _ -> %>Unknown
                <% end %>
              </p>
            </div>
            <svg class={"w-8 h-8 #{status_color(@constraint_status)}"} fill="none" stroke="currentColor" viewBox="0 0 24 24">
              <%= if @constraint_status == :healthy do %>
                <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M9 12l2 2 4-4m6 2a9 9 0 11-18 0 9 9 0 0118 0z"></path>
              <% else %>
                <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M12 9v2m0 4h.01m-6.938 4h13.856c1.54 0 2.502-1.667 1.732-2.5L13.732 4c-.77-.833-1.964-.833-2.732 0L3.732 16.5c-.77.833.192 2.5 1.732 2.5z"></path>
              <% end %>
            </svg>
          </div>
        </div>

        <!-- Violations Count -->
        <div class="p-6 bg-white rounded-lg border-2 border-gray-200">
          <div class="flex items-center justify-between">
            <div>
              <p class="text-sm font-medium text-gray-600">Active Violations</p>
              <p class="text-2xl font-bold text-red-600"><%= @violations_count %></p>
            </div>
            <svg class="w-8 h-8 text-red-500" fill="none" stroke="currentColor" viewBox="0 0 24 24">
              <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M12 8v4m0 4h.01M21 12a9 9 0 11-18 0 9 9 0 0118 0z"></path>
            </svg>
          </div>
        </div>

        <!-- System Uptime -->
        <div class="p-6 bg-white rounded-lg border-2 border-gray-200">
          <div class="flex items-center justify-between">
            <div>
              <p class="text-sm font-medium text-gray-600">System Uptime</p>
              <p class="text-2xl font-bold text-blue-600"><%= @uptime %></p>
            </div>
            <svg class="w-8 h-8 text-blue-500" fill="none" stroke="currentColor" viewBox="0 0 24 24">
              <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M12 8v4l3 3m6-3a9 9 0 11-18 0 9 9 0 0118 0z"></path>
            </svg>
          </div>
        </div>

        <!-- Memory Usage -->
        <div class="p-6 bg-white rounded-lg border-2 border-gray-200">
          <div class="flex items-center justify-between">
            <div>
              <p class="text-sm font-medium text-gray-600">Memory Usage</p>
              <p class="text-2xl font-bold text-purple-600"><%= format_memory(@system_metrics.memory_usage) %></p>
            </div>
            <svg class="w-8 h-8 text-purple-500" fill="none" stroke="currentColor" viewBox="0 0 24 24">
              <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M9 3v2m6-2v2M9 19v2m6-2v2M5 9H3m2 6H3m18-6h-2m2 6h-2M7 19h10a2 2 0 002-2V7a2 2 0 00-2-2H7a2 2 0 00-2 2v10a2 2 0 002 2zM9 9h6v6H9V9z"></path>
            </svg>
          </div>
        </div>
      </div>

      <!-- Control Panel -->
      <div class="bg-white rounded-lg border border-gray-200 p-6 mb-8">
        <h2 class="text-xl font-bold text-gray-900 mb-4">Control Panel</h2>
        <div class="flex flex-wrap gap-4">
          <button
            type="button"
            phx-click="force_constraint_check"
            class="inline-flex items-center px-4 py-2 border border-transparent text-sm font-medium rounded-md text-white bg-blue-600 hover:bg-blue-700 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-blue-500"
          >
            <svg class="w-4 h-4 mr-2" fill="none" stroke="currentColor" viewBox="0 0 24 24">
              <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M4 4v5h.582m15.356 2A8.001 8.001 0 004.582 9m0 0H9m11 11v-5h-.581m0 0a8.003 8.003 0 01-15.357-2m15.357 2H15"></path>
            </svg>
            Force Constraint Check
          </button>

          <button
            type="button"
            phx-click="force_integrity_scan"
            class="inline-flex items-center px-4 py-2 border border-transparent text-sm font-medium rounded-md text-white bg-green-600 hover:bg-green-700 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-green-500"
          >
            <svg class="w-4 h-4 mr-2" fill="none" stroke="currentColor" viewBox="0 0 24 24">
              <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M9 12l2 2 4-4m5.618-4.016A11.955 11.955 0 0112 2.944a11.955 11.955 0 01-8.618 3.04A12.02 12.02 0 003 9c0 5.591 3.824 10.29 9 11.622 5.176-1.332 9-6.03 9-11.622 0-1.042-.133-2.052-.382-3.016z"></path>
            </svg>
            Force Integrity Scan
          </button>

          <button
            type="button"
            phx-click="export_audit_log"
            class="inline-flex items-center px-4 py-2 border border-transparent text-sm font-medium rounded-md text-white bg-purple-600 hover:bg-purple-700 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-purple-500"
          >
            <svg class="w-4 h-4 mr-2" fill="none" stroke="currentColor" viewBox="0 0 24 24">
              <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M12 10v6m0 0l-3-3m3 3l3-3m2 8H7a2 2 0 01-2-2V5a2 2 0 012-2h5.586a1 1 0 01.707.293l5.414 5.414a1 1 0 01.293.707V19a2 2 0 01-2 2z"></path>
            </svg>
            Export Audit Log
          </button>

          <button
            type="button"
            phx-click="clear_violations"
            class="inline-flex items-center px-4 py-2 border border-gray-300 text-sm font-medium rounded-md text-gray-700 bg-white hover:bg-gray-50 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-indigo-500"
          >
            Clear Violations
          </button>

          <button
            type="button"
            phx-click="clear_alerts"
            class="inline-flex items-center px-4 py-2 border border-gray-300 text-sm font-medium rounded-md text-gray-700 bg-white hover:bg-gray-50 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-indigo-500"
          >
            Clear Alerts
          </button>
        </div>
      </div>

      <!-- Recent Activities -->
      <div class="grid grid-cols-1 lg:grid-cols-2 gap-8">
        <!-- Audit Log -->
        <div class="bg-white rounded-lg border border-gray-200 p-6">
          <h2 class="text-xl font-bold text-gray-900 mb-4">Recent Activities</h2>
          <div class="space-y-4 max-h-96 overflow-y-auto">
            <%= for activity <- Enum.take(@recent_activities, 10) do %>
              <div class="flex items-start space-x-3 p-3 bg-gray-50 rounded-lg">
                <div class="flex-shrink-0">
                  <div class="w-2 h-2 bg-blue-400 rounded-full mt-2"></div>
                </div>
                <div class="min-w-0 flex-1">
                  <p class="text-sm font-medium text-gray-900">
                    <%= format_activity_type(activity.type) %>
                  </p>
                  <p class="text-sm text-gray-500">
                    <%= activity.details || "No details available" %>
                  </p>
                  <p class="text-xs text-gray-400 mt-1">
                    <%= format_timestamp(activity.timestamp) %>
                  </p>
                </div>
              </div>
            <% end %>
          </div>
        </div>

        <!-- Constraint Violations -->
        <div class="bg-white rounded-lg border border-gray-200 p-6">
          <h2 class="text-xl font-bold text-gray-900 mb-4">Active Violations</h2>
          <div class="space-y-4 max-h-96 overflow-y-auto">
            <%= if @violations_count > 0 do %>
              <%= for violation <- Enum.take(@constraint_violations, 10) do %>
                <div class="flex items-start space-x-3 p-3 bg-red-50 border border-red-200 rounded-lg">
                  <div class="flex-shrink-0">
                    <svg class="w-5 h-5 text-red-400 mt-0.5" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                      <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M12 9v2m0 4h.01m-6.938 4h13.856c1.54 0 2.502-1.667 1.732-2.5L13.732 4c-.77-.833-1.964-.833-2.732 0L3.732 16.5c-.77.833.192 2.5 1.732 2.5z"></path>
                    </svg>
                  </div>
                  <div class="min-w-0 flex-1">
                    <p class="text-sm font-medium text-red-900">
                      <%= violation.type %>
                    </p>
                    <p class="text-sm text-red-700">
                      <%= violation.message || "Constraint violation detected" %>
                    </p>
                    <p class="text-xs text-red-500 mt-1">
                      <%= format_timestamp(violation.timestamp) %>
                    </p>
                  </div>
                </div>
              <% end %>
            <% else %>
              <div class="text-center py-8">
                <svg class="mx-auto h-12 w-12 text-green-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                  <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M9 12l2 2 4-4m6 2a9 9 0 11-18 0 9 9 0 0118 0z"></path>
                </svg>
                <h3 class="mt-2 text-sm font-medium text-gray-900">No Active Violations</h3>
                <p class="mt-1 text-sm text-gray-500">All constraints are currently satisfied.</p>
              </div>
            <% end %>
          </div>
        </div>
      </div>

      <!-- System Metrics -->
      <div class="mt-8 bg-white rounded-lg border border-gray-200 p-6">
        <h2 class="text-xl font-bold text-gray-900 mb-4">System Metrics</h2>
        <div class="grid grid-cols-2 md:grid-cols-3 lg:grid-cols-6 gap-4">
          <div class="text-center">
            <p class="text-2xl font-bold text-blue-600"><%= @system_metrics.process_count %></p>
            <p class="text-sm text-gray-600">Processes</p>
          </div>
          <div class="text-center">
            <p class="text-2xl font-bold text-green-600"><%= @system_metrics.run_queue %></p>
            <p class="text-sm text-gray-600">Run Queue</p>
          </div>
          <div class="text-center">
            <p class="text-2xl font-bold text-purple-600"><%= format_memory(@system_metrics.io_input) %></p>
            <p class="text-sm text-gray-600">I/O Input</p>
          </div>
          <div class="text-center">
            <p class="text-2xl font-bold text-yellow-600"><%= format_memory(@system_metrics.io_output) %></p>
            <p class="text-sm text-gray-600">I/O Output</p>
          </div>
          <div class="text-center">
            <p class="text-2xl font-bold text-red-600"><%= @system_metrics.reductions %></p>
            <p class="text-sm text-gray-600">Reductions</p>
          </div>
          <div class="text-center">
            <p class="text-2xl font-bold text-indigo-600"><%= format_memory(@system_metrics.memory_usage) %></p>
            <p class="text-sm text-gray-600">Memory</p>
          </div>
        </div>
      </div>

      <!-- Auto-refresh indicator -->
      <div class="mt-4 text-center">
        <p class="text-sm text-gray-500">
          <svg class="inline w-4 h-4 mr-1 animate-spin" fill="none" stroke="currentColor" viewBox="0 0 24 24">
            <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M4 4v5h.582m15.356 2A8.001 8.001 0 004.582 9m0 0H9m11 11v-5h-.581m0 0a8.003 8.003 0 01-15.357-2m15.357 2H15"></path>
          </svg>
          Auto-refreshing every <%= div(@refresh_interval, 1000) %> seconds
        </p>
      </div>
    </div>
    """
  end
end
