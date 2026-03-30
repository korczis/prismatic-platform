defmodule PrismaticWeb.OsintAnalyticsLive do
  @moduledoc """
  Real-time OSINT Analytics Dashboard.

  Displays live operational metrics for production OSINT systems:
  - Investigation performance and throughput
  - Signal processing pipeline metrics
  - Detection engine statistics
  - Mycelial coordination metrics
  - Recent investigation feed with live updates

  ## Auto-Refresh

  Dashboard auto-refreshes every 5 seconds for real-time metrics.
  """

  use PrismaticWeb, :live_view

  alias Prismatic.OSINT.Analytics.TelemetryCollector

  require Logger

  @refresh_interval_ms 5_000

  ## LiveView Callbacks

  @impl true
  def mount(_params, _session, socket) do
    if connected?(socket) do
      # Schedule periodic refresh
      Process.send_after(self(), :refresh_metrics, @refresh_interval_ms)
    end

    socket =
      socket
      |> assign(:page_title, "OSINT Analytics")
      |> assign(:investigation_stats, safe_load_investigation_stats())
      |> assign(:signal_processing_stats, safe_load_signal_processing_stats())
      |> assign(:detection_stats, safe_load_detection_stats())
      |> assign(:coordination_stats, safe_load_coordination_stats())
      |> assign(:recent_investigations, safe_load_recent_investigations())
      |> assign(:last_updated, DateTime.truncate(DateTime.utc_now(), :second))

    {:ok, socket}
  end

  @impl true
  def handle_info(:refresh_metrics, socket) do
    # Refresh all metrics
    socket =
      socket
      |> assign(:investigation_stats, safe_load_investigation_stats())
      |> assign(:signal_processing_stats, safe_load_signal_processing_stats())
      |> assign(:detection_stats, safe_load_detection_stats())
      |> assign(:coordination_stats, safe_load_coordination_stats())
      |> assign(:recent_investigations, safe_load_recent_investigations())
      |> assign(:last_updated, DateTime.truncate(DateTime.utc_now(), :second))

    # Schedule next refresh
    Process.send_after(self(), :refresh_metrics, @refresh_interval_ms)

    {:noreply, socket}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="p-6 space-y-6">
      <!-- Header -->
      <div class="flex justify-between items-center">
        <div>
          <h1 class="text-3xl font-bold text-white">OSINT Analytics</h1>
          <p class="mt-1 text-sm text-gray-400">
            Real-time operational metrics for OSINT investigation systems
          </p>
        </div>
        <div class="text-sm text-gray-400">
          Last updated: {format_timestamp(@last_updated)}
        </div>
      </div>
      
    <!-- System Status Cards -->
      <div class="grid grid-cols-1 lg:grid-cols-4 gap-6">
        <!-- Investigation Performance -->
        <div class="bg-white/[0.03] p-6 rounded-lg shadow">
          <div class="flex items-center justify-between mb-4">
            <h3 class="text-lg font-semibold text-white">Investigations</h3>
            <svg
              class="w-8 h-8 text-blue-500"
              fill="none"
              stroke="currentColor"
              viewBox="0 0 24 24"
            >
              <path
                stroke-linecap="round"
                stroke-linejoin="round"
                stroke-width="2"
                d="M9 5H7a2 2 0 00-2 2v12a2 2 0 002 2h10a2 2 0 002-2V7a2 2 0 00-2-2h-2M9 5a2 2 0 002 2h2a2 2 0 002-2M9 5a2 2 0 012-2h2a2 2 0 012 2"
              >
              </path>
            </svg>
          </div>
          <div class="space-y-2">
            <div class="flex justify-between">
              <span class="text-sm text-gray-400">Active:</span>
              <span class="text-xl font-bold text-blue-600">
                {@investigation_stats.active_count}
              </span>
            </div>
            <div class="flex justify-between">
              <span class="text-sm text-gray-400">Avg Duration:</span>
              <span class="text-sm font-medium text-white">
                {format_duration(@investigation_stats.avg_duration_ms)}
              </span>
            </div>
            <div class="flex justify-between">
              <span class="text-sm text-gray-400">Success Rate:</span>
              <span class="text-sm font-medium text-green-600">
                {format_percent(@investigation_stats.success_rate)}
              </span>
            </div>
            <div class="flex justify-between">
              <span class="text-sm text-gray-400">Per Hour:</span>
              <span class="text-sm font-medium text-white">
                {@investigation_stats.investigations_per_hour}
              </span>
            </div>
          </div>
        </div>
        <!-- Signal Processing -->
        <div class="bg-white/[0.03] p-6 rounded-lg shadow">
          <div class="flex items-center justify-between mb-4">
            <h3 class="text-lg font-semibold text-white">Signal Processing</h3>
            <svg
              class="w-8 h-8 text-green-500"
              fill="none"
              stroke="currentColor"
              viewBox="0 0 24 24"
            >
              <path
                stroke-linecap="round"
                stroke-linejoin="round"
                stroke-width="2"
                d="M13 10V3L4 14h7v7l9-11h-7z"
              >
              </path>
            </svg>
          </div>
          <div class="space-y-2">
            <div class="flex justify-between">
              <span class="text-sm text-gray-400">Signals/min:</span>
              <span class="text-xl font-bold text-green-600">
                {@signal_processing_stats.signals_per_minute}
              </span>
            </div>
            <div class="flex justify-between">
              <span class="text-sm text-gray-400">Avg Latency:</span>
              <span class="text-sm font-medium text-white">
                {@signal_processing_stats.avg_latency_ms}ms
              </span>
            </div>
            <div class="flex justify-between">
              <span class="text-sm text-gray-400">Batch Success:</span>
              <span class="text-sm font-medium text-green-600">
                {format_percent(@signal_processing_stats.batch_success_rate)}
              </span>
            </div>
            <div class="flex justify-between">
              <span class="text-sm text-gray-400">Total Processed:</span>
              <span class="text-sm font-medium text-white">
                {format_number(@signal_processing_stats.total_signals_processed)}
              </span>
            </div>
          </div>
        </div>
        <!-- Detection Engine -->
        <div class="bg-white/[0.03] p-6 rounded-lg shadow">
          <div class="flex items-center justify-between mb-4">
            <h3 class="text-lg font-semibold text-white">Detection Engine</h3>
            <svg
              class="w-8 h-8 text-purple-500"
              fill="none"
              stroke="currentColor"
              viewBox="0 0 24 24"
            >
              <path
                stroke-linecap="round"
                stroke-linejoin="round"
                stroke-width="2"
                d="M12 15v2m-6 4h12a2 2 0 002-2v-6a2 2 0 00-2-2H6a2 2 0 00-2 2v6a2 2 0 002 2zm10-10V7a4 4 0 00-8 0v4h8z"
              >
              </path>
            </svg>
          </div>
          <div class="space-y-2">
            <div class="flex justify-between">
              <span class="text-sm text-gray-400">Detections/hour:</span>
              <span class="text-xl font-bold text-purple-600">
                {@detection_stats.detections_per_hour}
              </span>
            </div>
            <div class="flex justify-between">
              <span class="text-sm text-gray-400">High Confidence:</span>
              <span class="text-sm font-medium text-green-600">
                {@detection_stats.high_confidence_count}
              </span>
            </div>
            <div class="flex justify-between">
              <span class="text-sm text-gray-400">Avg Confidence:</span>
              <span class="text-sm font-medium text-white">
                {format_percent(@detection_stats.avg_confidence)}
              </span>
            </div>
            <div class="flex justify-between">
              <span class="text-sm text-gray-400">Total:</span>
              <span class="text-sm font-medium text-white">
                {format_number(@detection_stats.total_detections)}
              </span>
            </div>
          </div>
        </div>
        <!-- Coordination -->
        <div class="bg-white/[0.03] p-6 rounded-lg shadow">
          <div class="flex items-center justify-between mb-4">
            <h3 class="text-lg font-semibold text-white">Coordination</h3>
            <svg
              class="w-8 h-8 text-orange-500"
              fill="none"
              stroke="currentColor"
              viewBox="0 0 24 24"
            >
              <path
                stroke-linecap="round"
                stroke-linejoin="round"
                stroke-width="2"
                d="M8 7h12m0 0l-4-4m4 4l-4 4m0 6H4m0 0l4 4m-4-4l4-4"
              >
              </path>
            </svg>
          </div>
          <div class="space-y-2">
            <div class="flex justify-between">
              <span class="text-sm text-gray-400">Signals Propagated:</span>
              <span class="text-xl font-bold text-orange-600">
                {@coordination_stats.signals_propagated}
              </span>
            </div>
            <div class="flex justify-between">
              <span class="text-sm text-gray-400">Active Sessions:</span>
              <span class="text-sm font-medium text-white">
                {@coordination_stats.active_coordination_sessions}
              </span>
            </div>
            <div class="flex justify-between">
              <span class="text-sm text-gray-400">Avg Latency:</span>
              <span class="text-sm font-medium text-white">
                {@coordination_stats.avg_propagation_latency_ms}ms
              </span>
            </div>
            <div class="flex justify-between">
              <span class="text-sm text-gray-400">Per Hour:</span>
              <span class="text-sm font-medium text-white">
                {@coordination_stats.propagations_per_hour}
              </span>
            </div>
          </div>
        </div>
      </div>
      <!-- Recent Investigations Feed -->
      <div class="bg-white/[0.03] rounded-lg shadow">
        <div class="px-6 py-4 border-b border-white/5">
          <h2 class="text-xl font-semibold text-white">
            Recent Investigations
          </h2>
        </div>
        <div class="divide-y divide-white/5 max-h-96 overflow-y-auto">
          <%= if Enum.empty?(@recent_investigations) do %>
            <div class="p-8 text-center text-gray-400">
              <svg
                class="mx-auto h-12 w-12 text-gray-400"
                fill="none"
                stroke="currentColor"
                viewBox="0 0 24 24"
              >
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="M9 12h6m-6 4h6m2 5H7a2 2 0 01-2-2V5a2 2 0 012-2h5.586a1 1 0 01.707.293l5.414 5.414a1 1 0 01.293.707V19a2 2 0 01-2 2z"
                >
                </path>
              </svg>
              <p class="mt-4">No recent investigations</p>
            </div>
          <% else %>
            <%= for investigation <- @recent_investigations do %>
              <div class="p-4 hover:bg-white/5 transition">
                <div class="flex justify-between items-start">
                  <div class="flex-1 min-w-0">
                    <div class="flex items-center space-x-3">
                      <span class="font-medium text-white truncate">
                        {investigation.target}
                      </span>
                      <span class={[
                        "px-2 py-0.5 rounded text-xs font-medium",
                        investigation_type_class(investigation.investigation_type)
                      ]}>
                        {format_investigation_type(investigation.investigation_type)}
                      </span>
                    </div>
                    <%= if investigation.signal_count > 0 do %>
                      <div class="mt-2 text-sm text-gray-400">
                        <span>{investigation.signal_count} signals</span>
                        <%= if investigation.detections_count > 0 do %>
                          <span class="ml-3 text-green-400">
                            {investigation.detections_count} detections
                          </span>
                        <% end %>
                      </div>
                    <% end %>
                  </div>
                  <div class="text-right flex-shrink-0 ml-4">
                    <div class={[
                      "inline-flex items-center px-2.5 py-1 rounded text-xs font-medium",
                      status_badge_class(investigation.status)
                    ]}>
                      {format_status(investigation.status)}
                    </div>
                    <div class="mt-2 text-xs text-gray-400">
                      {time_ago(investigation.updated_at)}
                    </div>
                    <%= if investigation.duration_ms > 0 do %>
                      <div class="mt-1 text-xs text-gray-400">
                        {format_duration(investigation.duration_ms)}
                      </div>
                    <% end %>
                  </div>
                </div>
              </div>
            <% end %>
          <% end %>
        </div>
      </div>
    </div>
    """
  end

  ## Private Functions - Data Loading (with defensive error handling)

  defp safe_load_investigation_stats do
    TelemetryCollector.get_investigation_stats()
  rescue
    e in [RuntimeError, ArgumentError, ErlangError, UndefinedFunctionError] ->
      Logger.warning("Failed to load investigation stats: #{Exception.message(e)}")
      %{active_count: 0, avg_duration_ms: 0, success_rate: 0.0, investigations_per_hour: 0}
  end

  defp safe_load_signal_processing_stats do
    TelemetryCollector.get_signal_processing_stats()
  rescue
    e in [RuntimeError, ArgumentError, ErlangError, UndefinedFunctionError] ->
      Logger.warning("Failed to load signal processing stats: #{Exception.message(e)}")
      %{signals_per_minute: 0, avg_latency_ms: 0, batch_success_rate: 0.0, total_signals_processed: 0}
  end

  defp safe_load_detection_stats do
    TelemetryCollector.get_detection_stats()
  rescue
    e in [RuntimeError, ArgumentError, ErlangError, UndefinedFunctionError] ->
      Logger.warning("Failed to load detection stats: #{Exception.message(e)}")
      %{detections_per_hour: 0, high_confidence_count: 0, avg_confidence: 0.0, total_detections: 0}
  end

  defp safe_load_coordination_stats do
    TelemetryCollector.get_coordination_stats()
  rescue
    e in [RuntimeError, ArgumentError, ErlangError, UndefinedFunctionError] ->
      Logger.warning("Failed to load coordination stats: #{Exception.message(e)}")
      %{signals_propagated: 0, active_coordination_sessions: 0, avg_propagation_latency_ms: 0, propagations_per_hour: 0}
  end

  defp safe_load_recent_investigations do
    TelemetryCollector.get_recent_investigations(limit: 20)
  rescue
    e in [RuntimeError, ArgumentError, ErlangError, UndefinedFunctionError] ->
      Logger.warning("Failed to load recent investigations: #{Exception.message(e)}")
      []
  end

  ## Private Functions - Formatting

  defp format_timestamp(datetime) do
    Calendar.strftime(datetime, "%H:%M:%S")
  end

  defp format_duration(ms) when ms < 1000, do: "#{ms}ms"
  defp format_duration(ms) when ms < 60_000, do: "#{Float.round(ms / 1000, 1)}s"
  defp format_duration(ms), do: "#{Float.round(ms / 60_000, 1)}m"

  defp format_percent(value) when is_float(value) do
    "#{trunc(value * 100)}%"
  end

  defp format_percent(_), do: "0%"

  defp format_number(num) when num >= 1_000_000 do
    "#{Float.round(num / 1_000_000, 1)}M"
  end

  defp format_number(num) when num >= 1_000 do
    "#{Float.round(num / 1_000, 1)}K"
  end

  defp format_number(num), do: to_string(num)

  defp time_ago(datetime) do
    diff_seconds = DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.diff(datetime, :second)

    cond do
      diff_seconds < 60 -> "#{diff_seconds}s ago"
      diff_seconds < 3600 -> "#{div(diff_seconds, 60)}m ago"
      diff_seconds < 86_400 -> "#{div(diff_seconds, 3600)}h ago"
      true -> "#{div(diff_seconds, 86_400)}d ago"
    end
  end

  defp format_investigation_type(:email), do: "Email"
  defp format_investigation_type(:domain), do: "Domain"
  defp format_investigation_type(:ip), do: "IP"
  defp format_investigation_type(:phone), do: "Phone"
  defp format_investigation_type(:url), do: "URL"
  defp format_investigation_type(type), do: type |> to_string() |> String.capitalize()

  defp format_status(:initialized), do: "Running"
  defp format_status(:completed), do: "Completed"
  defp format_status(:failed), do: "Failed"
  defp format_status(status), do: status |> to_string() |> String.capitalize()

  defp status_badge_class(:initialized), do: "bg-blue-500/10 text-blue-300"

  defp status_badge_class(:completed), do: "bg-green-500/10 text-green-300"

  defp status_badge_class(:failed), do: "bg-red-500/10 text-red-300"

  defp status_badge_class(_), do: "bg-white/5 text-gray-300"

  defp investigation_type_class(:email), do: "bg-purple-500/10 text-purple-300"

  defp investigation_type_class(:domain), do: "bg-blue-500/10 text-blue-300"

  defp investigation_type_class(:ip), do: "bg-cyan-900 text-cyan-300"

  defp investigation_type_class(:phone), do: "bg-green-500/10 text-green-300"

  defp investigation_type_class(_), do: "bg-white/5 text-gray-300"
end
