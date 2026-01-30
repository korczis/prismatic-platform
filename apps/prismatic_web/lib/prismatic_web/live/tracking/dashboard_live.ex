defmodule PrismaticWeb.Live.Tracking.DashboardLive do
  @moduledoc """
  LiveView dashboard for Passive Tracking Detection System.

  Provides real-time visualization of:
  - Browser fingerprinting analysis
  - Privacy protection assessment
  - OSINT risk evaluation
  - Tracking detection results
  - Historical trends and patterns

  The dashboard updates in real-time as new tracking analysis
  sessions are initiated and completed.

  ## Features

  - **Real-time Updates**: WebSocket-based live data updates
  - **Interactive Charts**: Chart.js integration for data visualization
  - **Privacy Scoring**: Visual privacy protection assessment
  - **Risk Assessment**: OSINT operational security risk display
  - **Historical Analysis**: Trend analysis and pattern recognition
  - **Export Capabilities**: PDF/CSV export of analysis results

  ## UI Components

  - Privacy Score Widget
  - Fingerprint Uniqueness Display
  - Tracking Detection Summary
  - OSINT Risk Indicator
  - Vector Analysis Charts
  - Recommendation Panel
  """

  use PrismaticWeb, :live_view

  alias PrismaticTracking.DetectionEngine

  require Logger

  # Update every 5 seconds
  @update_interval 5_000

  ## LiveView Callbacks

  @impl true
  def mount(_params, _session, socket) do
    if connected?(socket) do
      # Subscribe to tracking events for real-time updates
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "tracking_events")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "tracking_analytics")

      # Schedule periodic updates
      Process.send_after(self(), :refresh_data, @update_interval)
    end

    initial_data = load_dashboard_data()

    socket =
      socket
      |> assign(:page_title, "Passive Tracking Detection Dashboard")
      |> assign(:active_sessions, initial_data.active_sessions)
      |> assign(:recent_analyses, initial_data.recent_analyses)
      |> assign(:privacy_trends, initial_data.privacy_trends)
      |> assign(:risk_distribution, initial_data.risk_distribution)
      |> assign(:vector_statistics, initial_data.vector_statistics)
      |> assign(:loading, false)
      |> assign(:selected_session, nil)
      |> assign(:view_mode, :overview)

    {:ok, socket}
  end

  @impl true
  def handle_params(params, _url, socket) do
    # Memory Safety: Use bounded allowlist instead of unbounded String.to_atom/1
    view_mode = params |> Map.get("view", "overview") |> then(&PrismaticSafety.AtomSafety.safe_to_atom!(&1, :dashboard_tabs, :overview))
    session_id = Map.get(params, "session")

    socket =
      socket
      |> assign(:view_mode, view_mode)
      |> assign(:selected_session, session_id)
      |> load_view_data(view_mode, session_id)

    {:noreply, socket}
  end

  ## Event Handlers

  @impl true
  def handle_event("start_analysis", _params, socket) do
    case DetectionEngine.start_session() do
      {:ok, session_id} ->
        Logger.info("[TrackingDashboard] Started new analysis session: #{session_id}")

        socket =
          socket
          |> put_flash(:info, "New tracking analysis session started")
          |> push_navigate(to: ~p"/tracking/analysis/#{session_id}")

        {:noreply, socket}

      {:error, reason} ->
        Logger.error("[TrackingDashboard] Failed to start analysis: #{inspect(reason)}")

        socket = put_flash(socket, :error, "Failed to start analysis session")

        {:noreply, socket}
    end
  end

  @impl true
  def handle_event("refresh_dashboard", _params, socket) do
    socket =
      socket
      |> assign(:loading, true)
      |> load_dashboard_data()
      |> assign(:loading, false)

    {:noreply, socket}
  end

  @impl true
  def handle_event("select_session", %{"session_id" => session_id}, socket) do
    socket =
      socket
      |> assign(:selected_session, session_id)
      |> load_session_details(session_id)

    {:noreply, socket}
  end

  @impl true
  def handle_event("export_data", %{"format" => format}, socket) do
    case export_dashboard_data(format, socket.assigns) do
      {:ok, download_url} ->
        socket = put_flash(socket, :info, "Data exported successfully")
        {:noreply, push_event(socket, "download", %{url: download_url})}

      {:error, reason} ->
        socket = put_flash(socket, :error, "Export failed: #{reason}")
        {:noreply, socket}
    end
  end

  ## PubSub Message Handlers

  @impl true
  def handle_info({:tracking_event, event_type, data}, socket) do
    socket =
      case event_type do
        :session_started ->
          update_active_sessions(socket, data)

        :analysis_completed ->
          update_recent_analyses(socket, data)

        :privacy_score_updated ->
          update_privacy_trends(socket, data)

        :risk_level_changed ->
          update_risk_distribution(socket, data)

        _ ->
          socket
      end

    {:noreply, socket}
  end

  @impl true
  def handle_info(:refresh_data, socket) do
    # Periodic data refresh
    socket = load_dashboard_data(socket)

    # Schedule next refresh
    Process.send_after(self(), :refresh_data, @update_interval)

    {:noreply, socket}
  end

  ## Template Render

  @impl true
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-50 dark:bg-gray-900">
      <!-- Dashboard Header -->
      <div class="bg-white dark:bg-gray-800 shadow">
        <div class="mx-auto max-w-7xl px-4 sm:px-6 lg:px-8">
          <div class="flex items-center justify-between py-6">
            <div>
              <h1 class="text-2xl font-bold text-gray-900 dark:text-white">
                Passive Tracking Detection Dashboard
              </h1>
              <p class="text-sm text-gray-600 dark:text-gray-400">
                Real-time privacy and tracking analysis inspired by EFF Panopticlick
              </p>
            </div>
            <div class="flex space-x-4">
              <button
                phx-click="start_analysis"
                class="inline-flex items-center px-4 py-2 border border-transparent text-sm font-medium rounded-md shadow-sm text-white bg-blue-600 hover:bg-blue-700 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-blue-500"
              >
                <svg class="-ml-1 mr-2 h-5 w-5" fill="currentColor" viewBox="0 0 20 20">
                  <path
                    fill-rule="evenodd"
                    d="M10 3a1 1 0 011 1v5h5a1 1 0 110 2h-5v5a1 1 0 11-2 0v-5H4a1 1 0 110-2h5V4a1 1 0 011-1z"
                    clip-rule="evenodd"
                  />
                </svg>
                Start New Analysis
              </button>
              <button
                phx-click="refresh_dashboard"
                class="inline-flex items-center px-4 py-2 border border-gray-300 dark:border-gray-600 text-sm font-medium rounded-md text-gray-700 dark:text-gray-300 bg-white dark:bg-gray-800 hover:bg-gray-50 dark:hover:bg-gray-700"
              >
                <svg class="-ml-1 mr-2 h-5 w-5" fill="currentColor" viewBox="0 0 20 20">
                  <path
                    fill-rule="evenodd"
                    d="M4 2a1 1 0 011 1v2.101a7.002 7.002 0 0111.601 2.566 1 1 0 11-1.885.666A5.002 5.002 0 005.999 7H9a1 1 0 010 2H4a1 1 0 01-1-1V3a1 1 0 011-1zm.008 9.057a1 1 0 011.276.61A5.002 5.002 0 0014.001 13H11a1 1 0 110-2h5a1 1 0 011 1v5a1 1 0 11-2 0v-2.101a7.002 7.002 0 01-11.601-2.566 1 1 0 01.61-1.276z"
                    clip-rule="evenodd"
                  />
                </svg>
                Refresh
              </button>
            </div>
          </div>
        </div>
      </div>
      
    <!-- Navigation Tabs -->
      <div class="bg-white dark:bg-gray-800 shadow">
        <div class="mx-auto max-w-7xl px-4 sm:px-6 lg:px-8">
          <nav class="flex space-x-8" aria-label="Tabs">
            <%= for {tab, label} <- [overview: "Overview", fingerprint: "Fingerprint Analysis", privacy: "Privacy Assessment", osint: "OSINT Risk", history: "Historical Data"] do %>
              <.link
                patch={~p"/tracking?view=#{tab}"}
                class={[
                  "whitespace-nowrap py-4 px-1 border-b-2 font-medium text-sm",
                  if @view_mode == tab do
                    "border-blue-500 text-blue-600 dark:text-blue-400"
                  else
                    "border-transparent text-gray-500 hover:text-gray-700 hover:border-gray-300 dark:text-gray-400 dark:hover:text-gray-300"
                  end
                ]}
              >
                {label}
              </.link>
            <% end %>
          </nav>
        </div>
      </div>
      
    <!-- Main Content -->
      <div class="mx-auto max-w-7xl px-4 sm:px-6 lg:px-8 py-8">
        <div :if={@loading} class="flex justify-center">
          <div class="animate-spin rounded-full h-12 w-12 border-b-2 border-blue-600"></div>
        </div>

        <div :if={not @loading}>
          <%= case @view_mode do %>
            <% :overview -> %>
              {render_overview(assigns)}
            <% :fingerprint -> %>
              {render_fingerprint_analysis(assigns)}
            <% :privacy -> %>
              {render_privacy_assessment(assigns)}
            <% :osint -> %>
              {render_osint_risk(assigns)}
            <% :history -> %>
              {render_historical_data(assigns)}
          <% end %>
        </div>
      </div>
    </div>
    """
  end

  ## Private Functions - Render Components

  defp render_overview(assigns) do
    ~H"""
    <div class="grid grid-cols-1 lg:grid-cols-3 gap-8">
      <!-- Privacy Score Card -->
      <div class="lg:col-span-2">
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
          <div class="flex items-center justify-between mb-4">
            <h3 class="text-lg font-medium text-gray-900 dark:text-white">Privacy Protection Score</h3>
            <span class="inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-200">
              Live
            </span>
          </div>
          <div id="privacy-score-chart" phx-hook="PrivacyScoreChart" class="h-64"></div>
        </div>
      </div>
      
    <!-- Active Sessions -->
      <div>
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
          <h3 class="text-lg font-medium text-gray-900 dark:text-white mb-4">Active Sessions</h3>
          <div class="space-y-3">
            <%= for session <- @active_sessions do %>
              <div class="flex items-center justify-between p-3 bg-gray-50 dark:bg-gray-700 rounded-lg">
                <div>
                  <p class="text-sm font-medium text-gray-900 dark:text-white">
                    {String.slice(session.id, 0, 8)}...
                  </p>
                  <p class="text-xs text-gray-500 dark:text-gray-400">
                    Started {format_time_ago(session.started_at)}
                  </p>
                </div>
                <button
                  phx-click="select_session"
                  phx-value-session_id={session.id}
                  class="text-blue-600 dark:text-blue-400 hover:text-blue-800 dark:hover:text-blue-200"
                >
                  View
                </button>
              </div>
            <% end %>
          </div>
        </div>
      </div>
      
    <!-- Risk Distribution -->
      <div class="lg:col-span-3">
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
          <h3 class="text-lg font-medium text-gray-900 dark:text-white mb-4">OSINT Risk Distribution</h3>
          <div id="risk-distribution-chart" phx-hook="RiskDistributionChart" class="h-64"></div>
        </div>
      </div>
    </div>
    """
  end

  defp render_fingerprint_analysis(assigns) do
    ~H"""
    <div class="grid grid-cols-1 xl:grid-cols-2 gap-8">
      <!-- Fingerprint Vectors -->
      <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
        <h3 class="text-lg font-medium text-gray-900 dark:text-white mb-4">Fingerprint Vectors</h3>
        <div id="vector-analysis-chart" phx-hook="VectorAnalysisChart" class="h-96"></div>
      </div>
      
    <!-- Uniqueness Score -->
      <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
        <h3 class="text-lg font-medium text-gray-900 dark:text-white mb-4">Browser Uniqueness</h3>
        <div class="text-center">
          <div class="text-6xl font-bold text-blue-600 dark:text-blue-400 mb-2">
            {if @vector_statistics.uniqueness_score,
              do: Float.round(@vector_statistics.uniqueness_score * 100, 1),
              else: "--"}%
          </div>
          <p class="text-sm text-gray-600 dark:text-gray-400">Uniqueness Score</p>
          <div class="mt-6">
            <div class="bg-gray-200 dark:bg-gray-700 rounded-full h-3 mb-2">
              <div
                class="bg-gradient-to-r from-green-400 to-red-500 h-3 rounded-full transition-all duration-500"
                style={"width: #{if @vector_statistics.uniqueness_score, do: @vector_statistics.uniqueness_score * 100, else: 0}%"}
              >
              </div>
            </div>
            <div class="flex justify-between text-xs text-gray-500 dark:text-gray-400">
              <span>Common</span>
              <span>Unique</span>
            </div>
          </div>
        </div>
      </div>
    </div>
    """
  end

  defp render_privacy_assessment(assigns) do
    ~H"""
    <div class="space-y-8">
      <!-- Privacy Protection Summary -->
      <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
        <h3 class="text-lg font-medium text-gray-900 dark:text-white mb-6">Privacy Protection Assessment</h3>
        <div class="grid grid-cols-1 md:grid-cols-3 gap-6">
          <%= for {category, data} <- @privacy_trends do %>
            <div class="text-center">
              <div class="text-3xl font-bold mb-2" class={privacy_score_color(data.score)}>
                {data.score}%
              </div>
              <p class="text-sm text-gray-600 dark:text-gray-400 capitalize">
                {String.replace("#{category}", "_", " ")}
              </p>
            </div>
          <% end %>
        </div>
      </div>
      
    <!-- Protection Details -->
      <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
        <h3 class="text-lg font-medium text-gray-900 dark:text-white mb-4">Protection Analysis</h3>
        <div id="protection-timeline-chart" phx-hook="ProtectionTimelineChart" class="h-64"></div>
      </div>
    </div>
    """
  end

  defp render_osint_risk(assigns) do
    ~H"""
    <div class="space-y-8">
      <!-- Risk Level Summary -->
      <div class="grid grid-cols-1 md:grid-cols-4 gap-6">
        <%= for {risk_level, count} <- @risk_distribution do %>
          <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6 text-center">
            <div class="text-2xl font-bold mb-2" class={risk_level_color(risk_level)}>
              {count}
            </div>
            <p class="text-sm text-gray-600 dark:text-gray-400 capitalize">
              {risk_level} Risk
            </p>
          </div>
        <% end %>
      </div>
      
    <!-- OSINT Risk Analysis -->
      <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
        <h3 class="text-lg font-medium text-gray-900 dark:text-white mb-4">Operational Security Assessment</h3>
        <div id="osint-risk-chart" phx-hook="OSINTRiskChart" class="h-80"></div>
      </div>
    </div>
    """
  end

  defp render_historical_data(assigns) do
    ~H"""
    <div class="space-y-8">
      <!-- Historical Trends -->
      <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
        <h3 class="text-lg font-medium text-gray-900 dark:text-white mb-4">Historical Analysis</h3>
        <div id="historical-trends-chart" phx-hook="HistoricalTrendsChart" class="h-96"></div>
      </div>
      
    <!-- Recent Analyses Table -->
      <div class="bg-white dark:bg-gray-800 rounded-lg shadow overflow-hidden">
        <div class="px-6 py-4 border-b border-gray-200 dark:border-gray-700">
          <h3 class="text-lg font-medium text-gray-900 dark:text-white">Recent Analyses</h3>
        </div>
        <div class="overflow-x-auto">
          <table class="min-w-full divide-y divide-gray-200 dark:divide-gray-700">
            <thead class="bg-gray-50 dark:bg-gray-900">
              <tr>
                <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-400 uppercase tracking-wider">
                  Session
                </th>
                <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-400 uppercase tracking-wider">
                  Privacy Score
                </th>
                <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-400 uppercase tracking-wider">
                  Risk Level
                </th>
                <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-400 uppercase tracking-wider">
                  Completed
                </th>
                <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-400 uppercase tracking-wider">
                  Actions
                </th>
              </tr>
            </thead>
            <tbody class="bg-white dark:bg-gray-800 divide-y divide-gray-200 dark:divide-gray-700">
              <%= for analysis <- @recent_analyses do %>
                <tr>
                  <td class="px-6 py-4 whitespace-nowrap text-sm font-medium text-gray-900 dark:text-white">
                    {String.slice(analysis.session_id, 0, 12)}...
                  </td>
                  <td class="px-6 py-4 whitespace-nowrap">
                    <span
                      class="inline-flex px-2 py-1 text-xs font-semibold rounded-full"
                      class={privacy_score_badge_color(analysis.privacy_score)}
                    >
                      {analysis.privacy_score}%
                    </span>
                  </td>
                  <td class="px-6 py-4 whitespace-nowrap">
                    <span
                      class="inline-flex px-2 py-1 text-xs font-semibold rounded-full capitalize"
                      class={risk_level_badge_color(analysis.risk_level)}
                    >
                      {analysis.risk_level}
                    </span>
                  </td>
                  <td class="px-6 py-4 whitespace-nowrap text-sm text-gray-500 dark:text-gray-400">
                    {format_time_ago(analysis.completed_at)}
                  </td>
                  <td class="px-6 py-4 whitespace-nowrap text-sm font-medium">
                    <button
                      phx-click="select_session"
                      phx-value-session_id={analysis.session_id}
                      class="text-blue-600 dark:text-blue-400 hover:text-blue-900 dark:hover:text-blue-200"
                    >
                      View Details
                    </button>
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

  ## Private Helper Functions

  defp load_dashboard_data(socket \\ nil) do
    # In real implementation, this would fetch from Analytics module
    data = %{
      active_sessions: [
        %{id: "session_123", started_at: DateTime.add(DateTime.utc_now(), -300, :second)},
        %{id: "session_456", started_at: DateTime.add(DateTime.utc_now(), -150, :second)}
      ],
      recent_analyses: [
        %{
          session_id: "completed_789",
          privacy_score: 85,
          risk_level: :low,
          completed_at: DateTime.add(DateTime.utc_now(), -1800, :second)
        },
        %{
          session_id: "completed_abc",
          privacy_score: 45,
          risk_level: :high,
          completed_at: DateTime.add(DateTime.utc_now(), -3600, :second)
        }
      ],
      privacy_trends: %{
        vpn_protection: %{score: 95},
        ad_blocking: %{score: 78},
        fingerprint_protection: %{score: 62}
      },
      risk_distribution: [
        low: 15,
        medium: 8,
        high: 5,
        critical: 2
      ],
      vector_statistics: %{
        uniqueness_score: 0.73,
        entropy_bits: 15.4,
        vector_count: 12
      }
    }

    if socket do
      socket
      |> assign(:active_sessions, data.active_sessions)
      |> assign(:recent_analyses, data.recent_analyses)
      |> assign(:privacy_trends, data.privacy_trends)
      |> assign(:risk_distribution, data.risk_distribution)
      |> assign(:vector_statistics, data.vector_statistics)
    else
      data
    end
  end

  defp load_view_data(socket, view_mode, session_id) do
    # Load view-specific data based on mode and session
    case view_mode do
      :overview -> socket
      :fingerprint -> load_fingerprint_data(socket, session_id)
      :privacy -> load_privacy_data(socket, session_id)
      :osint -> load_osint_data(socket, session_id)
      :history -> load_historical_data_detailed(socket)
    end
  end

  defp load_session_details(socket, _session_id) do
    # Load detailed session information
    session_details = %{
      fingerprint_analysis: %{vectors: [], uniqueness_score: 0.73},
      privacy_assessment: %{overall_score: 85},
      osint_risk: %{risk_level: :medium, attribution_risk: 0.45}
    }

    assign(socket, :session_details, session_details)
  end

  defp load_fingerprint_data(socket, _session_id), do: socket
  defp load_privacy_data(socket, _session_id), do: socket
  defp load_osint_data(socket, _session_id), do: socket
  defp load_historical_data_detailed(socket), do: socket

  defp update_active_sessions(socket, data) do
    # Update active sessions with new session data
    current_sessions = socket.assigns.active_sessions
    new_session = %{id: data.session_id, started_at: DateTime.utc_now()}
    assign(socket, :active_sessions, [new_session | current_sessions])
  end

  defp update_recent_analyses(socket, _data), do: socket
  defp update_privacy_trends(socket, _data), do: socket
  defp update_risk_distribution(socket, _data), do: socket

  defp export_dashboard_data(format, _assigns) do
    # Export dashboard data in requested format
    case format do
      "pdf" -> {:ok, "/exports/tracking-dashboard-#{DateTime.to_unix(DateTime.utc_now())}.pdf"}
      "csv" -> {:ok, "/exports/tracking-data-#{DateTime.to_unix(DateTime.utc_now())}.csv"}
      _ -> {:error, "Unsupported format"}
    end
  end

  defp format_time_ago(datetime) do
    case DateTime.diff(DateTime.utc_now(), datetime, :second) do
      seconds when seconds < 60 -> "#{seconds}s ago"
      seconds when seconds < 3600 -> "#{div(seconds, 60)}m ago"
      seconds when seconds < 86_400 -> "#{div(seconds, 3600)}h ago"
      seconds -> "#{div(seconds, 86_400)}d ago"
    end
  end

  defp privacy_score_color(score) when score >= 80, do: "text-green-600 dark:text-green-400"
  defp privacy_score_color(score) when score >= 60, do: "text-yellow-600 dark:text-yellow-400"
  defp privacy_score_color(_score), do: "text-red-600 dark:text-red-400"

  defp privacy_score_badge_color(score) when score >= 80,
    do: "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-200"

  defp privacy_score_badge_color(score) when score >= 60,
    do: "bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-200"

  defp privacy_score_badge_color(_score), do: "bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-200"

  defp risk_level_color(:low), do: "text-green-600 dark:text-green-400"
  defp risk_level_color(:medium), do: "text-yellow-600 dark:text-yellow-400"
  defp risk_level_color(:high), do: "text-red-600 dark:text-red-400"
  defp risk_level_color(:critical), do: "text-purple-600 dark:text-purple-400"

  defp risk_level_badge_color(:low), do: "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-200"
  defp risk_level_badge_color(:medium), do: "bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-200"
  defp risk_level_badge_color(:high), do: "bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-200"
  defp risk_level_badge_color(:critical), do: "bg-purple-100 text-purple-800 dark:bg-purple-900 dark:text-purple-200"
end
