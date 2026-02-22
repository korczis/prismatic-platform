defmodule PrismaticWeb.Academy.DashboardLive do
  @moduledoc """
  Academy Dashboard - Main landing page for Prismatic Academy.

  Features:
  - Overview stats (total cases, active sessions, completion rate, health)
  - Cases grid with difficulty badges, duration, and tags
  - Quick navigation to case details and learning paths

  Route: /academy
  """

  use PrismaticWeb, :live_view

  @impl true
  def mount(_params, _session, socket) do
    # Load all data
    {:ok, all_cases} = PrismaticAcademy.list_cases()
    {:ok, filter_options} = PrismaticAcademy.get_filter_options()

    socket =
      socket
      |> assign(:page_title, "Prismatic Academy")
      |> assign(:all_cases, all_cases)
      |> assign(:filter_options, filter_options)
      |> assign(:search_query, "")
      |> assign(:selected_difficulty, "all")
      |> assign(:selected_lab_type, "all")
      |> assign(:selected_duration_range, "all")
      |> assign(:selected_tags, [])
      |> assign(:sort_by, nil)
      |> assign(:sort_order, "asc")
      |> assign(:page, 1)
      |> assign(:per_page, 12)
      |> assign(:view_mode, "grid")
      |> assign(:filters_expanded, false)
      |> load_dashboard_data()
      |> load_filtered_cases()

    {:ok, socket}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="p-6 bg-gray-950 min-h-screen">
      <!-- Breadcrumb -->
      <nav class="flex mb-4" aria-label="Breadcrumb">
        <ol class="inline-flex items-center space-x-1 md:space-x-3">
          <li class="inline-flex items-center">
            <span class="inline-flex items-center text-sm font-medium text-gray-300">
              <svg
                class="w-3 h-3 mr-2.5"
                aria-hidden="true"
                xmlns="http://www.w3.org/2000/svg"
                fill="currentColor"
                viewBox="0 0 20 20"
              >
                <path d="M10.707 2.293a1 1 0 00-1.414 0l-7 7a1 1 0 001.414 1.414L4 10.414V17a1 1 0 001 1h2a1 1 0 001-1v-2a1 1 0 011-1h2a1 1 0 011 1v2a1 1 0 001 1h2a1 1 0 001-1v-6.586l.293.293a1 1 0 001.414-1.414l-7-7z" />
              </svg>
              Academy
            </span>
          </li>
        </ol>
      </nav>
      <!-- Header -->
      <div class="mb-8 flex justify-between items-start">
        <div>
          <h1 class="text-3xl font-bold text-white">
            Prismatic Academy
          </h1>
          <p class="mt-2 text-gray-400">
            Interactive learning platform with evidence-based cases and real-world scenarios
          </p>
        </div>
        <.link
          navigate="/ide"
          class="inline-flex items-center px-4 py-2 text-sm font-medium text-white bg-blue-600 rounded-lg hover:bg-blue-700 focus:ring-4 focus:ring-blue-300 dark:focus:ring-blue-900"
        >
          <svg class="w-4 h-4 mr-2" fill="none" stroke="currentColor" viewBox="0 0 24 24">
            <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M10 20l4-16m4 4l4 4-4 4M6 16l-4-4 4-4" />
          </svg>
          Launch IDE
        </.link>
      </div>
      <!-- Stats Grid -->
      <div class="grid grid-cols-2 md:grid-cols-4 gap-4 mb-8">
        <div class="bg-white/[0.03] rounded-lg shadow p-4">
          <div class="text-sm text-gray-400">Total Cases</div>
          <div class="text-2xl font-bold text-white mt-1">
            {@stats.total_cases}
          </div>
        </div>
        <div class="bg-white/[0.03] rounded-lg shadow p-4">
          <div class="text-sm text-gray-400">Active Sessions</div>
          <div class="text-2xl font-bold text-blue-600 mt-1">
            {@stats.active_sessions}
          </div>
        </div>
        <div class="bg-white/[0.03] rounded-lg shadow p-4">
          <div class="text-sm text-gray-400">Completion Rate</div>
          <div class="text-2xl font-bold text-green-600 mt-1">
            {@stats.completion_rate}
          </div>
        </div>
        <div class="bg-white/[0.03] rounded-lg shadow p-4">
          <div class="flex items-center justify-between">
            <div class="text-sm text-gray-400">Health</div>
            <span class={health_indicator_class(@stats.health_status)}>
              {@stats.health_status}
            </span>
          </div>
          <div class="text-2xl font-bold text-white mt-1">
            {@stats.total_users}
            <span class="text-sm font-normal text-gray-400">users</span>
          </div>
        </div>
      </div>
      <!-- Cases Section with Advanced Controls -->
      <div class="mb-8">
        <!-- Header with Search and Controls -->
        <div class="flex flex-col lg:flex-row lg:items-center justify-between gap-4 mb-6">
          <div class="flex-1">
            <h2 class="text-lg font-semibold text-white mb-2">
              Academy Cases
            </h2>
            <div class="flex items-center gap-4 text-sm text-gray-400">
              <span>
                Showing <%= if assigns[:filtered_cases] && assigns[:pagination] do %>
                  <%= (@pagination.page - 1) * @pagination.per_page + 1 %>-<%= min(@pagination.page * @pagination.per_page, @pagination.total_count) %> of <%= @pagination.total_count %>
                <% else %>
                  <%= @stats.total_cases %>
                <% end %> cases
              </span>
              <%= if has_any_filters?(assigns) do %>
                <button
                  phx-click="clear_filters"
                  class="text-blue-400 hover:text-blue-300 transition-colors"
                >
                  Clear filters
                </button>
              <% end %>
            </div>
          </div>

          <!-- Search Bar -->
          <div class="flex-1 max-w-md">
            <form phx-change="search" phx-submit="search">
              <div class="relative">
                <input
                  type="text"
                  name="search[query]"
                  value={@search_query}
                  placeholder="Search cases..."
                  class="w-full pl-10 pr-4 py-2 bg-white/[0.05] border border-gray-700 rounded-lg text-white placeholder-gray-400 focus:ring-2 focus:ring-blue-500 focus:border-transparent"
                />
                <div class="absolute inset-y-0 left-0 flex items-center pl-3">
                  <svg class="h-4 w-4 text-gray-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                    <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M21 21l-6-6m2-5a7 7 0 11-14 0 7 7 0 0114 0z" />
                  </svg>
                </div>
              </div>
            </form>
          </div>
        </div>

        <!-- Filter Controls -->
        <div class="mb-6">
          <div class="flex items-center justify-between mb-3">
            <button
              phx-click="toggle_filters"
              class="flex items-center gap-2 text-gray-300 hover:text-white transition-colors"
            >
              <svg
                class={"w-4 h-4 transition-transform #{if @filters_expanded, do: "rotate-90", else: ""}"}
                fill="none"
                stroke="currentColor"
                viewBox="0 0 24 24"
              >
                <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M9 5l7 7-7 7" />
              </svg>
              Filters
            </button>

            <!-- Sort and View Controls -->
            <div class="flex items-center gap-4">
              <!-- Sort Dropdown -->
              <div class="relative">
                <select
                  phx-change="sort"
                  name="field"
                  class="appearance-none bg-white/[0.05] border border-gray-700 rounded-lg px-3 py-2 pr-8 text-white text-sm focus:ring-2 focus:ring-blue-500"
                >
                  <option value="">Default order</option>
                  <option value="title" selected={@sort_by == "title"}>Title</option>
                  <option value="difficulty" selected={@sort_by == "difficulty"}>Difficulty</option>
                  <option value="duration" selected={@sort_by == "duration"}>Duration</option>
                </select>
                <div class="absolute inset-y-0 right-0 flex items-center pr-2 pointer-events-none">
                  <svg class="h-4 w-4 text-gray-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                    <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M19 9l-7 7-7-7" />
                  </svg>
                </div>
              </div>

              <!-- Per Page Selector -->
              <div class="relative">
                <select
                  phx-change="change_per_page"
                  name="per_page"
                  class="appearance-none bg-white/[0.05] border border-gray-700 rounded-lg px-3 py-2 pr-8 text-white text-sm focus:ring-2 focus:ring-blue-500"
                >
                  <option value="12" selected={@per_page == 12}>12 per page</option>
                  <option value="24" selected={@per_page == 24}>24 per page</option>
                  <option value="48" selected={@per_page == 48}>48 per page</option>
                </select>
                <div class="absolute inset-y-0 right-0 flex items-center pr-2 pointer-events-none">
                  <svg class="h-4 w-4 text-gray-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                    <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M19 9l-7 7-7-7" />
                  </svg>
                </div>
              </div>
            </div>
          </div>

          <!-- Expanded Filters -->
          <%= if @filters_expanded do %>
            <div class="grid grid-cols-1 md:grid-cols-3 gap-4 p-4 bg-white/[0.02] rounded-lg">
              <!-- Difficulty Filter -->
              <div>
                <label class="block text-sm font-medium text-gray-300 mb-2">Difficulty</label>
                <select
                  phx-change="filter_difficulty"
                  name="difficulty"
                  class="w-full appearance-none bg-white/[0.05] border border-gray-700 rounded-lg px-3 py-2 text-white text-sm focus:ring-2 focus:ring-blue-500"
                >
                  <option value="all" selected={@selected_difficulty == "all"}>All levels</option>
                  <%= for difficulty <- @filter_options.difficulties do %>
                    <option value={difficulty} selected={@selected_difficulty == difficulty}>
                      <%= String.capitalize(difficulty) %>
                    </option>
                  <% end %>
                </select>
              </div>

              <!-- Lab Type Filter -->
              <div>
                <label class="block text-sm font-medium text-gray-300 mb-2">Lab Type</label>
                <select
                  phx-change="filter_lab_type"
                  name="lab_type"
                  class="w-full appearance-none bg-white/[0.05] border border-gray-700 rounded-lg px-3 py-2 text-white text-sm focus:ring-2 focus:ring-blue-500"
                >
                  <option value="all" selected={@selected_lab_type == "all"}>All types</option>
                  <%= for lab_type <- @filter_options.lab_types do %>
                    <option value={lab_type} selected={@selected_lab_type == lab_type}>
                      <%= String.capitalize(lab_type) %>
                    </option>
                  <% end %>
                </select>
              </div>

              <!-- Duration Filter -->
              <div>
                <label class="block text-sm font-medium text-gray-300 mb-2">Duration</label>
                <select
                  phx-change="filter_duration"
                  name="duration_range"
                  class="w-full appearance-none bg-white/[0.05] border border-gray-700 rounded-lg px-3 py-2 text-white text-sm focus:ring-2 focus:ring-blue-500"
                >
                  <option value="all" selected={@selected_duration_range == "all"}>All durations</option>
                  <%= for range <- @filter_options.duration_ranges do %>
                    <option value={range.value} selected={@selected_duration_range == range.value}>
                      <%= range.label %>
                    </option>
                  <% end %>
                </select>
              </div>
            </div>
          <% end %>
        </div>

        <!-- Cases Grid -->
        <%= if assigns[:filtered_cases] && Enum.empty?(@filtered_cases) do %>
          <div class="bg-white/[0.03] rounded-lg shadow p-12 text-center">
            <svg
              class="mx-auto h-12 w-12 text-gray-400"
              fill="none"
              stroke="currentColor"
              viewBox="0 0 24 24"
            >
              <path
                stroke-linecap="round"
                stroke-linejoin="round"
                stroke-width="2"
                d="M12 6.253v13m0-13C10.832 5.477 9.246 5 7.5 5S4.168 5.477 3 6.253v13C4.168 18.477 5.754 18 7.5 18s3.332.477 4.5 1.253m0-13C13.168 5.477 14.754 5 16.5 5c1.747 0 3.332.477 4.5 1.253v13C19.832 18.477 18.247 18 16.5 18c-1.746 0-3.332.477-4.5 1.253"
              />
            </svg>
            <h3 class="mt-4 text-lg font-medium text-white">
              No cases match your filters
            </h3>
            <p class="mt-2 text-sm text-gray-400 max-w-sm mx-auto">
              Try adjusting your search terms or filters to find relevant cases.
            </p>
            <button
              phx-click="clear_filters"
              class="mt-4 inline-flex items-center px-4 py-2 text-sm font-medium text-blue-400 hover:text-blue-300 transition-colors"
            >
              Clear all filters
            </button>
          </div>
        <% else %>
          <div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-6 mb-6">
            <%= for academy_case <- (assigns[:filtered_cases] || @cases || []) do %>
              <div class="bg-white/[0.03] rounded-lg shadow hover:shadow-lg transition-shadow flex flex-col">
                <div class="p-6 flex-1">
                  <!-- Difficulty + Lab Type -->
                  <div class="flex items-center gap-2 mb-3">
                    <span class={difficulty_badge_class(academy_case.difficulty)}>
                      {academy_case.difficulty}
                    </span>
                    <span class="px-2 py-0.5 text-xs font-medium rounded bg-white/5 text-gray-300">
                      {academy_case.lab_type}
                    </span>
                  </div>
                  <!-- Title -->
                  <h3 class="text-lg font-semibold text-white mb-2">
                    {academy_case.title}
                  </h3>
                  <!-- Description -->
                  <p class="text-sm text-gray-400 mb-4">
                    {academy_case.description}
                  </p>
                  <!-- Duration -->
                  <div class="flex items-center gap-1.5 text-sm text-gray-400 mb-3">
                    <svg
                      class="w-4 h-4"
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
                    <span>{academy_case.estimated_duration} min</span>
                  </div>
                  <!-- Tags -->
                  <div class="flex flex-wrap gap-1.5">
                    <%= for tag <- academy_case.tags do %>
                      <span class="px-2 py-0.5 text-xs rounded-full bg-blue-500/10 text-blue-300">
                        {tag}
                      </span>
                    <% end %>
                  </div>
                </div>
                <!-- Action -->
                <div class="px-6 pb-6">
                  <.link
                    navigate={~p"/academy/cases/#{academy_case.slug}"}
                    class="inline-flex items-center justify-center w-full gap-2 px-4 py-2 text-sm font-medium text-white bg-blue-600 rounded-lg hover:bg-blue-700 transition-colors"
                  >
                    <svg
                      class="w-4 h-4"
                      fill="none"
                      stroke="currentColor"
                      viewBox="0 0 24 24"
                    >
                      <path
                        stroke-linecap="round"
                        stroke-linejoin="round"
                        stroke-width="2"
                        d="M14.752 11.168l-3.197-2.132A1 1 0 0010 9.87v4.263a1 1 0 001.555.832l3.197-2.132a1 1 0 000-1.664z"
                      />
                      <path
                        stroke-linecap="round"
                        stroke-linejoin="round"
                        stroke-width="2"
                        d="M21 12a9 9 0 11-18 0 9 9 0 0118 0z"
                      />
                    </svg>
                    Start Case
                  </.link>
                </div>
              </div>
            <% end %>
          </div>

          <!-- Pagination -->
          <%= if assigns[:pagination] && @pagination.total_pages > 1 do %>
            <div class="flex items-center justify-between">
              <div class="text-sm text-gray-400">
                Page <%= @pagination.page %> of <%= @pagination.total_pages %>
                (<%= @pagination.total_count %> total cases)
              </div>

              <div class="flex items-center space-x-2">
                <!-- Previous Page -->
                <%= if @pagination.has_prev do %>
                  <button
                    phx-click="paginate"
                    phx-value-page={@pagination.page - 1}
                    class="px-3 py-2 text-sm font-medium text-gray-300 bg-white/[0.05] border border-gray-700 rounded-lg hover:bg-white/[0.08] hover:text-white transition-colors"
                  >
                    Previous
                  </button>
                <% else %>
                  <button
                    disabled
                    class="px-3 py-2 text-sm font-medium text-gray-500 bg-gray-800 border border-gray-700 rounded-lg cursor-not-allowed"
                  >
                    Previous
                  </button>
                <% end %>

                <!-- Page Numbers -->
                <%= for page_num <- max(1, @pagination.page - 2)..min(@pagination.total_pages, @pagination.page + 2) do %>
                  <%= if page_num == @pagination.page do %>
                    <button
                      class="px-3 py-2 text-sm font-medium text-white bg-blue-600 border border-blue-600 rounded-lg"
                    >
                      <%= page_num %>
                    </button>
                  <% else %>
                    <button
                      phx-click="paginate"
                      phx-value-page={page_num}
                      class="px-3 py-2 text-sm font-medium text-gray-300 bg-white/[0.05] border border-gray-700 rounded-lg hover:bg-white/[0.08] hover:text-white transition-colors"
                    >
                      <%= page_num %>
                    </button>
                  <% end %>
                <% end %>

                <!-- Next Page -->
                <%= if @pagination.has_next do %>
                  <button
                    phx-click="paginate"
                    phx-value-page={@pagination.page + 1}
                    class="px-3 py-2 text-sm font-medium text-gray-300 bg-white/[0.05] border border-gray-700 rounded-lg hover:bg-white/[0.08] hover:text-white transition-colors"
                  >
                    Next
                  </button>
                <% else %>
                  <button
                    disabled
                    class="px-3 py-2 text-sm font-medium text-gray-500 bg-gray-800 border border-gray-700 rounded-lg cursor-not-allowed"
                  >
                    Next
                  </button>
                <% end %>
              </div>
            </div>
          <% end %>
        <% end %>
      </div>
      <!-- Analytics Summary -->
      <%= if @analytics do %>
        <div class="grid grid-cols-1 md:grid-cols-3 gap-6">
          <!-- Learning Effectiveness -->
          <div class="bg-white/[0.03] rounded-lg shadow p-6">
            <h3 class="text-sm font-medium text-gray-400 mb-4">
              Learning Effectiveness
            </h3>
            <div class="space-y-3">
              <div class="flex items-center justify-between">
                <span class="text-sm text-gray-300">Knowledge Retention</span>
                <span class="text-sm font-medium text-white">
                  {format_percentage(@analytics.learning_effectiveness.knowledge_retention_rate)}
                </span>
              </div>
              <div class="w-full bg-white/10 rounded-full h-2">
                <div
                  class="bg-green-500 h-2 rounded-full"
                  style={"width: #{round(@analytics.learning_effectiveness.knowledge_retention_rate * 100)}%"}
                >
                </div>
              </div>
              <div class="flex items-center justify-between">
                <span class="text-sm text-gray-300">Skill Improvement</span>
                <span class="text-sm font-medium text-white">
                  {@analytics.learning_effectiveness.skill_improvement_score}/10
                </span>
              </div>
              <div class="w-full bg-white/10 rounded-full h-2">
                <div
                  class="bg-blue-500 h-2 rounded-full"
                  style={"width: #{round(@analytics.learning_effectiveness.skill_improvement_score * 10)}%"}
                >
                </div>
              </div>
            </div>
          </div>
          <!-- User Engagement -->
          <div class="bg-white/[0.03] rounded-lg shadow p-6">
            <h3 class="text-sm font-medium text-gray-400 mb-4">
              User Engagement
            </h3>
            <div class="space-y-4">
              <div class="flex items-center justify-between">
                <span class="text-sm text-gray-300">Daily Active</span>
                <span class="text-sm font-bold text-white">
                  {@analytics.user_engagement.daily_active_users}
                </span>
              </div>
              <div class="flex items-center justify-between">
                <span class="text-sm text-gray-300">Weekly Active</span>
                <span class="text-sm font-bold text-white">
                  {@analytics.user_engagement.weekly_active_users}
                </span>
              </div>
              <div class="flex items-center justify-between">
                <span class="text-sm text-gray-300">Monthly Active</span>
                <span class="text-sm font-bold text-white">
                  {@analytics.user_engagement.monthly_active_users}
                </span>
              </div>
            </div>
          </div>
          <!-- Case Completion Rates -->
          <div class="bg-white/[0.03] rounded-lg shadow p-6">
            <h3 class="text-sm font-medium text-gray-400 mb-4">
              Case Completion Rates
            </h3>
            <div class="space-y-3">
              <%= for {case_slug, rate} <- @analytics.cases_by_completion_rate do %>
                <div>
                  <div class="flex items-center justify-between mb-1">
                    <span class="text-xs text-gray-300 truncate max-w-[160px]">
                      {format_case_slug(case_slug)}
                    </span>
                    <span class="text-xs font-medium text-white">
                      {format_percentage(rate)}
                    </span>
                  </div>
                  <div class="w-full bg-white/10 rounded-full h-1.5">
                    <div
                      class={completion_bar_class(rate)}
                      style={"width: #{round(rate * 100)}%"}
                    >
                    </div>
                  </div>
                </div>
              <% end %>
            </div>
          </div>
        </div>
      <% end %>
    </div>
    """
  end

  # Event handlers for filtering, sorting, and pagination

  @impl true
  def handle_event("search", %{"search" => %{"query" => query}}, socket) do
    socket =
      socket
      |> assign(:search_query, query)
      |> assign(:page, 1)  # Reset to first page
      |> load_filtered_cases()

    {:noreply, socket}
  end

  @impl true
  def handle_event("filter_difficulty", %{"difficulty" => difficulty}, socket) do
    socket =
      socket
      |> assign(:selected_difficulty, difficulty)
      |> assign(:page, 1)  # Reset to first page
      |> load_filtered_cases()

    {:noreply, socket}
  end

  @impl true
  def handle_event("filter_lab_type", %{"lab_type" => lab_type}, socket) do
    socket =
      socket
      |> assign(:selected_lab_type, lab_type)
      |> assign(:page, 1)  # Reset to first page
      |> load_filtered_cases()

    {:noreply, socket}
  end

  @impl true
  def handle_event("filter_duration", %{"duration_range" => duration_range}, socket) do
    socket =
      socket
      |> assign(:selected_duration_range, duration_range)
      |> assign(:page, 1)  # Reset to first page
      |> load_filtered_cases()

    {:noreply, socket}
  end

  @impl true
  def handle_event("clear_filters", _params, socket) do
    socket =
      socket
      |> assign(:search_query, "")
      |> assign(:selected_difficulty, "all")
      |> assign(:selected_lab_type, "all")
      |> assign(:selected_duration_range, "all")
      |> assign(:selected_tags, [])
      |> assign(:page, 1)
      |> load_filtered_cases()

    {:noreply, socket}
  end

  @impl true
  def handle_event("toggle_filters", _params, socket) do
    {:noreply, assign(socket, :filters_expanded, !socket.assigns.filters_expanded)}
  end

  @impl true
  def handle_event("sort", %{"field" => field}, socket) do
    {sort_by, sort_order} =
      if socket.assigns.sort_by == field do
        {field, if(socket.assigns.sort_order == "asc", do: "desc", else: "asc")}
      else
        {field, "asc"}
      end

    socket =
      socket
      |> assign(:sort_by, sort_by)
      |> assign(:sort_order, sort_order)
      |> assign(:page, 1)  # Reset to first page
      |> load_filtered_cases()

    {:noreply, socket}
  end

  @impl true
  def handle_event("paginate", %{"page" => page_str}, socket) do
    page = String.to_integer(page_str)

    socket =
      socket
      |> assign(:page, page)
      |> load_filtered_cases()

    {:noreply, socket}
  end

  @impl true
  def handle_event("change_per_page", %{"per_page" => per_page_str}, socket) do
    per_page = String.to_integer(per_page_str)

    socket =
      socket
      |> assign(:per_page, per_page)
      |> assign(:page, 1)  # Reset to first page
      |> load_filtered_cases()

    {:noreply, socket}
  end

  @impl true
  def handle_event("change_view_mode", %{"mode" => mode}, socket) do
    {:noreply, assign(socket, :view_mode, mode)}
  end

  # Helper functions

  defp load_filtered_cases(socket) do
    filter_options = %{
      search: socket.assigns.search_query,
      difficulty: socket.assigns.selected_difficulty,
      lab_type: socket.assigns.selected_lab_type,
      duration_range: socket.assigns.selected_duration_range,
      tags: socket.assigns.selected_tags,
      sort_by: socket.assigns.sort_by,
      sort_order: socket.assigns.sort_order,
      page: socket.assigns.page,
      per_page: socket.assigns.per_page
    }

    case PrismaticAcademy.list_cases_filtered(filter_options) do
      {:ok, result} ->
        socket
        |> assign(:filtered_cases, result.cases)
        |> assign(:pagination, result.pagination)

      {:error, _reason} ->
        socket
        |> assign(:filtered_cases, [])
        |> assign(:pagination, %{page: 1, per_page: 12, total_count: 0, total_pages: 1, has_next: false, has_prev: false})
    end
  end

  defp has_any_filters?(assigns) do
    assigns.search_query != "" or
      assigns.selected_difficulty != "all" or
      assigns.selected_lab_type != "all" or
      assigns.selected_duration_range != "all" or
      length(assigns.selected_tags) > 0
  end

  # Data loading

  defp load_dashboard_data(socket) do
    cases = load_cases()
    analytics = load_analytics()
    health = load_health()

    stats = build_stats(cases, analytics, health)

    socket
    |> assign(:cases, cases)
    |> assign(:analytics, analytics)
    |> assign(:stats, stats)
  end

  @spec load_cases() :: [map()]
  defp load_cases do
    case PrismaticAcademy.list_cases() do
      {:ok, cases} -> cases
      {:error, _reason} -> []
    end
  end

  @spec load_analytics() :: map() | nil
  defp load_analytics do
    case PrismaticAcademy.get_analytics() do
      {:ok, analytics} -> analytics
      {:error, _reason} -> nil
    end
  end

  @spec load_health() :: map() | nil
  defp load_health do
    case PrismaticAcademy.health_check() do
      {:ok, health} -> health
      {:error, _reason} -> nil
    end
  end

  @spec build_stats([map()], map() | nil, map() | nil) :: map()
  defp build_stats(cases, analytics, health) do
    %{
      total_cases: length(cases),
      active_sessions: get_in_safe(health, [:active_sessions], 0),
      completion_rate: format_completion_rate(analytics),
      health_status: get_in_safe(health, [:status], :unknown),
      total_users: get_in_safe(analytics, [:total_users], 0)
    }
  end

  # Formatting helpers

  @spec format_completion_rate(map() | nil) :: String.t()
  defp format_completion_rate(nil), do: "N/A"

  defp format_completion_rate(analytics) do
    rate = Map.get(analytics, :completion_rate, 0)
    "#{round(rate * 100)}%"
  end

  @spec format_percentage(number()) :: String.t()
  defp format_percentage(value) when is_number(value) do
    "#{round(value * 100)}%"
  end

  defp format_percentage(_value), do: "N/A"

  @spec format_case_slug(String.t()) :: String.t()
  defp format_case_slug(slug) when is_binary(slug) do
    slug
    |> String.replace("-", " ")
    |> String.split()
    |> Enum.map_join(" ", &String.capitalize/1)
  end

  defp format_case_slug(slug), do: to_string(slug)

  # Style helpers

  @spec difficulty_badge_class(atom()) :: String.t()
  defp difficulty_badge_class(difficulty) do
    base = "px-2 py-0.5 text-xs font-medium rounded"

    case difficulty do
      :beginner ->
        "#{base} bg-green-100 text-green-800 bg-green-500/10 text-green-300"

      :intermediate ->
        "#{base} bg-yellow-100 text-yellow-800 bg-yellow-500/10 text-yellow-300"

      :advanced ->
        "#{base} bg-red-100 text-red-800 bg-red-500/10 text-red-300"

      _ ->
        "#{base} bg-gray-100 text-gray-200 bg-white/5 text-gray-300"
    end
  end

  @spec health_indicator_class(atom()) :: String.t()
  defp health_indicator_class(status) do
    base = "px-2 py-0.5 text-xs font-medium rounded"

    case status do
      :healthy ->
        "#{base} bg-green-100 text-green-800 bg-green-500/10 text-green-300"

      :degraded ->
        "#{base} bg-yellow-100 text-yellow-800 bg-yellow-500/10 text-yellow-300"

      :unhealthy ->
        "#{base} bg-red-100 text-red-800 bg-red-500/10 text-red-300"

      _ ->
        "#{base} bg-gray-100 text-gray-200 bg-white/5 text-gray-300"
    end
  end

  @spec completion_bar_class(number()) :: String.t()
  defp completion_bar_class(rate) when is_number(rate) do
    base = "h-1.5 rounded-full"

    cond do
      rate >= 0.8 -> "#{base} bg-green-500"
      rate >= 0.6 -> "#{base} bg-blue-500"
      rate >= 0.4 -> "#{base} bg-yellow-500"
      true -> "#{base} bg-red-500"
    end
  end

  defp completion_bar_class(_rate), do: "h-1.5 rounded-full bg-gray-500"

  @spec get_in_safe(map() | nil, [atom()], term()) :: term()
  defp get_in_safe(nil, _keys, default), do: default

  defp get_in_safe(data, keys, default) when is_map(data) do
    Enum.reduce_while(keys, data, fn key, acc ->
      case acc do
        %{^key => value} -> {:cont, value}
        _ -> {:halt, default}
      end
    end)
  end

  defp get_in_safe(_data, _keys, default), do: default
end
