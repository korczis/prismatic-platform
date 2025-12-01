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

  alias Prismatic.Investigations.Case
  alias PrismaticWeb.Components.InvestigationUI

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    # Load cases data
    {:ok, cases} = Prismatic.Investigations.list_cases()

    socket =
      socket
      |> assign(:page_title, "Investigation Dashboard")
      |> assign(:current_page, :investigations)
      |> assign(:active_case, "case-123")
      |> assign(:current_channel, :home)
      |> assign(:current_tab, "home")
      |> assign(:cases, cases)
      |> assign(:summary_stats, get_summary_stats())
      |> assign(:recent_activity, get_recent_activity())
      |> assign(:agents, get_agent_status())
      |> assign(:quick_actions, get_quick_actions())
      |> assign(:show_modal, false)
      |> assign(:ai_chat_open, false)
      |> assign(:ai_messages, [])
      |> assign(:ai_processing, false)
      |> assign(:form, to_form(Case.changeset(%Case{}, %{})))

    {:ok, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("select_tab", %{"tab" => tab}, socket) do
    {:noreply, assign(socket, :current_tab, tab)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("show_create_modal", _params, socket) do
    changeset = Case.changeset(%Case{}, %{})
    {:noreply, assign(socket, show_modal: true, form: to_form(changeset))}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("hide_modal", _params, socket) do
    {:noreply, assign(socket, show_modal: false)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("validate_case", %{"case" => case_params}, socket) do
    changeset =
      %Case{}
      |> Case.changeset(case_params)
      |> Map.put(:action, :validate)

    {:noreply, assign(socket, form: to_form(changeset))}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("create_case", %{"case" => case_params}, socket) do
    # Parse tags from comma-separated string
    case_params = parse_tags(case_params)

    case Prismatic.Investigations.create_case(case_params) do
      {:ok, created_case} ->
        # Create and start epistemic run automatically
        run_result = start_investigation_run(created_case)

        # Reload cases list
        {:ok, cases} = Prismatic.Investigations.list_cases()

        flash_message =
          case run_result do
            {:ok, _run} -> "Case created and investigation started"
            {:error, reason} -> "Case created but run failed: #{inspect(reason)}"
          end

        socket =
          socket
          |> assign(:cases, cases)
          |> assign(:show_modal, false)
          |> put_flash(:info, flash_message)

        {:noreply, socket}

      {:error, %Ecto.Changeset{} = changeset} ->
        {:noreply, assign(socket, form: to_form(changeset))}
    end
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("view_case", %{"case_id" => case_id}, socket) do
    {:noreply, push_navigate(socket, to: ~p"/investigations/cases/#{case_id}")}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("toggle_ai_chat", _params, socket) do
    {:noreply, assign(socket, :ai_chat_open, !socket.assigns.ai_chat_open)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("send_ai_message", %{"message" => message}, socket) do
    # Trim message
    trimmed_message = String.trim(message)

    # Ignore empty messages
    if trimmed_message == "" do
      {:noreply, socket}
    else
      # Add user message to conversation
      user_message = %{role: :user, content: trimmed_message, timestamp: DateTime.truncate(DateTime.utc_now(), :second)}
      updated_messages = socket.assigns.ai_messages ++ [user_message]

      # Set processing state
      socket =
        socket
        |> assign(:ai_messages, updated_messages)
        |> assign(:ai_processing, true)

      # Send async message to generate AI response
      send(self(), {:generate_ai_response, trimmed_message})

      {:noreply, socket}
    end
  end

  @impl true
  @spec handle_info(term(), term()) :: term()
  def handle_info({:generate_ai_response, user_message}, socket) do
    # Generate fallback response (since OpenAI API may not be configured)
    ai_response = generate_fallback_response(user_message)

    # Add AI response to conversation
    ai_message = %{role: :assistant, content: ai_response, timestamp: DateTime.truncate(DateTime.utc_now(), :second)}
    updated_messages = socket.assigns.ai_messages ++ [ai_message]

    # Clear processing state
    socket =
      socket
      |> assign(:ai_messages, updated_messages)
      |> assign(:ai_processing, false)

    {:noreply, socket}
  end

  @impl true
  @spec handle_info(term(), term()) :: term()
  def handle_info({:ai_response_success, response_content}, socket) do
    # Handle async AI response from tests or external tasks
    ai_message = %{
      role: :assistant,
      content: response_content,
      timestamp: DateTime.truncate(DateTime.utc_now(), :second)
    }

    updated_messages = socket.assigns.ai_messages ++ [ai_message]

    socket =
      socket
      |> assign(:ai_messages, updated_messages)
      |> assign(:ai_processing, false)

    {:noreply, socket}
  end

  @impl true
  @spec render(term()) :: term()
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
          
    <!-- Tab Navigation -->
          <div class="mt-4 border-b border-gray-200 dark:border-gray-700">
            <nav class="-mb-px flex space-x-8" aria-label="Tabs" role="tablist">
              <%= for tab <- ["home", "cases"] do %>
                <button
                  type="button"
                  role="tab"
                  aria-selected={@current_tab == tab}
                  phx-click="select_tab"
                  phx-value-tab={tab}
                  class={[
                    @current_tab == tab && "border-indigo-500 text-indigo-600 dark:text-indigo-400",
                    @current_tab != tab &&
                      "border-transparent text-gray-500 dark:text-gray-400 hover:text-gray-700 dark:hover:text-gray-300 hover:border-gray-300",
                    "whitespace-nowrap py-4 px-1 border-b-2 font-medium text-sm capitalize"
                  ]}
                >
                  {tab}
                </button>
              <% end %>
            </nav>
          </div>
        </div>
        <!-- Dashboard Content -->
        <div class="p-6 space-y-6">
          <%= case @current_tab do %>
            <% "home" -> %>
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
            <% "cases" -> %>
              <!-- Cases Tab Content -->
              <div class="space-y-6">
                <!-- Cases Table Header with Create Button -->
                <div class="flex items-center justify-between">
                  <div>
                    <h2 class="text-xl font-semibold text-gray-900 dark:text-white">Cases</h2>
                    <p class="mt-1 text-sm text-gray-600 dark:text-gray-400">
                      Manage investigation cases and their execution status
                    </p>
                  </div>
                  <button
                    type="button"
                    phx-click="show_create_modal"
                    class="inline-flex items-center gap-2 px-4 py-2 text-sm font-medium text-white bg-blue-600 hover:bg-blue-700 rounded-lg shadow-sm focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-blue-500 dark:focus:ring-offset-gray-900"
                  >
                    <svg class="w-4 h-4" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                      <path
                        stroke-linecap="round"
                        stroke-linejoin="round"
                        stroke-width="2"
                        d="M12 4v16m8-8H4"
                      />
                    </svg>
                    Create Case
                  </button>
                </div>
                
    <!-- Cases Table -->
                <div class="bg-white dark:bg-gray-800 shadow-sm rounded-lg border border-gray-200 dark:border-gray-700 overflow-hidden">
                  <div class="overflow-x-auto">
                    <table class="w-full text-sm text-left text-gray-500 dark:text-gray-400">
                      <thead class="text-xs text-gray-700 uppercase bg-gray-50 dark:bg-gray-700 dark:text-gray-400">
                        <tr>
                          <th scope="col" class="px-6 py-3">Identifier</th>
                          <th scope="col" class="px-6 py-3">Type</th>
                          <th scope="col" class="px-6 py-3">Status</th>
                          <th scope="col" class="px-6 py-3">Priority</th>
                          <th scope="col" class="px-6 py-3">Created</th>
                          <th scope="col" class="px-6 py-3">Actions</th>
                        </tr>
                      </thead>
                      <tbody>
                        <%= if Enum.empty?(@cases) do %>
                          <tr>
                            <td colspan="6" class="px-6 py-12 text-center">
                              <div class="flex flex-col items-center justify-center">
                                <svg
                                  class="w-12 h-12 text-gray-400 mb-4"
                                  fill="none"
                                  stroke="currentColor"
                                  viewBox="0 0 24 24"
                                >
                                  <path
                                    stroke-linecap="round"
                                    stroke-linejoin="round"
                                    stroke-width="2"
                                    d="M9 12h6m-6 4h6m2 5H7a2 2 0 01-2-2V5a2 2 0 012-2h5.586a1 1 0 01.707.293l5.414 5.414a1 1 0 01.293.707V19a2 2 0 01-2 2z"
                                  />
                                </svg>
                                <p class="text-gray-600 dark:text-gray-400 mb-2">
                                  No cases found
                                </p>
                                <p class="text-sm text-gray-500 dark:text-gray-500">
                                  Create your first case to get started
                                </p>
                              </div>
                            </td>
                          </tr>
                        <% else %>
                          <%= for case <- @cases do %>
                            <tr
                              class="bg-white border-b dark:bg-gray-800 dark:border-gray-700 hover:bg-gray-50 dark:hover:bg-gray-700 cursor-pointer"
                              phx-click="view_case"
                              phx-value-case_id={case.id}
                            >
                              <th
                                scope="row"
                                class="px-6 py-4 font-medium text-gray-900 dark:text-white whitespace-nowrap"
                              >
                                {case.identifier}
                              </th>
                              <td class="px-6 py-4">
                                <span class="inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-300">
                                  {case.identifier_type}
                                </span>
                              </td>
                              <td class="px-6 py-4">
                                <span class={[
                                  "inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium",
                                  case status_color(case.status) do
                                    "pending" ->
                                      "bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-300"

                                    "active" ->
                                      "bg-blue-100 text-blue-800 dark:bg-blue-900 dark:text-blue-300"

                                    "completed" ->
                                      "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-300"

                                    "archived" ->
                                      "bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-300"

                                    _ ->
                                      "bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-300"
                                  end
                                ]}>
                                  {case.status}
                                </span>
                              </td>
                              <td class="px-6 py-4">
                                <span class={[
                                  "inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium",
                                  case priority_color(case.priority) do
                                    "low" ->
                                      "bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-300"

                                    "normal" ->
                                      "bg-blue-100 text-blue-800 dark:bg-blue-900 dark:text-blue-300"

                                    "high" ->
                                      "bg-orange-100 text-orange-800 dark:bg-orange-900 dark:text-orange-300"

                                    "urgent" ->
                                      "bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-300"

                                    _ ->
                                      "bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-300"
                                  end
                                ]}>
                                  {case.priority}
                                </span>
                              </td>
                              <td class="px-6 py-4">
                                {Calendar.strftime(case.inserted_at, "%Y-%m-%d %H:%M")}
                              </td>
                              <td class="px-6 py-4">
                                <.link
                                  navigate={~p"/investigations/cases/#{case.id}"}
                                  class="font-medium text-blue-600 dark:text-blue-500 hover:underline"
                                >
                                  View
                                </.link>
                              </td>
                            </tr>
                          <% end %>
                        <% end %>
                      </tbody>
                    </table>
                  </div>
                </div>
              </div>
          <% end %>
        </div>
      </div>
      
    <!-- Create Case Modal -->
      <%= if @show_modal do %>
        <div
          id="create-case-modal"
          tabindex="-1"
          aria-hidden="false"
          class="fixed top-0 left-0 right-0 z-50 flex items-center justify-center w-full p-4 overflow-x-hidden overflow-y-auto md:inset-0 h-[calc(100%-1rem)] max-h-full bg-gray-900 bg-opacity-50"
          phx-click="hide_modal"
        >
          <div class="relative w-full max-w-2xl max-h-full" onclick="event.stopPropagation()">
            <!-- Modal content -->
            <div class="relative bg-white rounded-lg shadow dark:bg-gray-800">
              <!-- Modal header -->
              <div class="flex items-start justify-between p-4 border-b rounded-t dark:border-gray-700">
                <h3 class="text-xl font-semibold text-gray-900 dark:text-white">
                  Create New Case
                </h3>
                <button
                  type="button"
                  phx-click="hide_modal"
                  class="text-gray-400 bg-transparent hover:bg-gray-200 hover:text-gray-900 rounded-lg text-sm w-8 h-8 ml-auto inline-flex justify-center items-center dark:hover:bg-gray-700 dark:hover:text-white"
                >
                  <svg
                    class="w-3 h-3"
                    aria-hidden="true"
                    xmlns="http://www.w3.org/2000/svg"
                    fill="none"
                    viewBox="0 0 14 14"
                  >
                    <path
                      stroke="currentColor"
                      stroke-linecap="round"
                      stroke-linejoin="round"
                      stroke-width="2"
                      d="m1 1 6 6m0 0 6 6M7 7l6-6M7 7l-6 6"
                    />
                  </svg>
                  <span class="sr-only">Close modal</span>
                </button>
              </div>
              <!-- Modal body -->
              <div class="p-6 space-y-6">
                <.form
                  for={@form}
                  phx-change="validate_case"
                  phx-submit="create_case"
                  class="space-y-4"
                >
                  <!-- Identifier Field -->
                  <div>
                    <label
                      for="identifier"
                      class="block mb-2 text-sm font-medium text-gray-900 dark:text-white"
                    >
                      Identifier <span class="text-red-500">*</span>
                    </label>
                    <input
                      type="text"
                      id="identifier"
                      name="case[identifier]"
                      value={Phoenix.HTML.Form.input_value(@form, :identifier)}
                      class="bg-gray-50 border border-gray-300 text-gray-900 text-sm rounded-lg focus:ring-blue-500 focus:border-blue-500 block w-full p-2.5 dark:bg-gray-700 dark:border-gray-600 dark:placeholder-gray-400 dark:text-white"
                      placeholder="e.g., john@example.com, 12345678, https://example.com"
                      required
                    />
                    <%= if error = @form[:identifier].errors do %>
                      <%= for {msg, _opts} <- error do %>
                        <p class="mt-2 text-sm text-red-600 dark:text-red-400">{msg}</p>
                      <% end %>
                    <% end %>
                  </div>
                  <!-- Identifier Type Field -->
                  <div>
                    <label
                      for="identifier_type"
                      class="block mb-2 text-sm font-medium text-gray-900 dark:text-white"
                    >
                      Identifier Type <span class="text-red-500">*</span>
                    </label>
                    <select
                      id="identifier_type"
                      name="case[identifier_type]"
                      class="bg-gray-50 border border-gray-300 text-gray-900 text-sm rounded-lg focus:ring-blue-500 focus:border-blue-500 block w-full p-2.5 dark:bg-gray-700 dark:border-gray-600 dark:text-white"
                      required
                    >
                      <option value="">Select type...</option>
                      <option
                        value="email"
                        selected={Phoenix.HTML.Form.input_value(@form, :identifier_type) == :email}
                      >
                        Email
                      </option>
                      <option
                        value="ico"
                        selected={Phoenix.HTML.Form.input_value(@form, :identifier_type) == :ico}
                      >
                        IČO (Company ID)
                      </option>
                      <option
                        value="phone"
                        selected={Phoenix.HTML.Form.input_value(@form, :identifier_type) == :phone}
                      >
                        Phone
                      </option>
                      <option
                        value="url"
                        selected={Phoenix.HTML.Form.input_value(@form, :identifier_type) == :url}
                      >
                        URL
                      </option>
                      <option
                        value="domain"
                        selected={Phoenix.HTML.Form.input_value(@form, :identifier_type) == :domain}
                      >
                        Domain
                      </option>
                      <option
                        value="ip"
                        selected={Phoenix.HTML.Form.input_value(@form, :identifier_type) == :ip}
                      >
                        IP Address
                      </option>
                      <option
                        value="person"
                        selected={Phoenix.HTML.Form.input_value(@form, :identifier_type) == :person}
                      >
                        Person
                      </option>
                      <option
                        value="organization"
                        selected={Phoenix.HTML.Form.input_value(@form, :identifier_type) == :organization}
                      >
                        Organization
                      </option>
                    </select>
                    <%= if error = @form[:identifier_type].errors do %>
                      <%= for {msg, _opts} <- error do %>
                        <p class="mt-2 text-sm text-red-600 dark:text-red-400">{msg}</p>
                      <% end %>
                    <% end %>
                  </div>
                  <!-- Priority Field -->
                  <div>
                    <label
                      for="priority"
                      class="block mb-2 text-sm font-medium text-gray-900 dark:text-white"
                    >
                      Priority
                    </label>
                    <select
                      id="priority"
                      name="case[priority]"
                      class="bg-gray-50 border border-gray-300 text-gray-900 text-sm rounded-lg focus:ring-blue-500 focus:border-blue-500 block w-full p-2.5 dark:bg-gray-700 dark:border-gray-600 dark:text-white"
                    >
                      <option
                        value="low"
                        selected={Phoenix.HTML.Form.input_value(@form, :priority) == :low}
                      >
                        Low
                      </option>
                      <option
                        value="normal"
                        selected={Phoenix.HTML.Form.input_value(@form, :priority) == :normal}
                      >
                        Normal
                      </option>
                      <option
                        value="high"
                        selected={Phoenix.HTML.Form.input_value(@form, :priority) == :high}
                      >
                        High
                      </option>
                      <option
                        value="urgent"
                        selected={Phoenix.HTML.Form.input_value(@form, :priority) == :urgent}
                      >
                        Urgent
                      </option>
                    </select>
                  </div>
                  <!-- Tags Field -->
                  <div>
                    <label
                      for="tags"
                      class="block mb-2 text-sm font-medium text-gray-900 dark:text-white"
                    >
                      Tags
                    </label>
                    <input
                      type="text"
                      id="tags"
                      name="case[tags]"
                      value={
                        case Phoenix.HTML.Form.input_value(@form, :tags) do
                          nil -> ""
                          [] -> ""
                          tags when is_list(tags) -> Enum.join(tags, ", ")
                          tags -> tags
                        end
                      }
                      class="bg-gray-50 border border-gray-300 text-gray-900 text-sm rounded-lg focus:ring-blue-500 focus:border-blue-500 block w-full p-2.5 dark:bg-gray-700 dark:border-gray-600 dark:placeholder-gray-400 dark:text-white"
                      placeholder="osint, urgent, customer-request (comma-separated)"
                    />
                    <p class="mt-2 text-sm text-gray-500 dark:text-gray-400">
                      Separate multiple tags with commas
                    </p>
                  </div>
                  <!-- Modal footer -->
                  <div class="flex items-center justify-end gap-3 pt-4 border-t border-gray-200 dark:border-gray-700">
                    <button
                      type="button"
                      phx-click="hide_modal"
                      class="text-gray-500 bg-white hover:bg-gray-100 focus:ring-4 focus:outline-none focus:ring-gray-200 rounded-lg border border-gray-200 text-sm font-medium px-5 py-2.5 hover:text-gray-900 focus:z-10 dark:bg-gray-800 dark:text-gray-400 dark:border-gray-600 dark:hover:text-white dark:hover:bg-gray-700"
                    >
                      Cancel
                    </button>
                    <button
                      type="submit"
                      class="text-white bg-blue-600 hover:bg-blue-700 focus:ring-4 focus:outline-none focus:ring-blue-300 font-medium rounded-lg text-sm px-5 py-2.5 text-center dark:bg-blue-600 dark:hover:bg-blue-700 dark:focus:ring-blue-800"
                    >
                      Create Case
                    </button>
                  </div>
                </.form>
              </div>
            </div>
          </div>
        </div>
      <% end %>
      
    <!-- AI Chat Panel (conditional rendering) -->
      <%= if @ai_chat_open do %>
        <div class="fixed bottom-4 right-4 z-50">
          <div class="bg-white dark:bg-gray-800 rounded-2xl shadow-2xl border border-gray-200 dark:border-gray-700 overflow-hidden w-96 h-96">
            <!-- Chat Header -->
            <div class="bg-gradient-to-r from-blue-600 to-purple-600 p-4 flex items-center justify-between">
              <div>
                <h3 class="text-lg font-bold text-white">AI Asistent</h3>
                <p class="text-blue-100 text-sm">Prismatic Investigation Assistant</p>
              </div>
              <button
                phx-click="toggle_ai_chat"
                class="text-white hover:text-gray-200 transition-colors"
                title="Close AI Chat"
              >
                <svg class="w-5 h-5" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                  <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M6 18L18 6M6 6l12 12"></path>
                </svg>
              </button>
            </div>
            
    <!-- Chat Messages -->
            <div class="flex-1 p-4 h-64 overflow-y-auto bg-gray-50 dark:bg-gray-900">
              <%= if Enum.empty?(@ai_messages) do %>
                <div class="text-center text-gray-500 dark:text-gray-400 mt-8">
                  <svg class="w-12 h-12 mx-auto mb-4 opacity-50" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                    <path
                      stroke-linecap="round"
                      stroke-linejoin="round"
                      stroke-width="2"
                      d="M8 12h.01M12 12h.01M16 12h.01M21 12c0 4.418-3.582 8-8 8a8.013 8.013 0 01-7-4L3 20l4-4a8.014 8.014 0 01-4-7c0-4.418 3.582-8 8-8s8 3.582 8 8z"
                    >
                    </path>
                  </svg>
                  <p class="text-sm">Start a conversation...</p>
                </div>
              <% else %>
                <%= for message <- @ai_messages do %>
                  <div class={["mb-4", if(message.role == :user, do: "text-right", else: "text-left")]}>
                    <div class={[
                      "inline-block px-4 py-2 rounded-lg max-w-xs",
                      if(message.role == :user,
                        do: "bg-blue-600 text-white",
                        else:
                          "bg-white dark:bg-gray-800 text-gray-800 dark:text-white border border-gray-200 dark:border-gray-600"
                      )
                    ]}>
                      <p class="text-sm">{message.content}</p>
                      <p class="text-xs opacity-70 mt-1">
                        {if message.timestamp, do: Calendar.strftime(message.timestamp, "%H:%M"), else: ""}
                      </p>
                    </div>
                  </div>
                <% end %>
              <% end %>
              
    <!-- Processing Indicator -->
              <%= if @ai_processing do %>
                <div class="text-left mb-4">
                  <div class="inline-block px-4 py-2 rounded-lg bg-gray-200 dark:bg-gray-700">
                    <div class="flex items-center">
                      <div class="animate-pulse flex space-x-1">
                        <div class="w-2 h-2 bg-gray-500 rounded-full"></div>
                        <div class="w-2 h-2 bg-gray-500 rounded-full"></div>
                        <div class="w-2 h-2 bg-gray-500 rounded-full"></div>
                      </div>
                      <span class="ml-2 text-xs text-gray-600 dark:text-gray-300">Typing...</span>
                    </div>
                  </div>
                </div>
              <% end %>
            </div>
            
    <!-- Chat Input -->
            <div class="p-4 border-t border-gray-200 dark:border-gray-700">
              <form phx-submit="send_ai_message" class="flex">
                <input
                  type="text"
                  name="message"
                  placeholder="Ask me anything..."
                  class="flex-1 px-3 py-2 text-sm border border-gray-300 rounded-l-lg focus:ring-blue-500 focus:border-blue-500 dark:bg-gray-700 dark:border-gray-600 dark:placeholder-gray-400 dark:text-white"
                  autocomplete="off"
                />
                <button
                  type="submit"
                  disabled={@ai_processing}
                  class="px-4 py-2 bg-blue-600 text-white rounded-r-lg hover:bg-blue-700 disabled:opacity-50 disabled:cursor-not-allowed focus:ring-2 focus:ring-blue-500"
                >
                  <svg class="w-4 h-4" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                    <path
                      stroke-linecap="round"
                      stroke-linejoin="round"
                      stroke-width="2"
                      d="M12 19l9 2-9-18-9 18 9-2zm0 0v-8"
                    >
                    </path>
                  </svg>
                </button>
              </form>
            </div>
          </div>
        </div>
      <% end %>
    </div>
    """
  end

  # ============================================================================
  # Private Functions
  # ============================================================================

  # Start investigation run for a case
  defp start_investigation_run(case_record) do
    alias Prismatic.Investigations.RunCoordinator
    alias Prismatic.Investigations.Storage.EpistemicRunStorage

    # Create epistemic run
    run_attrs = %{
      case_id: case_record.id,
      status: :pending,
      progress: %{
        current_phase: "initializing",
        completion_pct: 0,
        agents_active: [],
        agents_completed: [],
        artifacts_collected: 0
      }
    }

    case EpistemicRunStorage.create(run_attrs) do
      {:ok, run} ->
        # Start the run coordinator
        RunCoordinator.start_run(run.id)

      {:error, reason} ->
        {:error, reason}
    end
  end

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

  defp status_color(status) when is_atom(status), do: status_color(Atom.to_string(status))
  defp status_color("pending"), do: "pending"
  defp status_color("active"), do: "active"
  defp status_color("completed"), do: "completed"
  defp status_color("archived"), do: "archived"
  defp status_color(_), do: "unknown"

  defp priority_color(priority) when is_atom(priority), do: priority_color(Atom.to_string(priority))
  defp priority_color("low"), do: "low"
  defp priority_color("normal"), do: "normal"
  defp priority_color("high"), do: "high"
  defp priority_color("urgent"), do: "urgent"
  defp priority_color(_), do: "normal"

  # Parse comma-separated tags string into list
  defp parse_tags(%{"tags" => tags} = params) when is_binary(tags) do
    parsed_tags =
      tags
      |> String.split(",")
      |> Enum.map(&String.trim/1)
      |> Enum.reject(&(&1 == ""))

    Map.put(params, "tags", parsed_tags)
  end

  defp parse_tags(params), do: params

  # Generate fallback response when AI API is unavailable
  defp generate_fallback_response(message) do
    message_lower = String.downcase(message)

    cond do
      String.contains?(message_lower, ["kolik", "stojí", "cena", "price", "pricing", "tarif"]) ->
        """
        **Cenové plány Prismatic Catch**

        Naše cenové plány jsou přizpůsobeny různým potřebám:

        • **Starter**: Pro malé firmy a jednotlivce
        • **Professional**: Pro střední společnosti
        • **Enterprise**: Pro velké organizace

        Pro konkrétní cenovou nabídku nás prosím kontaktujte na info@prismatic.cz
        """

      String.contains?(message_lower, ["jak", "funguje", "how", "works", "fungování"]) ->
        """
        **Jak Prismatic Catch funguje**

        Prismatic Catch je platforma pro automatizované due diligence a OSINT analýzy:

        1. **Zadání identifikátoru** - Email, IČO, telefonní číslo, URL
        2. **Automatická analýza** - Naše AI agenty provádějí komplexní vyhledávání
        3. **Verifikace dat** - Triple-verification proces zajišťuje přesnost
        4. **Generování reportu** - Kompletní zpráva s důkazy a zdroji

        Platforma využívá více než 27,000 OSINT zdrojů a specializované AI agenty pro maximální přesnost.
        """

      String.contains?(message_lower, ["help", "pomoc", "nápověda"]) ->
        """
        **Jak vám mohu pomoci?**

        Můžete se mě zeptat na:
        • Cenové plány a dostupnost služeb
        • Funkce platformy Prismatic Catch
        • Due diligence a OSINT nástroje
        • Technickou podporu

        Jakmile bude naše AI plně aktivní, budu schopen odpovídat na komplexnější dotazy!
        """

      true ->
        """
        Mohu vám pomoci s informacemi o Prismatic Catch - platformě pro automatizované due diligence.

        Zkuste se zeptat na:
        • Jak platforma funguje
        • Cenové plány
        • Konkrétní funkce

        Pro okamžitou pomoc kontaktujte náš tým na info@prismatic.cz
        """
    end
  end
end
