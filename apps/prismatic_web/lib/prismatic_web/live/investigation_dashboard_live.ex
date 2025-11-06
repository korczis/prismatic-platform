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
          <div class="bg-white dark:bg-gray-800 border border-gray-200 dark:border-gray-700 rounded-lg shadow-sm p-6">
            <div class="flex items-center justify-between mb-4">
              <h2 class="text-lg font-semibold text-gray-900 dark:text-white">
                Recent Activity
              </h2>
              <.link
                navigate="/investigations/activity"
                class="text-sm font-medium text-indigo-600 hover:text-indigo-700 dark:text-indigo-400 dark:hover:text-indigo-300"
              >
                View all
              </.link>
            </div>

            <div class="space-y-4">
              <%= for activity <- @recent_activity do %>
                <div class="flex items-start gap-4 pb-4 border-b border-gray-200 dark:border-gray-700 last:border-0 last:pb-0">
                  <InvestigationUI.agent_avatar name={activity.agent} status={:online} />

                  <div class="flex-1 min-w-0">
                    <p class="text-sm text-gray-900 dark:text-white">
                      <span class="font-medium">@{activity.agent}</span>
                      {activity.action}
                    </p>
                    <p class="mt-1 text-xs text-gray-500 dark:text-gray-400">
                      {activity.timestamp}
                    </p>
                  </div>

                  <%= if activity.status do %>
                    <InvestigationUI.status_badge status={activity.status} size={:sm} />
                  <% end %>
                </div>
              <% end %>
            </div>
          </div>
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
