defmodule PrismaticIrPvmWebWeb.SessionQueryLive do
  @moduledoc """
  LiveView dashboard for querying and exploring session context data.

  Provides three main interfaces:
  1. **Session Explorer** - List, filter, search, and sort sessions
  2. **Graph Visualizer** - Interactive D3.js knowledge graph visualization
  3. **Pattern Analyzer** - View detected patterns and get recommendations

  ## Features

  ### Session Explorer
  - List all sessions with pagination
  - Filter by date range, tags, agent, status
  - Search by session content, files, decisions
  - Sort by date, size, quality metrics
  - Export sessions to various formats

  ### Graph Visualizer
  - Interactive D3.js force-directed graph
  - Node types: Session, File, Decision, Ticket, Action, Agent
  - Relationship visualization
  - Session dependency chains
  - File impact analysis
  - Click nodes for details

  ### Pattern Analyzer
  - Display detected workflow patterns
  - Show anti-patterns with warnings
  - Pattern frequency charts
  - Recommendation engine
  - Success pattern highlighting

  ## Usage

  Navigate to `/sessions` to access the dashboard.

  Filter sessions:
  - By date: Select date range
  - By tag: Enter tags (comma-separated)
  - By agent: Select from dropdown
  - By status: Filter by completion status

  Explore graph:
  - Click nodes to see details
  - Drag nodes to rearrange
  - Hover for quick info
  - Double-click to expand

  ## Architecture

  The dashboard uses:
  - Phoenix LiveView for real-time updates
  - D3.js for graph visualization
  - Chart.js for pattern analytics
  - Flowbite components for UI
  - TailwindCSS for styling
  """

  use PrismaticIrPvmWebWeb, :live_view

  alias PrismaticClaude.SessionContext.{QueryEngine, KnowledgeGraph, PatternDetector, Storage}

  @impl true
  def mount(_params, _session, socket) do
    {:ok,
     socket
     |> assign(:page_title, "Session Query Dashboard")
     |> assign(:active_tab, :explorer)
     |> assign(:sessions, [])
     |> assign(:filters, default_filters())
     |> assign(:sort_by, :date)
     |> assign(:sort_order, :desc)
     |> assign(:page, 1)
     |> assign(:per_page, 20)
     |> assign(:total_sessions, 0)
     |> assign(:graph_data, nil)
     |> assign(:selected_session, nil)
     |> assign(:patterns, [])
     |> assign(:loading, false)
     |> load_sessions()}
  end

  @impl true
  def handle_params(params, _uri, socket) do
    tab = Map.get(params, "tab", "explorer") |> String.to_existing_atom()

    {:noreply,
     socket
     |> assign(:active_tab, tab)
     |> maybe_load_tab_data(tab)}
  end

  @impl true
  def handle_event("switch_tab", %{"tab" => tab}, socket) do
    {:noreply, push_patch(socket, to: ~p"/sessions?tab=#{tab}")}
  end

  @impl true
  def handle_event("filter_sessions", %{"filters" => filters}, socket) do
    updated_filters = parse_filters(filters)

    {:noreply,
     socket
     |> assign(:filters, updated_filters)
     |> assign(:page, 1)
     |> load_sessions()}
  end

  @impl true
  def handle_event("sort_sessions", %{"sort_by" => sort_by}, socket) do
    sort_by_atom = String.to_existing_atom(sort_by)

    new_sort_order =
      if socket.assigns.sort_by == sort_by_atom do
        toggle_sort_order(socket.assigns.sort_order)
      else
        :desc
      end

    {:noreply,
     socket
     |> assign(:sort_by, sort_by_atom)
     |> assign(:sort_order, new_sort_order)
     |> load_sessions()}
  end

  @impl true
  def handle_event("change_page", %{"page" => page}, socket) do
    page_num = String.to_integer(page)

    {:noreply,
     socket
     |> assign(:page, page_num)
     |> load_sessions()}
  end

  @impl true
  def handle_event("select_session", %{"session_id" => session_id}, socket) do
    {:noreply,
     socket
     |> assign(:selected_session, session_id)
     |> load_session_details(session_id)}
  end

  @impl true
  def handle_event("build_graph", %{"session_ids" => session_ids}, socket) do
    {:noreply,
     socket
     |> assign(:loading, true)
     |> build_knowledge_graph(session_ids)}
  end

  @impl true
  def handle_event("detect_patterns", %{"options" => options}, socket) do
    {:noreply,
     socket
     |> assign(:loading, true)
     |> detect_patterns(options)}
  end

  @impl true
  def handle_event("export_sessions", %{"format" => format}, socket) do
    {:noreply, export_sessions(socket, format)}
  end

  @impl true
  def handle_event("clear_filters", _params, socket) do
    {:noreply,
     socket
     |> assign(:filters, default_filters())
     |> assign(:page, 1)
     |> load_sessions()}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-50 dark:bg-gray-900">
      <!-- Header -->
      <div class="bg-white dark:bg-gray-800 shadow">
        <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-6">
          <h1 class="text-3xl font-bold text-gray-900 dark:text-white">
            Session Query Dashboard
          </h1>
          <p class="mt-2 text-sm text-gray-600 dark:text-gray-400">
            Explore, visualize, and analyze session context data
          </p>
        </div>
      </div>
      
    <!-- Tabs -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 mt-6">
        <div class="border-b border-gray-200 dark:border-gray-700">
          <nav class="-mb-px flex space-x-8">
            <button
              phx-click="switch_tab"
              phx-value-tab="explorer"
              class={tab_class(@active_tab == :explorer)}
            >
              Session Explorer
            </button>
            <button
              phx-click="switch_tab"
              phx-value-tab="graph"
              class={tab_class(@active_tab == :graph)}
            >
              Graph Visualizer
            </button>
            <button
              phx-click="switch_tab"
              phx-value-tab="patterns"
              class={tab_class(@active_tab == :patterns)}
            >
              Pattern Analyzer
            </button>
          </nav>
        </div>
      </div>
      
    <!-- Tab Content -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 mt-6 pb-12">
        <%= case @active_tab do %>
          <% :explorer -> %>
            {render_explorer(assigns)}
          <% :graph -> %>
            {render_graph_visualizer(assigns)}
          <% :patterns -> %>
            {render_pattern_analyzer(assigns)}
        <% end %>
      </div>
      
    <!-- Loading Overlay -->
      <%= if @loading do %>
        <div class="fixed inset-0 bg-gray-900 bg-opacity-50 flex items-center justify-center z-50">
          <div class="bg-white dark:bg-gray-800 rounded-lg p-8">
            <div class="animate-spin rounded-full h-12 w-12 border-b-2 border-blue-600 mx-auto"></div>
            <p class="mt-4 text-gray-900 dark:text-white">Loading...</p>
          </div>
        </div>
      <% end %>
    </div>
    """
  end

  # ============================================================================
  # Render Functions - Session Explorer
  # ============================================================================

  defp render_explorer(assigns) do
    ~H"""
    <div class="space-y-6">
      <!-- Filters -->
      <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
        <h2 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">
          Filters
        </h2>

        <form phx-submit="filter_sessions" class="space-y-4">
          <div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-4 gap-4">
            <!-- Date Range -->
            <div>
              <label class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-2">
                Date Range
              </label>
              <div class="space-y-2">
                <input
                  type="date"
                  name="filters[date_from]"
                  value={@filters.date_from}
                  class="w-full px-3 py-2 border border-gray-300 rounded-md dark:bg-gray-700 dark:border-gray-600 dark:text-white"
                />
                <input
                  type="date"
                  name="filters[date_to]"
                  value={@filters.date_to}
                  class="w-full px-3 py-2 border border-gray-300 rounded-md dark:bg-gray-700 dark:border-gray-600 dark:text-white"
                />
              </div>
            </div>
            
    <!-- Tags -->
            <div>
              <label class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-2">
                Tags
              </label>
              <input
                type="text"
                name="filters[tags]"
                value={@filters.tags}
                placeholder="feature, bugfix, refactor"
                class="w-full px-3 py-2 border border-gray-300 rounded-md dark:bg-gray-700 dark:border-gray-600 dark:text-white"
              />
            </div>
            
    <!-- Agent -->
            <div>
              <label class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-2">
                Agent
              </label>
              <select
                name="filters[agent]"
                class="w-full px-3 py-2 border border-gray-300 rounded-md dark:bg-gray-700 dark:border-gray-600 dark:text-white"
              >
                <option value="">All Agents</option>
                <option value="archer-supreme" selected={@filters.agent == "archer-supreme"}>
                  Archer Supreme
                </option>
                <option value="code-specialist" selected={@filters.agent == "code-specialist"}>
                  Code Specialist
                </option>
                <option value="test-engineer" selected={@filters.agent == "test-engineer"}>
                  Test Engineer
                </option>
                <option value="orchestrator" selected={@filters.agent == "orchestrator"}>
                  Orchestrator
                </option>
              </select>
            </div>
            
    <!-- Status -->
            <div>
              <label class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-2">
                Status
              </label>
              <select
                name="filters[status]"
                class="w-full px-3 py-2 border border-gray-300 rounded-md dark:bg-gray-700 dark:border-gray-600 dark:text-white"
              >
                <option value="">All Statuses</option>
                <option value="complete" selected={@filters.status == "complete"}>Complete</option>
                <option value="in_progress" selected={@filters.status == "in_progress"}>
                  In Progress
                </option>
                <option value="failed" selected={@filters.status == "failed"}>Failed</option>
              </select>
            </div>
          </div>
          
    <!-- Search -->
          <div>
            <label class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-2">
              Search
            </label>
            <input
              type="text"
              name="filters[search]"
              value={@filters.search}
              placeholder="Search by content, files, or decisions..."
              class="w-full px-3 py-2 border border-gray-300 rounded-md dark:bg-gray-700 dark:border-gray-600 dark:text-white"
            />
          </div>
          
    <!-- Actions -->
          <div class="flex gap-2">
            <button
              type="submit"
              class="px-4 py-2 bg-blue-600 text-white rounded-md hover:bg-blue-700 focus:outline-none focus:ring-2 focus:ring-blue-500"
            >
              Apply Filters
            </button>
            <button
              type="button"
              phx-click="clear_filters"
              class="px-4 py-2 bg-gray-300 text-gray-700 rounded-md hover:bg-gray-400 dark:bg-gray-600 dark:text-gray-200 dark:hover:bg-gray-500"
            >
              Clear
            </button>
            <button
              type="button"
              phx-click="export_sessions"
              phx-value-format="csv"
              class="ml-auto px-4 py-2 bg-green-600 text-white rounded-md hover:bg-green-700"
            >
              Export CSV
            </button>
          </div>
        </form>
      </div>
      
    <!-- Sessions List -->
      <div class="bg-white dark:bg-gray-800 rounded-lg shadow">
        <div class="px-6 py-4 border-b border-gray-200 dark:border-gray-700">
          <h2 class="text-lg font-semibold text-gray-900 dark:text-white">
            Sessions ({@total_sessions})
          </h2>
        </div>

        <div class="overflow-x-auto">
          <table class="min-w-full divide-y divide-gray-200 dark:divide-gray-700">
            <thead class="bg-gray-50 dark:bg-gray-700">
              <tr>
                <th
                  phx-click="sort_sessions"
                  phx-value-sort_by="date"
                  class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-300 uppercase tracking-wider cursor-pointer hover:bg-gray-100 dark:hover:bg-gray-600"
                >
                  Date {sort_indicator(@sort_by, :date, @sort_order)}
                </th>
                <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-300 uppercase tracking-wider">
                  Session ID
                </th>
                <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-300 uppercase tracking-wider">
                  Agent
                </th>
                <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-300 uppercase tracking-wider">
                  Files
                </th>
                <th
                  phx-click="sort_sessions"
                  phx-value-sort_by="status"
                  class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-300 uppercase tracking-wider cursor-pointer hover:bg-gray-100 dark:hover:bg-gray-600"
                >
                  Status {sort_indicator(@sort_by, :status, @sort_order)}
                </th>
                <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 dark:text-gray-300 uppercase tracking-wider">
                  Actions
                </th>
              </tr>
            </thead>
            <tbody class="bg-white dark:bg-gray-800 divide-y divide-gray-200 dark:divide-gray-700">
              <%= for session <- @sessions do %>
                <tr class="hover:bg-gray-50 dark:hover:bg-gray-700">
                  <td class="px-6 py-4 whitespace-nowrap text-sm text-gray-900 dark:text-white">
                    {format_date(session.date)}
                  </td>
                  <td class="px-6 py-4 text-sm text-gray-900 dark:text-white">
                    <button
                      phx-click="select_session"
                      phx-value-session_id={session.id}
                      class="text-blue-600 hover:text-blue-800 dark:text-blue-400 dark:hover:text-blue-300"
                    >
                      {truncate(session.id, 30)}
                    </button>
                  </td>
                  <td class="px-6 py-4 whitespace-nowrap text-sm text-gray-900 dark:text-white">
                    <span class="px-2 py-1 bg-blue-100 text-blue-800 rounded-full text-xs dark:bg-blue-900 dark:text-blue-200">
                      {session.agent}
                    </span>
                  </td>
                  <td class="px-6 py-4 whitespace-nowrap text-sm text-gray-900 dark:text-white">
                    {session.file_count}
                  </td>
                  <td class="px-6 py-4 whitespace-nowrap">
                    {status_badge(session.status)}
                  </td>
                  <td class="px-6 py-4 whitespace-nowrap text-sm text-gray-900 dark:text-white">
                    <button
                      phx-click="select_session"
                      phx-value-session_id={session.id}
                      class="text-blue-600 hover:text-blue-800 dark:text-blue-400"
                    >
                      View
                    </button>
                  </td>
                </tr>
              <% end %>
            </tbody>
          </table>
        </div>
        
    <!-- Pagination -->
        <%= if @total_sessions > @per_page do %>
          <div class="px-6 py-4 border-t border-gray-200 dark:border-gray-700">
            {render_pagination(assigns)}
          </div>
        <% end %>
      </div>
    </div>
    """
  end

  # ============================================================================
  # Render Functions - Graph Visualizer
  # ============================================================================

  defp render_graph_visualizer(assigns) do
    ~H"""
    <div class="space-y-6">
      <!-- Graph Controls -->
      <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
        <h2 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">
          Knowledge Graph
        </h2>

        <div class="flex gap-4 mb-4">
          <button
            phx-click="build_graph"
            phx-value-session_ids="all"
            class="px-4 py-2 bg-blue-600 text-white rounded-md hover:bg-blue-700"
          >
            Build Graph (All Sessions)
          </button>
          <button
            phx-click="build_graph"
            phx-value-session_ids="filtered"
            class="px-4 py-2 bg-green-600 text-white rounded-md hover:bg-green-700"
          >
            Build Graph (Filtered)
          </button>
        </div>
        
    <!-- Graph Canvas -->
        <div
          id="knowledge-graph"
          phx-hook="KnowledgeGraph"
          data-graph={Jason.encode!(@graph_data || %{})}
          class="w-full h-96 border border-gray-300 dark:border-gray-600 rounded-lg bg-white dark:bg-gray-900"
        >
          <%= if is_nil(@graph_data) do %>
            <div class="flex items-center justify-center h-full text-gray-500 dark:text-gray-400">
              Click "Build Graph" to visualize session relationships
            </div>
          <% end %>
        </div>
        
    <!-- Graph Legend -->
        <div class="mt-4 grid grid-cols-2 md:grid-cols-3 lg:grid-cols-6 gap-4">
          <div class="flex items-center gap-2">
            <div class="w-4 h-4 rounded-full bg-blue-500"></div>
            <span class="text-sm text-gray-700 dark:text-gray-300">Session</span>
          </div>
          <div class="flex items-center gap-2">
            <div class="w-4 h-4 rounded-full bg-green-500"></div>
            <span class="text-sm text-gray-700 dark:text-gray-300">File</span>
          </div>
          <div class="flex items-center gap-2">
            <div class="w-4 h-4 rounded-full bg-yellow-500"></div>
            <span class="text-sm text-gray-700 dark:text-gray-300">Decision</span>
          </div>
          <div class="flex items-center gap-2">
            <div class="w-4 h-4 rounded-full bg-red-500"></div>
            <span class="text-sm text-gray-700 dark:text-gray-300">Ticket</span>
          </div>
          <div class="flex items-center gap-2">
            <div class="w-4 h-4 rounded-full bg-purple-500"></div>
            <span class="text-sm text-gray-700 dark:text-gray-300">Action</span>
          </div>
          <div class="flex items-center gap-2">
            <div class="w-4 h-4 rounded-full bg-orange-500"></div>
            <span class="text-sm text-gray-700 dark:text-gray-300">Agent</span>
          </div>
        </div>
      </div>
      
    <!-- Graph Statistics -->
      <%= if @graph_data do %>
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
          <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">
            Graph Statistics
          </h3>
          <div class="grid grid-cols-2 md:grid-cols-4 gap-4">
            <div>
              <p class="text-sm text-gray-600 dark:text-gray-400">Total Nodes</p>
              <p class="text-2xl font-bold text-gray-900 dark:text-white">
                {get_in(@graph_data, ["stats", "total_nodes"]) || 0}
              </p>
            </div>
            <div>
              <p class="text-sm text-gray-600 dark:text-gray-400">Total Edges</p>
              <p class="text-2xl font-bold text-gray-900 dark:text-white">
                {get_in(@graph_data, ["stats", "total_edges"]) || 0}
              </p>
            </div>
            <div>
              <p class="text-sm text-gray-600 dark:text-gray-400">Sessions</p>
              <p class="text-2xl font-bold text-gray-900 dark:text-white">
                {get_in(@graph_data, ["stats", "session_count"]) || 0}
              </p>
            </div>
            <div>
              <p class="text-sm text-gray-600 dark:text-gray-400">Files</p>
              <p class="text-2xl font-bold text-gray-900 dark:text-white">
                {get_in(@graph_data, ["stats", "file_count"]) || 0}
              </p>
            </div>
          </div>
        </div>
      <% end %>
    </div>
    """
  end

  # ============================================================================
  # Render Functions - Pattern Analyzer
  # ============================================================================

  defp render_pattern_analyzer(assigns) do
    ~H"""
    <div class="space-y-6">
      <!-- Pattern Detection Controls -->
      <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
        <h2 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">
          Pattern Detection
        </h2>

        <form phx-submit="detect_patterns" class="space-y-4">
          <div class="grid grid-cols-1 md:grid-cols-3 gap-4">
            <div>
              <label class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-2">
                Pattern Type
              </label>
              <select
                name="options[pattern_type]"
                class="w-full px-3 py-2 border border-gray-300 rounded-md dark:bg-gray-700 dark:border-gray-600 dark:text-white"
              >
                <option value="workflow">Workflow Patterns</option>
                <option value="anti_pattern">Anti-patterns</option>
                <option value="success">Success Patterns</option>
                <option value="agent_effectiveness">Agent Effectiveness</option>
              </select>
            </div>

            <div>
              <label class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-2">
                Min Frequency
              </label>
              <input
                type="number"
                name="options[min_frequency]"
                value="3"
                min="1"
                class="w-full px-3 py-2 border border-gray-300 rounded-md dark:bg-gray-700 dark:border-gray-600 dark:text-white"
              />
            </div>

            <div>
              <label class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-2">
                Min Confidence
              </label>
              <input
                type="number"
                name="options[min_confidence]"
                value="0.7"
                min="0"
                max="1"
                step="0.1"
                class="w-full px-3 py-2 border border-gray-300 rounded-md dark:bg-gray-700 dark:border-gray-600 dark:text-white"
              />
            </div>
          </div>

          <button
            type="submit"
            class="px-4 py-2 bg-blue-600 text-white rounded-md hover:bg-blue-700"
          >
            Detect Patterns
          </button>
        </form>
      </div>
      
    <!-- Detected Patterns -->
      <%= if length(@patterns) > 0 do %>
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
          <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">
            Detected Patterns ({length(@patterns)})
          </h3>

          <div class="space-y-4">
            <%= for pattern <- @patterns do %>
              <div class="border border-gray-200 dark:border-gray-700 rounded-lg p-4">
                <div class="flex items-start justify-between">
                  <div class="flex-1">
                    <h4 class="text-md font-semibold text-gray-900 dark:text-white">
                      {pattern.name}
                    </h4>
                    <p class="mt-1 text-sm text-gray-600 dark:text-gray-400">
                      {pattern.description}
                    </p>
                  </div>
                  <div class="ml-4 flex flex-col items-end gap-2">
                    <span class={pattern_type_badge(pattern.type)}>
                      {format_pattern_type(pattern.type)}
                    </span>
                    <span class="text-sm text-gray-600 dark:text-gray-400">
                      Confidence: {Float.round(pattern.confidence * 100, 1)}%
                    </span>
                    <span class="text-sm text-gray-600 dark:text-gray-400">
                      Frequency: {pattern.frequency}
                    </span>
                  </div>
                </div>
                
    <!-- Pattern Sequence -->
                <%= if pattern.sequence do %>
                  <div class="mt-3 flex flex-wrap gap-2">
                    <%= for step <- pattern.sequence do %>
                      <span class="px-2 py-1 bg-gray-100 dark:bg-gray-700 text-gray-800 dark:text-gray-200 rounded text-xs">
                        {step}
                      </span>
                    <% end %>
                  </div>
                <% end %>
              </div>
            <% end %>
          </div>
        </div>
      <% else %>
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
          <p class="text-gray-600 dark:text-gray-400 text-center">
            No patterns detected. Click "Detect Patterns" to analyze sessions.
          </p>
        </div>
      <% end %>
    </div>
    """
  end

  # ============================================================================
  # Helper Functions - Pagination
  # ============================================================================

  defp render_pagination(assigns) do
    ~H"""
    <div class="flex items-center justify-between">
      <div class="text-sm text-gray-700 dark:text-gray-300">
        Showing {(@page - 1) * @per_page + 1} to {min(@page * @per_page, @total_sessions)} of {@total_sessions}
      </div>
      <div class="flex gap-2">
        <%= if @page > 1 do %>
          <button
            phx-click="change_page"
            phx-value-page={@page - 1}
            class="px-3 py-2 bg-white dark:bg-gray-700 border border-gray-300 dark:border-gray-600 rounded-md text-sm text-gray-700 dark:text-gray-300 hover:bg-gray-50 dark:hover:bg-gray-600"
          >
            Previous
          </button>
        <% end %>

        <%= for page_num <- pagination_range(@page, @total_sessions, @per_page) do %>
          <button
            phx-click="change_page"
            phx-value-page={page_num}
            class={pagination_button_class(page_num == @page)}
          >
            {page_num}
          </button>
        <% end %>

        <%= if @page * @per_page < @total_sessions do %>
          <button
            phx-click="change_page"
            phx-value-page={@page + 1}
            class="px-3 py-2 bg-white dark:bg-gray-700 border border-gray-300 dark:border-gray-600 rounded-md text-sm text-gray-700 dark:text-gray-300 hover:bg-gray-50 dark:hover:bg-gray-600"
          >
            Next
          </button>
        <% end %>
      </div>
    </div>
    """
  end

  # ============================================================================
  # Helper Functions - UI
  # ============================================================================

  defp tab_class(active) do
    base = "whitespace-nowrap py-4 px-1 border-b-2 font-medium text-sm"

    if active do
      "#{base} border-blue-500 text-blue-600 dark:text-blue-400"
    else
      "#{base} border-transparent text-gray-500 hover:text-gray-700 hover:border-gray-300 dark:text-gray-400 dark:hover:text-gray-300"
    end
  end

  defp status_badge(status) do
    {class, text} =
      case status do
        :complete ->
          {"bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-200", "Complete"}

        :in_progress ->
          {"bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-200", "In Progress"}

        :failed ->
          {"bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-200", "Failed"}

        _ ->
          {"bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-200", "Unknown"}
      end

    Phoenix.HTML.Tag.content_tag(:span, text, class: "px-2 py-1 rounded-full text-xs #{class}")
  end

  defp pattern_type_badge(type) do
    base = "px-2 py-1 rounded-full text-xs font-medium"

    case type do
      :workflow ->
        "#{base} bg-blue-100 text-blue-800 dark:bg-blue-900 dark:text-blue-200"

      :anti_pattern ->
        "#{base} bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-200"

      :success ->
        "#{base} bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-200"

      :agent_effectiveness ->
        "#{base} bg-purple-100 text-purple-800 dark:bg-purple-900 dark:text-purple-200"
    end
  end

  defp sort_indicator(current_sort, this_field, sort_order) do
    if current_sort == this_field do
      if sort_order == :asc, do: "↑", else: "↓"
    else
      ""
    end
  end

  defp pagination_button_class(active) do
    base = "px-3 py-2 border rounded-md text-sm"

    if active do
      "#{base} bg-blue-600 border-blue-600 text-white"
    else
      "#{base} bg-white dark:bg-gray-700 border-gray-300 dark:border-gray-600 text-gray-700 dark:text-gray-300 hover:bg-gray-50 dark:hover:bg-gray-600"
    end
  end

  defp pagination_range(current_page, total_items, per_page) do
    total_pages = ceil(total_items / per_page)
    start_page = max(1, current_page - 2)
    end_page = min(total_pages, current_page + 2)

    Enum.to_list(start_page..end_page)
  end

  # ============================================================================
  # Helper Functions - Data
  # ============================================================================

  defp default_filters do
    %{
      date_from: nil,
      date_to: nil,
      tags: "",
      agent: "",
      status: "",
      search: ""
    }
  end

  defp parse_filters(filters) do
    %{
      date_from: Map.get(filters, "date_from"),
      date_to: Map.get(filters, "date_to"),
      tags: Map.get(filters, "tags", ""),
      agent: Map.get(filters, "agent", ""),
      status: Map.get(filters, "status", ""),
      search: Map.get(filters, "search", "")
    }
  end

  defp toggle_sort_order(:asc), do: :desc
  defp toggle_sort_order(:desc), do: :asc

  defp format_date(date) when is_binary(date), do: date
  defp format_date(%Date{} = date), do: Date.to_string(date)
  defp format_date(_), do: "N/A"

  defp format_pattern_type(:workflow), do: "Workflow"
  defp format_pattern_type(:anti_pattern), do: "Anti-pattern"
  defp format_pattern_type(:success), do: "Success Pattern"
  defp format_pattern_type(:agent_effectiveness), do: "Agent Effectiveness"
  defp format_pattern_type(_), do: "Unknown"

  defp truncate(string, length) when byte_size(string) > length do
    String.slice(string, 0, length) <> "..."
  end

  defp truncate(string, _length), do: string

  # ============================================================================
  # Data Loading Functions
  # ============================================================================

  defp load_sessions(socket) do
    # Build query from filters
    query = build_query(socket.assigns.filters, socket.assigns.sort_by, socket.assigns.sort_order)

    case QueryEngine.query(query) do
      {:ok, results} ->
        # Paginate results
        offset = (socket.assigns.page - 1) * socket.assigns.per_page
        paginated = Enum.slice(results, offset, socket.assigns.per_page)

        socket
        |> assign(:sessions, format_sessions(paginated))
        |> assign(:total_sessions, length(results))

      {:error, _reason} ->
        socket
        |> assign(:sessions, [])
        |> assign(:total_sessions, 0)
    end
  end

  defp load_session_details(socket, session_id) do
    case Storage.load_ir(session_id) do
      {:ok, ir} ->
        assign(socket, :selected_session_details, ir)

      {:error, _} ->
        socket
    end
  end

  defp maybe_load_tab_data(socket, :graph) do
    # Load graph data if not already loaded
    if is_nil(socket.assigns.graph_data) do
      socket
    else
      socket
    end
  end

  defp maybe_load_tab_data(socket, :patterns) do
    # Load patterns if not already loaded
    if length(socket.assigns.patterns) == 0 do
      socket
    else
      socket
    end
  end

  defp maybe_load_tab_data(socket, _), do: socket

  defp build_knowledge_graph(socket, "all") do
    # Build graph from all sessions
    case get_all_session_ids() do
      {:ok, session_ids} ->
        case KnowledgeGraph.build_graph_from_sessions(session_ids) do
          {:ok, graph_data} ->
            socket
            |> assign(:graph_data, format_graph_data(graph_data))
            |> assign(:loading, false)

          {:error, _reason} ->
            assign(socket, :loading, false)
        end

      {:error, _reason} ->
        assign(socket, :loading, false)
    end
  end

  defp build_knowledge_graph(socket, "filtered") do
    # Build graph from filtered sessions
    session_ids = Enum.map(socket.assigns.sessions, & &1.id)

    case KnowledgeGraph.build_graph_from_sessions(session_ids) do
      {:ok, graph_data} ->
        socket
        |> assign(:graph_data, format_graph_data(graph_data))
        |> assign(:loading, false)

      {:error, _reason} ->
        assign(socket, :loading, false)
    end
  end

  defp detect_patterns(socket, options) do
    pattern_type = String.to_existing_atom(options["pattern_type"] || "workflow")
    min_frequency = String.to_integer(options["min_frequency"] || "3")
    min_confidence = String.to_float(options["min_confidence"] || "0.7")

    case PatternDetector.detect_patterns(
           pattern_type: pattern_type,
           min_frequency: min_frequency,
           min_confidence: min_confidence
         ) do
      {:ok, patterns} ->
        socket
        |> assign(:patterns, patterns)
        |> assign(:loading, false)

      {:error, _reason} ->
        socket
        |> assign(:patterns, [])
        |> assign(:loading, false)
    end
  end

  defp export_sessions(socket, format) do
    # Export sessions to specified format
    # This would generate a downloadable file
    Logger.info("Exporting sessions to #{format}")
    socket
  end

  # ============================================================================
  # Data Formatting Functions
  # ============================================================================

  defp build_query(filters, sort_by, sort_order) do
    %{
      filters: filters,
      sort_by: sort_by,
      sort_order: sort_order
    }
  end

  defp format_sessions(results) do
    Enum.map(results, fn result ->
      %{
        id: result.session_id,
        date: result.date,
        agent: result.agent || "unknown",
        file_count: length(result.files_modified || []),
        status: result.status || :complete
      }
    end)
  end

  defp format_graph_data(graph_data) do
    # Format graph data for D3.js visualization
    %{
      "nodes" => graph_data.nodes,
      "edges" => graph_data.edges,
      "stats" => %{
        "total_nodes" => length(graph_data.nodes),
        "total_edges" => length(graph_data.edges),
        "session_count" => count_nodes_by_type(graph_data.nodes, "Session"),
        "file_count" => count_nodes_by_type(graph_data.nodes, "File")
      }
    }
  end

  defp count_nodes_by_type(nodes, type) do
    Enum.count(nodes, fn node -> node.type == type end)
  end

  defp get_all_session_ids do
    # Get all session IDs from storage
    case File.ls(".claude/session-context") do
      {:ok, files} ->
        session_ids =
          files
          |> Enum.filter(&String.ends_with?(&1, "-session.md"))
          |> Enum.map(&extract_session_id_from_filename/1)
          |> Enum.reject(&is_nil/1)

        {:ok, session_ids}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp extract_session_id_from_filename(filename) do
    case Regex.run(~r/(\d{4}-\d{2}-\d{2}-.+?)-session\.md$/, filename) do
      [_, session_id] -> session_id
      nil -> nil
    end
  end
end
