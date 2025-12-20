defmodule PrismaticWeb.HawkeyeDashboardLive do
  @moduledoc """
  HAWKEYE Dashboard - Main application dashboard (Issue #291)

  Real-time visitor intelligence dashboard showing:
  - Active visitors and sessions
  - Company identification pipeline
  - Intent signals and scoring
  - Recent enrichment activity
  """
  use PrismaticWeb, :live_view

  @impl true
  def mount(_params, _session, socket) do
    if connected?(socket) do
      # Subscribe to real-time updates
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "hawkeye:visitors")
      # Schedule periodic refresh
      :timer.send_interval(5000, self(), :refresh_stats)
    end

    {:ok,
     socket
     |> assign(:page_title, "Dashboard")
     |> assign(:active_tab, :dashboard)
     |> assign_stats()
     |> assign_recent_visitors()
     |> assign_activity_feed()
     |> assign_chart_data()}
  end

  @impl true
  def handle_info(:refresh_stats, socket) do
    {:noreply,
     socket
     |> assign_stats()
     |> assign_recent_visitors()}
  end

  @impl true
  def handle_info({:new_visitor, _visitor}, socket) do
    {:noreply,
     socket
     |> assign_stats()
     |> assign_recent_visitors()
     |> assign_activity_feed()}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="space-y-6">
      <!-- Analytics Cards -->
      <div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-4 gap-6">
        <.hawkeye_stat_card
          title="Active Visitors"
          value={@stats.active_visitors}
          change="+12%"
          icon="users"
          color="blue"
        />
        <.hawkeye_stat_card
          title="Companies Identified"
          value={@stats.companies_identified}
          change="+8%"
          icon="building-office"
          color="green"
        />
        <.hawkeye_stat_card
          title="Avg Engagement"
          value={"#{@stats.avg_engagement}%"}
          change="+5%"
          icon="chart-bar"
          color="purple"
        />
        <.hawkeye_stat_card
          title="High-Intent Leads"
          value={@stats.high_intent_leads}
          change="+23%"
          icon="fire"
          color="red"
        />
      </div>

      <!-- Charts Row -->
      <div class="grid grid-cols-1 lg:grid-cols-2 gap-6">
        <!-- Visitors Over Time Chart -->
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
          <h3 class="text-lg font-medium text-gray-900 dark:text-white mb-4">
            Visitors Over Time
          </h3>
          <div id="visitors-chart" phx-hook="LineChart" data-chart={Jason.encode!(@chart_data.visitors_over_time)}>
            <canvas></canvas>
          </div>
        </div>

        <!-- Intent Distribution Chart -->
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
          <h3 class="text-lg font-medium text-gray-900 dark:text-white mb-4">
            Intent Distribution
          </h3>
          <div id="intent-chart" phx-hook="PieChart" data-chart={Jason.encode!(@chart_data.intent_distribution)}>
            <canvas></canvas>
          </div>
        </div>
      </div>

      <!-- Recent Visitors Table -->
      <div class="bg-white dark:bg-gray-800 rounded-lg shadow">
        <div class="p-6 border-b border-gray-200 dark:border-gray-700">
          <h3 class="text-lg font-medium text-gray-900 dark:text-white">
            Recent Visitors
          </h3>
        </div>
        <div class="overflow-x-auto">
          <table class="w-full">
            <thead class="bg-gray-50 dark:bg-gray-700">
              <tr>
                <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-300 uppercase tracking-wider">
                  Company
                </th>
                <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-300 uppercase tracking-wider">
                  Location
                </th>
                <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-300 uppercase tracking-wider">
                  Pages
                </th>
                <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-300 uppercase tracking-wider">
                  Engagement
                </th>
                <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-300 uppercase tracking-wider">
                  Intent
                </th>
                <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-300 uppercase tracking-wider">
                  Time on Site
                </th>
              </tr>
            </thead>
            <tbody class="bg-white dark:bg-gray-800 divide-y divide-gray-200 dark:divide-gray-700">
              <%= for visitor <- @recent_visitors do %>
                <tr class="hover:bg-gray-50 dark:hover:bg-gray-700 cursor-pointer">
                  <td class="px-6 py-4 whitespace-nowrap">
                    <.link
                      navigate={~p"/hawkeye/visitors/#{visitor.session_id}"}
                      class="flex items-center"
                    >
                      <div>
                        <div class="text-sm font-medium text-gray-900 dark:text-white hover:text-blue-600 dark:hover:text-blue-400">
                          <%= visitor.company_name %>
                        </div>
                        <div class="text-sm text-gray-500 dark:text-gray-400">
                          <%= visitor.company_domain %>
                        </div>
                      </div>
                    </.link>
                  </td>
                  <td class="px-6 py-4 whitespace-nowrap text-sm text-gray-500 dark:text-gray-400">
                    <%= visitor.city %>, <%= visitor.country_code %>
                  </td>
                  <td class="px-6 py-4 whitespace-nowrap text-sm text-gray-900 dark:text-white">
                    <%= visitor.page_views %>
                  </td>
                  <td class="px-6 py-4 whitespace-nowrap">
                    <.engagement_badge score={visitor.engagement_score} />
                  </td>
                  <td class="px-6 py-4 whitespace-nowrap">
                    <.intent_badge classification={visitor.intent_classification} />
                  </td>
                  <td class="px-6 py-4 whitespace-nowrap text-sm text-gray-500 dark:text-gray-400">
                    <%= format_duration(visitor.total_duration_ms) %>
                  </td>
                </tr>
              <% end %>
            </tbody>
          </table>
        </div>
      </div>

      <!-- Activity Feed -->
      <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
        <h3 class="text-lg font-medium text-gray-900 dark:text-white mb-4">
          Real-Time Activity
        </h3>
        <div class="space-y-4">
          <%= for activity <- @activity_feed do %>
            <div class="flex items-start space-x-3">
              <div class={"flex-shrink-0 w-2 h-2 mt-2 rounded-full #{activity_color(activity.type)}"}>
              </div>
              <div class="flex-1">
                <p class="text-sm text-gray-900 dark:text-white">
                  <%= activity.message %>
                </p>
                <p class="text-xs text-gray-500 dark:text-gray-400">
                  <%= format_time_ago(activity.timestamp) %>
                </p>
              </div>
            </div>
          <% end %>
        </div>
      </div>
    </div>
    """
  end

  # Components

  defp hawkeye_stat_card(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
      <div class="flex items-center justify-between">
        <div>
          <p class="text-sm font-medium text-gray-600 dark:text-gray-400">
            <%= @title %>
          </p>
          <p class="mt-2 text-3xl font-semibold text-gray-900 dark:text-white">
            <%= @value %>
          </p>
          <p class={"mt-2 text-sm #{if String.starts_with?(@change, "+"), do: "text-green-600", else: "text-red-600"}"}>
            <%= @change %> from yesterday
          </p>
        </div>
        <div class={"p-3 rounded-lg bg-#{@color}-100 dark:bg-#{@color}-900"}>
          <.icon name={"hero-#{@icon}"} class={"w-8 h-8 text-#{@color}-600 dark:text-#{@color}-400"} />
        </div>
      </div>
    </div>
    """
  end

  defp engagement_badge(assigns) do
    {color, label} = cond do
      assigns.score >= 75 -> {"green", "High"}
      assigns.score >= 50 -> {"yellow", "Medium"}
      true -> {"gray", "Low"}
    end

    assigns = assign(assigns, :color, color) |> assign(:label, label)

    ~H"""
    <span class={"inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium bg-#{@color}-100 text-#{@color}-800 dark:bg-#{@color}-900 dark:text-#{@color}-200"}>
      <%= @label %> (<%= round(@score) %>%)
    </span>
    """
  end

  defp intent_badge(assigns) do
    {color, label} = case assigns.classification do
      "high" -> {"red", "High Intent"}
      "medium" -> {"yellow", "Medium Intent"}
      "low" -> {"gray", "Low Intent"}
      _ -> {"gray", "Unknown"}
    end

    assigns = assign(assigns, :color, color) |> assign(:label, label)

    ~H"""
    <span class={"inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium bg-#{@color}-100 text-#{@color}-800 dark:bg-#{@color}-900 dark:text-#{@color}-200"}>
      <%= @label %>
    </span>
    """
  end

  # Helper Functions

  defp assign_stats(socket) do
    # Mock data - replace with real PrismaticVisitorIntelligence.Context calls
    stats = %{
      active_visitors: 47,
      companies_identified: 23,
      avg_engagement: 68,
      high_intent_leads: 12
    }

    assign(socket, :stats, stats)
  end

  defp assign_recent_visitors(socket) do
    # Mock data - replace with real Context.list_recent_sessions()
    visitors = [
      %{
        session_id: "sess_acme_001",
        company_name: "Acme Corporation",
        company_domain: "acme.com",
        city: "San Francisco",
        country_code: "US",
        page_views: 15,
        engagement_score: 85.0,
        intent_classification: "high",
        total_duration_ms: 420_000
      },
      %{
        session_id: "sess_techstart_002",
        company_name: "TechStart Inc",
        company_domain: "techstart.io",
        city: "Austin",
        country_code: "US",
        page_views: 8,
        engagement_score: 62.0,
        intent_classification: "medium",
        total_duration_ms: 180_000
      },
      %{
        session_id: "sess_global_003",
        company_name: "Global Systems",
        company_domain: "globalsys.com",
        city: "London",
        country_code: "GB",
        page_views: 3,
        engagement_score: 35.0,
        intent_classification: "low",
        total_duration_ms: 60_000
      }
    ]

    assign(socket, :recent_visitors, visitors)
  end

  defp assign_activity_feed(socket) do
    # Mock data - replace with real activity stream
    activities = [
      %{type: :visitor, message: "New visitor from Acme Corporation", timestamp: ~N[2025-12-20 10:30:00]},
      %{type: :company, message: "Company identified: TechStart Inc", timestamp: ~N[2025-12-20 10:28:00]},
      %{type: :intent, message: "High-intent signal detected for Global Systems", timestamp: ~N[2025-12-20 10:25:00]},
      %{type: :enrichment, message: "Completed enrichment for Innovate Labs", timestamp: ~N[2025-12-20 10:22:00]}
    ]

    assign(socket, :activity_feed, activities)
  end

  defp assign_chart_data(socket) do
    chart_data = %{
      visitors_over_time: %{
        labels: ["9:00", "10:00", "11:00", "12:00", "13:00", "14:00", "15:00"],
        datasets: [
          %{
            label: "Visitors",
            data: [12, 19, 15, 25, 22, 30, 28],
            borderColor: "rgb(59, 130, 246)",
            backgroundColor: "rgba(59, 130, 246, 0.1)"
          }
        ]
      },
      intent_distribution: %{
        labels: ["High Intent", "Medium Intent", "Low Intent", "Unknown"],
        datasets: [
          %{
            data: [25, 40, 30, 5],
            backgroundColor: [
              "rgba(239, 68, 68, 0.8)",
              "rgba(234, 179, 8, 0.8)",
              "rgba(156, 163, 175, 0.8)",
              "rgba(107, 114, 128, 0.5)"
            ]
          }
        ]
      }
    }

    assign(socket, :chart_data, chart_data)
  end

  defp format_duration(ms) when is_integer(ms) do
    seconds = div(ms, 1000)
    minutes = div(seconds, 60)
    hours = div(minutes, 60)

    cond do
      hours > 0 -> "#{hours}h #{rem(minutes, 60)}m"
      minutes > 0 -> "#{minutes}m #{rem(seconds, 60)}s"
      true -> "#{seconds}s"
    end
  end

  defp format_time_ago(timestamp) do
    now = NaiveDateTime.utc_now()
    diff_seconds = NaiveDateTime.diff(now, timestamp, :second)

    cond do
      diff_seconds < 60 -> "#{diff_seconds}s ago"
      diff_seconds < 3600 -> "#{div(diff_seconds, 60)}m ago"
      diff_seconds < 86400 -> "#{div(diff_seconds, 3600)}h ago"
      true -> "#{div(diff_seconds, 86400)}d ago"
    end
  end

  defp activity_color(type) do
    case type do
      :visitor -> "bg-blue-500"
      :company -> "bg-green-500"
      :intent -> "bg-red-500"
      :enrichment -> "bg-purple-500"
      _ -> "bg-gray-500"
    end
  end
end
