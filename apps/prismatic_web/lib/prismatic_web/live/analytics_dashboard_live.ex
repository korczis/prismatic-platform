defmodule PrismaticWeb.AnalyticsDashboardLive do
  @moduledoc """
  ML-powered analytics dashboard with real-time visualizations.

  ## Features

  - **Platform Health**: Live health monitoring with 0-100 score
  - **Session Analytics**: Completion patterns, success rates, trends
  - **Agent Performance**: Real-time agent metrics and rankings
  - **Quality Debt**: Debt tracking, velocity, projections
  - **Predictive Insights**: ML-powered forecasting
  - **Anomaly Detection**: Real-time anomaly alerts
  - **Interactive Charts**: D3.js/Chart.js visualizations
  - **Real-Time Updates**: Phoenix Channels live updates

  ## Tabs

  1. **Overview** - Platform health dashboard
  2. **Sessions** - Session analytics and patterns
  3. **Agents** - Agent performance metrics
  4. **Quality** - Quality debt tracking
  5. **Forecasts** - Predictive analytics
  6. **Insights** - Intelligence reports

  ## Usage

  Navigate to: `/analytics/dashboard`

  ## Real-Time Updates

  Dashboard automatically subscribes to:
  - `analytics:platform_health` - Platform health changes
  - `analytics:anomalies` - Anomaly alerts
  - `analytics:insights` - New insights
  """

  use PrismaticWeb, :live_view

  alias PrismaticClaude.SessionContext.AnalyticsEngine
  alias PrismaticClaude.SessionContext.DataAggregator

  require Logger

  # 30 seconds
  @update_interval 30_000

  @impl true
  def mount(_params, _session, socket) do
    if connected?(socket) do
      # Subscribe to real-time analytics updates
      Phoenix.PubSub.subscribe(PrismaticClaude.PubSub, "analytics:platform_health")
      Phoenix.PubSub.subscribe(PrismaticClaude.PubSub, "analytics:anomalies")
      Phoenix.PubSub.subscribe(PrismaticClaude.PubSub, "analytics:insights")

      # Schedule periodic refresh
      Process.send_after(self(), :refresh_data, @update_interval)
    end

    socket =
      socket
      |> assign(:page_title, "Analytics Dashboard")
      |> assign(:active_tab, "overview")
      |> assign(:time_range, :last_24h)
      |> assign(:loading, true)
      |> assign(:error, nil)
      |> load_dashboard_data()

    {:ok, socket}
  end

  @impl true
  def handle_params(params, _url, socket) do
    tab = Map.get(params, "tab", "overview")
    time_range = params |> Map.get("range", "last_24h") |> String.to_existing_atom()

    socket =
      socket
      |> assign(:active_tab, tab)
      |> assign(:time_range, time_range)
      |> load_tab_data(tab, time_range)

    {:noreply, socket}
  end

  @impl true
  def handle_event("switch_tab", %{"tab" => tab}, socket) do
    {:noreply, push_patch(socket, to: ~p"/analytics/dashboard?tab=#{tab}")}
  end

  @impl true
  def handle_event("change_time_range", %{"range" => range}, socket) do
    _time_range = String.to_existing_atom(range)
    tab = socket.assigns.active_tab

    {:noreply, push_patch(socket, to: ~p"/analytics/dashboard?tab=#{tab}&range=#{range}")}
  end

  @impl true
  def handle_event("refresh", _params, socket) do
    socket =
      socket
      |> assign(:loading, true)
      |> load_dashboard_data()

    {:noreply, socket}
  end

  @impl true
  def handle_event("export_report", %{"format" => format}, socket) do
    case generate_export(format, socket.assigns) do
      {:ok, _path} ->
        {:noreply, put_flash(socket, :info, "Report exported successfully")}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Export failed: #{inspect(reason)}")}
    end
  end

  @impl true
  def handle_info(:refresh_data, socket) do
    # Schedule next refresh
    Process.send_after(self(), :refresh_data, @update_interval)

    socket = load_dashboard_data(socket)

    {:noreply, socket}
  end

  @impl true
  def handle_info({:platform_health, health}, socket) do
    {:noreply, assign(socket, :platform_health, health)}
  end

  @impl true
  def handle_info({:anomalies, anomalies}, socket) do
    socket =
      socket
      |> assign(:anomalies, anomalies)
      |> put_flash(:warning, "#{length(anomalies)} new anomalies detected")

    {:noreply, socket}
  end

  @impl true
  def handle_info({:insights, insights}, socket) do
    {:noreply, assign(socket, :insights, insights)}
  end

  ## Private Functions

  defp load_dashboard_data(socket) do
    with {:ok, health} <- AnalyticsEngine.get_platform_health(),
         {:ok, sessions} <- DataAggregator.aggregate_sessions(time_range: socket.assigns.time_range),
         {:ok, agents} <- DataAggregator.aggregate_agents(time_range: socket.assigns.time_range),
         {:ok, quality_debt} <- DataAggregator.aggregate_quality_debt() do
      socket
      |> assign(:platform_health, health)
      |> assign(:sessions, sessions)
      |> assign(:agents, agents)
      |> assign(:quality_debt, quality_debt)
      |> assign(:anomalies, [])
      |> assign(:insights, [])
      |> assign(:loading, false)
      |> assign(:error, nil)
    else
      {:error, reason} ->
        Logger.error("[AnalyticsDashboard] Failed to load data: #{inspect(reason)}")

        socket
        |> assign(:loading, false)
        |> assign(:error, "Failed to load dashboard data")
    end
  end

  defp load_tab_data(socket, "overview", _time_range) do
    # Overview tab already loaded in mount
    socket
  end

  defp load_tab_data(socket, "sessions", time_range) do
    case DataAggregator.aggregate_sessions(time_range: time_range) do
      {:ok, sessions} -> assign(socket, :sessions, sessions)
      {:error, _} -> socket
    end
  end

  defp load_tab_data(socket, "agents", time_range) do
    case DataAggregator.aggregate_agents(time_range: time_range) do
      {:ok, agents} -> assign(socket, :agents, agents)
      {:error, _} -> socket
    end
  end

  defp load_tab_data(socket, "quality", _time_range) do
    case DataAggregator.aggregate_quality_debt() do
      {:ok, debt} -> assign(socket, :quality_debt, debt)
      {:error, _} -> socket
    end
  end

  defp load_tab_data(socket, "forecasts", _time_range) do
    # TODO(PLAT-12059): Load forecast data [priority:low]
    socket
  end

  defp load_tab_data(socket, "insights", time_range) do
    case AnalyticsEngine.generate_intelligence_report(period: time_range) do
      {:ok, report} -> assign(socket, :intelligence_report, report)
      {:error, _} -> socket
    end
  end

  defp load_tab_data(socket, _tab, _time_range), do: socket

  defp generate_export("pdf", _assigns) do
    # TODO(PLAT-12060): Implement PDF export [priority:low]
    {:error, :not_implemented}
  end

  defp generate_export("csv", _assigns) do
    # TODO(PLAT-12061): Implement CSV export [priority:low]
    {:error, :not_implemented}
  end

  defp generate_export("json", assigns) do
    # TODO(PLAT-12062): Implement JSON export [priority:low]
    data = %{
      platform_health: assigns.platform_health,
      sessions: assigns.sessions,
      agents: assigns.agents,
      quality_debt: assigns.quality_debt,
      exported_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
    }

    path = "/tmp/analytics_export_#{DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_unix()}.json"
    File.write(path, Jason.encode!(data, pretty: true))
  end

  defp health_status_color(score) when score >= 90, do: "green"
  defp health_status_color(score) when score >= 70, do: "yellow"
  defp health_status_color(score) when score >= 50, do: "orange"
  defp health_status_color(_score), do: "red"

  defp health_status_text(:healthy), do: "Healthy"
  defp health_status_text(:degraded), do: "Degraded"
  defp health_status_text(:critical), do: "Critical"

  defp format_duration(ms) when is_number(ms) do
    cond do
      ms < 1000 -> "#{round(ms)}ms"
      ms < 60_000 -> "#{Float.round(ms / 1000, 1)}s"
      ms < 3_600_000 -> "#{Float.round(ms / 60_000, 1)}m"
      true -> "#{Float.round(ms / 3_600_000, 1)}h"
    end
  end

  defp format_duration(_), do: "N/A"

  defp format_percentage(rate) when is_float(rate) do
    "#{Float.round(rate * 100, 1)}%"
  end

  defp format_percentage(_), do: "N/A"

  @impl true
  def render(assigns) do
    ~H"""
    <div class="analytics-dashboard min-h-screen bg-gray-50 dark:bg-gray-900">
      <!-- Header -->
      <div class="bg-white dark:bg-gray-800 shadow">
        <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-6">
          <div class="flex items-center justify-between">
            <div>
              <h1 class="text-3xl font-bold text-gray-900 dark:text-white">
                Analytics Dashboard
              </h1>
              <p class="mt-1 text-sm text-gray-500 dark:text-gray-400">
                ML-powered platform intelligence and real-time monitoring
              </p>
            </div>

            <div class="flex items-center space-x-4">
              <!-- Time Range Selector -->
              <select
                phx-change="change_time_range"
                name="range"
                class="rounded-lg border-gray-300 dark:border-gray-600 bg-white dark:bg-gray-700 text-gray-900 dark:text-white"
              >
                <option value="last_1h" selected={@time_range == :last_1h}>Last Hour</option>
                <option value="last_24h" selected={@time_range == :last_24h}>Last 24 Hours</option>
                <option value="last_7d" selected={@time_range == :last_7d}>Last 7 Days</option>
                <option value="last_30d" selected={@time_range == :last_30d}>Last 30 Days</option>
              </select>
              
    <!-- Refresh Button -->
              <button
                phx-click="refresh"
                class="inline-flex items-center px-4 py-2 border border-transparent rounded-lg shadow-sm text-sm font-medium text-white bg-blue-600 hover:bg-blue-700 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-blue-500"
              >
                <svg class="w-4 h-4 mr-2" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M4 4v5h.582m15.356 2A8.001 8.001 0 004.582 9m0 0H9m11 11v-5h-.581m0 0a8.003 8.003 0 01-15.357-2m15.357 2H15"
                  />
                </svg>
                Refresh
              </button>
            </div>
          </div>
        </div>
      </div>
      
    <!-- Loading State -->
      <%= if @loading do %>
        <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-12">
          <div class="flex items-center justify-center">
            <div class="animate-spin rounded-full h-12 w-12 border-b-2 border-blue-600"></div>
            <span class="ml-3 text-gray-600 dark:text-gray-400">Loading analytics...</span>
          </div>
        </div>
      <% end %>
      
    <!-- Error State -->
      <%= if @error do %>
        <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-12">
          <div class="bg-red-50 dark:bg-red-900 border border-red-200 dark:border-red-700 rounded-lg p-4">
            <div class="flex">
              <svg
                class="h-5 w-5 text-red-400"
                fill="none"
                stroke="currentColor"
                viewBox="0 0 24 24"
              >
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="M12 8v4m0 4h.01M21 12a9 9 0 11-18 0 9 9 0 0118 0z"
                />
              </svg>
              <div class="ml-3">
                <h3 class="text-sm font-medium text-red-800 dark:text-red-200">
                  Error Loading Dashboard
                </h3>
                <p class="mt-1 text-sm text-red-700 dark:text-red-300">{@error}</p>
              </div>
            </div>
          </div>
        </div>
      <% end %>
      
    <!-- Dashboard Content -->
      <%= if not @loading and not @error do %>
        <!-- Tabs -->
        <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 mt-8">
          <div class="border-b border-gray-200 dark:border-gray-700">
            <nav class="-mb-px flex space-x-8" aria-label="Tabs">
              <%= for {tab_id, tab_name} <- [
                {"overview", "Overview"},
                {"sessions", "Sessions"},
                {"agents", "Agents"},
                {"quality", "Quality Debt"},
                {"forecasts", "Forecasts"},
                {"insights", "Insights"}
              ] do %>
                <button
                  phx-click="switch_tab"
                  phx-value-tab={tab_id}
                  class={[
                    "whitespace-nowrap py-4 px-1 border-b-2 font-medium text-sm",
                    if(@active_tab == tab_id,
                      do: "border-blue-500 text-blue-600 dark:text-blue-400",
                      else:
                        "border-transparent text-gray-500 hover:text-gray-700 hover:border-gray-300 dark:text-gray-400 dark:hover:text-gray-300"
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
          <%= case @active_tab do %>
            <% "overview" -> %>
              {render_overview_tab(assigns)}
            <% "sessions" -> %>
              {render_sessions_tab(assigns)}
            <% "agents" -> %>
              {render_agents_tab(assigns)}
            <% "quality" -> %>
              {render_quality_tab(assigns)}
            <% "forecasts" -> %>
              {render_forecasts_tab(assigns)}
            <% "insights" -> %>
              {render_insights_tab(assigns)}
            <% _ -> %>
              <div class="text-center text-gray-500 dark:text-gray-400">
                Invalid tab
              </div>
          <% end %>
        </div>
      <% end %>
    </div>
    """
  end

  defp render_overview_tab(assigns) do
    ~H"""
    <div class="space-y-6">
      <!-- Platform Health Card -->
      <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6">
        <div class="flex items-center justify-between mb-4">
          <h2 class="text-xl font-semibold text-gray-900 dark:text-white">Platform Health</h2>
          <span class={[
            "px-3 py-1 rounded-full text-sm font-medium",
            case health_status_color(@platform_health.score) do
              "green" -> "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-200"
              "yellow" -> "bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-200"
              "orange" -> "bg-orange-100 text-orange-800 dark:bg-orange-900 dark:text-orange-200"
              "red" -> "bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-200"
            end
          ]}>
            {health_status_text(@platform_health.status)}
          </span>
        </div>

        <div class="grid grid-cols-1 md:grid-cols-4 gap-6">
          <!-- Health Score -->
          <div class="text-center">
            <div class="text-4xl font-bold text-gray-900 dark:text-white">
              {@platform_health.score}
            </div>
            <div class="text-sm text-gray-500 dark:text-gray-400">Health Score</div>
          </div>
          
    <!-- Active Sessions -->
          <div class="text-center">
            <div class="text-4xl font-bold text-blue-600 dark:text-blue-400">
              {@platform_health.active_sessions}
            </div>
            <div class="text-sm text-gray-500 dark:text-gray-400">Active Sessions</div>
          </div>
          
    <!-- Quality Debt -->
          <div class="text-center">
            <div class="text-4xl font-bold text-orange-600 dark:text-orange-400">
              {@platform_health.quality_debt_points}
            </div>
            <div class="text-sm text-gray-500 dark:text-gray-400">Quality Debt Points</div>
          </div>
          
    <!-- Agent Utilization -->
          <div class="text-center">
            <div class="text-4xl font-bold text-green-600 dark:text-green-400">
              {Float.round(@platform_health.agent_utilization * 100, 1)}%
            </div>
            <div class="text-sm text-gray-500 dark:text-gray-400">Agent Utilization</div>
          </div>
        </div>
      </div>
      
    <!-- Resource Usage -->
      <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6">
        <h2 class="text-xl font-semibold text-gray-900 dark:text-white mb-4">Resource Usage</h2>

        <div class="grid grid-cols-1 md:grid-cols-3 gap-6">
          <%= for {resource, value} <- @platform_health.resource_usage do %>
            <div>
              <div class="flex items-center justify-between mb-2">
                <span class="text-sm font-medium text-gray-700 dark:text-gray-300 capitalize">
                  {resource}
                </span>
                <span class="text-sm text-gray-500 dark:text-gray-400">
                  {Float.round(value, 1)}%
                </span>
              </div>
              <div class="w-full bg-gray-200 dark:bg-gray-700 rounded-full h-2">
                <div
                  class={[
                    "h-2 rounded-full",
                    if(value > 80, do: "bg-red-600", else: if(value > 60, do: "bg-yellow-600", else: "bg-green-600"))
                  ]}
                  style={"width: #{value}%"}
                >
                </div>
              </div>
            </div>
          <% end %>
        </div>
      </div>
      
    <!-- Quick Stats Grid -->
      <div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-4 gap-6">
        <!-- Session Stats -->
        <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6">
          <div class="text-sm font-medium text-gray-500 dark:text-gray-400">Total Sessions</div>
          <div class="mt-2 text-3xl font-bold text-gray-900 dark:text-white">
            {@sessions.total_sessions}
          </div>
          <div class="mt-2 text-sm text-green-600 dark:text-green-400">
            {format_percentage(@sessions.success_rate)} success rate
          </div>
        </div>
        
    <!-- Agent Performance -->
        <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6">
          <div class="text-sm font-medium text-gray-500 dark:text-gray-400">Active Agents</div>
          <div class="mt-2 text-3xl font-bold text-gray-900 dark:text-white">
            {length(@agents)}
          </div>
          <div class="mt-2 text-sm text-blue-600 dark:text-blue-400">
            Avg performance: {if(length(@agents) > 0,
              do: Float.round(Enum.reduce(@agents, 0, fn a, acc -> acc + a.performance_score end) / length(@agents), 1),
              else: 0
            )}
          </div>
        </div>
        
    <!-- Quality Debt Velocity -->
        <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6">
          <div class="text-sm font-medium text-gray-500 dark:text-gray-400">Debt Velocity</div>
          <div class="mt-2 text-3xl font-bold text-gray-900 dark:text-white">
            {@quality_debt.velocity_daily}
          </div>
          <div class="mt-2 text-sm text-orange-600 dark:text-orange-400">
            points/day
          </div>
        </div>
        
    <!-- Anomalies -->
        <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6">
          <div class="text-sm font-medium text-gray-500 dark:text-gray-400">Anomalies</div>
          <div class="mt-2 text-3xl font-bold text-gray-900 dark:text-white">
            {length(@anomalies)}
          </div>
          <div class="mt-2 text-sm text-red-600 dark:text-red-400">
            {if(length(@anomalies) > 0, do: "Action required", else: "All clear")}
          </div>
        </div>
      </div>
    </div>
    """
  end

  defp render_sessions_tab(assigns) do
    ~H"""
    <div class="space-y-6">
      <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6">
        <h2 class="text-xl font-semibold text-gray-900 dark:text-white mb-6">Session Analytics</h2>
        
    <!-- TODO(PLAT-STEROID5-022): Add Chart.js session charts [priority:high] -->
        <div class="text-center text-gray-500 dark:text-gray-400 py-12">
          Session charts will be rendered here
        </div>
      </div>
    </div>
    """
  end

  defp render_agents_tab(assigns) do
    ~H"""
    <div class="space-y-6">
      <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6">
        <h2 class="text-xl font-semibold text-gray-900 dark:text-white mb-6">Agent Performance</h2>
        
    <!-- Agent Performance Table -->
        <div class="overflow-x-auto">
          <table class="min-w-full divide-y divide-gray-200 dark:divide-gray-700">
            <thead class="bg-gray-50 dark:bg-gray-900">
              <tr>
                <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-400 uppercase tracking-wider">
                  Agent
                </th>
                <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-400 uppercase tracking-wider">
                  Invocations
                </th>
                <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-400 uppercase tracking-wider">
                  Success Rate
                </th>
                <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-400 uppercase tracking-wider">
                  Avg Duration
                </th>
                <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-400 uppercase tracking-wider">
                  Performance
                </th>
              </tr>
            </thead>
            <tbody class="bg-white dark:bg-gray-800 divide-y divide-gray-200 dark:divide-gray-700">
              <%= for agent <- @agents do %>
                <tr>
                  <td class="px-6 py-4 whitespace-nowrap text-sm font-medium text-gray-900 dark:text-white">
                    {agent.agent_id}
                  </td>
                  <td class="px-6 py-4 whitespace-nowrap text-sm text-gray-500 dark:text-gray-400">
                    {agent.invocations}
                  </td>
                  <td class="px-6 py-4 whitespace-nowrap text-sm text-gray-500 dark:text-gray-400">
                    {format_percentage(agent.success_rate)}
                  </td>
                  <td class="px-6 py-4 whitespace-nowrap text-sm text-gray-500 dark:text-gray-400">
                    {format_duration(agent.avg_duration_ms)}
                  </td>
                  <td class="px-6 py-4 whitespace-nowrap text-sm text-gray-500 dark:text-gray-400">
                    <div class="flex items-center">
                      <span class="mr-2">{agent.performance_score}</span>
                      <div class="w-24 bg-gray-200 dark:bg-gray-700 rounded-full h-2">
                        <div
                          class="bg-blue-600 h-2 rounded-full"
                          style={"width: #{agent.performance_score}%"}
                        >
                        </div>
                      </div>
                    </div>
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

  defp render_quality_tab(assigns) do
    ~H"""
    <div class="space-y-6">
      <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6">
        <h2 class="text-xl font-semibold text-gray-900 dark:text-white mb-6">Quality Debt Tracking</h2>
        
    <!-- TODO(PLAT-STEROID5-023): Add quality debt charts [priority:high] -->
        <div class="text-center text-gray-500 dark:text-gray-400 py-12">
          Quality debt charts will be rendered here
        </div>
      </div>
    </div>
    """
  end

  defp render_forecasts_tab(assigns) do
    ~H"""
    <div class="space-y-6">
      <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6">
        <h2 class="text-xl font-semibold text-gray-900 dark:text-white mb-6">
          Predictive Forecasts
        </h2>
        
    <!-- TODO(PLAT-STEROID5-024): Add forecast charts [priority:medium] -->
        <div class="text-center text-gray-500 dark:text-gray-400 py-12">
          Forecast charts will be rendered here
        </div>
      </div>
    </div>
    """
  end

  defp render_insights_tab(assigns) do
    ~H"""
    <div class="space-y-6">
      <div class="bg-white dark:bg-gray-800 shadow rounded-lg p-6">
        <h2 class="text-xl font-semibold text-gray-900 dark:text-white mb-6">
          Intelligence Insights
        </h2>
        
    <!-- TODO(PLAT-STEROID5-025): Add insights visualization [priority:medium] -->
        <div class="text-center text-gray-500 dark:text-gray-400 py-12">
          Intelligence insights will be rendered here
        </div>
      </div>
    </div>
    """
  end
end
