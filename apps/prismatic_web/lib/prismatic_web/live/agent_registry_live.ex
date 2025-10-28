defmodule PrismaticWeb.AgentRegistryLive do
  @moduledoc """
  LiveView for the Prismatic Platform Agent Registry interface.

  Provides a comprehensive web interface for browsing, searching, and
  managing all registered agents in the system.
  """

  use PrismaticWeb, :live_view

  import PrismaticWeb.Components.Flowbite.ChartContainer
  import PrismaticWeb.Components.Flowbite.ToastNotification
  import PrismaticWeb.CoreComponents

  alias PrismaticWeb.Contexts.AgentRegistry

  # Allow dependency injection for testing
  @agent_registry Application.compile_env(:prismatic_web, :agent_registry, AgentRegistry)

  @impl true
  def mount(_params, _session, socket) do
    agents = @agent_registry.list_agents()
    stats = @agent_registry.get_agent_stats()

    # Subscribe to agent registry updates
    if connected?(socket) do
      Phoenix.PubSub.subscribe(PrismaticWeb.PubSub, "agent_registry:updates")
    end

    # Emit telemetry event for mount
    :telemetry.execute(
      [:prismatic_web, :agent_registry, :mount],
      %{count: 1},
      %{agent_count: length(agents), timestamp: System.system_time(:millisecond)}
    )

    {:ok,
     socket
     |> assign(:agents, agents)
     |> assign(:filtered_agents, agents)
     |> assign(:stats, stats)
     |> assign(:search_query, "")
     |> assign(:selected_classification, "all")
     |> assign(:selected_tier, "all")
     |> assign(:selected_status, "all")
     |> assign(:show_details, false)
     |> assign(:selected_agent, nil)
     |> assign(:classifications, get_unique_classifications(agents))
     |> assign(:tiers, get_unique_tiers(agents))
     |> assign(:sort_by, "name")
     |> assign(:sort_order, "asc")
     |> assign(:page, 1)
     |> assign(:per_page, 20)
     |> assign(:view_mode, "table")
     |> assign(:toasts, [])
     |> assign(:loading, false)
     |> assign(:chart_data, load_chart_data(stats))
     |> stream_configure(:agents_stream, dom_id: fn agent -> "agent-#{agent.id || "unknown"}" end)
     |> stream(:agents_stream, paginate_and_sort_agents(agents, 1, 20, "name", "asc"))}
  end

  @impl true
  def handle_params(params, _url, socket) do
    case params do
      %{"id" => agent_id} ->
        # Find agent in already-loaded agents list (avoids cross-process mock issues in tests)
        # Agent is set by handle_event("show_agent"), but this handles direct URL navigation
        agent = socket.assigns.selected_agent || Enum.find(socket.assigns.agents, &(&1.id == agent_id))

        {:noreply,
         socket
         |> assign(:selected_agent, agent)
         |> assign(:show_details, true)}

      _ ->
        {:noreply, socket}
    end
  end

  @impl true
  def handle_event("search", %{"search" => %{"query" => query}}, socket) do
    filtered_agents =
      filter_agents(socket.assigns.agents, %{
        search: query,
        classification: socket.assigns.selected_classification,
        tier: socket.assigns.selected_tier,
        status: socket.assigns.selected_status
      })

    paginated_agents =
      paginate_and_sort_agents(
        filtered_agents,
        1,
        socket.assigns.per_page,
        socket.assigns.sort_by,
        socket.assigns.sort_order
      )

    # Emit telemetry event for search
    :telemetry.execute(
      [:prismatic_web, :agent_registry, :search],
      %{count: 1, results: length(filtered_agents)},
      %{query: query, timestamp: System.system_time(:millisecond)}
    )

    # Broadcast search event
    Phoenix.PubSub.broadcast(
      PrismaticWeb.PubSub,
      "agent_registry:updates",
      {:search_performed, %{query: query, result_count: length(filtered_agents)}}
    )

    socket =
      if length(filtered_agents) == 0 and query != "" do
        put_toast(socket, :warning, "No agents found matching '#{query}'", duration: 3000)
      else
        if query == "" do
          socket
        else
          put_toast(socket, :info, "Found #{length(filtered_agents)} agent(s)", duration: 2000)
        end
      end

    {:noreply,
     socket
     |> assign(:search_query, query)
     |> assign(:filtered_agents, filtered_agents)
     |> assign(:page, 1)
     |> stream(:agents_stream, paginated_agents, reset: true)}
  end

  @impl true
  def handle_event("filter_classification", %{"classification" => classification}, socket) do
    filtered_agents =
      filter_agents(socket.assigns.agents, %{
        search: socket.assigns.search_query,
        classification: classification,
        tier: socket.assigns.selected_tier,
        status: socket.assigns.selected_status
      })

    paginated_agents =
      paginate_and_sort_agents(
        filtered_agents,
        1,
        socket.assigns.per_page,
        socket.assigns.sort_by,
        socket.assigns.sort_order
      )

    # Emit telemetry event for filter
    :telemetry.execute(
      [:prismatic_web, :agent_registry, :filter],
      %{count: 1, results: length(filtered_agents)},
      %{filter_type: "classification", value: classification, timestamp: System.system_time(:millisecond)}
    )

    # Broadcast filter event
    Phoenix.PubSub.broadcast(
      PrismaticWeb.PubSub,
      "agent_registry:updates",
      {:filter_applied, %{type: "classification", value: classification, result_count: length(filtered_agents)}}
    )

    {:noreply,
     socket
     |> assign(:selected_classification, classification)
     |> assign(:filtered_agents, filtered_agents)
     |> assign(:page, 1)
     |> stream(:agents_stream, paginated_agents, reset: true)}
  end

  @impl true
  def handle_event("filter_tier", %{"tier" => tier}, socket) do
    filtered_agents =
      filter_agents(socket.assigns.agents, %{
        search: socket.assigns.search_query,
        classification: socket.assigns.selected_classification,
        tier: tier,
        status: socket.assigns.selected_status
      })

    paginated_agents =
      paginate_and_sort_agents(
        filtered_agents,
        1,
        socket.assigns.per_page,
        socket.assigns.sort_by,
        socket.assigns.sort_order
      )

    {:noreply,
     socket
     |> assign(:selected_tier, tier)
     |> assign(:filtered_agents, filtered_agents)
     |> assign(:page, 1)
     |> stream(:agents_stream, paginated_agents, reset: true)}
  end

  @impl true
  def handle_event("filter_status", %{"status" => status}, socket) do
    filtered_agents =
      filter_agents(socket.assigns.agents, %{
        search: socket.assigns.search_query,
        classification: socket.assigns.selected_classification,
        tier: socket.assigns.selected_tier,
        status: status
      })

    paginated_agents =
      paginate_and_sort_agents(
        filtered_agents,
        1,
        socket.assigns.per_page,
        socket.assigns.sort_by,
        socket.assigns.sort_order
      )

    {:noreply,
     socket
     |> assign(:selected_status, status)
     |> assign(:filtered_agents, filtered_agents)
     |> assign(:page, 1)
     |> stream(:agents_stream, paginated_agents, reset: true)}
  end

  @impl true
  def handle_event("show_agent", %{"agent_id" => agent_id}, socket) do
    # Find agent in already-loaded agents list (avoids cross-process mock issues in tests)
    agent = Enum.find(socket.assigns.agents, &(&1.id == agent_id))

    # Emit telemetry event for agent view
    :telemetry.execute(
      [:prismatic_web, :agent_registry, :agent_viewed],
      %{count: 1},
      %{agent_id: agent_id, timestamp: System.system_time(:millisecond)}
    )

    # Broadcast agent view event
    Phoenix.PubSub.broadcast(
      PrismaticWeb.PubSub,
      "agent_registry:updates",
      {:agent_viewed, %{agent_id: agent_id}}
    )

    {:noreply,
     socket
     |> assign(:selected_agent, agent)
     |> assign(:show_details, true)
     |> put_toast(:success, "Viewing agent: #{agent.name}", duration: 2000)
     |> push_patch(to: ~p"/agents/#{agent_id}")}
  end

  @impl true
  def handle_event("close_details", _params, socket) do
    {:noreply,
     socket
     |> assign(:show_details, false)
     |> assign(:selected_agent, nil)
     |> push_patch(to: ~p"/agents")}
  end

  @impl true
  def handle_event("clear_filters", _params, socket) do
    filtered_agents = socket.assigns.agents

    {:noreply,
     socket
     |> assign(:search_query, "")
     |> assign(:selected_classification, "all")
     |> assign(:selected_tier, "all")
     |> assign(:selected_status, "all")
     |> assign(:filtered_agents, filtered_agents)
     |> assign(:page, 1)
     |> stream(
       :agents_stream,
       paginate_and_sort_agents(
         filtered_agents,
         1,
         socket.assigns.per_page,
         socket.assigns.sort_by,
         socket.assigns.sort_order
       ),
       reset: true
     )}
  end

  @impl true
  def handle_event("sort", %{"field" => field}, socket) do
    {sort_by, sort_order} =
      if socket.assigns.sort_by == field do
        {field, if(socket.assigns.sort_order == "asc", do: "desc", else: "asc")}
      else
        {field, "asc"}
      end

    sorted_agents =
      paginate_and_sort_agents(
        socket.assigns.filtered_agents,
        socket.assigns.page,
        socket.assigns.per_page,
        sort_by,
        sort_order
      )

    {:noreply,
     socket
     |> assign(:sort_by, sort_by)
     |> assign(:sort_order, sort_order)
     |> stream(:agents_stream, sorted_agents, reset: true)}
  end

  @impl true
  def handle_event("paginate", %{"page" => page_str}, socket) do
    page = String.to_integer(page_str)

    paginated_agents =
      paginate_and_sort_agents(
        socket.assigns.filtered_agents,
        page,
        socket.assigns.per_page,
        socket.assigns.sort_by,
        socket.assigns.sort_order
      )

    {:noreply,
     socket
     |> assign(:page, page)
     |> stream(:agents_stream, paginated_agents, reset: true)}
  end

  @impl true
  def handle_event("change_per_page", %{"per_page" => per_page_str}, socket) do
    per_page = String.to_integer(per_page_str)
    # Reset to first page when changing per_page
    page = 1

    paginated_agents =
      paginate_and_sort_agents(
        socket.assigns.filtered_agents,
        page,
        per_page,
        socket.assigns.sort_by,
        socket.assigns.sort_order
      )

    {:noreply,
     socket
     |> assign(:per_page, per_page)
     |> assign(:page, page)
     |> stream(:agents_stream, paginated_agents, reset: true)}
  end

  @impl true
  def handle_event("toggle_view", %{"mode" => mode}, socket) do
    {:noreply, assign(socket, :view_mode, mode)}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-50 dark:bg-gray-900">
      <!-- Breadcrumbs -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-4">
        <nav class="flex" aria-label="Breadcrumb">
          <ol class="inline-flex items-center space-x-1 md:space-x-3">
            <li class="inline-flex items-center">
              <a
                href="/"
                class="inline-flex items-center text-sm font-medium text-gray-700 hover:text-blue-600 dark:text-gray-400 dark:hover:text-white"
              >
                <svg
                  class="w-3 h-3 mr-2.5"
                  aria-hidden="true"
                  xmlns="http://www.w3.org/2000/svg"
                  fill="currentColor"
                  viewBox="0 0 20 20"
                >
                  <path d="m19.707 9.293-2-2-7-7a1 1 0 0 0-1.414 0l-7 7-2 2a1 1 0 0 0 1.414 1.414L2 10.414V18a2 2 0 0 0 2 2h3a1 1 0 0 0 1-1v-4a1 1 0 0 1 1-1h2a1 1 0 0 1 1 1v4a1 1 0 0 0 1 1h3a2 2 0 0 0 2-2v-7.586l.293.293a1 1 0 0 0 1.414-1.414Z" />
                </svg>
                Home
              </a>
            </li>
            <li aria-current="page">
              <div class="flex items-center">
                <svg
                  class="w-3 h-3 mx-1 text-gray-400"
                  aria-hidden="true"
                  xmlns="http://www.w3.org/2000/svg"
                  fill="none"
                  viewBox="0 0 6 10"
                >
                  <path
                    stroke="currentColor"
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="m1 9 4-4-4-4"
                  />
                </svg>
                <span class="ml-1 text-sm font-medium text-gray-500 md:ml-2 dark:text-gray-400">
                  Agent Registry
                </span>
              </div>
            </li>
          </ol>
        </nav>
      </div>
      
    <!-- Page Header -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-6">
        <div>
          <h1 class="text-3xl font-bold text-gray-900 dark:text-white">
            🤖 Agent Registry
          </h1>
          <p class="mt-2 text-sm text-gray-600 dark:text-gray-400">
            Comprehensive directory of all Prismatic Platform agents
          </p>
        </div>
      </div>
      
    <!-- Stats Overview -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 mb-6">
        <div class="grid grid-cols-1 md:grid-cols-4 gap-4">
          <div class="bg-white dark:bg-gray-800 rounded-lg p-4 border border-gray-200 dark:border-gray-700">
            <div class="text-2xl font-bold text-blue-600 dark:text-blue-400">
              {@stats.total}
            </div>
            <div class="text-sm text-gray-500 dark:text-gray-400">Total Agents</div>
          </div>
          <div class="bg-white dark:bg-gray-800 rounded-lg p-4 border border-gray-200 dark:border-gray-700">
            <div class="text-2xl font-bold text-green-600 dark:text-green-400">
              {@stats.by_status["ACTIVE"] || 0}
            </div>
            <div class="text-sm text-gray-500 dark:text-gray-400">Active</div>
          </div>
          <div class="bg-white dark:bg-gray-800 rounded-lg p-4 border border-gray-200 dark:border-gray-700">
            <div class="text-2xl font-bold text-indigo-600 dark:text-indigo-400">
              {map_size(@stats.by_classification)}
            </div>
            <div class="text-sm text-gray-500 dark:text-gray-400">Classifications</div>
          </div>
          <div class="bg-white dark:bg-gray-800 rounded-lg p-4 border border-gray-200 dark:border-gray-700">
            <div class="text-2xl font-bold text-purple-600 dark:text-purple-400">
              {length(@filtered_agents)}
            </div>
            <div class="text-sm text-gray-500 dark:text-gray-400">Filtered Results</div>
          </div>
        </div>
        
    <!-- Agent Distribution Chart -->
        <div class="mt-6 bg-white dark:bg-gray-800 rounded-lg p-6 border border-gray-200 dark:border-gray-700">
          <h3 class="text-lg font-medium text-gray-900 dark:text-white mb-4">
            Agent Distribution by Classification
          </h3>
          <div class="h-64">
            <.chart_container
              id="agent-classification-chart"
              type="doughnut"
              data={@chart_data.datasets}
              labels={@chart_data.labels}
              height="h-64"
              show_legend={true}
            />
          </div>
        </div>
      </div>
      
    <!-- Main Content Area -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 pb-12">
        <!-- Advanced Filters and Controls -->
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700 mb-6">
          <!-- Filter Header -->
          <div class="px-6 py-4 border-b border-gray-200 dark:border-gray-700">
            <div class="flex items-center justify-between">
              <h3 class="text-lg font-medium text-gray-900 dark:text-white">
                Agent Filters & Controls
              </h3>
              <div class="flex items-center space-x-3">
                <!-- View Mode Toggle -->
                <div class="flex rounded-md shadow-sm" role="group">
                  <button
                    type="button"
                    phx-click="toggle_view"
                    phx-value-mode="table"
                    data-testid="view-mode-table"
                    class={[
                      "px-4 py-2 text-sm font-medium border rounded-l-lg focus:z-10 focus:ring-2 focus:ring-blue-500",
                      if(@view_mode == "table",
                        do: "bg-blue-600 text-white border-blue-600",
                        else:
                          "bg-white text-gray-900 border-gray-200 hover:bg-gray-100 dark:bg-gray-700 dark:border-gray-600 dark:text-white dark:hover:bg-gray-600"
                      )
                    ]}
                  >
                    <.icon name="hero-table-cells" class="w-4 h-4" />
                  </button>
                  <button
                    type="button"
                    phx-click="toggle_view"
                    phx-value-mode="grid"
                    data-testid="view-mode-grid"
                    class={[
                      "px-4 py-2 text-sm font-medium border-t border-b border-r rounded-r-lg focus:z-10 focus:ring-2 focus:ring-blue-500",
                      if(@view_mode == "grid",
                        do: "bg-blue-600 text-white border-blue-600",
                        else:
                          "bg-white text-gray-900 border-gray-200 hover:bg-gray-100 dark:bg-gray-700 dark:border-gray-600 dark:text-white dark:hover:bg-gray-600"
                      )
                    ]}
                  >
                    <.icon name="hero-squares-2x2" class="w-4 h-4" />
                  </button>
                </div>
                
    <!-- Per Page Selector -->
                <select
                  phx-change="change_per_page"
                  name="per_page"
                  class="rounded-md border-gray-300 dark:border-gray-600 dark:bg-gray-700 dark:text-white text-sm focus:border-blue-500 focus:ring-blue-500"
                >
                  <option value="10" selected={@per_page == 10}>10 per page</option>
                  <option value="20" selected={@per_page == 20}>20 per page</option>
                  <option value="50" selected={@per_page == 50}>50 per page</option>
                  <option value="100" selected={@per_page == 100}>100 per page</option>
                </select>
              </div>
            </div>
          </div>
          
    <!-- Filters -->
          <div class="p-6">
            <div class="grid grid-cols-1 lg:grid-cols-5 gap-4">
              <!-- Search -->
              <div class="lg:col-span-2">
                <label class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-2">
                  Search Agents
                </label>
                <form id="search-form" phx-submit="search" phx-change="search">
                  <input
                    type="text"
                    name="search[query]"
                    value={@search_query}
                    placeholder="Search by name, specialization, or capabilities..."
                    class="w-full rounded-md border-gray-300 dark:border-gray-600 dark:bg-gray-700 dark:text-white shadow-sm focus:border-blue-500 focus:ring-blue-500"
                  />
                </form>
              </div>
              
    <!-- Classification Filter -->
              <div>
                <label class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-2">
                  Classification
                </label>
                <select
                  phx-change="filter_classification"
                  name="classification"
                  class="w-full px-3 py-2 border border-gray-200 dark:border-gray-600 rounded-lg text-sm bg-white dark:bg-gray-700 text-gray-900 dark:text-gray-100"
                  data-testid="classification-filter"
                >
                  <option value="all" selected={@selected_classification == "all"}>
                    All Classifications
                  </option>
                  <%= for classification <- @classifications do %>
                    <option
                      value={classification}
                      selected={@selected_classification == classification}
                    >
                      {classification}
                    </option>
                  <% end %>
                </select>
              </div>
              
    <!-- Tier Filter -->
              <div>
                <label class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-2">
                  Tier
                </label>
                <select
                  phx-change="filter_tier"
                  name="tier"
                  class="w-full px-3 py-2 border border-gray-200 dark:border-gray-600 rounded-lg text-sm bg-white dark:bg-gray-700 text-gray-900 dark:text-gray-100"
                  data-testid="tier-filter"
                >
                  <option value="all" selected={@selected_tier == "all"}>All Tiers</option>
                  <%= for tier <- @tiers do %>
                    <option value={tier} selected={@selected_tier == to_string(tier)}>
                      Tier {tier}
                    </option>
                  <% end %>
                </select>
              </div>
              
    <!-- Status Filter -->
              <div>
                <label class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-2">
                  Status
                </label>
                <select
                  phx-change="filter_status"
                  name="status"
                  class="w-full px-3 py-2 border border-gray-200 dark:border-gray-600 rounded-lg text-sm bg-white dark:bg-gray-700 text-gray-900 dark:text-gray-100"
                  data-testid="status-filter"
                >
                  <option value="all" selected={@selected_status == "all"}>All Statuses</option>
                  <option value="ACTIVE" selected={@selected_status == "ACTIVE"}>Active</option>
                  <option value="PENDING_CREATION" selected={@selected_status == "PENDING_CREATION"}>
                    Pending Creation
                  </option>
                  <option value="INACTIVE" selected={@selected_status == "INACTIVE"}>Inactive</option>
                </select>
              </div>
            </div>
            
    <!-- Filter Actions -->
            <div class="mt-4 flex justify-between items-center">
              <div class="text-sm text-gray-500 dark:text-gray-400">
                Showing {get_pagination_info(@filtered_agents, @page, @per_page)} agents
              </div>
              <button
                phx-click="clear_filters"
                class="text-sm text-blue-600 dark:text-blue-400 hover:text-blue-800 dark:hover:text-blue-300 font-medium"
              >
                Clear all filters
              </button>
            </div>
          </div>
        </div>
        
    <!-- Content Display -->
        <%= if @view_mode == "table" do %>
          <.agents_table
            agents_stream={@streams.agents_stream}
            search_query={@search_query}
            sort_by={@sort_by}
            sort_order={@sort_order}
            filtered_agents={@filtered_agents}
            page={@page}
            per_page={@per_page}
            data-sort-field={@sort_by}
            data-sort-order={@sort_order}
          />
        <% else %>
          <.agents_grid agents_stream={@streams.agents_stream} />
        <% end %>
        
    <!-- Pagination -->
        <.pagination_controls
          filtered_agents={@filtered_agents}
          page={@page}
          per_page={@per_page}
        />
        
    <!-- Empty State -->
        <%= if length(@filtered_agents) == 0 do %>
          <div class="text-center py-12">
            <div class="text-gray-400 dark:text-gray-500 text-6xl mb-4">🤖</div>
            <h3 class="text-lg font-medium text-gray-900 dark:text-white mb-2">
              No agents found
            </h3>
            <p class="text-gray-500 dark:text-gray-400 mb-4">
              Try adjusting your search criteria or filters.
            </p>
            <button
              phx-click="clear_filters"
              class="inline-flex items-center px-4 py-2 border border-transparent text-sm font-medium rounded-md text-white bg-blue-600 hover:bg-blue-700"
            >
              Clear all filters
            </button>
          </div>
        <% end %>
      </div>
      
    <!-- Agent Details Modal -->
      <%= if @show_details && @selected_agent do %>
        <div
          class="fixed inset-0 bg-gray-600 bg-opacity-50 overflow-y-auto h-full w-full z-50"
          phx-click="close_details"
        >
          <div
            class="relative top-20 mx-auto p-5 border w-11/12 md:w-3/4 lg:w-1/2 shadow-lg rounded-md bg-white dark:bg-gray-800"
            phx-click="stop_propagation"
          >
            <div class="mt-3">
              <!-- Modal Header -->
              <div class="flex items-center justify-between mb-6">
                <h3 class="text-2xl font-bold text-gray-900 dark:text-white">
                  {@selected_agent.name}
                </h3>
                <button
                  phx-click="close_details"
                  class="text-gray-400 hover:text-gray-600 dark:hover:text-gray-300"
                >
                  <.icon name="hero-x-mark" class="w-6 h-6" />
                </button>
              </div>
              
    <!-- Agent Details -->
              <div data-testid="agent-detail-modal">
                <.agent_detail_view agent={@selected_agent} />
              </div>
            </div>
          </div>
        </div>
      <% end %>
      
    <!-- Toast Notifications -->
      <.toast_container toasts={@toasts} position="top-right" />
    </div>
    """
  end

  # Component for agent detail view
  defp agent_detail_view(assigns) do
    ~H"""
    <div class="space-y-6">
      <!-- Basic Information -->
      <div>
        <h4 class="text-lg font-semibold text-gray-900 dark:text-white mb-3">Agent Information</h4>
        <div class="grid grid-cols-1 md:grid-cols-2 gap-4">
          <div>
            <span class="text-sm font-medium text-gray-500 dark:text-gray-400">Classification:</span>
            <span class="ml-2 text-sm text-gray-900 dark:text-white">{@agent.classification}</span>
          </div>
          <div>
            <span class="text-sm font-medium text-gray-500 dark:text-gray-400">Status:</span>
            <span class={["ml-2 text-sm", status_text_class(@agent.status)]}>{@agent.status}</span>
          </div>
          <%= if @agent.tier do %>
            <div>
              <span class="text-sm font-medium text-gray-500 dark:text-gray-400">Tier:</span>
              <span class="ml-2 text-sm text-gray-900 dark:text-white">Tier {@agent.tier}</span>
            </div>
          <% end %>
          <div>
            <span class="text-sm font-medium text-gray-500 dark:text-gray-400">Authority Level:</span>
            <span class="ml-2 text-sm text-gray-900 dark:text-white">
              {@agent.authority_level || @agent.clearance_level || "Standard"}
            </span>
          </div>
        </div>
      </div>
      
    <!-- Specialization -->
      <%= if @agent.specialization do %>
        <div>
          <h4 class="text-lg font-semibold text-gray-900 dark:text-white mb-3">Specialization</h4>
          <p class="text-sm text-gray-600 dark:text-gray-300">{@agent.specialization}</p>
        </div>
      <% end %>
      
    <!-- Mission Statement -->
      <%= if @agent.mission_statement do %>
        <div>
          <h4 class="text-lg font-semibold text-gray-900 dark:text-white mb-3">Mission Statement</h4>
          <p class="text-sm text-gray-600 dark:text-gray-300 italic">{@agent.mission_statement}</p>
        </div>
      <% end %>
      
    <!-- Capabilities -->
      <%= if @agent.capabilities && length(@agent.capabilities) > 0 do %>
        <div>
          <h4 class="text-lg font-semibold text-gray-900 dark:text-white mb-3">Core Capabilities</h4>
          <ul class="space-y-2">
            <%= for capability <- @agent.capabilities do %>
              <li class="flex items-start">
                <span class="text-green-500 dark:text-green-400 mr-2">•</span>
                <span class="text-sm text-gray-600 dark:text-gray-300">{capability}</span>
              </li>
            <% end %>
          </ul>
        </div>
      <% end %>
      
    <!-- Primary Sources -->
      <%= if @agent.primary_sources && length(@agent.primary_sources) > 0 do %>
        <div>
          <h4 class="text-lg font-semibold text-gray-900 dark:text-white mb-3">Primary Sources</h4>
          <ul class="space-y-2">
            <%= for source <- @agent.primary_sources do %>
              <li class="flex items-start">
                <span class="text-blue-500 dark:text-blue-400 mr-2">•</span>
                <span class="text-sm text-gray-600 dark:text-gray-300">{source}</span>
              </li>
            <% end %>
          </ul>
        </div>
      <% end %>
      
    <!-- Success Metrics -->
      <%= if @agent.success_metrics && length(@agent.success_metrics) > 0 do %>
        <div>
          <h4 class="text-lg font-semibold text-gray-900 dark:text-white mb-3">Success Metrics</h4>
          <ul class="space-y-2">
            <%= for metric <- @agent.success_metrics do %>
              <li class="flex items-start">
                <span class="text-purple-500 dark:text-purple-400 mr-2">•</span>
                <span class="text-sm text-gray-600 dark:text-gray-300">{metric}</span>
              </li>
            <% end %>
          </ul>
        </div>
      <% end %>
      
    <!-- Additional Information -->
      <div>
        <h4 class="text-lg font-semibold text-gray-900 dark:text-white mb-3">
          Additional Information
        </h4>
        <div class="grid grid-cols-1 md:grid-cols-2 gap-4">
          <%= if @agent.languages && length(@agent.languages) > 0 do %>
            <div>
              <span class="text-sm font-medium text-gray-500 dark:text-gray-400">Languages:</span>
              <span class="ml-2 text-sm text-gray-900 dark:text-white">
                {Enum.join(@agent.languages, ", ")}
              </span>
            </div>
          <% end %>
          <%= if @agent.last_updated do %>
            <div>
              <span class="text-sm font-medium text-gray-500 dark:text-gray-400">Last Updated:</span>
              <span class="ml-2 text-sm text-gray-900 dark:text-white">{@agent.last_updated}</span>
            </div>
          <% end %>
        </div>
      </div>
      
    <!-- Agent Hierarchy -->
      <%= if @agent.reports_to || (@agent.manages && length(@agent.manages) > 0) ||
             (@agent.peers && length(@agent.peers) > 0) ||
             (@agent.coordinates_with && (is_binary(@agent.coordinates_with) || (is_list(@agent.coordinates_with) && length(@agent.coordinates_with) > 0))) do %>
        <div>
          <h4 class="text-lg font-semibold text-gray-900 dark:text-white mb-3">
            Agent Hierarchy & Relationships
          </h4>
          <div class="space-y-4">
            <%= if @agent.reports_to do %>
              <div>
                <span class="text-sm font-medium text-gray-500 dark:text-gray-400">Reports To:</span>
                <span class="ml-2 text-sm text-gray-900 dark:text-white">
                  <span class="inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium bg-blue-100 text-blue-800 dark:bg-blue-900 dark:text-blue-200">
                    {@agent.reports_to}
                  </span>
                </span>
              </div>
            <% end %>

            <%= if @agent.manages && length(@agent.manages) > 0 do %>
              <div>
                <span class="text-sm font-medium text-gray-500 dark:text-gray-400 block mb-2">
                  Manages:
                </span>
                <div class="flex flex-wrap gap-2">
                  <%= for subordinate <- @agent.manages do %>
                    <span class="inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-200">
                      {subordinate}
                    </span>
                  <% end %>
                </div>
              </div>
            <% end %>

            <%= if @agent.coordinates_with do %>
              <div>
                <span class="text-sm font-medium text-gray-500 dark:text-gray-400 block mb-2">
                  Coordinates With:
                </span>
                <div class="flex flex-wrap gap-2">
                  <%= cond do %>
                    <% is_list(@agent.coordinates_with) -> %>
                      <%= for agent <- @agent.coordinates_with do %>
                        <span class="inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium bg-purple-100 text-purple-800 dark:bg-purple-900 dark:text-purple-200">
                          {agent}
                        </span>
                      <% end %>
                    <% is_binary(@agent.coordinates_with) -> %>
                      <span class="inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium bg-purple-100 text-purple-800 dark:bg-purple-900 dark:text-purple-200">
                        {@agent.coordinates_with}
                      </span>
                    <% true -> %>
                  <% end %>
                </div>
              </div>
            <% end %>

            <%= if @agent.peers && length(@agent.peers) > 0 do %>
              <div>
                <span class="text-sm font-medium text-gray-500 dark:text-gray-400 block mb-2">
                  Peers:
                </span>
                <div class="flex flex-wrap gap-2">
                  <%= for peer <- @agent.peers do %>
                    <span class="inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-200">
                      {peer}
                    </span>
                  <% end %>
                </div>
              </div>
            <% end %>
          </div>
        </div>
      <% end %>
    </div>
    """
  end

  # Private helper functions

  defp filter_agents(agents, filters) do
    agents
    |> filter_by_search(filters.search)
    |> filter_by_classification(filters.classification)
    |> filter_by_tier(filters.tier)
    |> filter_by_status(filters.status)
  end

  defp filter_by_search(agents, ""), do: agents
  defp filter_by_search(agents, nil), do: agents

  defp filter_by_search(agents, query) do
    query
    |> @agent_registry.search_agents()
    |> then(fn search_results ->
      search_ids = MapSet.new(search_results, & &1.id)
      Enum.filter(agents, &MapSet.member?(search_ids, &1.id))
    end)
  end

  defp filter_by_classification(agents, "all"), do: agents
  defp filter_by_classification(agents, nil), do: agents

  defp filter_by_classification(agents, classification) do
    Enum.filter(agents, &(&1.classification == classification))
  end

  defp filter_by_tier(agents, "all"), do: agents
  defp filter_by_tier(agents, nil), do: agents

  defp filter_by_tier(agents, tier_str) when is_binary(tier_str) do
    case Integer.parse(tier_str) do
      {tier, ""} -> Enum.filter(agents, &(&1.tier == tier))
      _ -> agents
    end
  end

  defp filter_by_status(agents, "all"), do: agents
  defp filter_by_status(agents, nil), do: agents

  defp filter_by_status(agents, status) do
    Enum.filter(agents, &(&1.status == status))
  end

  defp get_unique_classifications(agents) do
    agents
    |> Enum.map(& &1.classification)
    |> Enum.uniq()
    |> Enum.sort()
  end

  defp get_unique_tiers(agents) do
    agents
    |> Enum.map(& &1.tier)
    |> Enum.reject(&is_nil/1)
    |> Enum.uniq()
    |> Enum.sort()
  end

  defp status_badge_class("ACTIVE"), do: "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-200"

  defp status_badge_class("PENDING_CREATION"), do: "bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-200"

  defp status_badge_class("INACTIVE"), do: "bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-200"

  defp status_badge_class(_), do: "bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-200"

  defp status_text_class("ACTIVE"), do: "text-green-600 dark:text-green-400"
  defp status_text_class("PENDING_CREATION"), do: "text-yellow-600 dark:text-yellow-400"
  defp status_text_class("INACTIVE"), do: "text-red-600 dark:text-red-400"
  defp status_text_class(_), do: "text-gray-600 dark:text-gray-400"

  # Helper functions for pagination and sorting

  defp paginate_and_sort_agents(agents, page, per_page, sort_by, sort_order) do
    agents
    |> sort_agents(sort_by, sort_order)
    |> paginate_agents(page, per_page)
  end

  defp sort_agents(agents, sort_by, sort_order) do
    sorted =
      case sort_by do
        "name" -> Enum.sort_by(agents, & &1.name)
        "classification" -> Enum.sort_by(agents, & &1.classification)
        "tier" -> Enum.sort_by(agents, &(&1.tier || 999))
        "status" -> Enum.sort_by(agents, & &1.status)
        "authority_level" -> Enum.sort_by(agents, &(&1.authority_level || ""))
        "specialization" -> Enum.sort_by(agents, &(&1.specialization || ""))
        _ -> agents
      end

    if sort_order == "desc", do: Enum.reverse(sorted), else: sorted
  end

  defp paginate_agents(agents, page, per_page) do
    start_index = (page - 1) * per_page

    agents
    |> Enum.drop(start_index)
    |> Enum.take(per_page)
  end

  defp get_pagination_info(agents, page, per_page) do
    total = length(agents)
    start_item = (page - 1) * per_page + 1
    end_item = min(page * per_page, total)
    "#{start_item}-#{end_item} of #{total}"
  end

  defp get_total_pages(agents, per_page) do
    total = length(agents)
    ceil(total / per_page)
  end

  # Component functions

  defp agents_table(assigns) do
    ~H"""
    <!-- Advanced Flowbite Data Table -->
    <div class="relative overflow-hidden bg-white shadow-md dark:bg-gray-800 sm:rounded-lg">
      <!-- Table Header with Search and Actions -->
      <div class="flex flex-col items-center justify-between p-4 space-y-3 md:flex-row md:space-y-0 md:space-x-4">
        <div class="w-full md:w-1/2">
          <form class="flex items-center" phx-submit="search" phx-change="search">
            <label for="table-search" class="sr-only">Search</label>
            <div class="relative w-full">
              <div class="absolute inset-y-0 left-0 flex items-center pl-3 pointer-events-none">
                <.icon name="hero-magnifying-glass" class="w-5 h-5 text-gray-500 dark:text-gray-400" />
              </div>
              <input
                type="text"
                id="table-search"
                name="search[query]"
                value={@search_query}
                class="block w-full p-2 pl-10 text-sm text-gray-900 border border-gray-300 rounded-lg bg-gray-50 focus:ring-blue-500 focus:border-blue-500 dark:bg-gray-700 dark:border-gray-600 dark:placeholder-gray-400 dark:text-white dark:focus:ring-blue-500 dark:focus:border-blue-500"
                placeholder="Search agents, capabilities, sources..."
              />
            </div>
          </form>
        </div>
        <div class="flex flex-col items-stretch justify-end flex-shrink-0 w-full space-y-2 md:w-auto md:flex-row md:space-y-0 md:items-center md:space-x-3">
          <!-- Export Button -->
          <button
            type="button"
            class="flex items-center justify-center px-4 py-2 text-sm font-medium text-gray-900 bg-white border border-gray-200 rounded-lg hover:bg-gray-100 hover:text-blue-700 focus:z-10 focus:ring-4 focus:ring-gray-200 dark:focus:ring-gray-700 dark:bg-gray-800 dark:text-gray-400 dark:border-gray-600 dark:hover:text-white dark:hover:bg-gray-700"
          >
            <.icon name="hero-arrow-down-tray" class="w-4 h-4 mr-2" /> Export
          </button>
          <!-- Filter Dropdown -->
          <div class="relative">
            <button
              id="filterDropdownButton"
              data-dropdown-toggle="filterDropdown"
              class="flex items-center justify-center w-full px-4 py-2 text-sm font-medium text-gray-900 bg-white border border-gray-200 rounded-lg md:w-auto focus:outline-none hover:bg-gray-100 hover:text-blue-700 focus:z-10 focus:ring-4 focus:ring-gray-200 dark:focus:ring-gray-700 dark:bg-gray-800 dark:text-gray-400 dark:border-gray-600 dark:hover:text-white dark:hover:bg-gray-700"
              type="button"
            >
              <.icon name="hero-funnel" class="w-4 h-4 mr-2" /> Filter
              <.icon name="hero-chevron-down" class="w-4 h-4 ml-2" />
            </button>
          </div>
        </div>
      </div>
      
    <!-- Enhanced Table -->
      <div class="overflow-x-auto">
        <table class="w-full text-sm text-left text-gray-500 dark:text-gray-400">
          <thead class="text-xs text-gray-700 uppercase bg-gray-50 dark:bg-gray-700 dark:text-gray-400">
            <tr>
              <!-- Agent Info Column -->
              <th scope="col" class="px-4 py-3">
                <button
                  phx-click="sort"
                  phx-value-field="name"
                  class="flex items-center space-x-1 hover:text-gray-900 dark:hover:text-white"
                  data-testid="sort-name"
                >
                  <span>Agent</span>
                  <.sort_icon field="name" current_sort={@sort_by} current_order={@sort_order} />
                </button>
              </th>
              <!-- Classification -->
              <th scope="col" class="px-4 py-3">
                <button
                  phx-click="sort"
                  phx-value-field="classification"
                  class="flex items-center space-x-1 hover:text-gray-900 dark:hover:text-white"
                >
                  <span>Classification</span>
                  <.sort_icon
                    field="classification"
                    current_sort={@sort_by}
                    current_order={@sort_order}
                  />
                </button>
              </th>
              <!-- Authority & Tier -->
              <th scope="col" class="px-4 py-3">
                <button
                  phx-click="sort"
                  phx-value-field="authority_level"
                  class="flex items-center space-x-1 hover:text-gray-900 dark:hover:text-white"
                >
                  <span>Authority</span>
                  <.sort_icon
                    field="authority_level"
                    current_sort={@sort_by}
                    current_order={@sort_order}
                  />
                </button>
              </th>
              <!-- Specialization -->
              <th scope="col" class="px-4 py-3">
                <button
                  phx-click="sort"
                  phx-value-field="specialization"
                  class="flex items-center space-x-1 hover:text-gray-900 dark:hover:text-white"
                >
                  <span>Specialization</span>
                  <.sort_icon
                    field="specialization"
                    current_sort={@sort_by}
                    current_order={@sort_order}
                  />
                </button>
              </th>
              <!-- Capabilities -->
              <th scope="col" class="px-4 py-3">
                <span>Capabilities</span>
              </th>
              <!-- Languages -->
              <th scope="col" class="px-4 py-3">
                <span>Languages</span>
              </th>
              <!-- Primary Sources -->
              <th scope="col" class="px-4 py-3">
                <span>Sources</span>
              </th>
              <!-- Status -->
              <th scope="col" class="px-4 py-3">
                <button
                  phx-click="sort"
                  phx-value-field="status"
                  class="flex items-center space-x-1 hover:text-gray-900 dark:hover:text-white"
                >
                  <span>Status</span>
                  <.sort_icon field="status" current_sort={@sort_by} current_order={@sort_order} />
                </button>
              </th>
              <!-- Actions -->
              <th scope="col" class="px-4 py-3">
                <span class="sr-only">Actions</span>
              </th>
            </tr>
          </thead>
          <tbody id="agents-table" phx-update="stream">
            <tr
              :for={{id, agent} <- @agents_stream}
              id={id}
              class="border-b dark:border-gray-700 hover:bg-gray-50 dark:hover:bg-gray-600"
              data-testid="agent-row"
              data-agent-name={String.downcase(agent.name)}
              data-filter-classification={agent.classification}
              data-filter-tier={agent.tier}
            >
              <!-- Agent Info -->
              <th
                scope="row"
                class="flex items-center px-4 py-4 text-gray-900 whitespace-nowrap dark:text-white"
              >
                <div class="flex-shrink-0 w-10 h-10">
                  <div class={[
                    "w-10 h-10 rounded-full flex items-center justify-center text-sm font-medium",
                    get_agent_avatar_class(agent.classification)
                  ]}>
                    {get_agent_avatar_text(agent)}
                  </div>
                </div>
                <div class="pl-3">
                  <div class="text-base font-semibold">{agent.name}</div>
                  <div class="font-normal text-gray-500 dark:text-gray-400 text-xs">
                    ID: {agent.id}
                  </div>
                  <%= if agent.mission_statement do %>
                    <div class="font-normal text-gray-500 dark:text-gray-400 text-xs italic max-w-xs truncate">
                      "{String.slice(agent.mission_statement, 0, 60)}..."
                    </div>
                  <% end %>
                </div>
              </th>
              <!-- Classification -->
              <td class="px-4 py-4">
                <span class={[
                  "inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium",
                  get_classification_badge_class(agent.classification)
                ]}>
                  {format_classification(agent.classification)}
                </span>
              </td>
              <!-- Authority & Tier -->
              <td class="px-4 py-4">
                <div class="flex flex-col space-y-1">
                  <%= if agent.authority_level || agent.clearance_level do %>
                    <span class="inline-flex items-center px-2 py-1 rounded text-xs font-medium bg-indigo-100 text-indigo-800 dark:bg-indigo-900 dark:text-indigo-200">
                      {agent.authority_level || agent.clearance_level}
                    </span>
                  <% end %>
                  <%= if agent.tier do %>
                    <span class="inline-flex items-center px-2 py-1 rounded text-xs font-medium bg-purple-100 text-purple-800 dark:bg-purple-900 dark:text-purple-200">
                      Tier {agent.tier}
                    </span>
                  <% end %>
                </div>
              </td>
              <!-- Specialization -->
              <td class="px-4 py-4 max-w-xs">
                <div class="text-sm text-gray-900 dark:text-white">
                  {agent.specialization || "General Purpose"}
                </div>
              </td>
              <!-- Capabilities -->
              <td class="px-4 py-4">
                <%= if agent.capabilities && length(agent.capabilities) > 0 do %>
                  <div class="flex flex-wrap gap-1 max-w-xs">
                    <%= for capability <- Enum.take(agent.capabilities, 3) do %>
                      <span class="inline-flex items-center px-2 py-1 rounded-full text-xs bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-200">
                        {String.slice(capability, 0, 20)}{if String.length(capability) > 20, do: "..."}
                      </span>
                    <% end %>
                    <%= if length(agent.capabilities) > 3 do %>
                      <span class="inline-flex items-center px-2 py-1 rounded-full text-xs bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-200">
                        +{length(agent.capabilities) - 3}
                      </span>
                    <% end %>
                  </div>
                <% else %>
                  <span class="text-gray-400 dark:text-gray-500 text-xs">No capabilities listed</span>
                <% end %>
              </td>
              <!-- Languages -->
              <td class="px-4 py-4">
                <%= if agent.languages && length(agent.languages) > 0 do %>
                  <div class="flex flex-wrap gap-1">
                    <%= for language <- Enum.take(agent.languages, 2) do %>
                      <span class="inline-flex items-center px-2 py-1 rounded text-xs bg-blue-100 text-blue-800 dark:bg-blue-900 dark:text-blue-200">
                        {String.capitalize(language)}
                      </span>
                    <% end %>
                    <%= if length(agent.languages) > 2 do %>
                      <span class="inline-flex items-center px-2 py-1 rounded text-xs bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-200">
                        +{length(agent.languages) - 2}
                      </span>
                    <% end %>
                  </div>
                <% else %>
                  <span class="text-gray-400 dark:text-gray-500 text-xs">English</span>
                <% end %>
              </td>
              <!-- Primary Sources -->
              <td class="px-4 py-4">
                <%= if agent.primary_sources && length(agent.primary_sources) > 0 do %>
                  <div class="flex flex-wrap gap-1 max-w-xs">
                    <%= for source <- Enum.take(agent.primary_sources, 2) do %>
                      <span class="inline-flex items-center px-2 py-1 rounded text-xs bg-orange-100 text-orange-800 dark:bg-orange-900 dark:text-orange-200">
                        {String.slice(source, 0, 15)}{if String.length(source) > 15, do: "..."}
                      </span>
                    <% end %>
                    <%= if length(agent.primary_sources) > 2 do %>
                      <span class="inline-flex items-center px-2 py-1 rounded text-xs bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-200">
                        +{length(agent.primary_sources) - 2}
                      </span>
                    <% end %>
                  </div>
                <% else %>
                  <span class="text-gray-400 dark:text-gray-500 text-xs">No sources</span>
                <% end %>
              </td>
              <!-- Status -->
              <td class="px-4 py-4">
                <div class="flex items-center">
                  <div class={[
                    "h-2.5 w-2.5 rounded-full mr-2",
                    get_status_dot_class(agent.status)
                  ]}>
                  </div>
                  <span class="text-sm font-medium">{format_status(agent.status)}</span>
                </div>
              </td>
              <!-- Actions -->
              <td class="px-4 py-4">
                <div class="flex items-center space-x-2">
                  <button
                    phx-click="show_agent"
                    phx-value-agent_id={agent.id}
                    class="font-medium text-blue-600 dark:text-blue-500 hover:underline"
                  >
                    View
                  </button>
                  <button
                    type="button"
                    class="font-medium text-gray-600 dark:text-gray-400 hover:underline"
                  >
                    Execute
                  </button>
                </div>
              </td>
            </tr>
          </tbody>
        </table>
      </div>
    </div>
    """
  end

  defp agents_grid(assigns) do
    ~H"""
    <div
      id="agents-grid"
      phx-update="stream"
      class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-6"
    >
      <div
        :for={{id, agent} <- @agents_stream}
        id={id}
        class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700 hover:shadow-md transition-shadow cursor-pointer"
        phx-click="show_agent"
        phx-value-agent_id={agent.id}
        data-testid="agent-card"
        data-agent-name={String.downcase(agent.name)}
        data-filter-classification={agent.classification}
        data-filter-tier={agent.tier}
      >
        <div class="p-6">
          <!-- Agent Header -->
          <div class="flex items-start justify-between mb-4">
            <div class="flex-1">
              <h3 class="text-lg font-semibold text-gray-900 dark:text-white">
                {agent.name}
              </h3>
              <p class="text-sm text-gray-500 dark:text-gray-400 mt-1">
                {agent.specialization}
              </p>
            </div>
            
    <!-- Status Badge -->
            <span class={[
              "inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium",
              status_badge_class(agent.status)
            ]}>
              {agent.status}
            </span>
          </div>
          
    <!-- Classification and Tier -->
          <div class="flex items-center space-x-4 mb-4">
            <div class="flex items-center">
              <span class="text-xs font-medium text-gray-500 dark:text-gray-400">
                {agent.classification}
              </span>
            </div>
            <%= if agent.tier do %>
              <div class="flex items-center">
                <span class="text-xs font-medium text-blue-600 dark:text-blue-400">
                  Tier {agent.tier}
                </span>
              </div>
            <% end %>
          </div>
          
    <!-- Capabilities Preview -->
          <%= if agent.capabilities && length(agent.capabilities) > 0 do %>
            <div class="mb-4">
              <div class="text-xs font-medium text-gray-500 dark:text-gray-400 mb-2">
                Key Capabilities
              </div>
              <div class="space-y-1">
                <%= for capability <- Enum.take(agent.capabilities, 3) do %>
                  <div class="text-xs text-gray-600 dark:text-gray-300">
                    • {capability}
                  </div>
                <% end %>
                <%= if length(agent.capabilities) > 3 do %>
                  <div class="text-xs text-blue-600 dark:text-blue-400">
                    +{length(agent.capabilities) - 3} more...
                  </div>
                <% end %>
              </div>
            </div>
          <% end %>
          
    <!-- Languages and Authority -->
          <div class="flex items-center justify-between text-xs text-gray-500 dark:text-gray-400">
            <div>
              <%= if agent.languages && length(agent.languages) > 0 do %>
                Languages: {Enum.join(agent.languages, ", ")}
              <% end %>
            </div>
            <div>
              {agent.authority_level || agent.clearance_level}
            </div>
          </div>
        </div>
      </div>
    </div>
    """
  end

  defp sort_icon(assigns) do
    ~H"""
    <%= if @current_sort == @field do %>
      <%= if @current_order == "asc" do %>
        <.icon name="hero-chevron-up" class="w-4 h-4" />
      <% else %>
        <.icon name="hero-chevron-down" class="w-4 h-4" />
      <% end %>
    <% else %>
      <.icon name="hero-chevron-up-down" class="w-4 h-4 opacity-50" />
    <% end %>
    """
  end

  defp pagination_controls(assigns) do
    total_pages = get_total_pages(assigns.filtered_agents, assigns.per_page)

    assigns = assign(assigns, :total_pages, total_pages)

    ~H"""
    <%= if @total_pages > 1 do %>
      <div class="bg-white dark:bg-gray-800 px-4 py-3 flex items-center justify-between border-t border-gray-200 dark:border-gray-700 sm:px-6 rounded-b-lg mt-6">
        <div class="flex-1 flex justify-between sm:hidden">
          <%= if @page > 1 do %>
            <button
              phx-click="paginate"
              phx-value-page={@page - 1}
              class="relative inline-flex items-center px-4 py-2 border border-gray-300 dark:border-gray-600 text-sm font-medium rounded-md text-gray-700 dark:text-gray-300 bg-white dark:bg-gray-700 hover:bg-gray-50 dark:hover:bg-gray-600"
            >
              Previous
            </button>
          <% end %>
          <%= if @page < @total_pages do %>
            <button
              phx-click="paginate"
              phx-value-page={@page + 1}
              class="ml-3 relative inline-flex items-center px-4 py-2 border border-gray-300 dark:border-gray-600 text-sm font-medium rounded-md text-gray-700 dark:text-gray-300 bg-white dark:bg-gray-700 hover:bg-gray-50 dark:hover:bg-gray-600"
            >
              Next
            </button>
          <% end %>
        </div>
        <div class="hidden sm:flex-1 sm:flex sm:items-center sm:justify-between">
          <div>
            <p class="text-sm text-gray-700 dark:text-gray-300" data-current-page={@page}>
              Showing page <span class="font-medium">{@page}</span>
              of <span class="font-medium">{@total_pages}</span>
            </p>
          </div>
          <div>
            <nav
              class="relative z-0 inline-flex rounded-md shadow-sm -space-x-px"
              aria-label="Pagination"
            >
              <%= if @page > 1 do %>
                <button
                  phx-click="paginate"
                  phx-value-page={@page - 1}
                  class="relative inline-flex items-center px-2 py-2 rounded-l-md border border-gray-300 dark:border-gray-600 bg-white dark:bg-gray-700 text-sm font-medium text-gray-500 dark:text-gray-300 hover:bg-gray-50 dark:hover:bg-gray-600"
                  data-testid="prev-page"
                >
                  <.icon name="hero-chevron-left" class="h-5 w-5" />
                </button>
              <% end %>

              <%= for page_num <- get_page_numbers(@page, @total_pages) do %>
                <%= if page_num == "..." do %>
                  <span class="relative inline-flex items-center px-4 py-2 border border-gray-300 dark:border-gray-600 bg-white dark:bg-gray-700 text-sm font-medium text-gray-700 dark:text-gray-300">
                    ...
                  </span>
                <% else %>
                  <button
                    phx-click="paginate"
                    phx-value-page={page_num}
                    class={[
                      "relative inline-flex items-center px-4 py-2 border text-sm font-medium",
                      if(page_num == @page,
                        do:
                          "z-10 bg-blue-50 dark:bg-blue-900 border-blue-500 text-blue-600 dark:text-blue-200",
                        else:
                          "bg-white dark:bg-gray-700 border-gray-300 dark:border-gray-600 text-gray-500 dark:text-gray-300 hover:bg-gray-50 dark:hover:bg-gray-600"
                      )
                    ]}
                  >
                    {page_num}
                  </button>
                <% end %>
              <% end %>

              <%= if @page < @total_pages do %>
                <button
                  phx-click="paginate"
                  phx-value-page={@page + 1}
                  class="relative inline-flex items-center px-2 py-2 rounded-r-md border border-gray-300 dark:border-gray-600 bg-white dark:bg-gray-700 text-sm font-medium text-gray-500 dark:text-gray-300 hover:bg-gray-50 dark:hover:bg-gray-600"
                  data-testid="next-page"
                >
                  <.icon name="hero-chevron-right" class="h-5 w-5" />
                </button>
              <% end %>
            </nav>
          </div>
        </div>
      </div>
    <% end %>
    """
  end

  defp get_page_numbers(current_page, total_pages) do
    cond do
      total_pages <= 7 ->
        Enum.to_list(1..total_pages)

      current_page <= 4 ->
        [1, 2, 3, 4, 5, "...", total_pages]

      current_page >= total_pages - 3 ->
        [1, "...", total_pages - 4, total_pages - 3, total_pages - 2, total_pages - 1, total_pages]

      true ->
        [1, "...", current_page - 1, current_page, current_page + 1, "...", total_pages]
    end
  end

  # Enhanced table helper functions

  defp get_agent_avatar_class("INTELLIGENCE_COMMANDER"), do: "bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-200"
  defp get_agent_avatar_class("COORDINATOR"), do: "bg-purple-100 text-purple-800 dark:bg-purple-900 dark:text-purple-200"

  defp get_agent_avatar_class("TACTICAL_SQUAD"),
    do: "bg-orange-100 text-orange-800 dark:bg-orange-900 dark:text-orange-200"

  defp get_agent_avatar_class("OSINT_SOURCE_AGENT"),
    do: "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-200"

  defp get_agent_avatar_class(_), do: "bg-blue-100 text-blue-800 dark:bg-blue-900 dark:text-blue-200"

  defp get_agent_avatar_text(agent) do
    cond do
      agent.classification == "INTELLIGENCE_COMMANDER" -> "⭐"
      agent.classification == "COORDINATOR" -> "🎯"
      agent.classification == "TACTICAL_SQUAD" -> "⚡"
      agent.classification == "OSINT_SOURCE_AGENT" -> "🔍"
      true -> String.first(agent.name)
    end
  end

  defp get_classification_badge_class("INTELLIGENCE_COMMANDER"),
    do: "bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-200"

  defp get_classification_badge_class("COORDINATOR"),
    do: "bg-purple-100 text-purple-800 dark:bg-purple-900 dark:text-purple-200"

  defp get_classification_badge_class("TACTICAL_SQUAD"),
    do: "bg-orange-100 text-orange-800 dark:bg-orange-900 dark:text-orange-200"

  defp get_classification_badge_class("OSINT_SOURCE_AGENT"),
    do: "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-200"

  defp get_classification_badge_class("STANDARD"), do: "bg-blue-100 text-blue-800 dark:bg-blue-900 dark:text-blue-200"
  defp get_classification_badge_class(_), do: "bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-200"

  defp format_classification("INTELLIGENCE_COMMANDER"), do: "Intel Commander"
  defp format_classification("COORDINATOR"), do: "Coordinator"
  defp format_classification("TACTICAL_SQUAD"), do: "Tactical Squad"
  defp format_classification("OSINT_SOURCE_AGENT"), do: "OSINT Source"
  defp format_classification("STANDARD"), do: "Standard"
  defp format_classification(classification), do: classification

  defp get_status_dot_class("ACTIVE"), do: "bg-green-500"
  defp get_status_dot_class("PENDING_CREATION"), do: "bg-yellow-500"
  defp get_status_dot_class("INACTIVE"), do: "bg-red-500"
  defp get_status_dot_class(_), do: "bg-gray-500"

  defp format_status("ACTIVE"), do: "Active"
  defp format_status("PENDING_CREATION"), do: "Pending"
  defp format_status("INACTIVE"), do: "Inactive"
  defp format_status(status), do: status

  # Chart data helpers
  defp load_chart_data(stats) do
    classification_counts = Map.get(stats, :by_classification, %{})

    labels = Enum.map(classification_counts, fn {class, _count} -> format_classification(class) end)
    data = Enum.map(classification_counts, fn {_class, count} -> count end)

    %{
      labels: labels,
      datasets: [
        %{
          label: "Agent Count",
          data: data,
          backgroundColor: [
            "rgba(239, 68, 68, 0.5)",
            "rgba(168, 85, 247, 0.5)",
            "rgba(249, 115, 22, 0.5)",
            "rgba(34, 197, 94, 0.5)",
            "rgba(59, 130, 246, 0.5)"
          ],
          borderColor: [
            "rgba(239, 68, 68, 1)",
            "rgba(168, 85, 247, 1)",
            "rgba(249, 115, 22, 1)",
            "rgba(34, 197, 94, 1)",
            "rgba(59, 130, 246, 1)"
          ],
          borderWidth: 1
        }
      ]
    }
  end
end
