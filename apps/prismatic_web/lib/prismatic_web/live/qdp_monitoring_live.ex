defmodule PrismaticWeb.QdpMonitoringLive do
  @moduledoc """
  Real-time Quality Debt Points (QDP) Monitoring Dashboard

  ARCHER SUPREME Quality Debt Elimination Campaign - Phase 1
  Charlie Squad Implementation - QDP Tracking System

  Features:
  - Real-time QDP calculation and display
  - Trend analysis and forecasting
  - Campaign progress tracking
  - Quality gate status monitoring
  - Alert system for QDP increases
  """
  use PrismaticWeb, :live_view

  alias PrismaticWeb.QdpMonitoring.AlertManager
  alias PrismaticWeb.QdpMonitoring.Calculator
  alias PrismaticWeb.QdpMonitoring.TrendAnalyzer

  # QDP Campaign Constants
  @campaign_target 0
  @campaign_baseline 5412
  @qdp_prevention_active true

  # Update intervals
  # 30 seconds
  @update_interval 30_000
  # 5 minutes
  @trend_update_interval 300_000

  def mount(_params, _session, socket) do
    if connected?(socket) do
      # Schedule periodic updates
      :timer.send_interval(@update_interval, self(), :update_qdp)
      :timer.send_interval(@trend_update_interval, self(), :update_trends)
    end

    # Initial QDP calculation
    initial_qdp = Calculator.calculate_current_qdp()

    socket =
      socket
      |> assign(:campaign_active, @qdp_prevention_active)
      |> assign(:campaign_target, @campaign_target)
      |> assign(:campaign_baseline, @campaign_baseline)
      |> assign(:current_qdp, initial_qdp)
      |> assign(:qdp_history, [])
      |> assign(:trend_forecast, nil)
      |> assign(:alerts, [])
      |> assign(:last_update, DateTime.truncate(DateTime.utc_now(), :second))
      |> assign(:campaign_status, determine_campaign_status(initial_qdp))
      |> assign(:phase, "Phase 1: Prevention Gates")
      |> assign(:loading, false)

    {:ok, socket}
  end

  def handle_info(:update_qdp, socket) do
    current_qdp = Calculator.calculate_current_qdp()

    # Check for alerts
    alerts =
      AlertManager.check_qdp_alerts(
        socket.assigns.current_qdp,
        current_qdp,
        socket.assigns.campaign_baseline
      )

    # Update QDP history (keep last 100 points)
    new_history = [
      %{timestamp: DateTime.truncate(DateTime.utc_now(), :second), qdp: current_qdp}
      | Enum.take(socket.assigns.qdp_history, 99)
    ]

    socket =
      socket
      |> assign(:current_qdp, current_qdp)
      |> assign(:qdp_history, new_history)
      |> assign(:alerts, alerts)
      |> assign(:last_update, DateTime.truncate(DateTime.utc_now(), :second))
      |> assign(:campaign_status, determine_campaign_status(current_qdp))
      |> assign(:loading, false)

    {:noreply, socket}
  end

  def handle_info(:update_trends, socket) do
    if length(socket.assigns.qdp_history) >= 10 do
      trend_forecast = TrendAnalyzer.analyze_trend(socket.assigns.qdp_history)
      socket = assign(socket, :trend_forecast, trend_forecast)
      {:noreply, socket}
    else
      {:noreply, socket}
    end
  end

  def handle_event("refresh_now", _params, socket) do
    send(self(), :update_qdp)
    send(self(), :update_trends)

    socket = assign(socket, :loading, true)
    {:noreply, socket}
  end

  def handle_event("dismiss_alert", %{"alert_id" => alert_id}, socket) do
    alerts = Enum.reject(socket.assigns.alerts, &(&1.id == alert_id))
    socket = assign(socket, :alerts, alerts)
    {:noreply, socket}
  end

  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-50 dark:bg-gray-900">
      <!-- Header -->
      <div class="bg-white dark:bg-gray-800 shadow-sm border-b border-gray-200 dark:border-gray-700">
        <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8">
          <div class="flex justify-between items-center py-6">
            <div class="flex items-center space-x-4">
              <div class="flex items-center space-x-2">
                <div class="w-3 h-3 bg-green-500 rounded-full animate-pulse"></div>
                <h1 class="text-3xl font-bold text-gray-900 dark:text-white">
                  QDP Monitoring
                </h1>
              </div>
              <div class="text-sm text-gray-500 dark:text-gray-400">
                ARCHER SUPREME Campaign - {@phase}
              </div>
            </div>

            <div class="flex items-center space-x-4">
              <div class="text-sm text-gray-500 dark:text-gray-400">
                Last updated: {Calendar.strftime(@last_update, "%H:%M:%S")}
              </div>
              <button
                phx-click="refresh_now"
                class="inline-flex items-center px-3 py-2 border border-transparent text-sm leading-4 font-medium rounded-md text-white bg-blue-600 hover:bg-blue-700 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-blue-500"
                class={@loading && "opacity-50 cursor-not-allowed"}
              >
                <svg class="w-4 h-4 mr-2" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M4 4v5h.582m15.356 2A8.001 8.001 0 004.582 9m0 0H9m11 11v-5h-.581m0 0a8.003 8.003 0 01-15.357-2m15.357 2H15"
                  />
                </svg>
                {if @loading, do: "Updating...", else: "Refresh"}
              </button>
            </div>
          </div>
        </div>
      </div>
      
    <!-- Alert Banner -->
      <%= if length(@alerts) > 0 do %>
        <div class="bg-red-50 border-l-4 border-red-400 p-4">
          <div class="flex">
            <div class="flex-shrink-0">
              <svg class="h-5 w-5 text-red-400" fill="currentColor" viewBox="0 0 20 20">
                <path
                  fill-rule="evenodd"
                  d="M10 18a8 8 0 100-16 8 8 0 000 16zM8.707 7.293a1 1 0 00-1.414 1.414L8.586 10l-1.293 1.293a1 1 0 101.414 1.414L10 11.414l1.293 1.293a1 1 0 001.414-1.414L11.414 10l1.293-1.293a1 1 0 00-1.414-1.414L10 8.586 8.707 7.293z"
                  clip-rule="evenodd"
                />
              </svg>
            </div>
            <div class="ml-3">
              <h3 class="text-sm font-medium text-red-800">
                QDP Campaign Alerts ({length(@alerts)})
              </h3>
              <div class="mt-2 text-sm text-red-700">
                <ul class="list-disc pl-5 space-y-1">
                  <%= for alert <- @alerts do %>
                    <li class="flex items-center justify-between">
                      <span>{alert.message}</span>
                      <button
                        phx-click="dismiss_alert"
                        phx-value-alert_id={alert.id}
                        class="ml-4 text-red-400 hover:text-red-600"
                      >
                        ×
                      </button>
                    </li>
                  <% end %>
                </ul>
              </div>
            </div>
          </div>
        </div>
      <% end %>
      
    <!-- Main Content -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-8">
        <div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-4 gap-6 mb-8">
          
    <!-- Current QDP Card -->
          <div class="bg-white dark:bg-gray-800 overflow-hidden shadow rounded-lg">
            <div class="p-5">
              <div class="flex items-center">
                <div class="flex-shrink-0">
                  <div class={[
                    "w-8 h-8 rounded-full flex items-center justify-center",
                    qdp_status_class(@current_qdp, @campaign_baseline)
                  ]}>
                    <span class="text-white font-bold text-sm">
                      {qdp_status_icon(@current_qdp, @campaign_baseline)}
                    </span>
                  </div>
                </div>
                <div class="ml-5 w-0 flex-1">
                  <dl>
                    <dt class="text-sm font-medium text-gray-500 dark:text-gray-400 truncate">
                      Current QDP
                    </dt>
                    <dd class="text-lg font-medium text-gray-900 dark:text-white">
                      {format_qdp(@current_qdp.total)}
                    </dd>
                  </dl>
                </div>
              </div>
            </div>
          </div>
          
    <!-- Campaign Target Card -->
          <div class="bg-white dark:bg-gray-800 overflow-hidden shadow rounded-lg">
            <div class="p-5">
              <div class="flex items-center">
                <div class="flex-shrink-0">
                  <div class="w-8 h-8 bg-green-500 rounded-full flex items-center justify-center">
                    <span class="text-white font-bold text-sm">🎯</span>
                  </div>
                </div>
                <div class="ml-5 w-0 flex-1">
                  <dl>
                    <dt class="text-sm font-medium text-gray-500 dark:text-gray-400 truncate">
                      Campaign Target
                    </dt>
                    <dd class="text-lg font-medium text-gray-900 dark:text-white">
                      {@campaign_target} QDP
                    </dd>
                  </dl>
                </div>
              </div>
            </div>
          </div>
          
    <!-- Progress Card -->
          <div class="bg-white dark:bg-gray-800 overflow-hidden shadow rounded-lg">
            <div class="p-5">
              <div class="flex items-center">
                <div class="flex-shrink-0">
                  <div class="w-8 h-8 bg-blue-500 rounded-full flex items-center justify-center">
                    <span class="text-white font-bold text-sm">📈</span>
                  </div>
                </div>
                <div class="ml-5 w-0 flex-1">
                  <dl>
                    <dt class="text-sm font-medium text-gray-500 dark:text-gray-400 truncate">
                      Progress
                    </dt>
                    <dd class="text-lg font-medium text-gray-900 dark:text-white">
                      {calculate_progress(@campaign_baseline, @current_qdp.total, @campaign_target)}%
                    </dd>
                  </dl>
                </div>
              </div>
            </div>
          </div>
          
    <!-- Status Card -->
          <div class="bg-white dark:bg-gray-800 overflow-hidden shadow rounded-lg">
            <div class="p-5">
              <div class="flex items-center">
                <div class="flex-shrink-0">
                  <div class={[
                    "w-8 h-8 rounded-full flex items-center justify-center",
                    campaign_status_class(@campaign_status)
                  ]}>
                    <span class="text-white font-bold text-sm">
                      {campaign_status_icon(@campaign_status)}
                    </span>
                  </div>
                </div>
                <div class="ml-5 w-0 flex-1">
                  <dl>
                    <dt class="text-sm font-medium text-gray-500 dark:text-gray-400 truncate">
                      Campaign Status
                    </dt>
                    <dd class="text-lg font-medium text-gray-900 dark:text-white">
                      {String.replace(@campaign_status, "_", " ") |> String.upcase()}
                    </dd>
                  </dl>
                </div>
              </div>
            </div>
          </div>
        </div>
        
    <!-- QDP Breakdown -->
        <div class="bg-white dark:bg-gray-800 shadow rounded-lg mb-8">
          <div class="px-4 py-5 sm:p-6">
            <h3 class="text-lg leading-6 font-medium text-gray-900 dark:text-white mb-4">
              QDP Breakdown
            </h3>

            <div class="grid grid-cols-1 md:grid-cols-3 gap-6">
              <div class="text-center p-4 bg-red-50 dark:bg-red-900/20 rounded-lg">
                <div class="text-2xl font-bold text-red-600 dark:text-red-400">
                  {@current_qdp.process_sleep}
                </div>
                <div class="text-sm text-red-500 dark:text-red-300">
                  Process.sleep QDP
                </div>
                <div class="text-xs text-gray-500 mt-1">
                  {@current_qdp.process_sleep_count} violations × 2 QDP
                </div>
              </div>

              <div class="text-center p-4 bg-yellow-50 dark:bg-yellow-900/20 rounded-lg">
                <div class="text-2xl font-bold text-yellow-600 dark:text-yellow-400">
                  {@current_qdp.todo}
                </div>
                <div class="text-sm text-yellow-500 dark:text-yellow-300">
                  TODO QDP
                </div>
                <div class="text-xs text-gray-500 mt-1">
                  {@current_qdp.todo_count} comments × 2 QDP
                </div>
              </div>

              <div class="text-center p-4 bg-orange-50 dark:bg-orange-900/20 rounded-lg">
                <div class="text-2xl font-bold text-orange-600 dark:text-orange-400">
                  {@current_qdp.credo}
                </div>
                <div class="text-sm text-orange-500 dark:text-orange-300">
                  Credo QDP
                </div>
                <div class="text-xs text-gray-500 mt-1">
                  {@current_qdp.credo_count} violations × ~1.4 QDP avg
                </div>
              </div>
            </div>
          </div>
        </div>
        
    <!-- Trend Analysis -->
        <%= if @trend_forecast do %>
          <div class="bg-white dark:bg-gray-800 shadow rounded-lg mb-8">
            <div class="px-4 py-5 sm:p-6">
              <h3 class="text-lg leading-6 font-medium text-gray-900 dark:text-white mb-4">
                Trend Analysis & Forecast
              </h3>

              <div class="grid grid-cols-1 md:grid-cols-2 gap-6">
                <div>
                  <h4 class="font-medium text-gray-900 dark:text-white mb-2">Current Trend</h4>
                  <div class="text-sm text-gray-600 dark:text-gray-300">
                    Direction: {trend_direction_icon(@trend_forecast.direction)}
                    {String.upcase(@trend_forecast.direction)}
                  </div>
                  <div class="text-sm text-gray-600 dark:text-gray-300">
                    Rate: {@trend_forecast.rate} QDP/day
                  </div>
                </div>

                <div>
                  <h4 class="font-medium text-gray-900 dark:text-white mb-2">Forecast</h4>
                  <div class="text-sm text-gray-600 dark:text-gray-300">
                    7 days: {@trend_forecast.seven_day_prediction} QDP
                  </div>
                  <div class="text-sm text-gray-600 dark:text-gray-300">
                    Target ETA: {@trend_forecast.target_eta || "N/A"}
                  </div>
                </div>
              </div>
            </div>
          </div>
        <% end %>
        
    <!-- Campaign Timeline -->
        <div class="bg-white dark:bg-gray-800 shadow rounded-lg">
          <div class="px-4 py-5 sm:p-6">
            <h3 class="text-lg leading-6 font-medium text-gray-900 dark:text-white mb-4">
              Campaign Timeline
            </h3>

            <div class="space-y-4">
              <div class="flex items-center">
                <div class="flex-shrink-0 w-4 h-4 bg-green-500 rounded-full"></div>
                <div class="ml-4">
                  <div class="font-medium text-gray-900 dark:text-white">Phase 1: Prevention Gates</div>
                  <div class="text-sm text-gray-500 dark:text-gray-400">Week 1 - Active</div>
                </div>
              </div>

              <div class="flex items-center">
                <div class="flex-shrink-0 w-4 h-4 bg-gray-300 rounded-full"></div>
                <div class="ml-4">
                  <div class="font-medium text-gray-500">Phase 2: Process.sleep Elimination</div>
                  <div class="text-sm text-gray-500 dark:text-gray-400">Weeks 2-3 - Pending</div>
                </div>
              </div>

              <div class="flex items-center">
                <div class="flex-shrink-0 w-4 h-4 bg-gray-300 rounded-full"></div>
                <div class="ml-4">
                  <div class="font-medium text-gray-500">Phase 3: TODO Cleanup</div>
                  <div class="text-sm text-gray-500 dark:text-gray-400">Week 4 - Pending</div>
                </div>
              </div>

              <div class="flex items-center">
                <div class="flex-shrink-0 w-4 h-4 bg-gray-300 rounded-full"></div>
                <div class="ml-4">
                  <div class="font-medium text-gray-500">Phase 4: Warnings & Credo</div>
                  <div class="text-sm text-gray-500 dark:text-gray-400">Week 5 - Pending</div>
                </div>
              </div>

              <div class="flex items-center">
                <div class="flex-shrink-0 w-4 h-4 bg-gray-300 rounded-full"></div>
                <div class="ml-4">
                  <div class="font-medium text-gray-500">Phase 5: Final Sweep</div>
                  <div class="text-sm text-gray-500 dark:text-gray-400">Week 6+ - Pending</div>
                </div>
              </div>
            </div>
          </div>
        </div>
      </div>
    </div>
    """
  end

  # Helper functions for rendering

  defp determine_campaign_status(current_qdp) do
    cond do
      current_qdp.total <= @campaign_target -> "target_achieved"
      current_qdp.total <= @campaign_baseline -> "on_track"
      current_qdp.total > @campaign_baseline -> "action_required"
      true -> "unknown"
    end
  end

  defp qdp_status_class(current_qdp, baseline) do
    if current_qdp.total <= baseline do
      "bg-green-500"
    else
      "bg-red-500"
    end
  end

  defp qdp_status_icon(current_qdp, baseline) do
    if current_qdp.total <= baseline, do: "✓", else: "⚠"
  end

  defp campaign_status_class(status) do
    case status do
      "target_achieved" -> "bg-green-500"
      "on_track" -> "bg-blue-500"
      "action_required" -> "bg-red-500"
      _ -> "bg-gray-500"
    end
  end

  defp campaign_status_icon(status) do
    case status do
      "target_achieved" -> "🎯"
      "on_track" -> "📈"
      "action_required" -> "⚠"
      _ -> "?"
    end
  end

  defp format_qdp(qdp) when is_integer(qdp) do
    Number.Delimit.number_to_delimited(qdp, delimiter: ",")
  end

  defp calculate_progress(baseline, current, target) do
    if baseline == target do
      100
    else
      progress = round((baseline - current) / (baseline - target) * 100)
      max(0, min(100, progress))
    end
  end

  defp trend_direction_icon(direction) do
    case direction do
      "decreasing" -> "📉"
      "increasing" -> "📈"
      "stable" -> "➡️"
      _ -> "?"
    end
  end
end
