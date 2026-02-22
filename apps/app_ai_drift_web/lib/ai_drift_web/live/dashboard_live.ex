defmodule AppAiDriftWeb.DashboardLive do
  @moduledoc """
  Main LiveView dashboard for AI Drift monitoring.

  Real-time visualization of drift detection, risk scores, and system health.
  """

  use Phoenix.LiveView
  use PhoenixHTMLHelpers

  # Aliases for future feature expansion
  # alias AppAiDrift.Detection.DriftDetector
  # alias AppAiDrift.Risk.RiskScorer
  # alias AppAiDriftWeb.Components.{Charts, Metrics, Alerts}

  # 5 seconds
  @refresh_interval 5000

  @impl true
  def mount(_params, session, socket) do
    tenant_id = session["tenant_id"] || "default"

    if connected?(socket) do
      # Subscribe to PubSub topics for real-time updates
      Phoenix.PubSub.subscribe(AppAiDriftWeb.PubSub, "drift:#{tenant_id}")
      Phoenix.PubSub.subscribe(AppAiDriftWeb.PubSub, "alerts:#{tenant_id}")
      Phoenix.PubSub.subscribe(AppAiDriftWeb.PubSub, "risk:#{tenant_id}")

      # Schedule periodic refresh for non-critical updates
      schedule_refresh()
    end

    socket =
      socket
      |> assign(:tenant_id, tenant_id)
      |> assign(:selected_system, nil)
      |> assign(:time_range, "24h")
      |> assign(:page_title, "AI Drift Dashboard")
      |> load_systems()
      |> load_metrics()
      |> load_recent_drifts()
      |> load_risk_summary()

    {:ok, socket}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-50">
      <!-- Header -->
      <header class="bg-white shadow-sm border-b">
        <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8">
          <div class="flex justify-between items-center py-4">
            <h1 class="text-2xl font-bold text-gray-900">AI Drift Monitoring</h1>
            <div class="flex items-center space-x-4">
              <.time_range_selector time_range={@time_range} />
              <.refresh_indicator />
            </div>
          </div>
        </div>
      </header>

      <!-- Main Content -->
      <main class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-8">
        <!-- System Selector -->
        <div class="mb-6">
          <.system_selector systems={@systems} selected={@selected_system} />
        </div>

        <!-- Metrics Grid -->
        <div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-4 gap-6 mb-8">
          <.metric_card title="Active Systems" value={@metrics.active_systems} trend="+2" />
          <.metric_card title="Drift Events (24h)" value={@metrics.drift_events_24h} trend="+15%" color="warning" />
          <.metric_card title="Avg Risk Score" value={format_score(@metrics.avg_risk_score)} trend="-5%" color="success" />
          <.metric_card title="Critical Alerts" value={@metrics.critical_alerts} trend="0" color="danger" />
        </div>

        <!-- Charts Row -->
        <div class="grid grid-cols-1 lg:grid-cols-2 gap-6 mb-8">
          <.card title="Drift Detection Timeline">
            <.drift_timeline_chart data={@drift_timeline} />
          </.card>

          <.card title="Risk Score Distribution">
            <.risk_distribution_chart data={@risk_distribution} />
          </.card>
        </div>

        <!-- Recent Drifts Table -->
        <.card title="Recent Drift Detections" class="mb-8">
          <.drift_table drifts={@recent_drifts} />
        </.card>

        <!-- Risk Summary -->
        <div class="grid grid-cols-1 lg:grid-cols-3 gap-6">
          <.card title="Risk Summary" class="lg:col-span-2">
            <.risk_summary summary={@risk_summary} />
          </.card>

          <.card title="Active Alerts">
            <.alert_list alerts={@active_alerts} />
          </.card>
        </div>
      </main>
    </div>
    """
  end

  # Components

  defp time_range_selector(assigns) do
    ~H"""
    <div class="relative">
      <select
        phx-change="change_time_range"
        class="block w-full px-3 py-2 text-sm border-gray-300 rounded-md focus:ring-blue-500 focus:border-blue-500"
      >
        <option value="1h" selected={@time_range == "1h"}>Last Hour</option>
        <option value="24h" selected={@time_range == "24h"}>Last 24 Hours</option>
        <option value="7d" selected={@time_range == "7d"}>Last 7 Days</option>
        <option value="30d" selected={@time_range == "30d"}>Last 30 Days</option>
      </select>
    </div>
    """
  end

  defp refresh_indicator(assigns) do
    ~H"""
    <div class="flex items-center text-sm text-gray-500">
      <svg class="animate-spin h-4 w-4 mr-2" xmlns="http://www.w3.org/2000/svg" fill="none" viewBox="0 0 24 24">
        <circle class="opacity-25" cx="12" cy="12" r="10" stroke="currentColor" stroke-width="4"></circle>
        <path class="opacity-75" fill="currentColor" d="M4 12a8 8 0 018-8V0C5.373 0 0 5.373 0 12h4zm2 5.291A7.962 7.962 0 014 12H0c0 3.042 1.135 5.824 3 7.938l3-2.647z"></path>
      </svg>
      Auto-refreshing
    </div>
    """
  end

  defp system_selector(assigns) do
    ~H"""
    <div class="bg-white rounded-lg shadow p-4">
      <h3 class="text-sm font-medium text-gray-700 mb-3">Select System</h3>
      <div class="flex flex-wrap gap-2">
        <button
          :for={system <- @systems}
          phx-click="select_system"
          phx-value-system={system.id}
          class={"px-4 py-2 rounded-md text-sm font-medium transition-colors " <>
            if system.id == @selected,
              do: "bg-blue-600 text-white",
              else: "bg-gray-100 text-gray-700 hover:bg-gray-200"}
        >
          <%= system.name %>
          <span class="ml-2 text-xs opacity-75">(<%= system.event_count %>)</span>
        </button>
      </div>
    </div>
    """
  end

  defp metric_card(assigns) do
    color_classes =
      case Map.get(assigns, :color) do
        "warning" -> "text-yellow-600 bg-yellow-50"
        "danger" -> "text-red-600 bg-red-50"
        "success" -> "text-green-600 bg-green-50"
        _ -> "text-blue-600 bg-blue-50"
      end

    assigns = assign(assigns, :color_classes, color_classes)

    ~H"""
    <div class="bg-white rounded-lg shadow p-6">
      <div class="flex items-center justify-between mb-2">
        <h3 class="text-sm font-medium text-gray-500"><%= @title %></h3>
        <span class={"px-2 py-1 text-xs rounded-full #{@color_classes}"}>
          <%= @trend %>
        </span>
      </div>
      <div class="text-2xl font-bold text-gray-900"><%= @value %></div>
    </div>
    """
  end

  defp card(assigns) do
    ~H"""
    <div class={"bg-white rounded-lg shadow #{Map.get(assigns, :class, "")}"}>
      <div class="px-6 py-4 border-b border-gray-200">
        <h3 class="text-lg font-medium text-gray-900"><%= @title %></h3>
      </div>
      <div class="p-6">
        <%= render_slot(@inner_block) %>
      </div>
    </div>
    """
  end

  defp drift_table(assigns) do
    ~H"""
    <div class="overflow-x-auto">
      <table class="min-w-full divide-y divide-gray-200">
        <thead>
          <tr>
            <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase tracking-wider">
              System
            </th>
            <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase tracking-wider">
              Type
            </th>
            <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase tracking-wider">
              Confidence
            </th>
            <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase tracking-wider">
              Risk Score
            </th>
            <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase tracking-wider">
              Detected
            </th>
            <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase tracking-wider">
              Actions
            </th>
          </tr>
        </thead>
        <tbody class="bg-white divide-y divide-gray-200">
          <tr :for={drift <- @drifts}>
            <td class="px-6 py-4 whitespace-nowrap text-sm font-medium text-gray-900">
              <%= drift.system_id %>
            </td>
            <td class="px-6 py-4 whitespace-nowrap text-sm text-gray-500">
              <span class="px-2 inline-flex text-xs leading-5 font-semibold rounded-full bg-blue-100 text-blue-800">
                <%= drift.drift_type %>
              </span>
            </td>
            <td class="px-6 py-4 whitespace-nowrap text-sm text-gray-500">
              <%= format_percentage(drift.confidence) %>
            </td>
            <td class="px-6 py-4 whitespace-nowrap text-sm">
              <.risk_badge score={drift.risk_score} />
            </td>
            <td class="px-6 py-4 whitespace-nowrap text-sm text-gray-500">
              <%= format_time_ago(drift.detected_at) %>
            </td>
            <td class="px-6 py-4 whitespace-nowrap text-sm text-blue-600">
              <button phx-click="view_drift" phx-value-id={drift.id} class="hover:underline">
                View Details
              </button>
            </td>
          </tr>
        </tbody>
      </table>
    </div>
    """
  end

  defp risk_badge(assigns) do
    {bg_color, text_color} =
      case risk_level(assigns.score) do
        :critical -> {"bg-red-100", "text-red-800"}
        :high -> {"bg-orange-100", "text-orange-800"}
        :medium -> {"bg-yellow-100", "text-yellow-800"}
        :low -> {"bg-blue-100", "text-blue-800"}
        _ -> {"bg-gray-100", "text-gray-800"}
      end

    assigns =
      assigns
      |> assign(:bg_color, bg_color)
      |> assign(:text_color, text_color)

    ~H"""
    <span class={"px-2 inline-flex text-xs leading-5 font-semibold rounded-full #{@bg_color} #{@text_color}"}>
      <%= format_score(@score) %>
    </span>
    """
  end

  defp drift_timeline_chart(assigns) do
    ~H"""
    <div class="h-64 flex items-center justify-center bg-gray-50 rounded-lg">
      <div class="text-center text-gray-500">
        <svg class="w-12 h-12 mx-auto mb-2" fill="none" stroke="currentColor" viewBox="0 0 24 24">
          <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M9 19v-6a2 2 0 00-2-2H5a2 2 0 00-2 2v6a2 2 0 002 2h2a2 2 0 002-2zm0 0V9a2 2 0 012-2h2a2 2 0 012 2v10m-6 0a2 2 0 002 2h2a2 2 0 002-2m0 0V5a2 2 0 012-2h2a2 2 0 012 2v14a2 2 0 01-2 2h-2a2 2 0 01-2-2z" />
        </svg>
        <p>Drift Timeline Chart</p>
        <p class="text-sm">Chart.js integration pending</p>
      </div>
    </div>
    """
  end

  defp risk_distribution_chart(assigns) do
    ~H"""
    <div class="h-64 flex items-center justify-center bg-gray-50 rounded-lg">
      <div class="text-center text-gray-500">
        <svg class="w-12 h-12 mx-auto mb-2" fill="none" stroke="currentColor" viewBox="0 0 24 24">
          <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M11 3.055A9.001 9.001 0 1020.945 13H11V3.055z" />
          <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M20.488 9H15V3.512A9.025 9.025 0 0120.488 9z" />
        </svg>
        <p>Risk Distribution Chart</p>
        <p class="text-sm">Chart.js integration pending</p>
      </div>
    </div>
    """
  end

  defp risk_summary(assigns) do
    ~H"""
    <div class="space-y-4">
      <div class="flex items-center justify-between">
        <span class="text-sm font-medium text-gray-700">Overall Risk Score</span>
        <span class={"text-lg font-semibold " <> risk_color(@summary.total_risk)}>
          <%= format_score(@summary.total_risk) %>
        </span>
      </div>

      <div class="flex items-center space-x-2">
        <span class="text-sm text-gray-500">Trend:</span>
        <span class={"text-sm font-medium " <> trend_color(@summary.trend)}>
          <%= trend_text(@summary.trend) %>
        </span>
      </div>

      <div>
        <h4 class="text-sm font-medium text-gray-700 mb-2">Top Risk Factors</h4>
        <ul class="space-y-1">
          <li :for={risk <- @summary.top_risks} class="text-sm text-gray-600">
            • <%= risk %>
          </li>
        </ul>
      </div>
    </div>
    """
  end

  defp alert_list(assigns) do
    ~H"""
    <div class="space-y-3">
      <div :for={alert <- @alerts} class="p-3 rounded-md border-l-4 bg-gray-50" class={alert_border_color(alert.severity)}>
        <div class="flex items-start">
          <div class="flex-shrink-0">
            <div class={"w-2 h-2 rounded-full mt-2 " <> alert_dot_color(alert.severity)}></div>
          </div>
          <div class="ml-3 flex-1">
            <p class="text-sm font-medium text-gray-900">
              <%= alert.message %>
            </p>
            <p class="text-xs text-gray-500 mt-1">
              <%= alert.time %>
            </p>
          </div>
        </div>
      </div>

      <div :if={@alerts == []} class="text-center py-6 text-gray-500">
        <svg class="w-8 h-8 mx-auto mb-2" fill="none" stroke="currentColor" viewBox="0 0 24 24">
          <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M9 12l2 2 4-4m6 2a9 9 0 11-18 0 9 9 0 0118 0z" />
        </svg>
        <p class="text-sm">No active alerts</p>
      </div>
    </div>
    """
  end

  # Event Handlers

  @impl true
  def handle_event("change_time_range", %{"value" => time_range}, socket) do
    socket =
      socket
      |> assign(:time_range, time_range)
      |> load_metrics()
      |> load_recent_drifts()

    {:noreply, socket}
  end

  @impl true
  def handle_event("select_system", %{"system" => system_id}, socket) do
    socket =
      socket
      |> assign(:selected_system, system_id)
      |> load_metrics()
      |> load_recent_drifts()

    {:noreply, socket}
  end

  @impl true
  def handle_event("view_drift", %{"id" => drift_id}, socket) do
    {:noreply, push_navigate(socket, to: "/drift/#{drift_id}")}
  end

  @impl true
  def handle_info(:refresh, socket) do
    socket =
      socket
      |> load_metrics()
      |> load_recent_drifts()
      |> load_risk_summary()

    schedule_refresh()
    {:noreply, socket}
  end

  @impl true
  def handle_info({:drift_detected, drift_event}, socket) do
    # Real-time drift detection update
    socket =
      socket
      |> load_recent_drifts()
      |> load_metrics()
      |> put_flash(:info, "New drift detected in #{drift_event.system_id}")

    {:noreply, socket}
  end

  @impl true
  def handle_info({:alert_triggered, alert}, socket) do
    # Real-time alert update
    socket =
      socket
      |> load_risk_summary()
      |> put_flash(:warning, "Alert: #{alert.message}")

    {:noreply, socket}
  end

  @impl true
  def handle_info({:risk_updated, risk_data}, socket) do
    # Real-time risk score update
    socket =
      socket
      |> load_risk_summary()
      |> assign(:latest_risk, risk_data)

    {:noreply, socket}
  end

  @impl true
  def handle_info({:metrics_updated, metrics}, socket) do
    # Real-time metrics update
    socket = assign(socket, :metrics, metrics)
    {:noreply, socket}
  end

  # Private Functions

  defp load_systems(socket) do
    systems = [
      %{id: "model_v1", name: "Model v1", event_count: 15234},
      %{id: "model_v2", name: "Model v2", event_count: 8921},
      %{id: "decision_engine", name: "Decision Engine", event_count: 22150}
    ]

    assign(socket, :systems, systems)
  end

  defp load_metrics(socket) do
    # In production, fetch from database
    metrics = %{
      active_systems: 3,
      drift_events_24h: 47,
      avg_risk_score: 0.42,
      critical_alerts: 2
    }

    socket
    |> assign(:metrics, metrics)
    |> assign(:drift_timeline, generate_timeline_data())
    |> assign(:risk_distribution, generate_distribution_data())
  end

  defp load_recent_drifts(socket) do
    # In production, fetch from database
    drifts = [
      %{
        id: "drift_001",
        system_id: "model_v1",
        drift_type: :content,
        confidence: 0.87,
        risk_score: 0.72,
        detected_at: DateTime.utc_now()
      },
      %{
        id: "drift_002",
        system_id: "model_v2",
        drift_type: :confidence,
        confidence: 0.65,
        risk_score: 0.45,
        detected_at: DateTime.add(DateTime.utc_now(), -3600, :second)
      }
    ]

    assign(socket, :recent_drifts, drifts)
  end

  defp load_risk_summary(socket) do
    summary = %{
      total_risk: 0.58,
      trend: :increasing,
      top_risks: ["Model v1 drift", "Confidence degradation", "Data quality"]
    }

    alerts = [
      %{id: 1, severity: :high, message: "Model v1 showing significant drift", time: "5m ago"},
      %{id: 2, severity: :medium, message: "Confidence threshold breached", time: "1h ago"}
    ]

    socket
    |> assign(:risk_summary, summary)
    |> assign(:active_alerts, alerts)
  end

  defp generate_timeline_data do
    # Generate sample timeline data
    Enum.map(0..23, fn hour ->
      %{
        hour: hour,
        drift_count: :rand.uniform(10),
        risk_score: :rand.uniform() * 0.8
      }
    end)
  end

  defp generate_distribution_data do
    # Generate sample distribution data
    %{
      negligible: 45,
      low: 25,
      medium: 20,
      high: 8,
      critical: 2
    }
  end

  defp schedule_refresh do
    Process.send_after(self(), :refresh, @refresh_interval)
  end

  defp format_score(score) when is_float(score), do: :erlang.float_to_binary(score, decimals: 2)
  defp format_score(score), do: to_string(score)

  defp format_percentage(value) when is_float(value), do: "#{round(value * 100)}%"
  defp format_percentage(_), do: "N/A"

  defp format_time_ago(datetime) do
    seconds = DateTime.diff(DateTime.utc_now(), datetime)

    cond do
      seconds < 60 -> "#{seconds}s ago"
      seconds < 3600 -> "#{div(seconds, 60)}m ago"
      seconds < 86400 -> "#{div(seconds, 3600)}h ago"
      true -> "#{div(seconds, 86400)}d ago"
    end
  end

  defp risk_level(score) when score >= 0.9, do: :critical
  defp risk_level(score) when score >= 0.7, do: :high
  defp risk_level(score) when score >= 0.5, do: :medium
  defp risk_level(score) when score >= 0.3, do: :low
  defp risk_level(_), do: :negligible

  defp risk_color(score) do
    case risk_level(score) do
      :critical -> "text-red-600"
      :high -> "text-orange-600"
      :medium -> "text-yellow-600"
      :low -> "text-blue-600"
      _ -> "text-gray-600"
    end
  end

  defp trend_color(:increasing), do: "text-red-600"
  defp trend_color(:decreasing), do: "text-green-600"
  defp trend_color(:stable), do: "text-gray-600"
  defp trend_color(_), do: "text-gray-600"

  defp trend_text(:increasing), do: "↗ Increasing"
  defp trend_text(:decreasing), do: "↘ Decreasing"
  defp trend_text(:stable), do: "→ Stable"
  defp trend_text(_), do: "Unknown"

  defp alert_border_color(:high), do: "border-red-400"
  defp alert_border_color(:medium), do: "border-yellow-400"
  defp alert_border_color(:low), do: "border-blue-400"
  defp alert_border_color(_), do: "border-gray-400"

  defp alert_dot_color(:high), do: "bg-red-400"
  defp alert_dot_color(:medium), do: "bg-yellow-400"
  defp alert_dot_color(:low), do: "bg-blue-400"
  defp alert_dot_color(_), do: "bg-gray-400"
end
