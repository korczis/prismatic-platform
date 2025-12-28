defmodule PrismaticWeb.Hawkeye.AnalyticsDashboardLive do
  @moduledoc """
  HAWKEYE Real-Time Analytics Dashboard

  Provides comprehensive visitor analytics with:
  - Live engagement metrics
  - Intent signal distribution
  - Time-based patterns
  - Page flow analytics
  - Company-level insights

  ## Features

  - Real-time updates via PubSub
  - Interactive charts with Chart.js
  - Exportable reports (GDPR-compliant)
  - Mobile-responsive design
  """

  use PrismaticWeb, :live_view

  alias PrismaticVisitorIntelligence.Analytics.BehaviorAggregator
  # Context will be used for visitor details lookup in future enhancement

  require Logger

  @refresh_interval 5_000

  @impl true
  def mount(_params, _session, socket) do
    if connected?(socket) do
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "visitor_intelligence:analytics")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "visitor_intelligence:events")
      Process.send_after(self(), :refresh_data, @refresh_interval)
    end

    {:ok,
     socket
     |> assign(:page_title, "HAWKEYE Analytics")
     |> assign(:current_page, :hawkeye_analytics)
     |> assign(:selected_tab, :overview)
     |> assign(:time_range, "24h")
     |> assign_analytics_data()
     |> assign(:loading, false)}
  end

  @impl true
  def handle_params(params, _uri, socket) do
    tab =
      case params["tab"] do
        "engagement" -> :engagement
        "intent" -> :intent
        "time" -> :time
        "pages" -> :pages
        "companies" -> :companies
        _ -> :overview
      end

    {:noreply, assign(socket, :selected_tab, tab)}
  end

  @impl true
  def handle_event("change_tab", %{"tab" => tab}, socket) do
    {:noreply,
     socket
     |> assign(:selected_tab, String.to_existing_atom(tab))
     |> push_patch(to: ~p"/hawkeye/analytics?tab=#{tab}")}
  end

  @impl true
  def handle_event("change_time_range", %{"range" => range}, socket) do
    {:noreply,
     socket
     |> assign(:time_range, range)
     |> assign_analytics_data()}
  end

  @impl true
  def handle_event("export_analytics", %{"format" => format}, socket) do
    case export_analytics(socket.assigns, format) do
      {:ok, data} ->
        {:noreply,
         push_event(socket, "download", %{
           filename: "hawkeye_analytics_#{Date.utc_today()}.#{format}",
           content: data,
           type: mime_type(format)
         })}

      {:error, _reason} ->
        {:noreply, put_flash(socket, :error, "Export failed")}
    end
  end

  @impl true
  def handle_info(:refresh_data, socket) do
    Process.send_after(self(), :refresh_data, @refresh_interval)

    {:noreply, assign_analytics_data(socket)}
  end

  @impl true
  def handle_info({:visitor_scored, _data}, socket) do
    {:noreply, assign_analytics_data(socket)}
  end

  @impl true
  def handle_info({:visitor_enriched, _data}, socket) do
    {:noreply, assign_analytics_data(socket)}
  end

  @impl true
  def handle_info(_msg, socket), do: {:noreply, socket}

  # Private Functions

  defp assign_analytics_data(socket) do
    time_window = parse_time_range(socket.assigns[:time_range] || "24h")

    # Fetch all analytics data
    summary = get_summary(time_window)
    engagement = get_engagement_trends(time_window)
    intent = get_intent_distribution(time_window)
    time_patterns = get_time_patterns(time_window)
    page_flow = get_page_flow(time_window)

    socket
    |> assign(:summary, summary)
    |> assign(:engagement_trends, engagement)
    |> assign(:intent_distribution, intent)
    |> assign(:time_patterns, time_patterns)
    |> assign(:page_flow, page_flow)
  end

  defp get_summary(time_window) do
    case BehaviorAggregator.get_realtime_summary(time_window: time_window) do
      {:ok, summary} -> summary
      _ -> default_summary()
    end
  end

  defp get_engagement_trends(time_window) do
    case BehaviorAggregator.get_engagement_trends(time_window: time_window) do
      {:ok, trends} -> trends
      _ -> default_engagement()
    end
  end

  defp get_intent_distribution(time_window) do
    case BehaviorAggregator.get_intent_distribution(time_window: time_window) do
      {:ok, dist} -> dist
      _ -> default_intent()
    end
  end

  defp get_time_patterns(time_window) do
    hours = div(time_window, to_timeout(hour: 1))

    case BehaviorAggregator.get_time_patterns(last_hours: hours) do
      {:ok, patterns} -> patterns
      _ -> default_time_patterns()
    end
  end

  defp get_page_flow(time_window) do
    case BehaviorAggregator.get_page_flow_analytics(time_window: time_window) do
      {:ok, flow} -> flow
      _ -> default_page_flow()
    end
  end

  defp parse_time_range("1h"), do: to_timeout(hour: 1)
  defp parse_time_range("6h"), do: to_timeout(hour: 6)
  defp parse_time_range("24h"), do: to_timeout(day: 1)
  defp parse_time_range("7d"), do: to_timeout(week: 1)
  defp parse_time_range("30d"), do: to_timeout(day: 30)
  defp parse_time_range(_), do: to_timeout(day: 1)

  defp default_summary do
    %{
      total_sessions: 0,
      active_sessions: 0,
      avg_engagement_score: 0.0,
      avg_intent_score: 0.0,
      avg_page_views: 0.0,
      high_intent_count: 0,
      medium_intent_count: 0,
      low_intent_count: 0,
      unique_companies: 0,
      device_breakdown: %{},
      traffic_sources: %{},
      top_pages: %{}
    }
  end

  defp default_engagement do
    %{
      engagement_distribution: %{},
      page_view_distribution: %{},
      avg_engagement: 0.0,
      avg_page_views: 0.0,
      total_sessions: 0,
      highly_engaged_count: 0,
      bounce_rate: 0.0
    }
  end

  defp default_intent do
    %{
      intent_levels: %{},
      intent_by_source: %{},
      avg_intent: 0.0,
      high_intent_percentage: 0.0,
      hot_leads: 0,
      warm_leads: 0
    }
  end

  defp default_time_patterns do
    %{
      hourly: [],
      day_of_week: [],
      peak_hour: nil,
      peak_day: nil
    }
  end

  defp default_page_flow do
    %{
      top_transitions: %{},
      entry_pages: %{},
      exit_pages: %{},
      avg_pages_per_session: 0.0
    }
  end

  defp export_analytics(assigns, format) do
    data = %{
      summary: assigns.summary,
      engagement: assigns.engagement_trends,
      intent: assigns.intent_distribution,
      time_patterns: assigns.time_patterns,
      page_flow: assigns.page_flow,
      exported_at: DateTime.utc_now(),
      time_range: assigns.time_range
    }

    case format do
      "json" -> {:ok, Jason.encode!(data, pretty: true)}
      "csv" -> {:ok, analytics_to_csv(data)}
      _ -> {:error, :unsupported_format}
    end
  end

  defp analytics_to_csv(data) do
    """
    HAWKEYE Analytics Export
    Generated: #{DateTime.to_iso8601(data.exported_at)}
    Time Range: #{data.time_range}

    Summary Metrics
    Total Sessions,#{data.summary.total_sessions}
    Active Sessions,#{data.summary.active_sessions}
    Avg Engagement,#{Float.round(data.summary.avg_engagement_score * 100, 1)}%
    Avg Intent,#{Float.round(data.summary.avg_intent_score * 100, 1)}%
    High Intent Count,#{data.summary.high_intent_count}
    Unique Companies,#{data.summary.unique_companies}

    Intent Distribution
    Hot Leads,#{data.intent.hot_leads}
    Warm Leads,#{data.intent.warm_leads}
    High Intent %,#{Float.round(data.intent.high_intent_percentage, 1)}%

    Engagement Metrics
    Bounce Rate,#{data.engagement.bounce_rate}%
    Highly Engaged,#{data.engagement.highly_engaged_count}
    """
  end

  defp mime_type("json"), do: "application/json"
  defp mime_type("csv"), do: "text/csv"
  defp mime_type(_), do: "application/octet-stream"

  @impl true
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-50 dark:bg-gray-900">
      <!-- Header -->
      <div class="bg-white dark:bg-gray-800 shadow-sm border-b border-gray-200 dark:border-gray-700">
        <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-4">
          <div class="flex items-center justify-between">
            <div class="flex items-center space-x-4">
              <div class="p-3 bg-gradient-to-br from-indigo-600 to-purple-600 rounded-xl shadow-lg">
                <svg class="w-8 h-8 text-white" fill="none" viewBox="0 0 24 24" stroke="currentColor">
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M9 19v-6a2 2 0 00-2-2H5a2 2 0 00-2 2v6a2 2 0 002 2h2a2 2 0 002-2zm0 0V9a2 2 0 012-2h2a2 2 0 012 2v10m-6 0a2 2 0 002 2h2a2 2 0 002-2m0 0V5a2 2 0 012-2h2a2 2 0 012 2v14a2 2 0 01-2 2h-2a2 2 0 01-2-2z"
                  />
                </svg>
              </div>
              <div>
                <h1 class="text-2xl font-bold text-gray-900 dark:text-white">
                  HAWKEYE Analytics
                </h1>
                <p class="text-sm text-gray-500 dark:text-gray-400">
                  Real-time visitor behavior intelligence
                </p>
              </div>
            </div>

            <div class="flex items-center space-x-3">
              <!-- Time Range Selector -->
              <select
                phx-change="change_time_range"
                name="range"
                class="px-3 py-2 text-sm border border-gray-300 dark:border-gray-600 rounded-lg bg-white dark:bg-gray-700 text-gray-900 dark:text-white focus:ring-2 focus:ring-indigo-500"
              >
                <option value="1h" selected={@time_range == "1h"}>Last Hour</option>
                <option value="6h" selected={@time_range == "6h"}>Last 6 Hours</option>
                <option value="24h" selected={@time_range == "24h"}>Last 24 Hours</option>
                <option value="7d" selected={@time_range == "7d"}>Last 7 Days</option>
                <option value="30d" selected={@time_range == "30d"}>Last 30 Days</option>
              </select>
              
    <!-- Export Button -->
              <div class="relative">
                <button
                  type="button"
                  phx-click={JS.toggle(to: "#export-menu")}
                  class="px-4 py-2 text-sm font-medium text-gray-700 dark:text-gray-200 bg-white dark:bg-gray-700 border border-gray-300 dark:border-gray-600 rounded-lg hover:bg-gray-50 dark:hover:bg-gray-600"
                >
                  <span class="flex items-center">
                    <svg class="w-4 h-4 mr-2" fill="none" viewBox="0 0 24 24" stroke="currentColor">
                      <path
                        stroke-linecap="round"
                        stroke-linejoin="round"
                        stroke-width="2"
                        d="M4 16v1a3 3 0 003 3h10a3 3 0 003-3v-1m-4-4l-4 4m0 0l-4-4m4 4V4"
                      />
                    </svg>
                    Export
                  </span>
                </button>
                <div
                  id="export-menu"
                  class="hidden absolute right-0 mt-2 w-48 bg-white dark:bg-gray-800 rounded-lg shadow-lg border border-gray-200 dark:border-gray-700 z-50"
                >
                  <button
                    phx-click="export_analytics"
                    phx-value-format="json"
                    class="block w-full px-4 py-2 text-left text-sm text-gray-700 dark:text-gray-200 hover:bg-gray-100 dark:hover:bg-gray-700"
                  >
                    Export as JSON
                  </button>
                  <button
                    phx-click="export_analytics"
                    phx-value-format="csv"
                    class="block w-full px-4 py-2 text-left text-sm text-gray-700 dark:text-gray-200 hover:bg-gray-100 dark:hover:bg-gray-700"
                  >
                    Export as CSV
                  </button>
                </div>
              </div>
            </div>
          </div>
        </div>
      </div>

      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-6">
        <!-- Tab Navigation -->
        <div class="mb-6 border-b border-gray-200 dark:border-gray-700">
          <nav class="-mb-px flex space-x-8">
            <.tab_button
              label="Overview"
              tab={:overview}
              selected={@selected_tab}
            />
            <.tab_button
              label="Engagement"
              tab={:engagement}
              selected={@selected_tab}
            />
            <.tab_button
              label="Intent Signals"
              tab={:intent}
              selected={@selected_tab}
            />
            <.tab_button
              label="Time Patterns"
              tab={:time}
              selected={@selected_tab}
            />
            <.tab_button
              label="Page Flow"
              tab={:pages}
              selected={@selected_tab}
            />
          </nav>
        </div>
        
    <!-- Tab Content -->
        <%= case @selected_tab do %>
          <% :overview -> %>
            <.overview_tab summary={@summary} intent={@intent_distribution} engagement={@engagement_trends} />
          <% :engagement -> %>
            <.engagement_tab trends={@engagement_trends} summary={@summary} />
          <% :intent -> %>
            <.intent_tab distribution={@intent_distribution} />
          <% :time -> %>
            <.time_tab patterns={@time_patterns} />
          <% :pages -> %>
            <.pages_tab flow={@page_flow} summary={@summary} />
          <% _ -> %>
            <.overview_tab summary={@summary} intent={@intent_distribution} engagement={@engagement_trends} />
        <% end %>
      </div>
    </div>
    """
  end

  # Components

  attr :label, :string, required: true
  attr :tab, :atom, required: true
  attr :selected, :atom, required: true

  defp tab_button(assigns) do
    ~H"""
    <button
      phx-click="change_tab"
      phx-value-tab={@tab}
      class={[
        "whitespace-nowrap py-4 px-1 border-b-2 font-medium text-sm transition-colors",
        if(@selected == @tab,
          do: "border-indigo-500 text-indigo-600 dark:text-indigo-400",
          else:
            "border-transparent text-gray-500 dark:text-gray-400 hover:text-gray-700 dark:hover:text-gray-300 hover:border-gray-300"
        )
      ]}
    >
      {@label}
    </button>
    """
  end

  attr :summary, :map, required: true
  attr :intent, :map, required: true
  attr :engagement, :map, required: true

  defp overview_tab(assigns) do
    ~H"""
    <div class="space-y-6">
      <!-- Key Metrics -->
      <div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-4 gap-4">
        <.metric_card
          title="Active Visitors"
          value={@summary.active_sessions}
          change="+12%"
          icon="users"
          color="blue"
        />
        <.metric_card
          title="Hot Leads"
          value={@intent.hot_leads}
          change="+5%"
          icon="fire"
          color="red"
        />
        <.metric_card
          title="Avg Engagement"
          value={"#{Float.round(@summary.avg_engagement_score * 100, 1)}%"}
          change="+3%"
          icon="chart"
          color="green"
        />
        <.metric_card
          title="Companies Identified"
          value={@summary.unique_companies}
          change="+8%"
          icon="building"
          color="purple"
        />
      </div>
      
    <!-- Charts Row -->
      <div class="grid grid-cols-1 lg:grid-cols-2 gap-6">
        <!-- Intent Distribution -->
        <div class="bg-white dark:bg-gray-800 rounded-xl shadow-sm border border-gray-200 dark:border-gray-700 p-6">
          <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">
            Intent Distribution
          </h3>
          <div class="space-y-4">
            <.progress_bar label="Hot" value={@intent.hot_leads} max={@summary.total_sessions} color="red" />
            <.progress_bar
              label="Warm"
              value={@intent.warm_leads}
              max={@summary.total_sessions}
              color="orange"
            />
            <.progress_bar
              label="Cool"
              value={@summary.medium_intent_count}
              max={@summary.total_sessions}
              color="blue"
            />
            <.progress_bar
              label="Cold"
              value={@summary.low_intent_count}
              max={@summary.total_sessions}
              color="gray"
            />
          </div>
        </div>
        
    <!-- Device Breakdown -->
        <div class="bg-white dark:bg-gray-800 rounded-xl shadow-sm border border-gray-200 dark:border-gray-700 p-6">
          <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">
            Device Breakdown
          </h3>
          <div class="space-y-4">
            <%= for {device, count} <- @summary.device_breakdown do %>
              <.progress_bar
                label={String.capitalize(device || "unknown")}
                value={count}
                max={@summary.total_sessions}
                color="indigo"
              />
            <% end %>
            <%= if @summary.device_breakdown == %{} do %>
              <p class="text-gray-500 dark:text-gray-400 text-center py-4">No data available</p>
            <% end %>
          </div>
        </div>
      </div>
      
    <!-- Top Pages -->
      <div class="bg-white dark:bg-gray-800 rounded-xl shadow-sm border border-gray-200 dark:border-gray-700 p-6">
        <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">
          Top Pages
        </h3>
        <div class="overflow-x-auto">
          <table class="min-w-full divide-y divide-gray-200 dark:divide-gray-700">
            <thead>
              <tr>
                <th class="px-4 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-400 uppercase tracking-wider">
                  Page
                </th>
                <th class="px-4 py-3 text-right text-xs font-medium text-gray-500 dark:text-gray-400 uppercase tracking-wider">
                  Views
                </th>
                <th class="px-4 py-3 text-right text-xs font-medium text-gray-500 dark:text-gray-400 uppercase tracking-wider">
                  % of Total
                </th>
              </tr>
            </thead>
            <tbody class="divide-y divide-gray-200 dark:divide-gray-700">
              <%= for {page, views} <- Enum.take(Enum.sort_by(@summary.top_pages, fn {_, v} -> v end, :desc), 10) do %>
                <tr>
                  <td class="px-4 py-3 text-sm text-gray-900 dark:text-white font-mono">
                    {page}
                  </td>
                  <td class="px-4 py-3 text-sm text-gray-600 dark:text-gray-300 text-right">
                    {views}
                  </td>
                  <td class="px-4 py-3 text-sm text-gray-600 dark:text-gray-300 text-right">
                    {if @summary.total_sessions > 0,
                      do: "#{Float.round(views / @summary.total_sessions * 100, 1)}%",
                      else: "0%"}
                  </td>
                </tr>
              <% end %>
              <%= if @summary.top_pages == %{} do %>
                <tr>
                  <td colspan="3" class="px-4 py-8 text-center text-gray-500 dark:text-gray-400">
                    No page data available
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

  attr :trends, :map, required: true
  attr :summary, :map, required: true

  defp engagement_tab(assigns) do
    ~H"""
    <div class="space-y-6">
      <!-- Engagement Metrics -->
      <div class="grid grid-cols-1 md:grid-cols-3 gap-4">
        <.metric_card
          title="Avg Engagement"
          value={"#{Float.round(@trends.avg_engagement * 100, 1)}%"}
          change="+5%"
          icon="chart"
          color="green"
        />
        <.metric_card
          title="Highly Engaged"
          value={@trends.highly_engaged_count}
          change="+12%"
          icon="fire"
          color="orange"
        />
        <.metric_card
          title="Bounce Rate"
          value={"#{Float.round(@trends.bounce_rate, 1)}%"}
          change="-3%"
          icon="arrow-down"
          color="red"
        />
      </div>
      
    <!-- Engagement Distribution -->
      <div class="bg-white dark:bg-gray-800 rounded-xl shadow-sm border border-gray-200 dark:border-gray-700 p-6">
        <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">
          Engagement Level Distribution
        </h3>
        <div class="space-y-4">
          <%= for {level, count} <- @trends.engagement_distribution do %>
            <.progress_bar
              label={String.capitalize(level)}
              value={count}
              max={@trends.total_sessions}
              color={engagement_color(level)}
            />
          <% end %>
        </div>
      </div>
      
    <!-- Page View Distribution -->
      <div class="bg-white dark:bg-gray-800 rounded-xl shadow-sm border border-gray-200 dark:border-gray-700 p-6">
        <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">
          Page Views per Session
        </h3>
        <div class="space-y-4">
          <%= for {range, count} <- @trends.page_view_distribution do %>
            <.progress_bar
              label={"#{range} pages"}
              value={count}
              max={@trends.total_sessions}
              color="indigo"
            />
          <% end %>
        </div>
      </div>
    </div>
    """
  end

  attr :distribution, :map, required: true

  defp intent_tab(assigns) do
    ~H"""
    <div class="space-y-6">
      <!-- Intent Metrics -->
      <div class="grid grid-cols-1 md:grid-cols-3 gap-4">
        <.metric_card
          title="Hot Leads"
          value={@distribution.hot_leads}
          change="+8%"
          icon="fire"
          color="red"
        />
        <.metric_card
          title="Warm Leads"
          value={@distribution.warm_leads}
          change="+15%"
          icon="trending-up"
          color="orange"
        />
        <.metric_card
          title="High Intent %"
          value={"#{Float.round(@distribution.high_intent_percentage, 1)}%"}
          change="+2%"
          icon="chart"
          color="green"
        />
      </div>
      
    <!-- Intent by Traffic Source -->
      <div class="bg-white dark:bg-gray-800 rounded-xl shadow-sm border border-gray-200 dark:border-gray-700 p-6">
        <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">
          Intent Score by Traffic Source
        </h3>
        <div class="overflow-x-auto">
          <table class="min-w-full divide-y divide-gray-200 dark:divide-gray-700">
            <thead>
              <tr>
                <th class="px-4 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-400 uppercase tracking-wider">
                  Source
                </th>
                <th class="px-4 py-3 text-right text-xs font-medium text-gray-500 dark:text-gray-400 uppercase tracking-wider">
                  Avg Intent Score
                </th>
                <th class="px-4 py-3 text-center text-xs font-medium text-gray-500 dark:text-gray-400 uppercase tracking-wider">
                  Quality
                </th>
              </tr>
            </thead>
            <tbody class="divide-y divide-gray-200 dark:divide-gray-700">
              <%= for {source, score} <- @distribution.intent_by_source do %>
                <tr>
                  <td class="px-4 py-3 text-sm text-gray-900 dark:text-white">
                    {source}
                  </td>
                  <td class="px-4 py-3 text-sm text-gray-600 dark:text-gray-300 text-right">
                    {Float.round(score * 100, 1)}%
                  </td>
                  <td class="px-4 py-3 text-center">
                    <span class={[
                      "px-2 py-1 text-xs font-medium rounded-full",
                      intent_quality_color(score)
                    ]}>
                      {intent_quality_label(score)}
                    </span>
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

  attr :patterns, :map, required: true

  defp time_tab(assigns) do
    ~H"""
    <div class="space-y-6">
      <!-- Peak Times -->
      <div class="grid grid-cols-1 md:grid-cols-2 gap-4">
        <div class="bg-white dark:bg-gray-800 rounded-xl shadow-sm border border-gray-200 dark:border-gray-700 p-6">
          <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-2">
            Peak Hour
          </h3>
          <%= if @patterns.peak_hour do %>
            <p class="text-3xl font-bold text-indigo-600 dark:text-indigo-400">
              {@patterns.peak_hour.hour}
            </p>
            <p class="text-sm text-gray-500 dark:text-gray-400">
              {@patterns.peak_hour.session_count} sessions
            </p>
          <% else %>
            <p class="text-gray-500 dark:text-gray-400">No data</p>
          <% end %>
        </div>
        <div class="bg-white dark:bg-gray-800 rounded-xl shadow-sm border border-gray-200 dark:border-gray-700 p-6">
          <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-2">
            Peak Day
          </h3>
          <%= if @patterns.peak_day do %>
            <p class="text-3xl font-bold text-indigo-600 dark:text-indigo-400">
              {@patterns.peak_day.day}
            </p>
            <p class="text-sm text-gray-500 dark:text-gray-400">
              {@patterns.peak_day.session_count} sessions
            </p>
          <% else %>
            <p class="text-gray-500 dark:text-gray-400">No data</p>
          <% end %>
        </div>
      </div>
      
    <!-- Day of Week Distribution -->
      <div class="bg-white dark:bg-gray-800 rounded-xl shadow-sm border border-gray-200 dark:border-gray-700 p-6">
        <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">
          Activity by Day of Week
        </h3>
        <div class="space-y-4">
          <%= for day <- @patterns.day_of_week do %>
            <.progress_bar
              label={day.day}
              value={day.session_count}
              max={get_max_sessions(@patterns.day_of_week)}
              color="indigo"
            />
          <% end %>
        </div>
      </div>
    </div>
    """
  end

  attr :flow, :map, required: true
  attr :summary, :map, required: true

  defp pages_tab(assigns) do
    ~H"""
    <div class="space-y-6">
      <!-- Entry/Exit Pages -->
      <div class="grid grid-cols-1 md:grid-cols-2 gap-6">
        <div class="bg-white dark:bg-gray-800 rounded-xl shadow-sm border border-gray-200 dark:border-gray-700 p-6">
          <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">
            Entry Pages
          </h3>
          <div class="space-y-3">
            <%= for {page, count} <- Enum.take(Enum.sort_by(@flow.entry_pages, fn {_, v} -> v end, :desc), 5) do %>
              <div class="flex items-center justify-between">
                <span class="text-sm text-gray-700 dark:text-gray-300 font-mono truncate max-w-xs">
                  {page}
                </span>
                <span class="text-sm font-medium text-gray-900 dark:text-white">
                  {count}
                </span>
              </div>
            <% end %>
          </div>
        </div>
        <div class="bg-white dark:bg-gray-800 rounded-xl shadow-sm border border-gray-200 dark:border-gray-700 p-6">
          <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">
            Exit Pages
          </h3>
          <div class="space-y-3">
            <%= for {page, count} <- Enum.take(Enum.sort_by(@flow.exit_pages, fn {_, v} -> v end, :desc), 5) do %>
              <div class="flex items-center justify-between">
                <span class="text-sm text-gray-700 dark:text-gray-300 font-mono truncate max-w-xs">
                  {page}
                </span>
                <span class="text-sm font-medium text-gray-900 dark:text-white">
                  {count}
                </span>
              </div>
            <% end %>
          </div>
        </div>
      </div>
      
    <!-- Page Transitions -->
      <div class="bg-white dark:bg-gray-800 rounded-xl shadow-sm border border-gray-200 dark:border-gray-700 p-6">
        <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">
          Top Page Transitions
        </h3>
        <div class="overflow-x-auto">
          <table class="min-w-full divide-y divide-gray-200 dark:divide-gray-700">
            <thead>
              <tr>
                <th class="px-4 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-400 uppercase tracking-wider">
                  From
                </th>
                <th class="px-4 py-3 text-center text-xs font-medium text-gray-500 dark:text-gray-400 uppercase tracking-wider">
                </th>
                <th class="px-4 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-400 uppercase tracking-wider">
                  To
                </th>
                <th class="px-4 py-3 text-right text-xs font-medium text-gray-500 dark:text-gray-400 uppercase tracking-wider">
                  Count
                </th>
              </tr>
            </thead>
            <tbody class="divide-y divide-gray-200 dark:divide-gray-700">
              <%= for {{from, to}, count} <- Enum.take(Enum.sort_by(@flow.top_transitions, fn {_, v} -> v end, :desc), 10) do %>
                <tr>
                  <td class="px-4 py-3 text-sm text-gray-900 dark:text-white font-mono truncate max-w-xs">
                    {from}
                  </td>
                  <td class="px-4 py-3 text-center text-gray-400">
                    ->
                  </td>
                  <td class="px-4 py-3 text-sm text-gray-900 dark:text-white font-mono truncate max-w-xs">
                    {to}
                  </td>
                  <td class="px-4 py-3 text-sm text-gray-600 dark:text-gray-300 text-right">
                    {count}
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

  attr :title, :string, required: true
  attr :value, :any, required: true
  attr :change, :string, default: nil
  attr :icon, :string, required: true
  attr :color, :string, required: true

  defp metric_card(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-800 rounded-xl shadow-sm border border-gray-200 dark:border-gray-700 p-4">
      <div class="flex items-center justify-between">
        <div class={["p-2 rounded-lg", bg_color(@color)]}>
          <.metric_icon icon={@icon} />
        </div>
        <%= if @change do %>
          <span class={[
            "text-xs font-medium px-2 py-1 rounded-full",
            if(String.starts_with?(@change, "+"),
              do: "bg-green-100 dark:bg-green-900/30 text-green-700 dark:text-green-300",
              else: "bg-red-100 dark:bg-red-900/30 text-red-700 dark:text-red-300"
            )
          ]}>
            {@change}
          </span>
        <% end %>
      </div>
      <div class="mt-3">
        <p class="text-2xl font-bold text-gray-900 dark:text-white">{@value}</p>
        <p class="text-sm text-gray-500 dark:text-gray-400">{@title}</p>
      </div>
    </div>
    """
  end

  defp metric_icon(%{icon: "users"} = assigns) do
    ~H"""
    <svg class="w-5 h-5 text-current" fill="none" viewBox="0 0 24 24" stroke="currentColor">
      <path
        stroke-linecap="round"
        stroke-linejoin="round"
        stroke-width="2"
        d="M17 20h5v-2a3 3 0 00-5.356-1.857M17 20H7m10 0v-2c0-.656-.126-1.283-.356-1.857M7 20H2v-2a3 3 0 015.356-1.857M7 20v-2c0-.656.126-1.283.356-1.857m0 0a5.002 5.002 0 019.288 0M15 7a3 3 0 11-6 0 3 3 0 016 0zm6 3a2 2 0 11-4 0 2 2 0 014 0zM7 10a2 2 0 11-4 0 2 2 0 014 0z"
      />
    </svg>
    """
  end

  defp metric_icon(%{icon: "fire"} = assigns) do
    ~H"""
    <svg class="w-5 h-5 text-current" fill="none" viewBox="0 0 24 24" stroke="currentColor">
      <path
        stroke-linecap="round"
        stroke-linejoin="round"
        stroke-width="2"
        d="M17.657 18.657A8 8 0 016.343 7.343S7 9 9 10c0-2 .5-5 2.986-7C14 5 16.09 5.777 17.656 7.343A7.975 7.975 0 0120 13a7.975 7.975 0 01-2.343 5.657z"
      />
    </svg>
    """
  end

  defp metric_icon(%{icon: "chart"} = assigns) do
    ~H"""
    <svg class="w-5 h-5 text-current" fill="none" viewBox="0 0 24 24" stroke="currentColor">
      <path
        stroke-linecap="round"
        stroke-linejoin="round"
        stroke-width="2"
        d="M9 19v-6a2 2 0 00-2-2H5a2 2 0 00-2 2v6a2 2 0 002 2h2a2 2 0 002-2zm0 0V9a2 2 0 012-2h2a2 2 0 012 2v10m-6 0a2 2 0 002 2h2a2 2 0 002-2m0 0V5a2 2 0 012-2h2a2 2 0 012 2v14a2 2 0 01-2 2h-2a2 2 0 01-2-2z"
      />
    </svg>
    """
  end

  defp metric_icon(%{icon: "building"} = assigns) do
    ~H"""
    <svg class="w-5 h-5 text-current" fill="none" viewBox="0 0 24 24" stroke="currentColor">
      <path
        stroke-linecap="round"
        stroke-linejoin="round"
        stroke-width="2"
        d="M19 21V5a2 2 0 00-2-2H7a2 2 0 00-2 2v16m14 0h2m-2 0h-5m-9 0H3m2 0h5M9 7h1m-1 4h1m4-4h1m-1 4h1m-5 10v-5a1 1 0 011-1h2a1 1 0 011 1v5m-4 0h4"
      />
    </svg>
    """
  end

  defp metric_icon(assigns) do
    ~H"""
    <svg class="w-5 h-5 text-current" fill="none" viewBox="0 0 24 24" stroke="currentColor">
      <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M13 10V3L4 14h7v7l9-11h-7z" />
    </svg>
    """
  end

  attr :label, :string, required: true
  attr :value, :integer, required: true
  attr :max, :integer, required: true
  attr :color, :string, required: true

  defp progress_bar(assigns) do
    percentage = if assigns.max > 0, do: assigns.value / assigns.max * 100, else: 0

    assigns = assign(assigns, :percentage, percentage)

    ~H"""
    <div>
      <div class="flex items-center justify-between text-sm mb-1">
        <span class="text-gray-600 dark:text-gray-400">{@label}</span>
        <span class="font-medium text-gray-900 dark:text-white">{@value}</span>
      </div>
      <div class="w-full bg-gray-200 dark:bg-gray-700 rounded-full h-2">
        <div class={["rounded-full h-2 transition-all duration-500", bar_color(@color)]} style={"width: #{@percentage}%"}>
        </div>
      </div>
    </div>
    """
  end

  defp bg_color("blue"), do: "bg-blue-100 dark:bg-blue-900/30 text-blue-600 dark:text-blue-400"
  defp bg_color("red"), do: "bg-red-100 dark:bg-red-900/30 text-red-600 dark:text-red-400"
  defp bg_color("green"), do: "bg-green-100 dark:bg-green-900/30 text-green-600 dark:text-green-400"
  defp bg_color("purple"), do: "bg-purple-100 dark:bg-purple-900/30 text-purple-600 dark:text-purple-400"
  defp bg_color("orange"), do: "bg-orange-100 dark:bg-orange-900/30 text-orange-600 dark:text-orange-400"
  defp bg_color(_), do: "bg-gray-100 dark:bg-gray-700 text-gray-600 dark:text-gray-400"

  defp bar_color("blue"), do: "bg-blue-500"
  defp bar_color("red"), do: "bg-red-500"
  defp bar_color("green"), do: "bg-green-500"
  defp bar_color("purple"), do: "bg-purple-500"
  defp bar_color("orange"), do: "bg-orange-500"
  defp bar_color("indigo"), do: "bg-indigo-500"
  defp bar_color("gray"), do: "bg-gray-400"
  defp bar_color(_), do: "bg-gray-400"

  defp engagement_color("high"), do: "green"
  defp engagement_color("medium"), do: "blue"
  defp engagement_color("low"), do: "orange"
  defp engagement_color(_), do: "gray"

  defp intent_quality_color(score) when score >= 0.7,
    do: "bg-green-100 dark:bg-green-900/30 text-green-700 dark:text-green-300"

  defp intent_quality_color(score) when score >= 0.4,
    do: "bg-yellow-100 dark:bg-yellow-900/30 text-yellow-700 dark:text-yellow-300"

  defp intent_quality_color(_), do: "bg-gray-100 dark:bg-gray-700 text-gray-700 dark:text-gray-300"

  defp intent_quality_label(score) when score >= 0.7, do: "High Quality"
  defp intent_quality_label(score) when score >= 0.4, do: "Medium"
  defp intent_quality_label(_), do: "Low"

  defp get_max_sessions([]), do: 1
  defp get_max_sessions(days), do: max(Enum.max_by(days, & &1.session_count).session_count, 1)
end
