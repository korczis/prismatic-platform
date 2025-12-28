defmodule PrismaticWeb.Live.VisitorIntelligence.DashboardLive do
  @moduledoc """
  LiveView dashboard for B2B Visitor Intelligence with Recent Company Visitors panel.

  Provides real-time visualization of:
  - Recent company visitors in dedicated side panel
  - Visitor activity timeline
  - Script installation status
  - Real-time visitor metrics
  - Company identification and scoring
  """

  use PrismaticWeb, :live_view

  alias Prismatic.VisitorIntelligence

  require Logger

  # Update interval for real-time data
  @update_interval 10_000

  @impl true
  def mount(_params, session, socket) do
    workspace_id = get_workspace_id(session)

    if connected?(socket) do
      # Subscribe to visitor events for real-time updates
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "visitor_events:#{workspace_id}")

      # Schedule periodic updates
      Process.send_after(self(), :refresh_data, @update_interval)
    end

    # Load initial data
    {:ok, script_status} = VisitorIntelligence.get_script_status(workspace_id)
    recent_companies = VisitorIntelligence.list_recent_company_visits(workspace_id, limit: 15)
    recent_persons = VisitorIntelligence.list_recent_identified_persons(workspace_id, limit: 10)

    # Get visitor activity for past 24 hours
    to = DateTime.utc_now()
    from = DateTime.add(to, -86_400, :second)
    {:ok, visitor_timeline} = VisitorIntelligence.get_visitors_over_time(workspace_id, from, to, "hour")

    socket =
      socket
      |> assign(:page_title, "Visitor Intelligence Dashboard")
      |> assign(:workspace_id, workspace_id)
      |> assign(:script_status, script_status)
      |> assign(:recent_companies, recent_companies)
      |> assign(:recent_persons, recent_persons)
      |> assign(:visitor_timeline, visitor_timeline)
      |> assign(:selected_session, nil)
      |> assign(:panel_expanded, true)
      |> assign(:loading, false)

    {:ok, socket}
  end

  @impl true
  def handle_params(params, _url, socket) do
    session_id = Map.get(params, "session_id")

    socket =
      if session_id do
        assign(socket, :selected_session, session_id)
      else
        socket
      end

    {:noreply, socket}
  end

  @impl true
  def handle_event("toggle_panel", _params, socket) do
    {:noreply, assign(socket, :panel_expanded, !socket.assigns.panel_expanded)}
  end

  @impl true
  def handle_event("view_session", %{"session_id" => session_id}, socket) do
    socket =
      socket
      |> assign(:selected_session, session_id)
      |> push_patch(to: ~p"/visitor-intelligence?session_id=#{session_id}")

    {:noreply, socket}
  end

  @impl true
  def handle_event("refresh_companies", _params, socket) do
    workspace_id = socket.assigns.workspace_id
    recent_companies = VisitorIntelligence.list_recent_company_visits(workspace_id, limit: 15)
    recent_persons = VisitorIntelligence.list_recent_identified_persons(workspace_id, limit: 10)

    socket =
      socket
      |> assign(:recent_companies, recent_companies)
      |> assign(:recent_persons, recent_persons)
      |> put_flash(:info, "Recent visitors refreshed")

    {:noreply, socket}
  end

  @impl true
  def handle_info(:refresh_data, socket) do
    workspace_id = socket.assigns.workspace_id

    # Refresh data
    {:ok, script_status} = VisitorIntelligence.get_script_status(workspace_id)
    recent_companies = VisitorIntelligence.list_recent_company_visits(workspace_id, limit: 15)
    recent_persons = VisitorIntelligence.list_recent_identified_persons(workspace_id, limit: 10)

    to = DateTime.utc_now()
    from = DateTime.add(to, -86_400, :second)
    {:ok, visitor_timeline} = VisitorIntelligence.get_visitors_over_time(workspace_id, from, to, "hour")

    socket =
      socket
      |> assign(:script_status, script_status)
      |> assign(:recent_companies, recent_companies)
      |> assign(:recent_persons, recent_persons)
      |> assign(:visitor_timeline, visitor_timeline)

    # Schedule next refresh
    Process.send_after(self(), :refresh_data, @update_interval)

    {:noreply, socket}
  end

  @impl true
  def handle_info({:new_visitor, visitor_data}, socket) do
    workspace_id = socket.assigns.workspace_id

    # Only update if visitor is for our workspace
    if visitor_data.workspace_id == workspace_id do
      recent_companies = VisitorIntelligence.list_recent_company_visits(workspace_id, limit: 15)
      socket = assign(socket, :recent_companies, recent_companies)
      {:noreply, socket}
    else
      {:noreply, socket}
    end
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="flex h-screen bg-gray-50 dark:bg-gray-900">
      <!-- Left Side Panels Container (Two Panels) -->
      <div class={[
        "flex flex-col lg:flex-row transition-all duration-300",
        if(@panel_expanded, do: "w-full lg:w-[768px]", else: "w-12")
      ]}>
        <!-- Recent Identified Persons Panel -->
        <div
          data-testid="recent-persons-panel"
          class={[
            "bg-white dark:bg-gray-800 border-r border-gray-200 dark:border-gray-700",
            if(@panel_expanded, do: "w-full lg:w-96", else: "w-0 overflow-hidden")
          ]}
        >
          <div class="h-full flex flex-col">
            <!-- Panel Header -->
            <div class="flex items-center justify-between p-4 border-b border-gray-200 dark:border-gray-700">
              <h2 :if={@panel_expanded} class="text-lg font-semibold text-gray-900 dark:text-white">
                Recent Identified Persons
              </h2>
            </div>
            
    <!-- Panel Content -->
            <div :if={@panel_expanded} class="flex-1 overflow-y-auto p-4">
              <div :if={@recent_persons == []} class="text-center py-8">
                <svg class="mx-auto h-12 w-12 text-gray-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M16 7a4 4 0 11-8 0 4 4 0 018 0zM12 14a7 7 0 00-7 7h14a7 7 0 00-7-7z"
                  >
                  </path>
                </svg>
                <p class="mt-2 text-sm text-gray-500 dark:text-gray-400">
                  No identified persons yet
                </p>
              </div>

              <div :if={@recent_persons != []} class="space-y-3">
                <%= for person <- @recent_persons do %>
                  <div
                    phx-click="view_session"
                    phx-value-session_id={person.session_id}
                    class="p-3 bg-gray-50 dark:bg-gray-700 rounded-lg hover:bg-gray-100 dark:hover:bg-gray-600 cursor-pointer transition-colors"
                  >
                    <!-- Person Name and Role -->
                    <div class="mb-2">
                      <p class="font-medium text-gray-900 dark:text-white truncate">
                        {person.person_name}
                      </p>
                      <p :if={person.person_role} class="text-xs text-gray-600 dark:text-gray-400">
                        {person.person_role}
                      </p>
                      <p :if={person.person_department} class="text-xs text-gray-500 dark:text-gray-400">
                        {person.person_department}
                      </p>
                    </div>
                    
    <!-- Company and Email -->
                    <div class="mb-2">
                      <p :if={person.company_name} class="text-xs text-gray-600 dark:text-gray-400">
                        <span class="font-medium">{person.company_name}</span>
                      </p>
                      <p :if={person.person_email} class="text-xs text-blue-600 dark:text-blue-400 truncate">
                        {person.person_email}
                      </p>
                    </div>
                    
    <!-- Confidence and Source Badges -->
                    <div class="flex items-center gap-2 mb-2">
                      <span class={[
                        "inline-flex items-center px-2 py-0.5 rounded text-xs font-medium",
                        confidence_badge_class(person.confidence_percent)
                      ]}>
                        {person.confidence_percent}% Confidence
                      </span>
                      <span
                        :if={person.source}
                        class="inline-flex items-center px-2 py-0.5 rounded text-xs font-medium bg-gray-100 text-gray-800 dark:bg-gray-600 dark:text-gray-200"
                      >
                        {person.source}
                      </span>
                      <span :if={person.verified} class="inline-flex items-center px-1.5 py-0.5 rounded text-xs">
                        <svg class="w-3 h-3 text-green-600 dark:text-green-400" fill="currentColor" viewBox="0 0 20 20">
                          <path
                            fill-rule="evenodd"
                            d="M16.707 5.293a1 1 0 010 1.414l-8 8a1 1 0 01-1.414 0l-4-4a1 1 0 011.414-1.414L8 12.586l7.293-7.293a1 1 0 011.414 0z"
                            clip-rule="evenodd"
                          >
                          </path>
                        </svg>
                      </span>
                    </div>
                    
    <!-- Time Ago -->
                    <p class="text-xs text-gray-500 dark:text-gray-400">
                      {person.time_ago}
                    </p>
                  </div>
                <% end %>
              </div>
            </div>
          </div>
        </div>
        
    <!-- Recent Company Visitors Panel -->
        <div
          data-testid="recent-companies-panel"
          class={[
            "bg-white dark:bg-gray-800 border-r border-gray-200 dark:border-gray-700",
            if(@panel_expanded, do: "w-full lg:w-96", else: "w-full")
          ]}
        >
          <div class="h-full flex flex-col">
            <!-- Panel Header -->
            <div class="flex items-center justify-between p-4 border-b border-gray-200 dark:border-gray-700">
              <h2 :if={@panel_expanded} class="text-lg font-semibold text-gray-900 dark:text-white">
                Recent Company Visitors
              </h2>
              <button
                phx-click="toggle_panel"
                class="p-1 text-gray-500 hover:text-gray-700 dark:text-gray-400 dark:hover:text-gray-200"
                title={if @panel_expanded, do: "Collapse panel", else: "Expand panel"}
              >
                <svg :if={@panel_expanded} class="w-5 h-5" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                  <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M11 19l-7-7 7-7m8 14l-7-7 7-7">
                  </path>
                </svg>
                <svg :if={not @panel_expanded} class="w-5 h-5" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                  <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M13 5l7 7-7 7M5 5l7 7-7 7">
                  </path>
                </svg>
              </button>
            </div>
            
    <!-- Panel Content -->
            <div :if={@panel_expanded} class="flex-1 overflow-y-auto p-4">
              <div :if={@recent_companies == []} class="text-center py-8">
                <svg class="mx-auto h-12 w-12 text-gray-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M19 21V5a2 2 0 00-2-2H7a2 2 0 00-2 2v16m14 0h2m-2 0h-5m-9 0H3m2 0h5M12 3v18"
                  >
                  </path>
                </svg>
                <p class="mt-2 text-sm text-gray-500 dark:text-gray-400">
                  No recent visitors yet
                </p>
                <button
                  phx-click="refresh_companies"
                  class="mt-4 text-sm text-blue-600 dark:text-blue-400 hover:text-blue-800 dark:hover:text-blue-300"
                >
                  Refresh
                </button>
              </div>

              <div :if={@recent_companies != []} class="space-y-3">
                <%= for company <- @recent_companies do %>
                  <div
                    phx-click="view_session"
                    phx-value-session_id={company.session_id}
                    class="p-3 bg-gray-50 dark:bg-gray-700 rounded-lg hover:bg-gray-100 dark:hover:bg-gray-600 cursor-pointer transition-colors"
                  >
                    <!-- Company Name and Domain -->
                    <div class="mb-2">
                      <p class="font-medium text-gray-900 dark:text-white truncate">
                        {company.company_name}
                      </p>
                      <p :if={company.company_domain} class="text-xs text-gray-500 dark:text-gray-400">
                        {company.company_domain}
                      </p>
                    </div>
                    
    <!-- Intent and Engagement Badges -->
                    <div class="flex items-center gap-2 mb-2">
                      <span class={[
                        "inline-flex items-center px-2 py-0.5 rounded text-xs font-medium",
                        intent_badge_class(company.intent_label)
                      ]}>
                        {company.intent_label} Intent
                      </span>
                      <span class="inline-flex items-center px-2 py-0.5 rounded text-xs font-medium bg-blue-100 text-blue-800 dark:bg-blue-900 dark:text-blue-200">
                        {company.engagement_percent}% Engaged
                      </span>
                    </div>
                    
    <!-- Time Ago -->
                    <p class="text-xs text-gray-500 dark:text-gray-400">
                      {company.time_ago}
                    </p>
                  </div>
                <% end %>
              </div>
              
    <!-- Refresh Button -->
              <div :if={@recent_companies != []} class="mt-4 text-center">
                <button
                  phx-click="refresh_companies"
                  class="text-sm text-blue-600 dark:text-blue-400 hover:text-blue-800 dark:hover:text-blue-300"
                >
                  Load More
                </button>
              </div>
            </div>
          </div>
        </div>
      </div>
      
    <!-- Main Dashboard Content -->
      <div class="flex-1 overflow-y-auto">
        <!-- Header -->
        <div class="bg-white dark:bg-gray-800 shadow">
          <div class="mx-auto max-w-7xl px-4 sm:px-6 lg:px-8">
            <div class="flex items-center justify-between py-6">
              <div>
                <h1 class="text-2xl font-bold text-gray-900 dark:text-white">
                  Visitor Intelligence Dashboard
                </h1>
                <p class="text-sm text-gray-600 dark:text-gray-400">
                  Real-time B2B visitor tracking and company identification
                </p>
              </div>
              
    <!-- Script Status Indicator -->
              <div class="flex items-center gap-2">
                <span class="text-sm text-gray-600 dark:text-gray-400">Script Status:</span>
                <span class={[
                  "inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium",
                  script_status_class(@script_status.status)
                ]}>
                  {String.capitalize(@script_status.status)}
                </span>
              </div>
            </div>
          </div>
        </div>
        
    <!-- Main Content Area -->
        <div class="mx-auto max-w-7xl px-4 sm:px-6 lg:px-8 py-8">
          <!-- Key Metrics -->
          <div class="grid grid-cols-1 md:grid-cols-3 gap-6 mb-8">
            <!-- Total Sessions -->
            <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
              <div class="flex items-center">
                <div class="flex-1">
                  <p class="text-sm font-medium text-gray-600 dark:text-gray-400">
                    Total Sessions
                  </p>
                  <p class="text-2xl font-semibold text-gray-900 dark:text-white">
                    {@script_status.total_sessions}
                  </p>
                </div>
                <div class="p-3 bg-blue-50 dark:bg-blue-900 rounded-full">
                  <svg
                    class="w-6 h-6 text-blue-600 dark:text-blue-400"
                    fill="none"
                    stroke="currentColor"
                    viewBox="0 0 24 24"
                  >
                    <path
                      stroke-linecap="round"
                      stroke-linejoin="round"
                      stroke-width="2"
                      d="M12 4.354a4 4 0 110 5.292M15 21H3v-1a6 6 0 0112 0v1zm0 0h6v-1a6 6 0 00-9-5.197M13 7a4 4 0 11-8 0 4 4 0 018 0z"
                    >
                    </path>
                  </svg>
                </div>
              </div>
            </div>
            
    <!-- Recent Sessions (Last Hour) -->
            <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
              <div class="flex items-center">
                <div class="flex-1">
                  <p class="text-sm font-medium text-gray-600 dark:text-gray-400">
                    Recent Visitors (1h)
                  </p>
                  <p class="text-2xl font-semibold text-gray-900 dark:text-white">
                    {@script_status.recent_sessions}
                  </p>
                </div>
                <div class="p-3 bg-green-50 dark:bg-green-900 rounded-full">
                  <svg
                    class="w-6 h-6 text-green-600 dark:text-green-400"
                    fill="none"
                    stroke="currentColor"
                    viewBox="0 0 24 24"
                  >
                    <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M13 7h8m0 0v8m0-8l-8 8-4-4-6 6">
                    </path>
                  </svg>
                </div>
              </div>
            </div>
            
    <!-- Companies Identified -->
            <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
              <div class="flex items-center">
                <div class="flex-1">
                  <p class="text-sm font-medium text-gray-600 dark:text-gray-400">
                    Companies Identified
                  </p>
                  <p class="text-2xl font-semibold text-gray-900 dark:text-white">
                    {length(@recent_companies)}
                  </p>
                </div>
                <div class="p-3 bg-purple-50 dark:bg-purple-900 rounded-full">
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
                      d="M19 21V5a2 2 0 00-2-2H7a2 2 0 00-2 2v16m14 0h2m-2 0h-5m-9 0H3m2 0h5M9 7h1m-1 4h1m4-4h1m-1 4h1m-5 10v-5a1 1 0 011-1h2a1 1 0 011 1v5m-4 0h4"
                    >
                    </path>
                  </svg>
                </div>
              </div>
            </div>
          </div>
          
    <!-- Visitor Activity Timeline -->
          <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
            <h3 class="text-lg font-medium text-gray-900 dark:text-white mb-4">
              Visitor Activity (Last 24 Hours)
            </h3>
            <div
              id="visitor-timeline-chart"
              phx-hook="VisitorTimelineChart"
              data-timeline={Jason.encode!(@visitor_timeline)}
            >
              <canvas id="timeline-canvas"></canvas>
            </div>
          </div>
          
    <!-- Session Details (when selected) -->
          <div :if={@selected_session} class="mt-8 bg-white dark:bg-gray-800 rounded-lg shadow p-6">
            <h3 class="text-lg font-medium text-gray-900 dark:text-white mb-4">
              Session Details
            </h3>
            <p class="text-sm text-gray-600 dark:text-gray-400">
              Session ID: {@selected_session}
            </p>
            <!-- Add more session details here when implemented -->
          </div>
        </div>
      </div>
    </div>
    """
  end

  # Private helper functions

  defp get_workspace_id(session) do
    # In production, this would come from user session/auth
    # For now, using a default workspace ID
    session["workspace_id"] || "workspace-default"
  end

  defp intent_badge_class("High"), do: "bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-200"
  defp intent_badge_class("Medium"), do: "bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-200"
  defp intent_badge_class("Low"), do: "bg-gray-100 text-gray-800 dark:bg-gray-900 dark:text-gray-200"
  defp intent_badge_class(_), do: "bg-gray-100 text-gray-600 dark:bg-gray-700 dark:text-gray-400"

  defp script_status_class("active"), do: "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-200"
  defp script_status_class("inactive"), do: "bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-200"
  defp script_status_class(_), do: "bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-200"

  defp confidence_badge_class(percent) when percent >= 80,
    do: "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-200"

  defp confidence_badge_class(percent) when percent >= 60,
    do: "bg-blue-100 text-blue-800 dark:bg-blue-900 dark:text-blue-200"

  defp confidence_badge_class(percent) when percent >= 40,
    do: "bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-200"

  defp confidence_badge_class(_), do: "bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-300"
end
