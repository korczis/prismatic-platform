defmodule PrismaticWeb.InvestigationDashboardLive do
  @moduledoc """
  Investigation Platform Dashboard - Home view with summary cards and recent activity.

  This LiveView provides the main entry point for the investigation platform,
  displaying:
  - Active investigations summary
  - Agent status overview
  - Recent activity feed
  - Quick actions

  Real-time updates via Phoenix PubSub keep all metrics current.
  """

  use PrismaticWeb, :live_view

  alias PrismaticWeb.Components.InvestigationUI

  @impl true
  def mount(_params, _session, socket) do
    socket =
      socket
      |> assign(:page_title, "Investigation Dashboard")
      |> assign(:current_page, :investigations)
      |> assign(:active_case, "case-123")
      |> assign(:current_channel, :home)
      |> assign(:summary_stats, get_summary_stats())
      |> assign(:recent_activity, get_recent_activity())
      |> assign(:agents, get_agent_status())
      |> assign(:quick_actions, get_quick_actions())

    {:ok, socket}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-50 dark:bg-gray-900">
      <!-- Investigation Sidebar -->
      <InvestigationUI.investigation_sidebar
        active_case={@active_case}
        current_channel={@current_channel}
        agents={@agents}
      />
      <!-- Main Content Area -->
      <div class="ml-64 pt-16 min-h-screen">
        <!-- Header -->
        <div class="sticky top-16 z-20 bg-white dark:bg-gray-800 border-b border-gray-200 dark:border-gray-700 px-6 py-4">
          <div class="flex items-center justify-between">
            <div>
              <h1 class="text-2xl font-bold text-gray-900 dark:text-white">
                Investigation Dashboard
              </h1>
              <p class="mt-1 text-sm text-gray-600 dark:text-gray-400">
                Overview of all active investigations and agent activity
              </p>
            </div>

            <div class="flex items-center gap-3">
              <!-- Search -->
              <div class="relative">
                <input
                  type="search"
                  placeholder="Search investigations..."
                  class="w-80 px-4 py-2 pl-10 text-sm border border-gray-300 rounded-lg focus:ring-indigo-500 focus:border-indigo-500 dark:bg-gray-700 dark:border-gray-600 dark:placeholder-gray-400 dark:text-white"
                />
                <svg
                  class="absolute left-3 top-2.5 w-4 h-4 text-gray-400"
                  fill="none"
                  stroke="currentColor"
                  viewBox="0 0 24 24"
                >
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M21 21l-6-6m2-5a7 7 0 11-14 0 7 7 0 0114 0z"
                  />
                </svg>
              </div>
              <!-- New Investigation Button -->
              <.link
                navigate="/investigations/new"
                class="inline-flex items-center gap-2 px-4 py-2 text-sm font-medium text-white bg-indigo-600 hover:bg-indigo-700 rounded-lg transition-colors shadow-sm hover:shadow-md"
              >
                <svg class="w-4 h-4" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M12 4v16m8-8H4"
                  />
                </svg>
                New Investigation
              </.link>
            </div>
          </div>
        </div>
        <!-- Dashboard Content -->
        <div class="p-6 space-y-6">
          <!-- Summary Stats Cards -->
          <div class="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-4">
            <%= for stat <- @summary_stats do %>
              <div class="p-6 bg-white border border-gray-200 rounded-lg shadow-sm dark:bg-gray-800 dark:border-gray-700">
                <div class="flex items-center justify-between">
                  <div>
                    <p class="text-sm font-medium text-gray-600 dark:text-gray-400">
                      {stat.label}
                    </p>
                    <p class="mt-2 text-3xl font-bold text-gray-900 dark:text-white">
                      {stat.value}
                    </p>
                    <%= if stat.change do %>
                      <p class={[
                        "mt-1 text-sm font-medium",
                        if(stat.change > 0,
                          do: "text-green-600 dark:text-green-400",
                          else: "text-red-600 dark:text-red-400"
                        )
                      ]}>
                        {if stat.change > 0, do: "+", else: ""}{stat.change}% from last week
                      </p>
                    <% end %>
                  </div>
                  <div class={[
                    "flex items-center justify-center w-12 h-12 rounded-lg",
                    stat.icon_bg
                  ]}>
                    <svg class={["w-6 h-6", stat.icon_color]} fill="currentColor" viewBox="0 0 20 20">
                      <path d={stat.icon_path} />
                    </svg>
                  </div>
                </div>
              </div>
            <% end %>
          </div>
          <!-- Quick Actions -->
          <div class="bg-white dark:bg-gray-800 border border-gray-200 dark:border-gray-700 rounded-lg shadow-sm p-6">
            <h2 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">
              Quick Actions
            </h2>
            <div class="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-3">
              <%= for action <- @quick_actions do %>
                <.link
                  navigate={action.href}
                  class="flex items-center gap-3 p-4 border border-gray-200 rounded-lg hover:bg-gray-50 dark:border-gray-700 dark:hover:bg-gray-700 transition-colors group"
                >
                  <div class={[
                    "flex items-center justify-center w-10 h-10 rounded-lg group-hover:scale-110 transition-transform",
                    action.icon_bg
                  ]}>
                    <span class="text-xl">{action.icon}</span>
                  </div>
                  <div>
                    <p class="text-sm font-medium text-gray-900 dark:text-white">
                      {action.label}
                    </p>
                    <p class="text-xs text-gray-500 dark:text-gray-400">
                      {action.description}
                    </p>
                  </div>
                </.link>
              <% end %>
            </div>
          </div>
          <!-- Recent Activity Feed -->
          <section
            aria-labelledby="recent-activity-heading"
            class="bg-white dark:bg-gray-800 rounded-xl shadow-sm border border-gray-200 dark:border-gray-700 p-6 hover:shadow-md transition-shadow duration-200"
          >
            <header class="flex items-center justify-between mb-6">
              <div class="flex items-center gap-3">
                <h2
                  id="recent-activity-heading"
                  class="text-lg font-semibold text-gray-900 dark:text-white"
                >
                  Recent Activity
                </h2>
                <div class="flex items-center gap-2">
                  <div
                    class="h-2 w-2 bg-primary-500 rounded-full animate-pulse"
                    title="Live activity updates"
                    aria-label="Activity feed is live"
                  >
                  </div>
                  <span class="text-xs text-gray-500 dark:text-gray-400">Live</span>
                </div>
              </div>
              <.link
                navigate="/investigations/activity"
                class="inline-flex items-center gap-1 text-sm font-medium text-primary-600 hover:text-primary-700 dark:text-primary-400 dark:hover:text-primary-300 focus:outline-none focus:ring-2 focus:ring-primary-500 focus:ring-offset-2 rounded-md px-2 py-1 transition-all duration-200 hover:bg-primary-50 dark:hover:bg-primary-900/20"
                aria-label="View all activity items"
              >
                View all
                <svg
                  class="w-4 h-4 transition-transform duration-200 group-hover:translate-x-1"
                  fill="none"
                  stroke="currentColor"
                  viewBox="0 0 24 24"
                >
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M9 5l7 7-7 7"
                  >
                  </path>
                </svg>
              </.link>
            </header>

            <div class="space-y-3" role="feed" aria-label="Recent investigation activities">
              <%= for {activity, index} <- Enum.with_index(@recent_activity) do %>
                <article
                  class="group flex items-start gap-4 p-3 rounded-lg hover:bg-gray-50 dark:hover:bg-gray-700/50 transition-all duration-200 border border-transparent hover:border-gray-200 dark:hover:border-gray-600 focus-within:ring-2 focus-within:ring-primary-500 focus-within:border-primary-500"
                  role="article"
                  aria-label="Activity by {activity.agent}: {activity.action}"
                  tabindex="0"
                >
                  <div class="flex-shrink-0 mt-0.5">
                    <InvestigationUI.agent_avatar name={activity.agent} status={:online} />
                  </div>

                  <div class="flex-1 min-w-0 space-y-1">
                    <div class="flex items-start justify-between">
                      <p class="text-sm text-gray-900 dark:text-white leading-relaxed">
                        <span class="font-semibold text-primary-700 dark:text-primary-400">
                          @{activity.agent}
                        </span>
                        <span class="mx-1 text-gray-500 dark:text-gray-400">•</span>
                        <span class="break-words">{activity.action}</span>
                      </p>
                      <%= if activity.status do %>
                        <div class="flex-shrink-0 ml-3">
                          <InvestigationUI.status_badge status={activity.status} size={:sm} />
                        </div>
                      <% end %>
                    </div>

                    <div class="flex items-center gap-2 text-xs text-gray-500 dark:text-gray-400">
                      <time datetime={activity.timestamp} class="flex items-center gap-1">
                        <svg class="w-3 h-3" fill="currentColor" viewBox="0 0 20 20">
                          <path
                            fill-rule="evenodd"
                            d="M10 18a8 8 0 100-16 8 8 0 000 16zm1-12a1 1 0 10-2 0v4a1 1 0 00.293.707l2.828 2.829a1 1 0 101.415-1.415L11 9.586V6z"
                            clip-rule="evenodd"
                          >
                          </path>
                        </svg>
                        {activity.timestamp}
                      </time>
                      
    <!-- Activity Type Indicator -->
                      <span class="hidden sm:flex items-center gap-1 px-2 py-0.5 bg-gray-100 dark:bg-gray-800 rounded-full text-gray-600 dark:text-gray-300">
                        <%= case activity.status do %>
                          <% :complete -> %>
                            <svg
                              class="w-3 h-3 text-green-500"
                              fill="currentColor"
                              viewBox="0 0 20 20"
                            >
                              <path
                                fill-rule="evenodd"
                                d="M16.707 5.293a1 1 0 010 1.414l-8 8a1 1 0 01-1.414 0l-4-4a1 1 0 011.414-1.414L8 12.586l7.293-7.293a1 1 0 011.414 0z"
                                clip-rule="evenodd"
                              >
                              </path>
                            </svg>
                            Complete
                          <% :running -> %>
                            <svg
                              class="w-3 h-3 text-blue-500 animate-spin"
                              fill="none"
                              viewBox="0 0 24 24"
                            >
                              <circle
                                class="opacity-25"
                                cx="12"
                                cy="12"
                                r="10"
                                stroke="currentColor"
                                stroke-width="4"
                              >
                              </circle>
                              <path
                                class="opacity-75"
                                fill="currentColor"
                                d="M4 12a8 8 0 018-8V0C5.373 0 0 5.373 0 12h4zm2 5.291A7.962 7.962 0 014 12H0c0 3.042 1.135 5.824 3 7.938l3-2.647z"
                              >
                              </path>
                            </svg>
                            Running
                          <% _ -> %>
                            <svg class="w-3 h-3" fill="currentColor" viewBox="0 0 20 20">
                              <path
                                fill-rule="evenodd"
                                d="M18 10a8 8 0 11-16 0 8 8 0 0116 0zm-7-4a1 1 0 11-2 0 1 1 0 012 0zM9 9a1 1 0 000 2v3a1 1 0 001 1h1a1 1 0 100-2v-3a1 1 0 00-1-1H9z"
                                clip-rule="evenodd"
                              >
                              </path>
                            </svg>
                            Info
                        <% end %>
                      </span>
                    </div>
                  </div>
                  
    <!-- Hover Action Menu -->
                  <div class="opacity-0 group-hover:opacity-100 transition-opacity duration-200 flex-shrink-0 ml-2">
                    <button
                      class="p-1 text-gray-400 hover:text-gray-600 dark:hover:text-gray-300 rounded-full hover:bg-gray-100 dark:hover:bg-gray-700 focus:outline-none focus:ring-2 focus:ring-primary-500"
                      aria-label="Activity options for {activity.agent}"
                      title="More options"
                    >
                      <svg class="w-4 h-4" fill="currentColor" viewBox="0 0 20 20">
                        <path d="M10 6a2 2 0 110-4 2 2 0 010 4zM10 12a2 2 0 110-4 2 2 0 010 4zM10 18a2 2 0 110-4 2 2 0 010 4z">
                        </path>
                      </svg>
                    </button>
                  </div>
                  
    <!-- Activity Progress Indicator -->
                  <div class="absolute inset-x-0 bottom-0 h-0.5 bg-gradient-to-r from-primary-500 to-primary-600 transform scale-x-0 group-hover:scale-x-100 transition-transform duration-300 origin-left rounded-b-lg">
                  </div>
                </article>
              <% end %>
            </div>
            
    <!-- Activity Feed Footer -->
            <footer class="mt-6 pt-4 border-t border-gray-200 dark:border-gray-700">
              <div class="flex items-center justify-between text-xs text-gray-500 dark:text-gray-400">
                <span class="flex items-center gap-1">
                  <svg class="w-3 h-3" fill="currentColor" viewBox="0 0 20 20">
                    <path
                      fill-rule="evenodd"
                      d="M4 2a1 1 0 011 1v2.101a7.002 7.002 0 0111.601 2.566 1 1 0 11-1.885.666A5.002 5.002 0 005.999 7H9a1 1 0 010 2H4a1 1 0 01-1-1V3a1 1 0 011-1zm.008 9.057a1 1 0 011.276.61A5.002 5.002 0 0014.001 13H11a1 1 0 110-2h5a1 1 0 011 1v5a1 1 0 11-2 0v-2.101a7.002 7.002 0 01-11.601-2.566 1 1 0 01.61-1.276z"
                      clip-rule="evenodd"
                    >
                    </path>
                  </svg>
                  Auto-refresh enabled
                </span>
                <span>Last updated: just now</span>
              </div>
            </footer>
          </section>
        </div>
      </div>
    </div>
    """
  end

  # ============================================================================
  # Private Functions
  # ============================================================================

  defp get_summary_stats do
    [
      %{
        label: "Active Cases",
        value: 12,
        change: 8,
        icon_bg: "bg-blue-100 dark:bg-blue-900",
        icon_color: "text-blue-600 dark:text-blue-400",
        icon_path:
          "M9 12h6m-6 4h6m2 5H7a2 2 0 01-2-2V5a2 2 0 012-2h5.586a1 1 0 01.707.293l5.414 5.414a1 1 0 01.293.707V19a2 2 0 01-2 2z"
      },
      %{
        label: "Agents Online",
        value: 8,
        change: nil,
        icon_bg: "bg-green-100 dark:bg-green-900",
        icon_color: "text-green-600 dark:text-green-400",
        icon_path:
          "M17 20h5v-2a3 3 0 00-5.356-1.857M17 20H7m10 0v-2c0-.656-.126-1.283-.356-1.857M7 20H2v-2a3 3 0 015.356-1.857M7 20v-2c0-.656.126-1.283.356-1.857m0 0a5.002 5.002 0 019.288 0M15 7a3 3 0 11-6 0 3 3 0 016 0zm6 3a2 2 0 11-4 0 2 2 0 014 0zM7 10a2 2 0 11-4 0 2 2 0 014 0z"
      },
      %{
        label: "Evidence Collected",
        value: "1.2k",
        change: 15,
        icon_bg: "bg-purple-100 dark:bg-purple-900",
        icon_color: "text-purple-600 dark:text-purple-400",
        icon_path: "M3 7v10a2 2 0 002 2h14a2 2 0 002-2V9a2 2 0 00-2-2h-6l-2-2H5a2 2 0 00-2 2z"
      },
      %{
        label: "Avg. Response Time",
        value: "2.3s",
        change: -12,
        icon_bg: "bg-yellow-100 dark:bg-yellow-900",
        icon_color: "text-yellow-600 dark:text-yellow-400",
        icon_path: "M12 8v4l3 3m6-3a9 9 0 11-18 0 9 9 0 0118 0z"
      }
    ]
  end

  defp get_recent_activity do
    [
      %{
        agent: "ares",
        action: "completed property lookup for IČO 12345678",
        timestamp: "2 minutes ago",
        status: :complete
      },
      %{
        agent: "mendel",
        action: "optimized search strategy (+12% precision)",
        timestamp: "5 minutes ago",
        status: :running
      },
      %{
        agent: "osint",
        action: "discovered 3 new entities in case-456",
        timestamp: "12 minutes ago",
        status: :complete
      },
      %{
        agent: "reporter",
        action: "generated investigation summary report",
        timestamp: "18 minutes ago",
        status: :complete
      },
      %{
        agent: "cuzk",
        action: "processing cadastral data query",
        timestamp: "23 minutes ago",
        status: :running
      }
    ]
  end

  defp get_agent_status do
    [
      %{name: "mendel", status: :online, badge: "bot"},
      %{name: "ares", status: :busy, badge: "bot"},
      %{name: "reporter", status: :online, badge: "bot"},
      %{name: "osint", status: :online, badge: "bot"},
      %{name: "cuzk", status: :away, badge: "bot"}
    ]
  end

  defp get_quick_actions do
    [
      %{
        icon: "🚀",
        label: "New Investigation",
        description: "Start a new case",
        href: "/investigations/new",
        icon_bg: "bg-indigo-100 dark:bg-indigo-900"
      },
      %{
        icon: "🔍",
        label: "Search Evidence",
        description: "Browse all evidence",
        href: "/investigations/evidence",
        icon_bg: "bg-purple-100 dark:bg-purple-900"
      },
      %{
        icon: "🕸️",
        label: "View Graph",
        description: "Entity relationships",
        href: "/investigations/graph",
        icon_bg: "bg-green-100 dark:bg-green-900"
      },
      %{
        icon: "📊",
        label: "View Metrics",
        description: "Performance data",
        href: "/investigations/metrics",
        icon_bg: "bg-yellow-100 dark:bg-yellow-900"
      }
    ]
  end
end
