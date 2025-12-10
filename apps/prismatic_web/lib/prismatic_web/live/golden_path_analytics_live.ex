defmodule PrismaticWeb.GoldenPathAnalyticsLive do
  @moduledoc """
  Real-time Analytics Dashboard for Golden Path Investigation.

  Provides comprehensive business intelligence visualization for the
  Golden Path Investigation feature with:

  - Real-time metrics updates via PubSub
  - Investigation funnel visualization
  - Performance monitoring
  - Customer behavior analysis
  - Export capabilities for business analysis

  ## Tabs

  1. **Overview** - Key metrics and trends
  2. **Investigations** - Detailed investigation analytics
  3. **Performance** - System and agent performance
  4. **Sessions** - User session analytics
  5. **Funnel** - Conversion funnel analysis
  6. **Alerts** - Active alerts and notifications

  ## Usage

  Navigate to: `/analytics/golden-path`
  """

  use PrismaticWeb, :live_view

  alias Phoenix.PubSub
  alias PrismaticWeb.Analytics.GoldenPathAnalytics

  require Logger

  # Auto-refresh interval (30 seconds)
  @refresh_interval 30_000

  @impl true
  def mount(_params, _session, socket) do
    if connected?(socket) do
      # Subscribe to real-time analytics updates
      PubSub.subscribe(PrismaticWeb.PubSub, "golden_path:analytics:events")

      # Schedule periodic refresh
      Process.send_after(self(), :refresh_data, @refresh_interval)
    end

    socket =
      socket
      |> assign(:page_title, "Golden Path Analytics")
      |> assign(:active_tab, "overview")
      |> assign(:time_range, :last_24h)
      |> assign(:loading, true)
      |> assign(:error, nil)
      |> assign(:auto_refresh, true)
      |> load_analytics_data()

    {:ok, socket}
  end

  @impl true
  def handle_params(params, _url, socket) do
    tab = Map.get(params, "tab", "overview")

    time_range =
      case Map.get(params, "range", "last_24h") do
        "last_1h" -> :last_1h
        "last_24h" -> :last_24h
        "last_7d" -> :last_7d
        "last_30d" -> :last_30d
        _ -> :last_24h
      end

    socket =
      socket
      |> assign(:active_tab, tab)
      |> assign(:time_range, time_range)
      |> load_analytics_data()

    {:noreply, socket}
  end

  @impl true
  def handle_event("switch_tab", %{"tab" => tab}, socket) do
    {:noreply, push_patch(socket, to: ~p"/analytics/golden-path?tab=#{tab}&range=#{socket.assigns.time_range}")}
  end

  @impl true
  def handle_event("change_time_range", %{"range" => range}, socket) do
    {:noreply, push_patch(socket, to: ~p"/analytics/golden-path?tab=#{socket.assigns.active_tab}&range=#{range}")}
  end

  @impl true
  def handle_event("refresh", _params, socket) do
    socket =
      socket
      |> assign(:loading, true)
      |> load_analytics_data()

    {:noreply, socket}
  end

  @impl true
  def handle_event("toggle_auto_refresh", _params, socket) do
    {:noreply, assign(socket, :auto_refresh, not socket.assigns.auto_refresh)}
  end

  @impl true
  def handle_event("export_data", %{"format" => format}, socket) do
    format_atom = String.to_existing_atom(format)

    case GoldenPathAnalytics.export_data(socket.assigns.time_range, format_atom) do
      {:ok, data} ->
        timestamp = DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_unix()
        filename = "golden_path_analytics_#{timestamp}.#{format}"

        socket =
          socket
          |> push_event("download", %{
            data: data,
            filename: filename,
            content_type: if(format == "json", do: "application/json", else: "text/csv")
          })
          |> put_flash(:info, "Analytics data exported successfully")

        {:noreply, socket}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Export failed: #{inspect(reason)}")}
    end
  end

  @impl true
  def handle_info(:refresh_data, socket) do
    socket =
      if socket.assigns.auto_refresh do
        load_analytics_data(socket)
      else
        socket
      end

    # Schedule next refresh
    Process.send_after(self(), :refresh_data, @refresh_interval)

    {:noreply, socket}
  end

  @impl true
  def handle_info({:golden_path_event, _event}, socket) do
    # Increment real-time counter without full reload
    {:noreply, update(socket, :realtime_event_count, &((&1 || 0) + 1))}
  end

  @impl true
  def handle_info(_msg, socket) do
    {:noreply, socket}
  end

  defp load_analytics_data(socket) do
    case GoldenPathAnalytics.get_dashboard_data(timeframe: socket.assigns.time_range) do
      {:ok, data} ->
        socket
        |> assign(:dashboard_data, data)
        |> assign(:loading, false)
        |> assign(:error, nil)
        |> assign(:last_updated, DateTime.truncate(DateTime.utc_now(), :second))

      {:error, reason} ->
        Logger.error("[GoldenPathAnalyticsLive] Failed to load data: #{inspect(reason)}")

        socket
        |> assign(:loading, false)
        |> assign(:error, "Failed to load analytics data")
    end
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-50 dark:bg-gray-900">
      <!-- Header -->
      <div class="bg-white dark:bg-gray-800 shadow">
        <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-6">
          <div class="flex flex-col md:flex-row md:items-center md:justify-between gap-4">
            <div>
              <h1 class="text-3xl font-bold text-gray-900 dark:text-white">
                Golden Path Analytics
              </h1>
              <p class="mt-1 text-sm text-gray-500 dark:text-gray-400">
                Business intelligence for Intelligence Investigation
              </p>
            </div>

            <div class="flex flex-wrap items-center gap-3">
              <!-- Time Range Selector -->
              <select
                phx-change="change_time_range"
                name="range"
                class="rounded-lg border-gray-300 dark:border-gray-600 bg-white dark:bg-gray-700 text-gray-900 dark:text-white text-sm"
              >
                <option value="last_1h" selected={@time_range == :last_1h}>Last Hour</option>
                <option value="last_24h" selected={@time_range == :last_24h}>Last 24 Hours</option>
                <option value="last_7d" selected={@time_range == :last_7d}>Last 7 Days</option>
                <option value="last_30d" selected={@time_range == :last_30d}>Last 30 Days</option>
              </select>
              
    <!-- Auto-refresh Toggle -->
              <button
                phx-click="toggle_auto_refresh"
                class={[
                  "inline-flex items-center px-3 py-2 rounded-lg text-sm font-medium transition-colors",
                  if(@auto_refresh,
                    do: "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-200",
                    else: "bg-gray-100 text-gray-600 dark:bg-gray-700 dark:text-gray-400"
                  )
                ]}
              >
                <svg class="w-4 h-4 mr-1.5" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M4 4v5h.582m15.356 2A8.001 8.001 0 004.582 9m0 0H9m11 11v-5h-.581m0 0a8.003 8.003 0 01-15.357-2m15.357 2H15"
                  />
                </svg>
                {if @auto_refresh, do: "Auto", else: "Manual"}
              </button>
              
    <!-- Refresh Button -->
              <button
                phx-click="refresh"
                class="inline-flex items-center px-4 py-2 border border-transparent rounded-lg shadow-sm text-sm font-medium text-white bg-blue-600 hover:bg-blue-700 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-blue-500"
              >
                <svg
                  class={["w-4 h-4 mr-2", if(@loading, do: "animate-spin", else: "")]}
                  fill="none"
                  stroke="currentColor"
                  viewBox="0 0 24 24"
                >
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M4 4v5h.582m15.356 2A8.001 8.001 0 004.582 9m0 0H9m11 11v-5h-.581m0 0a8.003 8.003 0 01-15.357-2m15.357 2H15"
                  />
                </svg>
                Refresh
              </button>
              
    <!-- Export Dropdown -->
              <div class="relative inline-block text-left">
                <button
                  type="button"
                  class="inline-flex items-center px-4 py-2 border border-gray-300 dark:border-gray-600 rounded-lg shadow-sm text-sm font-medium text-gray-700 dark:text-gray-200 bg-white dark:bg-gray-700 hover:bg-gray-50 dark:hover:bg-gray-600"
                  id="export-menu-button"
                  phx-click={JS.toggle(to: "#export-dropdown")}
                >
                  <svg class="w-4 h-4 mr-2" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                    <path
                      stroke-linecap="round"
                      stroke-linejoin="round"
                      stroke-width="2"
                      d="M12 10v6m0 0l-3-3m3 3l3-3m2 8H7a2 2 0 01-2-2V5a2 2 0 012-2h5.586a1 1 0 01.707.293l5.414 5.414a1 1 0 01.293.707V19a2 2 0 01-2 2z"
                    />
                  </svg>
                  Export
                </button>
                <div
                  id="export-dropdown"
                  class="hidden origin-top-right absolute right-0 mt-2 w-40 rounded-md shadow-lg bg-white dark:bg-gray-700 ring-1 ring-black ring-opacity-5 z-50"
                >
                  <div class="py-1">
                    <button
                      phx-click="export_data"
                      phx-value-format="json"
                      class="block w-full text-left px-4 py-2 text-sm text-gray-700 dark:text-gray-200 hover:bg-gray-100 dark:hover:bg-gray-600"
                    >
                      Export JSON
                    </button>
                    <button
                      phx-click="export_data"
                      phx-value-format="csv"
                      class="block w-full text-left px-4 py-2 text-sm text-gray-700 dark:text-gray-200 hover:bg-gray-100 dark:hover:bg-gray-600"
                    >
                      Export CSV
                    </button>
                  </div>
                </div>
              </div>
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
              <svg class="h-5 w-5 text-red-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="M12 8v4m0 4h.01M21 12a9 9 0 11-18 0 9 9 0 0118 0z"
                />
              </svg>
              <div class="ml-3">
                <h3 class="text-sm font-medium text-red-800 dark:text-red-200">Error</h3>
                <p class="mt-1 text-sm text-red-700 dark:text-red-300">{@error}</p>
              </div>
            </div>
          </div>
        </div>
      <% end %>
      
    <!-- Dashboard Content -->
      <%= if not @loading and not @error and @dashboard_data do %>
        <!-- Tabs -->
        <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 mt-6">
          <div class="border-b border-gray-200 dark:border-gray-700">
            <nav class="-mb-px flex space-x-8 overflow-x-auto" aria-label="Tabs">
              <%= for {tab_id, tab_name, icon} <- [
                {"overview", "Overview", "M3 12l2-2m0 0l7-7 7 7M5 10v10a1 1 0 001 1h3m10-11l2 2m-2-2v10a1 1 0 01-1 1h-3m-6 0a1 1 0 001-1v-4a1 1 0 011-1h2a1 1 0 011 1v4a1 1 0 001 1m-6 0h6"},
                {"investigations", "Investigations", "M9 5H7a2 2 0 00-2 2v12a2 2 0 002 2h10a2 2 0 002-2V7a2 2 0 00-2-2h-2M9 5a2 2 0 002 2h2a2 2 0 002-2M9 5a2 2 0 012-2h2a2 2 0 012 2m-3 7h3m-3 4h3m-6-4h.01M9 16h.01"},
                {"performance", "Performance", "M13 10V3L4 14h7v7l9-11h-7z"},
                {"sessions", "Sessions", "M16 7a4 4 0 11-8 0 4 4 0 018 0zM12 14a7 7 0 00-7 7h14a7 7 0 00-7-7z"},
                {"funnel", "Funnel", "M3 4a1 1 0 011-1h16a1 1 0 011 1v2.586a1 1 0 01-.293.707l-6.414 6.414a1 1 0 00-.293.707V17l-4 4v-6.586a1 1 0 00-.293-.707L3.293 7.293A1 1 0 013 6.586V4z"},
                {"alerts", "Alerts", "M15 17h5l-1.405-1.405A2.032 2.032 0 0118 14.158V11a6.002 6.002 0 00-4-5.659V5a2 2 0 10-4 0v.341C7.67 6.165 6 8.388 6 11v3.159c0 .538-.214 1.055-.595 1.436L4 17h5m6 0v1a3 3 0 11-6 0v-1m6 0H9"}
              ] do %>
                <button
                  phx-click="switch_tab"
                  phx-value-tab={tab_id}
                  class={[
                    "whitespace-nowrap py-4 px-1 border-b-2 font-medium text-sm flex items-center gap-2",
                    if(@active_tab == tab_id,
                      do: "border-blue-500 text-blue-600 dark:text-blue-400",
                      else:
                        "border-transparent text-gray-500 hover:text-gray-700 hover:border-gray-300 dark:text-gray-400 dark:hover:text-gray-300"
                    )
                  ]}
                >
                  <svg class="w-5 h-5" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                    <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d={icon} />
                  </svg>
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
            <% "investigations" -> %>
              {render_investigations_tab(assigns)}
            <% "performance" -> %>
              {render_performance_tab(assigns)}
            <% "sessions" -> %>
              {render_sessions_tab(assigns)}
            <% "funnel" -> %>
              {render_funnel_tab(assigns)}
            <% "alerts" -> %>
              {render_alerts_tab(assigns)}
            <% _ -> %>
              {render_overview_tab(assigns)}
          <% end %>
        </div>
        
    <!-- Footer with last updated -->
        <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 pb-8">
          <p class="text-xs text-gray-500 dark:text-gray-400 text-center">
            Last updated: {Calendar.strftime(@last_updated, "%Y-%m-%d %H:%M:%S UTC")}
            <%= if @realtime_event_count && @realtime_event_count > 0 do %>
              <span class="ml-2 text-green-600 dark:text-green-400">
                (+{@realtime_event_count} events since load)
              </span>
            <% end %>
          </p>
        </div>
      <% end %>
    </div>
    """
  end

  # ============================================================================
  # Tab Renders
  # ============================================================================

  defp render_overview_tab(assigns) do
    ~H"""
    <div class="space-y-6">
      <!-- Key Metrics Cards -->
      <div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-4 gap-6">
        <!-- Total Investigations -->
        <div class="bg-white dark:bg-gray-800 rounded-xl shadow-sm border border-gray-200 dark:border-gray-700 p-6">
          <div class="flex items-center justify-between">
            <div>
              <p class="text-sm font-medium text-gray-500 dark:text-gray-400">Total Investigations</p>
              <p class="mt-2 text-3xl font-bold text-gray-900 dark:text-white">
                {@dashboard_data.summary.total_investigations}
              </p>
            </div>
            <div class="p-3 bg-blue-100 dark:bg-blue-900 rounded-full">
              <svg class="w-6 h-6 text-blue-600 dark:text-blue-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="M21 21l-6-6m2-5a7 7 0 11-14 0 7 7 0 0114 0z"
                />
              </svg>
            </div>
          </div>
          {render_trend_badge(@dashboard_data.trends.investigations)}
        </div>
        
    <!-- Completion Rate -->
        <div class="bg-white dark:bg-gray-800 rounded-xl shadow-sm border border-gray-200 dark:border-gray-700 p-6">
          <div class="flex items-center justify-between">
            <div>
              <p class="text-sm font-medium text-gray-500 dark:text-gray-400">Completion Rate</p>
              <p class="mt-2 text-3xl font-bold text-green-600 dark:text-green-400">
                {@dashboard_data.summary.completion_rate}%
              </p>
            </div>
            <div class="p-3 bg-green-100 dark:bg-green-900 rounded-full">
              <svg class="w-6 h-6 text-green-600 dark:text-green-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="M9 12l2 2 4-4m6 2a9 9 0 11-18 0 9 9 0 0118 0z"
                />
              </svg>
            </div>
          </div>
          {render_trend_badge(@dashboard_data.trends.completions)}
        </div>
        
    <!-- PDF Exports -->
        <div class="bg-white dark:bg-gray-800 rounded-xl shadow-sm border border-gray-200 dark:border-gray-700 p-6">
          <div class="flex items-center justify-between">
            <div>
              <p class="text-sm font-medium text-gray-500 dark:text-gray-400">PDF Exports</p>
              <p class="mt-2 text-3xl font-bold text-red-600 dark:text-red-400">
                {@dashboard_data.summary.pdf_export_count}
              </p>
            </div>
            <div class="p-3 bg-red-100 dark:bg-red-900 rounded-full">
              <svg class="w-6 h-6 text-red-600 dark:text-red-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="M12 10v6m0 0l-3-3m3 3l3-3m2 8H7a2 2 0 01-2-2V5a2 2 0 012-2h5.586a1 1 0 01.707.293l5.414 5.414a1 1 0 01.293.707V19a2 2 0 01-2 2z"
                />
              </svg>
            </div>
          </div>
          {render_trend_badge(@dashboard_data.trends.exports)}
        </div>
        
    <!-- Avg Duration -->
        <div class="bg-white dark:bg-gray-800 rounded-xl shadow-sm border border-gray-200 dark:border-gray-700 p-6">
          <div class="flex items-center justify-between">
            <div>
              <p class="text-sm font-medium text-gray-500 dark:text-gray-400">Avg Duration</p>
              <p class="mt-2 text-3xl font-bold text-purple-600 dark:text-purple-400">
                {@dashboard_data.summary.average_duration_formatted}
              </p>
            </div>
            <div class="p-3 bg-purple-100 dark:bg-purple-900 rounded-full">
              <svg
                class="w-6 h-6 text-purple-600 dark:text-purple-400"
                fill="none"
                stroke="currentColor"
                viewBox="0 0 24 24"
              >
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="M12 8v4l3 3m6-3a9 9 0 11-18 0 9 9 0 0118 0z"
                />
              </svg>
            </div>
          </div>
          <p class="mt-2 text-sm text-gray-500 dark:text-gray-400">
            {@dashboard_data.summary.average_duration_ms} ms
          </p>
        </div>
      </div>
      
    <!-- Investigation Breakdown -->
      <div class="grid grid-cols-1 lg:grid-cols-2 gap-6">
        <!-- By Type -->
        <div class="bg-white dark:bg-gray-800 rounded-xl shadow-sm border border-gray-200 dark:border-gray-700 p-6">
          <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">By Investigation Type</h3>
          <div class="space-y-4">
            <%= for {type, stats} <- @dashboard_data.investigations.by_type || %{} do %>
              <div class="flex items-center justify-between">
                <div class="flex items-center gap-3">
                  <span class={[
                    "inline-flex items-center justify-center w-8 h-8 rounded-full text-sm font-medium",
                    type_badge_class(type)
                  ]}>
                    {type_icon(type)}
                  </span>
                  <span class="font-medium text-gray-900 dark:text-white capitalize">{type}</span>
                </div>
                <div class="text-right">
                  <p class="font-semibold text-gray-900 dark:text-white">{stats.started}</p>
                  <p class="text-xs text-gray-500 dark:text-gray-400">{stats.success_rate}% success</p>
                </div>
              </div>
            <% end %>
            <%= if @dashboard_data.investigations.by_type == %{} do %>
              <p class="text-gray-500 dark:text-gray-400 text-center py-4">No investigations yet</p>
            <% end %>
          </div>
        </div>
        
    <!-- Active Alerts -->
        <div class="bg-white dark:bg-gray-800 rounded-xl shadow-sm border border-gray-200 dark:border-gray-700 p-6">
          <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">Active Alerts</h3>
          <div class="space-y-3">
            <%= for alert <- @dashboard_data.alerts || [] do %>
              <div class={[
                "p-3 rounded-lg border",
                alert_class(alert.severity)
              ]}>
                <div class="flex items-start gap-3">
                  <svg class="w-5 h-5 flex-shrink-0 mt-0.5" fill="currentColor" viewBox="0 0 20 20">
                    <path
                      fill-rule="evenodd"
                      d="M8.257 3.099c.765-1.36 2.722-1.36 3.486 0l5.58 9.92c.75 1.334-.213 2.98-1.742 2.98H4.42c-1.53 0-2.493-1.646-1.743-2.98l5.58-9.92zM11 13a1 1 0 11-2 0 1 1 0 012 0zm-1-8a1 1 0 00-1 1v3a1 1 0 002 0V6a1 1 0 00-1-1z"
                      clip-rule="evenodd"
                    />
                  </svg>
                  <div>
                    <p class="font-medium">{alert.message}</p>
                    <p class="text-xs mt-1 opacity-75">Type: {alert.type}</p>
                  </div>
                </div>
              </div>
            <% end %>
            <%= if @dashboard_data.alerts == [] do %>
              <div class="text-center py-6">
                <svg class="w-12 h-12 mx-auto text-green-500" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M9 12l2 2 4-4m6 2a9 9 0 11-18 0 9 9 0 0118 0z"
                  />
                </svg>
                <p class="mt-2 text-gray-500 dark:text-gray-400">All systems operating normally</p>
              </div>
            <% end %>
          </div>
        </div>
      </div>
    </div>
    """
  end

  defp render_investigations_tab(assigns) do
    ~H"""
    <div class="space-y-6">
      <!-- Investigation Summary Cards -->
      <div class="grid grid-cols-1 md:grid-cols-3 gap-6">
        <div class="bg-white dark:bg-gray-800 rounded-xl shadow-sm border border-gray-200 dark:border-gray-700 p-6">
          <p class="text-sm font-medium text-gray-500 dark:text-gray-400">Started</p>
          <p class="mt-2 text-3xl font-bold text-blue-600 dark:text-blue-400">
            {@dashboard_data.investigations.total_started}
          </p>
        </div>
        <div class="bg-white dark:bg-gray-800 rounded-xl shadow-sm border border-gray-200 dark:border-gray-700 p-6">
          <p class="text-sm font-medium text-gray-500 dark:text-gray-400">Completed</p>
          <p class="mt-2 text-3xl font-bold text-green-600 dark:text-green-400">
            {@dashboard_data.investigations.total_completed}
          </p>
        </div>
        <div class="bg-white dark:bg-gray-800 rounded-xl shadow-sm border border-gray-200 dark:border-gray-700 p-6">
          <p class="text-sm font-medium text-gray-500 dark:text-gray-400">Failed</p>
          <p class="mt-2 text-3xl font-bold text-red-600 dark:text-red-400">
            {@dashboard_data.investigations.total_failed}
          </p>
        </div>
      </div>
      
    <!-- By Type Details -->
      <div class="bg-white dark:bg-gray-800 rounded-xl shadow-sm border border-gray-200 dark:border-gray-700 overflow-hidden">
        <div class="px-6 py-4 border-b border-gray-200 dark:border-gray-700">
          <h3 class="text-lg font-semibold text-gray-900 dark:text-white">Investigation Type Breakdown</h3>
        </div>
        <div class="overflow-x-auto">
          <table class="min-w-full divide-y divide-gray-200 dark:divide-gray-700">
            <thead class="bg-gray-50 dark:bg-gray-900">
              <tr>
                <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-400 uppercase tracking-wider">
                  Type
                </th>
                <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-400 uppercase tracking-wider">
                  Started
                </th>
                <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-400 uppercase tracking-wider">
                  Completed
                </th>
                <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-400 uppercase tracking-wider">
                  Failed
                </th>
                <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-400 uppercase tracking-wider">
                  Success Rate
                </th>
              </tr>
            </thead>
            <tbody class="bg-white dark:bg-gray-800 divide-y divide-gray-200 dark:divide-gray-700">
              <%= for {type, stats} <- @dashboard_data.investigations.by_type || %{} do %>
                <tr>
                  <td class="px-6 py-4 whitespace-nowrap">
                    <span class={[
                      "inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium",
                      type_badge_class(type)
                    ]}>
                      {type}
                    </span>
                  </td>
                  <td class="px-6 py-4 whitespace-nowrap text-sm text-gray-900 dark:text-white">{stats.started}</td>
                  <td class="px-6 py-4 whitespace-nowrap text-sm text-green-600 dark:text-green-400">{stats.completed}</td>
                  <td class="px-6 py-4 whitespace-nowrap text-sm text-red-600 dark:text-red-400">{stats.failed}</td>
                  <td class="px-6 py-4 whitespace-nowrap">
                    <div class="flex items-center">
                      <span class="text-sm font-medium text-gray-900 dark:text-white mr-2">{stats.success_rate}%</span>
                      <div class="w-24 bg-gray-200 dark:bg-gray-700 rounded-full h-2">
                        <div class="bg-green-600 h-2 rounded-full" style={"width: #{stats.success_rate}%"}></div>
                      </div>
                    </div>
                  </td>
                </tr>
              <% end %>
            </tbody>
          </table>
        </div>
      </div>
      
    <!-- Hourly Distribution -->
      <div class="bg-white dark:bg-gray-800 rounded-xl shadow-sm border border-gray-200 dark:border-gray-700 p-6">
        <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">Hourly Distribution</h3>
        <div class="flex items-end justify-between h-32 gap-1">
          <%= for hour <- 0..23 do %>
            <% count = Map.get(@dashboard_data.investigations.hourly_distribution || %{}, hour, 0) %>
            <% max_count = Enum.max(Map.values(@dashboard_data.investigations.hourly_distribution || %{0 => 1})) %>
            <% height = if max_count > 0, do: count / max_count * 100, else: 0 %>
            <div class="flex-1 flex flex-col items-center gap-1">
              <div
                class="w-full bg-blue-500 dark:bg-blue-600 rounded-t"
                style={"height: #{height}%; min-height: #{if count > 0, do: 4, else: 0}px"}
                title={"#{hour}:00 - #{count} investigations"}
              >
              </div>
              <span class="text-xs text-gray-500 dark:text-gray-400">{hour}</span>
            </div>
          <% end %>
        </div>
      </div>
    </div>
    """
  end

  defp render_performance_tab(assigns) do
    ~H"""
    <div class="space-y-6">
      <!-- Performance Summary -->
      <div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-4 gap-6">
        <div class="bg-white dark:bg-gray-800 rounded-xl shadow-sm border border-gray-200 dark:border-gray-700 p-6">
          <p class="text-sm font-medium text-gray-500 dark:text-gray-400">Average Duration</p>
          <p class="mt-2 text-2xl font-bold text-gray-900 dark:text-white">
            {@dashboard_data.performance.investigation_duration.average_ms}ms
          </p>
        </div>
        <div class="bg-white dark:bg-gray-800 rounded-xl shadow-sm border border-gray-200 dark:border-gray-700 p-6">
          <p class="text-sm font-medium text-gray-500 dark:text-gray-400">P50 Duration</p>
          <p class="mt-2 text-2xl font-bold text-green-600 dark:text-green-400">
            {@dashboard_data.performance.investigation_duration.p50_ms}ms
          </p>
        </div>
        <div class="bg-white dark:bg-gray-800 rounded-xl shadow-sm border border-gray-200 dark:border-gray-700 p-6">
          <p class="text-sm font-medium text-gray-500 dark:text-gray-400">P90 Duration</p>
          <p class="mt-2 text-2xl font-bold text-yellow-600 dark:text-yellow-400">
            {@dashboard_data.performance.investigation_duration.p90_ms}ms
          </p>
        </div>
        <div class="bg-white dark:bg-gray-800 rounded-xl shadow-sm border border-gray-200 dark:border-gray-700 p-6">
          <p class="text-sm font-medium text-gray-500 dark:text-gray-400">P99 Duration</p>
          <p class="mt-2 text-2xl font-bold text-red-600 dark:text-red-400">
            {@dashboard_data.performance.investigation_duration.p99_ms}ms
          </p>
        </div>
      </div>
      
    <!-- Agent Performance Table -->
      <div class="bg-white dark:bg-gray-800 rounded-xl shadow-sm border border-gray-200 dark:border-gray-700 overflow-hidden">
        <div class="px-6 py-4 border-b border-gray-200 dark:border-gray-700">
          <h3 class="text-lg font-semibold text-gray-900 dark:text-white">Agent Performance</h3>
        </div>
        <div class="overflow-x-auto">
          <table class="min-w-full divide-y divide-gray-200 dark:divide-gray-700">
            <thead class="bg-gray-50 dark:bg-gray-900">
              <tr>
                <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-400 uppercase tracking-wider">
                  Agent
                </th>
                <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-400 uppercase tracking-wider">
                  Executions
                </th>
                <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-400 uppercase tracking-wider">
                  Avg Duration
                </th>
                <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-400 uppercase tracking-wider">
                  Min/Max
                </th>
                <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-400 uppercase tracking-wider">
                  Success Rate
                </th>
              </tr>
            </thead>
            <tbody class="bg-white dark:bg-gray-800 divide-y divide-gray-200 dark:divide-gray-700">
              <%= for {agent_id, metrics} <- @dashboard_data.performance.agent_metrics || %{} do %>
                <tr>
                  <td class="px-6 py-4 whitespace-nowrap text-sm font-medium text-gray-900 dark:text-white">{agent_id}</td>
                  <td class="px-6 py-4 whitespace-nowrap text-sm text-gray-500 dark:text-gray-400">{metrics.executions}</td>
                  <td class="px-6 py-4 whitespace-nowrap text-sm text-gray-500 dark:text-gray-400">
                    {metrics.avg_duration_ms}ms
                  </td>
                  <td class="px-6 py-4 whitespace-nowrap text-sm text-gray-500 dark:text-gray-400">
                    {metrics.min_duration_ms}ms / {metrics.max_duration_ms}ms
                  </td>
                  <td class="px-6 py-4 whitespace-nowrap">
                    <span class={[
                      "inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium",
                      if(metrics.success_rate >= 90,
                        do: "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-200",
                        else:
                          if(metrics.success_rate >= 70,
                            do: "bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-200",
                            else: "bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-200"
                          )
                      )
                    ]}>
                      {metrics.success_rate}%
                    </span>
                  </td>
                </tr>
              <% end %>
              <%= if @dashboard_data.performance.agent_metrics == %{} do %>
                <tr>
                  <td colspan="5" class="px-6 py-8 text-center text-gray-500 dark:text-gray-400">
                    No agent performance data available
                  </td>
                </tr>
              <% end %>
            </tbody>
          </table>
        </div>
      </div>
      
    <!-- Error Rate & Throughput -->
      <div class="grid grid-cols-1 md:grid-cols-2 gap-6">
        <div class="bg-white dark:bg-gray-800 rounded-xl shadow-sm border border-gray-200 dark:border-gray-700 p-6">
          <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">Error Rate</h3>
          <div class="text-center py-4">
            <p class="text-4xl font-bold text-gray-900 dark:text-white">
              {Float.round(@dashboard_data.performance.error_rate * 100, 2)}%
            </p>
            <p class="text-sm text-gray-500 dark:text-gray-400 mt-2">Investigation failure rate</p>
          </div>
        </div>
        <div class="bg-white dark:bg-gray-800 rounded-xl shadow-sm border border-gray-200 dark:border-gray-700 p-6">
          <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">Throughput</h3>
          <div class="text-center py-4">
            <p class="text-4xl font-bold text-gray-900 dark:text-white">
              {@dashboard_data.performance.throughput_per_hour}
            </p>
            <p class="text-sm text-gray-500 dark:text-gray-400 mt-2">Investigations per hour</p>
          </div>
        </div>
      </div>
    </div>
    """
  end

  defp render_sessions_tab(assigns) do
    ~H"""
    <div class="space-y-6">
      <!-- Session Summary -->
      <div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-4 gap-6">
        <div class="bg-white dark:bg-gray-800 rounded-xl shadow-sm border border-gray-200 dark:border-gray-700 p-6">
          <p class="text-sm font-medium text-gray-500 dark:text-gray-400">Active Sessions</p>
          <p class="mt-2 text-3xl font-bold text-green-600 dark:text-green-400">
            {@dashboard_data.sessions.active_sessions}
          </p>
        </div>
        <div class="bg-white dark:bg-gray-800 rounded-xl shadow-sm border border-gray-200 dark:border-gray-700 p-6">
          <p class="text-sm font-medium text-gray-500 dark:text-gray-400">Total Sessions</p>
          <p class="mt-2 text-3xl font-bold text-blue-600 dark:text-blue-400">
            {@dashboard_data.sessions.total_sessions}
          </p>
        </div>
        <div class="bg-white dark:bg-gray-800 rounded-xl shadow-sm border border-gray-200 dark:border-gray-700 p-6">
          <p class="text-sm font-medium text-gray-500 dark:text-gray-400">Avg Duration</p>
          <p class="mt-2 text-3xl font-bold text-purple-600 dark:text-purple-400">
            {@dashboard_data.sessions.average_session_duration_seconds}s
          </p>
        </div>
        <div class="bg-white dark:bg-gray-800 rounded-xl shadow-sm border border-gray-200 dark:border-gray-700 p-6">
          <p class="text-sm font-medium text-gray-500 dark:text-gray-400">Avg Activities</p>
          <p class="mt-2 text-3xl font-bold text-orange-600 dark:text-orange-400">
            {Float.round(@dashboard_data.sessions.average_activities_per_session || 0.0, 1)}
          </p>
        </div>
      </div>
      
    <!-- Session Engagement -->
      <div class="bg-white dark:bg-gray-800 rounded-xl shadow-sm border border-gray-200 dark:border-gray-700 p-6">
        <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">Session Engagement Insights</h3>
        <div class="prose dark:prose-invert max-w-none">
          <p class="text-gray-600 dark:text-gray-300">
            Session analytics help understand user engagement patterns and optimize the investigation experience.
          </p>
          <ul class="mt-4 space-y-2 text-gray-600 dark:text-gray-300">
            <li>Active sessions indicate real-time user engagement</li>
            <li>Average duration shows typical user journey length</li>
            <li>Activities per session reveal depth of engagement</li>
          </ul>
        </div>
      </div>
    </div>
    """
  end

  defp render_funnel_tab(assigns) do
    ~H"""
    <div class="space-y-6">
      <!-- Funnel Visualization -->
      <div class="bg-white dark:bg-gray-800 rounded-xl shadow-sm border border-gray-200 dark:border-gray-700 p-6">
        <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-6">Conversion Funnel</h3>

        <div class="space-y-4">
          <%= for stage <- @dashboard_data.conversion_funnel.stages || [] do %>
            <div class="relative">
              <div class="flex items-center justify-between mb-2">
                <span class="font-medium text-gray-900 dark:text-white">{stage.name}</span>
                <span class="text-sm text-gray-500 dark:text-gray-400">
                  {stage.count} ({stage.percentage}%)
                </span>
              </div>
              <div class="w-full bg-gray-200 dark:bg-gray-700 rounded-full h-8">
                <div
                  class="bg-gradient-to-r from-blue-500 to-blue-600 h-8 rounded-full flex items-center justify-center transition-all duration-500"
                  style={"width: #{stage.percentage}%"}
                >
                  <%= if stage.percentage > 10 do %>
                    <span class="text-white text-sm font-medium">{stage.count}</span>
                  <% end %>
                </div>
              </div>
            </div>
          <% end %>
        </div>
      </div>
      
    <!-- Drop-off Analysis -->
      <div class="bg-white dark:bg-gray-800 rounded-xl shadow-sm border border-gray-200 dark:border-gray-700 p-6">
        <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">Drop-off Analysis</h3>

        <div class="grid grid-cols-1 md:grid-cols-3 gap-6">
          <div class="text-center p-4 bg-gray-50 dark:bg-gray-900 rounded-lg">
            <p class="text-sm text-gray-500 dark:text-gray-400">View to Start</p>
            <p class="mt-2 text-2xl font-bold text-orange-600 dark:text-orange-400">
              {@dashboard_data.conversion_funnel.drop_off_rates.view_to_start}%
            </p>
            <p class="text-xs text-gray-500 dark:text-gray-400 mt-1">drop-off rate</p>
          </div>
          <div class="text-center p-4 bg-gray-50 dark:bg-gray-900 rounded-lg">
            <p class="text-sm text-gray-500 dark:text-gray-400">Start to Complete</p>
            <p class="mt-2 text-2xl font-bold text-red-600 dark:text-red-400">
              {@dashboard_data.conversion_funnel.drop_off_rates.start_to_complete}%
            </p>
            <p class="text-xs text-gray-500 dark:text-gray-400 mt-1">drop-off rate</p>
          </div>
          <div class="text-center p-4 bg-gray-50 dark:bg-gray-900 rounded-lg">
            <p class="text-sm text-gray-500 dark:text-gray-400">Complete to Export</p>
            <p class="mt-2 text-2xl font-bold text-yellow-600 dark:text-yellow-400">
              {@dashboard_data.conversion_funnel.drop_off_rates.complete_to_export}%
            </p>
            <p class="text-xs text-gray-500 dark:text-gray-400 mt-1">drop-off rate</p>
          </div>
        </div>
      </div>
    </div>
    """
  end

  defp render_alerts_tab(assigns) do
    ~H"""
    <div class="space-y-6">
      <div class="bg-white dark:bg-gray-800 rounded-xl shadow-sm border border-gray-200 dark:border-gray-700 p-6">
        <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">Active Alerts</h3>

        <div class="space-y-4">
          <%= for alert <- @dashboard_data.alerts || [] do %>
            <div class={[
              "p-4 rounded-lg border",
              alert_class(alert.severity)
            ]}>
              <div class="flex items-start gap-4">
                <div class={[
                  "flex-shrink-0 w-10 h-10 rounded-full flex items-center justify-center",
                  severity_icon_class(alert.severity)
                ]}>
                  <svg class="w-5 h-5" fill="currentColor" viewBox="0 0 20 20">
                    <path
                      fill-rule="evenodd"
                      d="M8.257 3.099c.765-1.36 2.722-1.36 3.486 0l5.58 9.92c.75 1.334-.213 2.98-1.742 2.98H4.42c-1.53 0-2.493-1.646-1.743-2.98l5.58-9.92zM11 13a1 1 0 11-2 0 1 1 0 012 0zm-1-8a1 1 0 00-1 1v3a1 1 0 002 0V6a1 1 0 00-1-1z"
                      clip-rule="evenodd"
                    />
                  </svg>
                </div>
                <div class="flex-1">
                  <div class="flex items-center justify-between">
                    <p class="font-semibold">{alert.message}</p>
                    <span class={[
                      "px-2 py-1 text-xs font-medium rounded-full",
                      severity_badge_class(alert.severity)
                    ]}>
                      {alert.severity}
                    </span>
                  </div>
                  <p class="text-sm mt-1 opacity-75">Alert type: {alert.type}</p>
                </div>
              </div>
            </div>
          <% end %>

          <%= if @dashboard_data.alerts == [] do %>
            <div class="text-center py-12">
              <svg class="w-16 h-16 mx-auto text-green-500" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="M9 12l2 2 4-4m6 2a9 9 0 11-18 0 9 9 0 0118 0z"
                />
              </svg>
              <h3 class="mt-4 text-lg font-medium text-gray-900 dark:text-white">All Clear</h3>
              <p class="mt-2 text-gray-500 dark:text-gray-400">No active alerts. System is operating normally.</p>
            </div>
          <% end %>
        </div>
      </div>
    </div>
    """
  end

  # ============================================================================
  # Helper Functions
  # ============================================================================

  defp render_trend_badge(trend_data) do
    assigns = %{trend_data: trend_data}

    ~H"""
    <div class="mt-3 flex items-center gap-2">
      <%= case @trend_data.trend do %>
        <% :increasing -> %>
          <span class="inline-flex items-center text-green-600 dark:text-green-400 text-sm">
            <svg class="w-4 h-4 mr-1" fill="none" stroke="currentColor" viewBox="0 0 24 24">
              <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M13 7h8m0 0v8m0-8l-8 8-4-4-6 6" />
            </svg>
            +{@trend_data.change}%
          </span>
        <% :decreasing -> %>
          <span class="inline-flex items-center text-red-600 dark:text-red-400 text-sm">
            <svg class="w-4 h-4 mr-1" fill="none" stroke="currentColor" viewBox="0 0 24 24">
              <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M13 17h8m0 0V9m0 8l-8-8-4 4-6-6" />
            </svg>
            {@trend_data.change}%
          </span>
        <% _ -> %>
          <span class="inline-flex items-center text-gray-500 dark:text-gray-400 text-sm">
            <svg class="w-4 h-4 mr-1" fill="none" stroke="currentColor" viewBox="0 0 24 24">
              <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M5 12h14" />
            </svg>
            Stable
          </span>
      <% end %>
      <span class="text-xs text-gray-500 dark:text-gray-400">vs previous period</span>
    </div>
    """
  end

  defp type_badge_class(:email), do: "bg-blue-100 text-blue-800 dark:bg-blue-900 dark:text-blue-200"
  defp type_badge_class(:domain), do: "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-200"
  defp type_badge_class(:ico), do: "bg-purple-100 text-purple-800 dark:bg-purple-900 dark:text-purple-200"
  defp type_badge_class(_), do: "bg-gray-100 text-gray-800 dark:bg-gray-900 dark:text-gray-200"

  defp type_icon(:email), do: "@"
  defp type_icon(:domain), do: "D"
  defp type_icon(:ico), do: "#"
  defp type_icon(_), do: "?"

  defp alert_class(:high),
    do: "bg-red-50 dark:bg-red-900/30 border-red-200 dark:border-red-800 text-red-800 dark:text-red-200"

  defp alert_class(:warning),
    do:
      "bg-yellow-50 dark:bg-yellow-900/30 border-yellow-200 dark:border-yellow-800 text-yellow-800 dark:text-yellow-200"

  defp alert_class(_),
    do: "bg-blue-50 dark:bg-blue-900/30 border-blue-200 dark:border-blue-800 text-blue-800 dark:text-blue-200"

  defp severity_icon_class(:high), do: "bg-red-100 dark:bg-red-900 text-red-600 dark:text-red-400"
  defp severity_icon_class(:warning), do: "bg-yellow-100 dark:bg-yellow-900 text-yellow-600 dark:text-yellow-400"
  defp severity_icon_class(_), do: "bg-blue-100 dark:bg-blue-900 text-blue-600 dark:text-blue-400"

  defp severity_badge_class(:high), do: "bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-200"
  defp severity_badge_class(:warning), do: "bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-200"
  defp severity_badge_class(_), do: "bg-blue-100 text-blue-800 dark:bg-blue-900 dark:text-blue-200"
end
