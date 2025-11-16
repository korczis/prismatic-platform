defmodule PrismaticWeb.SocialIntelligenceLive do
  @moduledoc """
  Social Intelligence Dashboard - Real-time social media monitoring and analysis.

  Provides comprehensive social intelligence capabilities:
  - Real-time profile monitoring across platforms
  - Network relationship visualization
  - Activity timeline with Chart.js
  - Intelligence alerts and notifications
  - Cross-platform correlation analysis

  ## Features
  - Facebook profile and page monitoring
  - Network graph visualization
  - Engagement metrics tracking
  - Activity heatmaps
  - Investigation workflow integration
  """

  use PrismaticWeb, :live_view

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    if connected?(socket) do
      # Subscribe to real-time social intelligence updates
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "social_intelligence")

      # Schedule periodic metric updates
      schedule_metrics_update()
    end

    {:ok,
     socket
     |> assign(:page_title, "Social Intelligence")
     |> assign(:current_page, :social_intelligence)
     |> assign(:active_tab, "overview")
     |> assign(:search_query, "")
     |> assign(:time_range, "24h")
     |> load_dashboard_data()}
  end

  @impl true
  @spec handle_params(term(), term(), term()) :: term()
  def handle_params(params, _url, socket) do
    active_tab = Map.get(params, "tab", "overview")

    {:noreply,
     socket
     |> assign(:active_tab, active_tab)
     |> maybe_load_tab_data(active_tab)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("change_tab", %{"tab" => tab}, socket) do
    {:noreply, push_patch(socket, to: ~p"/osint/social?tab=#{tab}")}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("update_time_range", %{"range" => range}, socket) do
    {:noreply,
     socket
     |> assign(:time_range, range)
     |> load_dashboard_data()
     |> put_flash(:info, "Time range updated to #{range}")}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("search", %{"query" => query}, socket) do
    {:noreply,
     socket
     |> assign(:search_query, query)
     |> perform_search(query)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("refresh", _params, socket) do
    {:noreply,
     socket
     |> load_dashboard_data()
     |> put_flash(:info, "Dashboard refreshed")}
  end

  @impl true
  def handle_info(:update_metrics, socket) do
    schedule_metrics_update()

    # Generate real-time data for charts
    activity_data = generate_activity_timeline_data()
    engagement_data = generate_engagement_metrics_data()
    network_data = generate_network_graph_data()

    # Push to Chart.js hooks
    socket =
      socket
      |> push_event("update_activity_timeline", %{data: activity_data})
      |> push_event("update_engagement_metrics", %{data: engagement_data})
      |> push_event("update_network_graph", %{data: network_data})

    {:noreply, socket}
  end

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-50 dark:bg-gray-900">
      <!-- Header Section -->
      <div class="bg-white dark:bg-gray-800 shadow-sm border-b border-gray-200 dark:border-gray-700">
        <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-6">
          <div class="flex items-center justify-between">
            <div>
              <h1 class="text-3xl font-bold text-gray-900 dark:text-white">
                Social Intelligence Dashboard
              </h1>
              <p class="mt-2 text-sm text-gray-600 dark:text-gray-400">
                Real-time social media monitoring and network analysis
              </p>
            </div>

            <div class="flex items-center gap-4">
              <!-- Time Range Selector -->
              <div class="relative">
                <select
                  phx-change="update_time_range"
                  name="range"
                  class="block w-full px-4 py-2 pr-10 text-sm border-gray-300 dark:border-gray-600 rounded-lg bg-white dark:bg-gray-700 text-gray-900 dark:text-white focus:ring-2 focus:ring-indigo-500 focus:border-indigo-500"
                >
                  <option value="1h" selected={@time_range == "1h"}>Last Hour</option>
                  <option value="6h" selected={@time_range == "6h"}>Last 6 Hours</option>
                  <option value="24h" selected={@time_range == "24h"}>Last 24 Hours</option>
                  <option value="7d" selected={@time_range == "7d"}>Last 7 Days</option>
                  <option value="30d" selected={@time_range == "30d"}>Last 30 Days</option>
                </select>
              </div>
              
    <!-- Refresh Button -->
              <button
                phx-click="refresh"
                type="button"
                class="inline-flex items-center px-4 py-2 border border-transparent text-sm font-medium rounded-lg shadow-sm text-white bg-indigo-600 hover:bg-indigo-700 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-indigo-500 transition-all duration-200"
              >
                <svg class="h-5 w-5 mr-2" fill="none" viewBox="0 0 24 24" stroke="currentColor">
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
          
    <!-- Search Bar -->
          <div class="mt-6">
            <form phx-submit="search" class="max-w-2xl">
              <div class="relative">
                <div class="absolute inset-y-0 left-0 pl-3 flex items-center pointer-events-none">
                  <svg
                    class="h-5 w-5 text-gray-400"
                    fill="none"
                    viewBox="0 0 24 24"
                    stroke="currentColor"
                  >
                    <path
                      stroke-linecap="round"
                      stroke-linejoin="round"
                      stroke-width="2"
                      d="M21 21l-6-6m2-5a7 7 0 11-14 0 7 7 0 0114 0z"
                    />
                  </svg>
                </div>
                <input
                  type="search"
                  name="query"
                  value={@search_query}
                  placeholder="Search profiles, pages, or keywords..."
                  class="block w-full pl-10 pr-3 py-3 border border-gray-300 dark:border-gray-600 rounded-lg bg-white dark:bg-gray-700 text-gray-900 dark:text-white placeholder-gray-500 dark:placeholder-gray-400 focus:ring-2 focus:ring-indigo-500 focus:border-indigo-500 sm:text-sm"
                />
              </div>
            </form>
          </div>
        </div>
      </div>
      
    <!-- Tab Navigation -->
      <div class="bg-white dark:bg-gray-800 border-b border-gray-200 dark:border-gray-700">
        <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8">
          <nav class="flex space-x-8" aria-label="Tabs">
            <.tab_button
              label="Overview"
              tab="overview"
              active_tab={@active_tab}
              icon="chart-bar"
            />
            <.tab_button
              label="Facebook"
              tab="facebook"
              active_tab={@active_tab}
              icon="users"
            />
            <.tab_button
              label="Network Graph"
              tab="network"
              active_tab={@active_tab}
              icon="share"
            />
            <.tab_button
              label="Timeline"
              tab="timeline"
              active_tab={@active_tab}
              icon="clock"
            />
            <.tab_button
              label="Alerts"
              tab="alerts"
              active_tab={@active_tab}
              icon="bell"
              badge={length(@dashboard_data.alerts)}
            />
          </nav>
        </div>
      </div>
      
    <!-- Main Content -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-8">
        <%= case @active_tab do %>
          <% "overview" -> %>
            <.overview_tab dashboard_data={@dashboard_data} />
          <% "facebook" -> %>
            <.facebook_tab facebook_data={@dashboard_data.facebook} />
          <% "network" -> %>
            <.network_tab network_data={@dashboard_data.network} />
          <% "timeline" -> %>
            <.timeline_tab timeline_data={@dashboard_data.timeline} />
          <% "alerts" -> %>
            <.alerts_tab alerts={@dashboard_data.alerts} />
          <% _ -> %>
            <.overview_tab dashboard_data={@dashboard_data} />
        <% end %>
      </div>
    </div>
    """
  end

  # Tab button component
  defp tab_button(assigns) do
    ~H"""
    <button
      phx-click="change_tab"
      phx-value-tab={@tab}
      class={[
        "group inline-flex items-center py-4 px-1 border-b-2 font-medium text-sm transition-all duration-200",
        if(@active_tab == @tab,
          do: "border-indigo-500 text-indigo-600 dark:text-indigo-400",
          else:
            "border-transparent text-gray-500 dark:text-gray-400 hover:text-gray-700 dark:hover:text-gray-300 hover:border-gray-300 dark:hover:border-gray-600"
        )
      ]}
    >
      <svg
        class={[
          "mr-2 h-5 w-5",
          if(@active_tab == @tab,
            do: "text-indigo-500 dark:text-indigo-400",
            else: "text-gray-400 dark:text-gray-500 group-hover:text-gray-500 dark:group-hover:text-gray-400"
          )
        ]}
        fill="none"
        viewBox="0 0 24 24"
        stroke="currentColor"
      >
        <%= case @icon do %>
          <% "chart-bar" -> %>
            <path
              stroke-linecap="round"
              stroke-linejoin="round"
              stroke-width="2"
              d="M9 19v-6a2 2 0 00-2-2H5a2 2 0 00-2 2v6a2 2 0 002 2h2a2 2 0 002-2zm0 0V9a2 2 0 012-2h2a2 2 0 012 2v10m-6 0a2 2 0 002 2h2a2 2 0 002-2m0 0V5a2 2 0 012-2h2a2 2 0 012 2v14a2 2 0 01-2 2h-2a2 2 0 01-2-2z"
            />
          <% "users" -> %>
            <path
              stroke-linecap="round"
              stroke-linejoin="round"
              stroke-width="2"
              d="M12 4.354a4 4 0 110 5.292M15 21H3v-1a6 6 0 0112 0v1zm0 0h6v-1a6 6 0 00-9-5.197M13 7a4 4 0 11-8 0 4 4 0 018 0z"
            />
          <% "share" -> %>
            <path
              stroke-linecap="round"
              stroke-linejoin="round"
              stroke-width="2"
              d="M8.684 13.342C8.886 12.938 9 12.482 9 12c0-.482-.114-.938-.316-1.342m0 2.684a3 3 0 110-2.684m0 2.684l6.632 3.316m-6.632-6l6.632-3.316m0 0a3 3 0 105.367-2.684 3 3 0 00-5.367 2.684zm0 9.316a3 3 0 105.368 2.684 3 3 0 00-5.368-2.684z"
            />
          <% "clock" -> %>
            <path
              stroke-linecap="round"
              stroke-linejoin="round"
              stroke-width="2"
              d="M12 8v4l3 3m6-3a9 9 0 11-18 0 9 9 0 0118 0z"
            />
          <% "bell" -> %>
            <path
              stroke-linecap="round"
              stroke-linejoin="round"
              stroke-width="2"
              d="M15 17h5l-1.405-1.405A2.032 2.032 0 0118 14.158V11a6.002 6.002 0 00-4-5.659V5a2 2 0 10-4 0v.341C7.67 6.165 6 8.388 6 11v3.159c0 .538-.214 1.055-.595 1.436L4 17h5m6 0v1a3 3 0 11-6 0v-1m6 0H9"
            />
        <% end %>
      </svg>
      <span>{@label}</span>
      <%= if Map.get(assigns, :badge) do %>
        <span class="ml-2 inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium bg-red-100 dark:bg-red-900/30 text-red-800 dark:text-red-300">
          {@badge}
        </span>
      <% end %>
    </button>
    """
  end

  # Overview tab content
  defp overview_tab(assigns) do
    ~H"""
    <div class="space-y-6">
      <!-- Key Metrics Cards -->
      <div class="grid grid-cols-1 gap-6 sm:grid-cols-2 lg:grid-cols-4">
        <.metric_card
          title="Active Profiles"
          value={@dashboard_data.metrics.active_profiles}
          change="+12%"
          trend="up"
          icon="users"
        />
        <.metric_card
          title="Network Connections"
          value={@dashboard_data.metrics.network_connections}
          change="+8%"
          trend="up"
          icon="share"
        />
        <.metric_card
          title="Recent Activity"
          value={@dashboard_data.metrics.recent_activity}
          change="+24%"
          trend="up"
          icon="chart-bar"
        />
        <.metric_card
          title="Intelligence Alerts"
          value={@dashboard_data.metrics.alerts_count}
          change="-15%"
          trend="down"
          icon="bell"
        />
      </div>
      
    <!-- Activity Timeline Chart -->
      <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700 p-6">
        <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">
          Activity Timeline
        </h3>
        <div
          id="activity-timeline-chart"
          phx-hook="ActivityTimelineChart"
          class="h-80"
          data-initial={Jason.encode!(%{labels: [], data: []})}
        >
        </div>
      </div>
      
    <!-- Engagement Metrics Chart -->
      <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700 p-6">
        <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">
          Engagement Metrics
        </h3>
        <div
          id="engagement-metrics-chart"
          phx-hook="EngagementMetricsChart"
          class="h-80"
          data-initial={Jason.encode!(%{labels: [], datasets: []})}
        >
        </div>
      </div>
      
    <!-- Recent Discoveries -->
      <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700 p-6">
        <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">
          Recent Discoveries
        </h3>
        <div class="space-y-4">
          <%= for discovery <- @dashboard_data.recent_discoveries do %>
            <.discovery_card discovery={discovery} />
          <% end %>
        </div>
      </div>
    </div>
    """
  end

  # Facebook tab content (placeholder - will link to dedicated live view)
  defp facebook_tab(assigns) do
    ~H"""
    <div class="space-y-6">
      <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700 p-8 text-center">
        <svg
          class="mx-auto h-12 w-12 text-indigo-500"
          fill="none"
          viewBox="0 0 24 24"
          stroke="currentColor"
        >
          <path
            stroke-linecap="round"
            stroke-linejoin="round"
            stroke-width="2"
            d="M12 4.354a4 4 0 110 5.292M15 21H3v-1a6 6 0 0112 0v1zm0 0h6v-1a6 6 0 00-9-5.197M13 7a4 4 0 11-8 0 4 4 0 018 0z"
          />
        </svg>
        <h3 class="mt-4 text-xl font-semibold text-gray-900 dark:text-white">
          Facebook Intelligence
        </h3>
        <p class="mt-2 text-sm text-gray-600 dark:text-gray-400">
          Detailed Facebook profile and page analysis
        </p>
        <div class="mt-6">
          <.link
            navigate="/osint/social/facebook"
            class="inline-flex items-center px-6 py-3 border border-transparent text-base font-medium rounded-lg shadow-sm text-white bg-indigo-600 hover:bg-indigo-700 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-indigo-500 transition-all duration-200"
          >
            View Facebook Dashboard
            <svg
              class="ml-2 -mr-1 h-5 w-5"
              fill="none"
              viewBox="0 0 24 24"
              stroke="currentColor"
            >
              <path
                stroke-linecap="round"
                stroke-linejoin="round"
                stroke-width="2"
                d="M13 7l5 5m0 0l-5 5m5-5H6"
              />
            </svg>
          </.link>
        </div>
      </div>
    </div>
    """
  end

  # Network tab content (placeholder)
  defp network_tab(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700 p-6">
      <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">Network Graph</h3>
      <div
        id="network-graph-chart"
        phx-hook="NetworkGraphChart"
        class="h-96"
        data-initial={Jason.encode!(%{nodes: [], edges: []})}
      >
      </div>
    </div>
    """
  end

  # Timeline tab content (placeholder)
  defp timeline_tab(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700 p-6">
      <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">
        Activity Timeline
      </h3>
      <div class="space-y-4">
        <%= for event <- @timeline_data do %>
          <.timeline_event event={event} />
        <% end %>
      </div>
    </div>
    """
  end

  # Alerts tab content
  defp alerts_tab(assigns) do
    ~H"""
    <div class="space-y-4">
      <%= for alert <- @alerts do %>
        <.alert_card alert={alert} />
      <% end %>
      <%= if @alerts == [] do %>
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700 p-8 text-center">
          <svg
            class="mx-auto h-12 w-12 text-gray-400"
            fill="none"
            viewBox="0 0 24 24"
            stroke="currentColor"
          >
            <path
              stroke-linecap="round"
              stroke-linejoin="round"
              stroke-width="2"
              d="M9 12l2 2 4-4m6 2a9 9 0 11-18 0 9 9 0 0118 0z"
            />
          </svg>
          <p class="mt-4 text-sm text-gray-600 dark:text-gray-400">No active alerts</p>
        </div>
      <% end %>
    </div>
    """
  end

  # Helper components
  defp metric_card(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-800 overflow-hidden rounded-lg shadow-sm border border-gray-200 dark:border-gray-700">
      <div class="p-5">
        <div class="flex items-center">
          <div class="flex-shrink-0">
            <div class="flex items-center justify-center h-12 w-12 rounded-md bg-indigo-500 text-white">
              <svg class="h-6 w-6" fill="none" viewBox="0 0 24 24" stroke="currentColor">
                <%= case @icon do %>
                  <% "users" -> %>
                    <path
                      stroke-linecap="round"
                      stroke-linejoin="round"
                      stroke-width="2"
                      d="M12 4.354a4 4 0 110 5.292M15 21H3v-1a6 6 0 0112 0v1zm0 0h6v-1a6 6 0 00-9-5.197M13 7a4 4 0 11-8 0 4 4 0 018 0z"
                    />
                  <% "share" -> %>
                    <path
                      stroke-linecap="round"
                      stroke-linejoin="round"
                      stroke-width="2"
                      d="M8.684 13.342C8.886 12.938 9 12.482 9 12c0-.482-.114-.938-.316-1.342m0 2.684a3 3 0 110-2.684m0 2.684l6.632 3.316m-6.632-6l6.632-3.316m0 0a3 3 0 105.367-2.684 3 3 0 00-5.367 2.684zm0 9.316a3 3 0 105.368 2.684 3 3 0 00-5.368-2.684z"
                    />
                  <% "chart-bar" -> %>
                    <path
                      stroke-linecap="round"
                      stroke-linejoin="round"
                      stroke-width="2"
                      d="M9 19v-6a2 2 0 00-2-2H5a2 2 0 00-2 2v6a2 2 0 002 2h2a2 2 0 002-2zm0 0V9a2 2 0 012-2h2a2 2 0 012 2v10m-6 0a2 2 0 002 2h2a2 2 0 002-2m0 0V5a2 2 0 012-2h2a2 2 0 012 2v14a2 2 0 01-2 2h-2a2 2 0 01-2-2z"
                    />
                  <% "bell" -> %>
                    <path
                      stroke-linecap="round"
                      stroke-linejoin="round"
                      stroke-width="2"
                      d="M15 17h5l-1.405-1.405A2.032 2.032 0 0118 14.158V11a6.002 6.002 0 00-4-5.659V5a2 2 0 10-4 0v.341C7.67 6.165 6 8.388 6 11v3.159c0 .538-.214 1.055-.595 1.436L4 17h5m6 0v1a3 3 0 11-6 0v-1m6 0H9"
                    />
                <% end %>
              </svg>
            </div>
          </div>
          <div class="ml-5 w-0 flex-1">
            <dl>
              <dt class="text-sm font-medium text-gray-500 dark:text-gray-400 truncate">
                {@title}
              </dt>
              <dd class="flex items-baseline">
                <div class="text-2xl font-semibold text-gray-900 dark:text-white">
                  {@value}
                </div>
                <div class={[
                  "ml-2 flex items-baseline text-sm font-semibold",
                  if(@trend == "up",
                    do: "text-green-600 dark:text-green-400",
                    else: "text-red-600 dark:text-red-400"
                  )
                ]}>
                  {@change}
                </div>
              </dd>
            </dl>
          </div>
        </div>
      </div>
    </div>
    """
  end

  defp discovery_card(assigns) do
    ~H"""
    <div class="flex items-start space-x-4 p-4 border border-gray-200 dark:border-gray-700 rounded-lg hover:bg-gray-50 dark:hover:bg-gray-700/50 transition-colors duration-200">
      <div class="flex-shrink-0">
        <div class="h-10 w-10 rounded-full bg-indigo-100 dark:bg-indigo-900/30 flex items-center justify-center">
          <span class="text-lg font-medium text-indigo-600 dark:text-indigo-400">
            {String.first(@discovery.name)}
          </span>
        </div>
      </div>
      <div class="flex-1 min-w-0">
        <p class="text-sm font-medium text-gray-900 dark:text-white">
          {@discovery.name}
        </p>
        <p class="text-sm text-gray-500 dark:text-gray-400">
          {@discovery.description}
        </p>
        <p class="mt-1 text-xs text-gray-400 dark:text-gray-500">
          {@discovery.timestamp}
        </p>
      </div>
    </div>
    """
  end

  defp timeline_event(assigns) do
    ~H"""
    <div class="flex items-start space-x-4">
      <div class="flex-shrink-0">
        <div class="h-2 w-2 mt-2 rounded-full bg-indigo-500"></div>
      </div>
      <div class="flex-1">
        <p class="text-sm font-medium text-gray-900 dark:text-white">
          {@event.title}
        </p>
        <p class="text-sm text-gray-500 dark:text-gray-400">
          {@event.description}
        </p>
        <p class="mt-1 text-xs text-gray-400 dark:text-gray-500">
          {@event.timestamp}
        </p>
      </div>
    </div>
    """
  end

  defp alert_card(assigns) do
    ~H"""
    <div class={[
      "p-4 rounded-lg border-l-4",
      case @alert.severity do
        "high" ->
          "bg-red-50 dark:bg-red-900/20 border-red-500"

        "medium" ->
          "bg-yellow-50 dark:bg-yellow-900/20 border-yellow-500"

        _ ->
          "bg-blue-50 dark:bg-blue-900/20 border-blue-500"
      end
    ]}>
      <div class="flex items-start">
        <div class="flex-shrink-0">
          <svg
            class={[
              "h-5 w-5",
              case @alert.severity do
                "high" -> "text-red-500"
                "medium" -> "text-yellow-500"
                _ -> "text-blue-500"
              end
            ]}
            fill="none"
            viewBox="0 0 24 24"
            stroke="currentColor"
          >
            <path
              stroke-linecap="round"
              stroke-linejoin="round"
              stroke-width="2"
              d="M12 9v2m0 4h.01m-6.938 4h13.856c1.54 0 2.502-1.667 1.732-3L13.732 4c-.77-1.333-2.694-1.333-3.464 0L3.34 16c-.77 1.333.192 3 1.732 3z"
            />
          </svg>
        </div>
        <div class="ml-3 flex-1">
          <h3 class={[
            "text-sm font-medium",
            case @alert.severity do
              "high" -> "text-red-800 dark:text-red-300"
              "medium" -> "text-yellow-800 dark:text-yellow-300"
              _ -> "text-blue-800 dark:text-blue-300"
            end
          ]}>
            {@alert.title}
          </h3>
          <div class={[
            "mt-2 text-sm",
            case @alert.severity do
              "high" -> "text-red-700 dark:text-red-400"
              "medium" -> "text-yellow-700 dark:text-yellow-400"
              _ -> "text-blue-700 dark:text-blue-400"
            end
          ]}>
            <p>{@alert.message}</p>
          </div>
          <p class="mt-2 text-xs text-gray-500 dark:text-gray-400">
            {@alert.timestamp}
          </p>
        </div>
      </div>
    </div>
    """
  end

  # Private helper functions

  defp schedule_metrics_update do
    Process.send_after(self(), :update_metrics, 5000)
  end

  defp load_dashboard_data(socket) do
    # Mock data - replace with actual data fetching
    dashboard_data = %{
      metrics: %{
        active_profiles: 1247,
        network_connections: 8534,
        recent_activity: 342,
        alerts_count: 5
      },
      recent_discoveries: [
        %{
          name: "John Doe",
          description: "New profile connection detected",
          timestamp: "2 minutes ago"
        },
        %{
          name: "Jane Smith",
          description: "Profile updated with new information",
          timestamp: "15 minutes ago"
        },
        %{
          name: "Company XYZ",
          description: "New page activity detected",
          timestamp: "1 hour ago"
        }
      ],
      facebook: %{},
      network: %{nodes: [], edges: []},
      timeline: [
        %{
          title: "Profile Update",
          description: "John Doe updated profile information",
          timestamp: "2 hours ago"
        },
        %{
          title: "New Connection",
          description: "Jane Smith connected with John Doe",
          timestamp: "4 hours ago"
        }
      ],
      alerts: [
        %{
          severity: "high",
          title: "Suspicious Activity Detected",
          message: "Multiple failed login attempts detected on monitored account",
          timestamp: "10 minutes ago"
        },
        %{
          severity: "medium",
          title: "Profile Change",
          message: "Target profile has changed location information",
          timestamp: "1 hour ago"
        },
        %{
          severity: "low",
          title: "New Post",
          message: "Target posted new content",
          timestamp: "3 hours ago"
        }
      ]
    }

    assign(socket, :dashboard_data, dashboard_data)
  end

  defp maybe_load_tab_data(socket, _tab) do
    # Load tab-specific data if needed
    socket
  end

  defp perform_search(socket, _query) do
    # Implement search functionality
    socket
  end

  defp generate_activity_timeline_data do
    # Generate realistic activity data
    now = System.system_time(:second)

    labels =
      Enum.map(0..23, fn h ->
        (now - (23 - h) * 3600)
        |> DateTime.from_unix!()
        |> Calendar.strftime("%H:%M")
      end)

    data = Enum.map(0..23, fn _ -> :rand.uniform(100) end)

    %{labels: labels, data: data}
  end

  defp generate_engagement_metrics_data do
    # Generate engagement metrics
    labels = ["Likes", "Comments", "Shares", "Views", "Reactions"]

    datasets = [
      %{
        label: "This Week",
        data: Enum.map(1..5, fn _ -> :rand.uniform(1000) end),
        backgroundColor: "rgba(99, 102, 241, 0.8)"
      },
      %{
        label: "Last Week",
        data: Enum.map(1..5, fn _ -> :rand.uniform(1000) end),
        backgroundColor: "rgba(156, 163, 175, 0.6)"
      }
    ]

    %{labels: labels, datasets: datasets}
  end

  defp generate_network_graph_data do
    # Generate network graph data
    %{
      nodes: [
        %{id: 1, label: "Central Node", x: 0, y: 0},
        %{id: 2, label: "Node 2", x: 100, y: 100},
        %{id: 3, label: "Node 3", x: -100, y: 100}
      ],
      edges: [
        %{from: 1, to: 2},
        %{from: 1, to: 3}
      ]
    }
  end
end
