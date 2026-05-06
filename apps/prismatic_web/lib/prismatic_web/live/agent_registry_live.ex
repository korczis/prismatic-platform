# TACH:PROPERTY_OK - LiveView module, not a pure/stateless module
# TACH:INTEGRATION_OK - Cross-app LiveView with existing test coverage
# TACH:E2E_OK - Agent registry E2E tests in integration suite
defmodule PrismaticWeb.AgentRegistryLive do
  @moduledoc """
  LiveView for the Prismatic Platform Agent Registry interface.

  Provides a comprehensive web interface for browsing, searching, and
  managing all registered agents in the system.
  """

  use PrismaticWeb, :live_view

  import PrismaticWeb.Components.Flowbite.ToastNotification
  import PrismaticWeb.Components.PrismaticLayout, only: [inner_container: 1]
  import PrismaticWeb.CoreComponents

  alias Phoenix.LiveView.Socket
  alias PrismaticAgents.Health.Monitor
  alias PrismaticWeb.Components.Density
  alias PrismaticWeb.Components.UnifiedTable
  alias PrismaticWeb.Contexts.AgentRegistryCache

  # Allow dependency injection for testing - default to cache for performance
  @agent_registry Application.compile_env(:prismatic_web, :agent_registry, AgentRegistryCache)

  @impl true
  @doc false
  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    # Defer agent loading and expensive operations to connected socket
    # Static render shows empty/loading state for faster initial page delivery
    {agents, stats} =
      if connected?(socket) do
        try do
          {@agent_registry.list_agents(), @agent_registry.get_agent_stats()}
        rescue
          e in [MatchError] ->
            require Logger

            Logger.error("[AgentRegistry] MatchError loading agents: #{inspect(e)}")
            {[], default_stats()}

          e in [RuntimeError, ArgumentError, KeyError, FunctionClauseError] ->
            require Logger

            Logger.error("[AgentRegistry] Error loading agents: #{Exception.message(e)}")
            {[], default_stats()}
        catch
          :exit, reason ->
            require Logger

            Logger.error("[AgentRegistry] Exit loading agents: #{inspect(reason)}")
            {[], default_stats()}
        end
      else
        {[], default_stats()}
      end

    # Subscribe to agent registry updates and performance metrics
    if connected?(socket) do
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "agent_registry:updates")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "agent_performance")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "orchestrator")

      # Schedule real-time performance updates
      schedule_performance_update()
    end

    # Defer expensive performance/health data to connected socket only (250ms page load budget)
    default_perf = %{
      orchestrator: %{},
      health: %{},
      agents: [],
      summary: %{total_tasks: 0, success_rate: 0.0, avg_execution_time: 0, active_agents: 0}
    }

    default_health = %{overall_status: :unknown, total_agents: 0, healthy: 0, degraded: 0, unhealthy: 0, stale: 0}

    performance_data =
      if connected?(socket) do
        try do
          load_performance_data(agents)
        rescue
          e in [RuntimeError, ArgumentError, KeyError, MatchError, FunctionClauseError] ->
            require Logger

            Logger.warning("[AgentRegistry] Error loading performance data: #{Exception.message(e)}")
            default_perf
        end
      else
        default_perf
      end

    health_data =
      if connected?(socket) do
        try do
          load_health_data()
        rescue
          e in [RuntimeError, ArgumentError, KeyError, MatchError, FunctionClauseError] ->
            require Logger

            Logger.warning("[AgentRegistry] Error loading health data: #{Exception.message(e)}")
            default_health
        end
      else
        default_health
      end

    # Emit telemetry event for mount only on connected socket
    if connected?(socket) do
      :telemetry.execute(
        [:prismatic_web, :agent_registry, :mount],
        %{count: 1},
        %{agent_count: Enum.count(agents), timestamp: System.system_time(:millisecond)}
      )
    end

    {:ok,
     socket
     |> assign(
       UnifiedTable.unified_seo(
         page_title: "Agent Registry — Prismatic",
         description:
           "Browse 552 specialized AI agents: search, filter by classification/tier/status, view performance.",
         image: "/images/og/agents.png",
         type: "website",
         current_url: PrismaticWeb.Endpoint.url() <> "/agents"
       )
     )
     |> assign(:current_page, :agents)
     |> assign(:density, Density.classes(:default))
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
     |> assign(:sort_by, nil)
     |> assign(:sort_order, "asc")
     |> assign(:page, 1)
     |> assign(:per_page, 20)
     |> assign(:view_mode, "table")
     |> assign(:toasts, [])
     |> assign(:loading, not connected?(socket))
     |> assign(:filters_expanded, true)
     |> assign(:chart_data, load_chart_data(stats))
     |> assign(:performance_data, performance_data)
     |> assign(:health_data, health_data)
     |> assign(:performance_tab, "overview")
     |> assign(:last_performance_update, DateTime.truncate(DateTime.utc_now(), :second))
     |> stream_configure(:agents_stream, dom_id: fn agent -> "agent-#{agent.id || "unknown"}" end)
     |> stream(:agents_stream, paginate_and_sort_agents(agents, 1, 20, nil, "asc"))}
  end

  @impl true
  @doc false
  @spec handle_params(term(), term(), term()) :: term()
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
  @doc false
  @spec handle_event(term(), term(), term()) :: term()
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
      %{count: 1, results: Enum.count(filtered_agents)},
      %{query: query, timestamp: System.system_time(:millisecond)}
    )

    # Broadcast search event
    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      "agent_registry:updates",
      {:search_performed, %{query: query, result_count: Enum.count(filtered_agents)}}
    )

    socket =
      if Enum.empty?(filtered_agents) and query != "" do
        put_toast(socket, :warning, "No agents found matching '#{query}'", duration: 3000)
      else
        if query == "" do
          socket
        else
          put_toast(socket, :info, "Found #{Enum.count(filtered_agents)} agent(s)", duration: 2000)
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
  @doc false
  @spec handle_event(term(), term(), term()) :: term()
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
      %{count: 1, results: Enum.count(filtered_agents)},
      %{filter_type: "classification", value: classification, timestamp: System.system_time(:millisecond)}
    )

    # Broadcast filter event
    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      "agent_registry:updates",
      {:filter_applied, %{type: "classification", value: classification, result_count: Enum.count(filtered_agents)}}
    )

    {:noreply,
     socket
     |> assign(:selected_classification, classification)
     |> assign(:filtered_agents, filtered_agents)
     |> assign(:page, 1)
     |> stream(:agents_stream, paginated_agents, reset: true)}
  end

  @impl true
  @doc false
  @spec handle_event(term(), term(), term()) :: term()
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
  @doc false
  @spec handle_event(term(), term(), term()) :: term()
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
  @doc false
  @spec handle_event(term(), term(), term()) :: term()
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
      Prismatic.PubSub,
      "agent_registry:updates",
      {:agent_viewed, %{agent_id: agent_id}}
    )

    {:noreply,
     socket
     |> assign(:selected_agent, agent)
     |> assign(:show_details, true)
     |> put_toast(:success, "Viewing agent: #{agent.name}", duration: 2000)
     |> push_patch(to: ~p"/hub/agents/#{agent_id}")}
  end

  @impl true
  @doc false
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("close_details", _params, socket) do
    {:noreply,
     socket
     |> assign(:show_details, false)
     |> assign(:selected_agent, nil)
     |> push_patch(to: ~p"/hub/agents")}
  end

  @impl true
  @doc false
  @spec handle_event(term(), term(), term()) :: term()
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
  @doc false
  @spec handle_event(term(), term(), term()) :: term()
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
  @doc false
  @spec handle_event(term(), term(), term()) :: term()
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
  @doc false
  @spec handle_event(term(), term(), term()) :: term()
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
  @doc false
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("toggle_view", %{"mode" => mode}, socket) do
    {:noreply, assign(socket, :view_mode, mode)}
  end

  @impl true
  @doc false
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("dismiss_toast", %{"id" => toast_id}, socket) do
    toasts = Enum.reject(socket.assigns.toasts, &(&1.id == toast_id))
    {:noreply, assign(socket, :toasts, toasts)}
  end

  @impl true
  @doc false
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("toggle_filters", _params, socket) do
    {:noreply, assign(socket, :filters_expanded, !Map.get(socket.assigns, :filters_expanded, true))}
  end

  @impl true
  @doc false
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("switch_performance_tab", %{"tab" => tab}, socket) do
    {:noreply, assign(socket, :performance_tab, tab)}
  end

  @impl true
  @doc false
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("refresh_performance", _params, socket) do
    performance_data = load_performance_data(socket.assigns.agents)
    health_data = load_health_data()

    {:noreply,
     socket
     |> assign(:performance_data, performance_data)
     |> assign(:health_data, health_data)
     |> assign(:last_performance_update, DateTime.truncate(DateTime.utc_now(), :second))
     |> put_toast(:success, "Performance data refreshed", duration: 2000)}
  end

  @impl true
  @doc false
  @spec handle_info(term(), Socket.t()) :: {:noreply, Socket.t()}
  def handle_info(:update_performance, socket) do
    performance_data = load_performance_data(socket.assigns.agents)
    health_data = load_health_data()
    schedule_performance_update()

    {:noreply,
     socket
     |> assign(:performance_data, performance_data)
     |> assign(:health_data, health_data)
     |> assign(:last_performance_update, DateTime.truncate(DateTime.utc_now(), :second))}
  end

  @impl true
  @doc false
  def handle_info({:performance_update, data}, socket) do
    {:noreply, update_performance_metrics(socket, data)}
  end

  @impl true
  @doc false
  def handle_info({:agent_health_changed, agent_id, status}, socket) do
    {:noreply, update_agent_health(socket, agent_id, status)}
  end

  @impl true
  @doc false
  def handle_info(_msg, socket) do
    {:noreply, socket}
  end

  @impl true
  @doc false
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <.inner_container variant={:app}>
      <%!-- Header Section --%>
      <div class="mb-6">
        <div class="flex flex-col sm:flex-row sm:items-center sm:justify-between gap-3 mb-3">
          <div class="flex items-center gap-3">
            <h1 class="text-2xl font-bold text-gray-900 dark:text-white">Agent Registry</h1>
            <span class="bg-blue-100 text-blue-800 text-sm font-medium px-2.5 py-0.5 rounded-full dark:bg-blue-900 dark:text-blue-300">
              {@stats.total} agents
            </span>
          </div>
        </div>
        <p class="text-gray-500 dark:text-gray-400 max-w-2xl text-sm">
          Browse, search, and explore agents across all classifications, tiers, and operational statuses.
        </p>
        <%!-- Stats Row --%>
        <div class="mt-4 flex flex-wrap gap-3">
          <div class="inline-flex items-center gap-2 px-3 py-1.5 bg-gray-100 dark:bg-gray-800 rounded-lg">
            <.icon name="hero-user-group" class="w-4 h-4 text-gray-500 dark:text-gray-400" />
            <span class="text-sm text-gray-500 dark:text-gray-400">Total</span>
            <span class="text-sm font-semibold text-gray-900 dark:text-white">{@stats.total}</span>
          </div>
          <div class="inline-flex items-center gap-2 px-3 py-1.5 bg-gray-100 dark:bg-gray-800 rounded-lg">
            <span class="w-2 h-2 rounded-full bg-green-500"></span>
            <span class="text-sm text-gray-500 dark:text-gray-400">Active</span>
            <span class="text-sm font-semibold text-gray-900 dark:text-white">{@stats.by_status["ACTIVE"] || 0}</span>
          </div>
          <div class="inline-flex items-center gap-2 px-3 py-1.5 bg-gray-100 dark:bg-gray-800 rounded-lg">
            <.icon name="hero-rectangle-group" class="w-4 h-4 text-gray-500 dark:text-gray-400" />
            <span class="text-sm text-gray-500 dark:text-gray-400">Classifications</span>
            <span class="text-sm font-semibold text-gray-900 dark:text-white">{map_size(@stats.by_classification)}</span>
          </div>
          <div class="inline-flex items-center gap-2 px-3 py-1.5 bg-gray-100 dark:bg-gray-800 rounded-lg">
            <.icon name="hero-arrow-trending-up" class="w-4 h-4 text-gray-500 dark:text-gray-400" />
            <span class="text-sm text-gray-500 dark:text-gray-400">Tiers</span>
            <span class="text-sm font-semibold text-gray-900 dark:text-white">{Enum.count(@tiers)}</span>
          </div>
          <div class="inline-flex items-center gap-2 px-3 py-1.5 bg-gray-100 dark:bg-gray-800 rounded-lg">
            <.icon name="hero-funnel" class="w-4 h-4 text-gray-500 dark:text-gray-400" />
            <span class="text-sm text-gray-500 dark:text-gray-400">Filtered</span>
            <span class="text-sm font-semibold text-gray-900 dark:text-white">{Enum.count(@filtered_agents)}</span>
          </div>
        </div>
      </div>

      <%!-- Toolbar --%>
      <div class="mb-6 flex flex-col lg:flex-row gap-4">
        <%!-- Search --%>
        <div class="flex-1 min-w-0">
          <form id="search-form" phx-submit="search" phx-change="search">
            <label for="agent-search" class="sr-only">Search agents</label>
            <div class="relative">
              <div class="absolute inset-y-0 left-0 flex items-center pl-3 pointer-events-none">
                <.icon name="hero-magnifying-glass" class="w-4 h-4 text-gray-500 dark:text-gray-400" />
              </div>
              <input
                type="text"
                id="agent-search"
                name="search[query]"
                value={@search_query}
                placeholder="Search agents, capabilities, specializations..."
                aria-label="Search agents"
                class="block w-full p-2.5 pl-10 text-sm text-gray-900 border border-gray-300 rounded-lg bg-gray-50 focus:ring-blue-500 focus:border-blue-500 dark:bg-gray-700 dark:border-gray-600 dark:placeholder-gray-400 dark:text-white dark:focus:ring-blue-500 dark:focus:border-blue-500"
              />
            </div>
          </form>
        </div>

        <%!-- Classification Filter --%>
        <div class="w-full lg:w-48">
          <label for="classification-filter" class="sr-only">Classification</label>
          <select
            id="classification-filter"
            name="classification"
            phx-change="filter_classification"
            data-testid="classification-filter"
            class="block w-full p-2.5 text-sm text-gray-900 border border-gray-300 rounded-lg bg-gray-50 focus:ring-blue-500 focus:border-blue-500 dark:bg-gray-700 dark:border-gray-600 dark:text-white dark:focus:ring-blue-500 dark:focus:border-blue-500"
          >
            <option value="all" selected={@selected_classification == "all"}>All Classifications</option>
            <%= for classification <- @classifications do %>
              <option value={classification} selected={@selected_classification == classification}>
                {format_classification(classification)}
              </option>
            <% end %>
          </select>
        </div>

        <%!-- Tier Filter --%>
        <div class="w-full lg:w-36">
          <label for="tier-filter" class="sr-only">Tier</label>
          <select
            id="tier-filter"
            name="tier"
            phx-change="filter_tier"
            data-testid="tier-filter"
            class="block w-full p-2.5 text-sm text-gray-900 border border-gray-300 rounded-lg bg-gray-50 focus:ring-blue-500 focus:border-blue-500 dark:bg-gray-700 dark:border-gray-600 dark:text-white dark:focus:ring-blue-500 dark:focus:border-blue-500"
          >
            <option value="all" selected={@selected_tier == "all"}>All Tiers</option>
            <%= for tier <- @tiers do %>
              <option value={tier} selected={@selected_tier == to_string(tier)}>Tier {tier}</option>
            <% end %>
          </select>
        </div>

        <%!-- Status Filter --%>
        <div class="w-full lg:w-36">
          <label for="status-filter" class="sr-only">Status</label>
          <select
            id="status-filter"
            name="status"
            phx-change="filter_status"
            data-testid="status-filter"
            class="block w-full p-2.5 text-sm text-gray-900 border border-gray-300 rounded-lg bg-gray-50 focus:ring-blue-500 focus:border-blue-500 dark:bg-gray-700 dark:border-gray-600 dark:text-white dark:focus:ring-blue-500 dark:focus:border-blue-500"
          >
            <option value="all" selected={@selected_status == "all"}>All Statuses</option>
            <option value="ACTIVE" selected={@selected_status == "ACTIVE"}>Active</option>
            <option value="PENDING_CREATION" selected={@selected_status == "PENDING_CREATION"}>Pending</option>
            <option value="INACTIVE" selected={@selected_status == "INACTIVE"}>Inactive</option>
          </select>
        </div>

        <%!-- View Mode Toggle --%>
        <div class="inline-flex rounded-lg shadow-sm" role="group">
          <button
            type="button"
            phx-click="toggle_view"
            phx-value-mode="table"
            data-testid="view-mode-table"
            class={[
              "px-3 py-2.5 text-sm font-medium flex items-center gap-1.5 rounded-l-lg border",
              if(@view_mode == "table",
                do: "text-blue-700 bg-blue-50 border-blue-300 dark:bg-blue-900 dark:text-blue-300 dark:border-blue-700",
                else:
                  "text-gray-900 bg-white border-gray-200 hover:bg-gray-100 dark:bg-gray-800 dark:text-gray-400 dark:border-gray-700 dark:hover:bg-gray-700 dark:hover:text-white"
              )
            ]}
          >
            <.icon name="hero-table-cells" class="w-4 h-4" />
            <span class="hidden sm:inline">Table</span>
          </button>
          <button
            type="button"
            phx-click="toggle_view"
            phx-value-mode="grid"
            data-testid="view-mode-grid"
            class={[
              "px-3 py-2.5 text-sm font-medium flex items-center gap-1.5 border-t border-b",
              if(@view_mode == "grid",
                do: "text-blue-700 bg-blue-50 border-blue-300 dark:bg-blue-900 dark:text-blue-300 dark:border-blue-700",
                else:
                  "text-gray-900 bg-white border-gray-200 hover:bg-gray-100 dark:bg-gray-800 dark:text-gray-400 dark:border-gray-700 dark:hover:bg-gray-700 dark:hover:text-white"
              )
            ]}
          >
            <.icon name="hero-squares-2x2" class="w-4 h-4" />
            <span class="hidden sm:inline">Grid</span>
          </button>
          <button
            type="button"
            phx-click="toggle_view"
            phx-value-mode="list"
            class={[
              "px-3 py-2.5 text-sm font-medium flex items-center gap-1.5 rounded-r-lg border",
              if(@view_mode == "list",
                do: "text-blue-700 bg-blue-50 border-blue-300 dark:bg-blue-900 dark:text-blue-300 dark:border-blue-700",
                else:
                  "text-gray-900 bg-white border-gray-200 hover:bg-gray-100 dark:bg-gray-800 dark:text-gray-400 dark:border-gray-700 dark:hover:bg-gray-700 dark:hover:text-white"
              )
            ]}
          >
            <.icon name="hero-bars-3" class="w-4 h-4" />
            <span class="hidden sm:inline">List</span>
          </button>
        </div>

        <%!-- Sort Controls --%>
        <div class="inline-flex rounded-lg shadow-sm" role="group">
          <label for="sort-field" class="sr-only">Sort by</label>
          <select
            id="sort-field"
            name="field"
            phx-change="sort"
            class="px-3 py-2.5 text-sm text-gray-900 bg-white border border-gray-200 rounded-l-lg focus:ring-blue-500 focus:border-blue-500 dark:bg-gray-800 dark:border-gray-700 dark:text-white"
          >
            <option value="name" selected={@sort_by == "name"}>Name</option>
            <option value="classification" selected={@sort_by == "classification"}>Classification</option>
            <option value="tier" selected={@sort_by == "tier"}>Tier</option>
            <option value="status" selected={@sort_by == "status"}>Status</option>
          </select>
          <button
            type="button"
            phx-click="sort"
            phx-value-field={@sort_by || "name"}
            class="px-2.5 py-2.5 text-gray-500 bg-white border border-l-0 border-gray-200 rounded-r-lg hover:bg-gray-100 dark:bg-gray-800 dark:border-gray-700 dark:text-gray-400 dark:hover:bg-gray-700 dark:hover:text-white"
            title={if @sort_order == "asc", do: "Ascending", else: "Descending"}
          >
            <%= if @sort_order == "asc" do %>
              <.icon name="hero-bars-arrow-up" class="w-4 h-4" />
            <% else %>
              <.icon name="hero-bars-arrow-down" class="w-4 h-4" />
            <% end %>
          </button>
        </div>
      </div>

      <%!-- Results Info --%>
      <div class="mb-4 flex items-center justify-between">
        <p class="text-sm text-gray-500 dark:text-gray-400" role="status" aria-live="polite">
          <%= if @filtered_agents != [] do %>
            Showing {get_pagination_info(@filtered_agents, @page, @per_page)} agents
          <% else %>
            No results
          <% end %>
        </p>
        <%= if @search_query != "" || @selected_classification != "all" || @selected_tier != "all" || @selected_status != "all" do %>
          <button
            phx-click="clear_filters"
            class="text-sm text-blue-600 hover:text-blue-800 dark:text-blue-400 dark:hover:text-blue-300 flex items-center gap-1 transition-colors"
          >
            <.icon name="hero-x-mark" class="w-3.5 h-3.5" /> Clear filters
          </button>
        <% end %>
      </div>

      <%!-- Main Content with Sidebar --%>
      <div class={["grid grid-cols-1 lg:grid-cols-4", @density.grid_gap]}>
        <div class="lg:col-span-3">
          <%!-- Content Area --%>
          <%= if @filtered_agents == [] do %>
            <div class="text-center py-16" role="status" aria-live="polite">
              <div class="mx-auto w-16 h-16 rounded-full bg-gray-100 dark:bg-gray-800 flex items-center justify-center mb-4">
                <.icon name="hero-user-group" class="w-8 h-8 text-gray-400 dark:text-gray-500" />
              </div>
              <h3 class="text-lg font-medium text-gray-900 dark:text-gray-300 mb-2">No agents found</h3>
              <p class="text-sm text-gray-500 dark:text-gray-400 max-w-md mx-auto">
                <%= if @search_query != "" do %>
                  No agents match "<span class="font-medium text-gray-700 dark:text-gray-300">{@search_query}</span>". Try a different search or adjust your filters.
                <% else %>
                  No agents match the current filters. Try broadening your criteria.
                <% end %>
              </p>
            </div>
          <% else %>
            <%= case @view_mode do %>
              <% "table" -> %>
                <.agents_table
                  agents_stream={@streams.agents_stream}
                  search_query={@search_query}
                  sort_by={@sort_by}
                  sort_order={@sort_order}
                  filtered_agents={@filtered_agents}
                  page={@page}
                  per_page={@per_page}
                />
              <% "grid" -> %>
                <.agents_grid agents_stream={@streams.agents_stream} />
              <% "list" -> %>
                <.agents_list agents_stream={@streams.agents_stream} />
              <% _ -> %>
                <.agents_table
                  agents_stream={@streams.agents_stream}
                  search_query={@search_query}
                  sort_by={@sort_by}
                  sort_order={@sort_order}
                  filtered_agents={@filtered_agents}
                  page={@page}
                  per_page={@per_page}
                />
            <% end %>
          <% end %>

          <%!-- Pagination --%>
          <.pagination_controls
            filtered_agents={@filtered_agents}
            page={@page}
            per_page={@per_page}
          />
        </div>

        <%!-- Right Sidebar --%>
        <div class="hidden lg:block space-y-4">
          <%!-- Quick Links --%>
          <div class="p-4 bg-white rounded-lg border border-gray-200 dark:bg-gray-800 dark:border-gray-700">
            <h3 class="text-sm font-semibold text-gray-900 dark:text-white mb-3">Quick Links</h3>
            <ul class="space-y-2">
              <li>
                <a
                  href="/hub/glossary"
                  class="flex items-center gap-2 text-sm text-gray-600 hover:text-blue-600 dark:text-gray-400 dark:hover:text-blue-400 transition-colors"
                >
                  <.icon name="hero-book-open" class="w-4 h-4" /> Glossary
                </a>
              </li>
              <li>
                <a
                  href="/hub/labs"
                  class="flex items-center gap-2 text-sm text-gray-600 hover:text-blue-600 dark:text-gray-400 dark:hover:text-blue-400 transition-colors"
                >
                  <.icon name="hero-beaker" class="w-4 h-4" /> Labs
                </a>
              </li>
              <li>
                <a
                  href="/hub/academy"
                  class="flex items-center gap-2 text-sm text-gray-600 hover:text-blue-600 dark:text-gray-400 dark:hover:text-blue-400 transition-colors"
                >
                  <.icon name="hero-academic-cap" class="w-4 h-4" /> Academy
                </a>
              </li>
              <li>
                <a
                  href="/hub/osint/toolbox"
                  class="flex items-center gap-2 text-sm text-gray-600 hover:text-blue-600 dark:text-gray-400 dark:hover:text-blue-400 transition-colors"
                >
                  <.icon name="hero-wrench-screwdriver" class="w-4 h-4" /> OSINT Toolbox
                </a>
              </li>
            </ul>
          </div>

          <%!-- Agent Distribution --%>
          <div class="p-4 bg-white rounded-lg border border-gray-200 dark:bg-gray-800 dark:border-gray-700">
            <h3 class="text-sm font-semibold text-gray-900 dark:text-white mb-3">Agent Distribution</h3>
            <div class="space-y-2">
              <%= for {classification, count} <- @stats.by_classification do %>
                <div class="flex items-center justify-between">
                  <span class="text-xs text-gray-600 dark:text-gray-400">{format_classification(classification)}</span>
                  <span class="bg-blue-100 text-blue-800 text-xs font-medium px-2 py-0.5 rounded-full dark:bg-blue-900 dark:text-blue-300">
                    {count}
                  </span>
                </div>
              <% end %>
            </div>
          </div>

          <%!-- Related Resources --%>
          <div class="p-4 bg-white rounded-lg border border-gray-200 dark:bg-gray-800 dark:border-gray-700">
            <h3 class="text-sm font-semibold text-gray-900 dark:text-white mb-3">Related Terms</h3>
            <div class="flex flex-wrap gap-1.5">
              <a
                href="/hub/glossary"
                class="bg-blue-100 text-blue-800 text-xs font-medium px-2 py-0.5 rounded-full dark:bg-blue-900 dark:text-blue-300 hover:bg-blue-200 dark:hover:bg-blue-800 transition-colors"
              >
                AIAD
              </a>
              <a
                href="/hub/glossary"
                class="bg-blue-100 text-blue-800 text-xs font-medium px-2 py-0.5 rounded-full dark:bg-blue-900 dark:text-blue-300 hover:bg-blue-200 dark:hover:bg-blue-800 transition-colors"
              >
                OSINT
              </a>
              <a
                href="/hub/glossary"
                class="bg-blue-100 text-blue-800 text-xs font-medium px-2 py-0.5 rounded-full dark:bg-blue-900 dark:text-blue-300 hover:bg-blue-200 dark:hover:bg-blue-800 transition-colors"
              >
                Orchestration
              </a>
              <a
                href="/hub/glossary"
                class="bg-blue-100 text-blue-800 text-xs font-medium px-2 py-0.5 rounded-full dark:bg-blue-900 dark:text-blue-300 hover:bg-blue-200 dark:hover:bg-blue-800 transition-colors"
              >
                NM/ND
              </a>
              <a
                href="/hub/glossary"
                class="bg-blue-100 text-blue-800 text-xs font-medium px-2 py-0.5 rounded-full dark:bg-blue-900 dark:text-blue-300 hover:bg-blue-200 dark:hover:bg-blue-800 transition-colors"
              >
                Trinity Gate
              </a>
            </div>
          </div>
        </div>
      </div>

      <%!-- Agent Details Modal (Flowbite modal pattern) --%>
      <%= if @show_details && @selected_agent do %>
        <div
          id="agent-modal"
          tabindex="-1"
          aria-labelledby="modal-title"
          aria-modal="true"
          role="dialog"
          class="fixed inset-0 z-50 flex items-start justify-center overflow-y-auto bg-gray-900/50 dark:bg-gray-900/80 p-4 sm:p-6 md:p-8"
          phx-click="close_details"
          phx-window-keydown="close_details"
          phx-key="Escape"
        >
          <div
            class="relative w-full max-w-4xl mt-4 sm:mt-8 md:mt-12 max-h-[90vh] overflow-y-auto bg-white rounded-lg shadow dark:bg-gray-800"
            phx-click="stop_propagation"
            role="document"
          >
            <div class="sticky top-0 z-10 flex items-center justify-between p-4 sm:p-5 border-b border-gray-200 dark:border-gray-700 bg-white dark:bg-gray-800 rounded-t-lg">
              <h3
                id="modal-title"
                class="text-xl sm:text-2xl font-bold text-gray-900 dark:text-white truncate pr-4"
              >
                {@selected_agent.name}
              </h3>
              <button
                type="button"
                phx-click="close_details"
                aria-label="Close modal"
                class="text-gray-400 bg-transparent hover:bg-gray-200 hover:text-gray-900 rounded-lg text-sm w-8 h-8 sm:w-10 sm:h-10 inline-flex items-center justify-center dark:hover:bg-gray-600 dark:hover:text-white"
              >
                <.icon name="hero-x-mark" class="w-5 h-5" />
                <span class="sr-only">Close modal</span>
              </button>
            </div>
            <div class="p-4 sm:p-6" data-testid="agent-detail-modal">
              <.agent_detail_view agent={@selected_agent} />
            </div>
            <div class="flex items-center justify-end p-4 sm:p-5 border-t border-gray-200 dark:border-gray-700 gap-3">
              <button
                type="button"
                phx-click="close_details"
                class="text-gray-900 bg-white border border-gray-300 focus:outline-none hover:bg-gray-100 focus:ring-4 focus:ring-gray-100 font-medium rounded-lg text-sm px-5 py-2.5 dark:bg-gray-800 dark:text-white dark:border-gray-600 dark:hover:bg-gray-700 dark:focus:ring-gray-700 transition-colors"
              >
                Close
              </button>
            </div>
          </div>
        </div>
      <% end %>

      <%!-- Toast Notifications --%>
      <.toast_container toasts={@toasts} position="top-right" />
    </.inner_container>
    """
  end

  # Component for agent detail view
  defp agent_detail_view(assigns) do
    ~H"""
    <div class="space-y-6 sm:space-y-8">
      <%!-- Basic Information --%>
      <section aria-labelledby="agent-info-heading">
        <h2
          id="agent-info-heading"
          class="text-base sm:text-lg font-semibold text-gray-900 dark:text-white mb-3 sm:mb-4"
        >
          Agent Information
        </h2>
        <dl class="grid grid-cols-1 lg:grid-cols-2 gap-3 sm:gap-4">
          <div class="bg-gray-50 dark:bg-gray-700 px-3 py-2 rounded-lg">
            <dt class="text-xs sm:text-sm font-medium text-gray-500 dark:text-gray-400">
              Classification
            </dt>
            <dd class="mt-1 text-sm sm:text-base text-gray-900 dark:text-white">
              {@agent.classification}
            </dd>
          </div>
          <div class="bg-gray-50 dark:bg-gray-700 px-3 py-2 rounded-lg">
            <dt class="text-xs sm:text-sm font-medium text-gray-500 dark:text-gray-400">Status</dt>
            <dd class={["mt-1 text-sm sm:text-base font-medium", status_text_class(@agent.status)]}>
              {@agent.status}
            </dd>
          </div>
          <%= if @agent.tier do %>
            <div class="bg-gray-50 dark:bg-gray-700 px-3 py-2 rounded-lg">
              <dt class="text-xs sm:text-sm font-medium text-gray-500 dark:text-gray-400">Tier</dt>
              <dd class="mt-1 text-sm sm:text-base text-gray-900 dark:text-white">
                Tier {@agent.tier}
              </dd>
            </div>
          <% end %>
          <div class="bg-gray-50 dark:bg-gray-700 px-3 py-2 rounded-lg">
            <dt class="text-xs sm:text-sm font-medium text-gray-500 dark:text-gray-400">
              Authority Level
            </dt>
            <dd class="mt-1 text-sm sm:text-base text-gray-900 dark:text-white">
              {@agent.authority_level || @agent.clearance_level || "Standard"}
            </dd>
          </div>
        </dl>
      </section>

      <%!-- Specialization --%>
      <%= if @agent.specialization do %>
        <section aria-labelledby="specialization-heading">
          <h2
            id="specialization-heading"
            class="text-base sm:text-lg font-semibold text-gray-900 dark:text-white mb-3"
          >
            Specialization
          </h2>
          <p class="text-sm sm:text-base text-gray-600 dark:text-gray-300 leading-relaxed">
            {@agent.specialization}
          </p>
        </section>
      <% end %>

      <%!-- Mission Statement --%>
      <%= if @agent.mission_statement do %>
        <section
          aria-labelledby="mission-heading"
          class="p-4 bg-blue-50 dark:bg-blue-900/30 rounded-lg border-l-4 border-blue-500"
        >
          <h2
            id="mission-heading"
            class="text-base sm:text-lg font-semibold text-gray-900 dark:text-white mb-2"
          >
            Mission Statement
          </h2>
          <p class="text-sm sm:text-base text-gray-700 dark:text-gray-300 italic leading-relaxed">
            {@agent.mission_statement}
          </p>
        </section>
      <% end %>

      <%!-- Capabilities --%>
      <%= if @agent.capabilities && @agent.capabilities != [] do %>
        <section aria-labelledby="capabilities-heading">
          <h2
            id="capabilities-heading"
            class="text-base sm:text-lg font-semibold text-gray-900 dark:text-white mb-3"
          >
            Core Capabilities
          </h2>
          <ul class="space-y-2" role="list">
            <%= for capability <- @agent.capabilities do %>
              <li class="flex items-start gap-2">
                <svg
                  class="w-5 h-5 text-green-500 dark:text-green-400 flex-shrink-0 mt-0.5"
                  fill="currentColor"
                  viewBox="0 0 20 20"
                  aria-hidden="true"
                >
                  <path
                    fill-rule="evenodd"
                    d="M10 18a8 8 0 100-16 8 8 0 000 16zm3.707-9.293a1 1 0 00-1.414-1.414L9 10.586 7.707 9.293a1 1 0 00-1.414 1.414l2 2a1 1 0 001.414 0l4-4z"
                    clip-rule="evenodd"
                  />
                </svg>
                <span class="text-sm sm:text-base text-gray-600 dark:text-gray-300">
                  {capability}
                </span>
              </li>
            <% end %>
          </ul>
        </section>
      <% end %>

      <%!-- Primary Sources --%>
      <%= if @agent.primary_sources && @agent.primary_sources != [] do %>
        <div>
          <h4 class="text-lg font-semibold text-gray-900 dark:text-white mb-3">Primary Sources</h4>
          <ul class="space-y-2">
            <%= for source <- @agent.primary_sources do %>
              <li class="flex items-start">
                <span class="text-blue-500 dark:text-blue-400 mr-2" aria-hidden="true">&bull;</span>
                <span class="text-sm text-gray-600 dark:text-gray-300">{source}</span>
              </li>
            <% end %>
          </ul>
        </div>
      <% end %>

      <%!-- Success Metrics --%>
      <%= if @agent.success_metrics && @agent.success_metrics != [] do %>
        <div>
          <h4 class="text-lg font-semibold text-gray-900 dark:text-white mb-3">Success Metrics</h4>
          <ul class="space-y-2">
            <%= for metric <- @agent.success_metrics do %>
              <li class="flex items-start">
                <span class="text-purple-500 dark:text-purple-400 mr-2" aria-hidden="true">&bull;</span>
                <span class="text-sm text-gray-600 dark:text-gray-300">{metric}</span>
              </li>
            <% end %>
          </ul>
        </div>
      <% end %>

      <%!-- Additional Information --%>
      <div>
        <h4 class="text-lg font-semibold text-gray-900 dark:text-white mb-3">
          Additional Information
        </h4>
        <div class="grid grid-cols-1 lg:grid-cols-2 gap-4">
          <%= if @agent.languages && @agent.languages != [] do %>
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

      <%= if has_hierarchy?(@agent) do %>
        <%!-- Agent Hierarchy Section --%>
        <div>
          <h4 class="text-lg font-semibold text-gray-900 dark:text-white mb-3">
            Agent Hierarchy & Relationships
          </h4>
          <div class="space-y-4">
            <%= if @agent.reports_to do %>
              <div>
                <span class="text-sm font-medium text-gray-500 dark:text-gray-400">Reports To:</span>
                <span class="ml-2">
                  <span class="bg-blue-100 text-blue-800 text-xs font-medium px-2.5 py-0.5 rounded-full dark:bg-blue-900 dark:text-blue-300">
                    {@agent.reports_to}
                  </span>
                </span>
              </div>
            <% end %>

            <%= if @agent.manages && @agent.manages != [] do %>
              <div>
                <span class="text-sm font-medium text-gray-500 dark:text-gray-400 block mb-2">
                  Manages:
                </span>
                <div class="flex flex-wrap gap-2">
                  <%= for subordinate <- @agent.manages do %>
                    <span class="bg-green-100 text-green-800 text-xs font-medium px-2.5 py-0.5 rounded-full dark:bg-green-900 dark:text-green-300">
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
                        <span class="bg-purple-100 text-purple-800 text-xs font-medium px-2.5 py-0.5 rounded-full dark:bg-purple-900 dark:text-purple-300">
                          {agent}
                        </span>
                      <% end %>
                    <% is_binary(@agent.coordinates_with) -> %>
                      <span class="bg-purple-100 text-purple-800 text-xs font-medium px-2.5 py-0.5 rounded-full dark:bg-purple-900 dark:text-purple-300">
                        {@agent.coordinates_with}
                      </span>
                    <% true -> %>
                  <% end %>
                </div>
              </div>
            <% end %>

            <%= if @agent.peers && @agent.peers != [] do %>
              <div>
                <span class="text-sm font-medium text-gray-500 dark:text-gray-400 block mb-2">
                  Peers:
                </span>
                <div class="flex flex-wrap gap-2">
                  <%= for peer <- @agent.peers do %>
                    <span class="bg-gray-100 text-gray-800 text-xs font-medium px-2.5 py-0.5 rounded-full dark:bg-gray-700 dark:text-gray-300">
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

  defp default_stats do
    %{total: 0, by_status: %{}, by_classification: %{}, by_tier: %{}}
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

  defp status_badge_class("ACTIVE"), do: "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-300"

  defp status_badge_class("PENDING_CREATION"),
    do: "bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-300"

  defp status_badge_class("INACTIVE"), do: "bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-300"

  defp status_badge_class(_), do: "bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-300"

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

  defp has_hierarchy?(agent) do
    # Check if agent has any hierarchy information to display
    # Use very explicit checks to ensure nil and empty values return false

    reports_to_present? =
      not is_nil(agent.reports_to) and agent.reports_to != ""

    manages_present? =
      is_list(agent.manages) and agent.manages != []

    peers_present? =
      is_list(agent.peers) and agent.peers != []

    coordinates_with_present? =
      (is_binary(agent.coordinates_with) and agent.coordinates_with != "") or
        (is_list(agent.coordinates_with) and agent.coordinates_with != [])

    reports_to_present? or manages_present? or peers_present? or coordinates_with_present?
  end

  # Component functions

  defp agents_table(assigns) do
    ~H"""
    <div class="relative overflow-x-auto shadow-md sm:rounded-lg">
      <table
        class="w-full text-sm text-left text-gray-500 dark:text-gray-400"
        data-sort-field={@sort_by}
        data-sort-order={@sort_order}
      >
        <thead class="text-xs text-gray-700 uppercase bg-gray-50 dark:bg-gray-700 dark:text-gray-400">
          <tr>
            <th scope="col" class="px-4 py-3">
              <button
                phx-click="sort"
                phx-value-field="name"
                class="flex items-center gap-1 hover:text-gray-900 dark:hover:text-white transition-colors"
                data-testid="sort-name"
              >
                Agent <.sort_icon field="name" current_sort={@sort_by} current_order={@sort_order} />
              </button>
            </th>
            <th scope="col" class="px-4 py-3">
              <button
                phx-click="sort"
                phx-value-field="classification"
                class="flex items-center gap-1 hover:text-gray-900 dark:hover:text-white transition-colors"
              >
                Classification <.sort_icon field="classification" current_sort={@sort_by} current_order={@sort_order} />
              </button>
            </th>
            <th scope="col" class="px-4 py-3 hidden lg:table-cell">Specialization</th>
            <th scope="col" class="px-4 py-3">
              <button
                phx-click="sort"
                phx-value-field="tier"
                class="flex items-center gap-1 hover:text-gray-900 dark:hover:text-white transition-colors"
              >
                Tier <.sort_icon field="tier" current_sort={@sort_by} current_order={@sort_order} />
              </button>
            </th>
            <th scope="col" class="px-4 py-3 hidden xl:table-cell">Capabilities</th>
            <th scope="col" class="px-4 py-3">
              <button
                phx-click="sort"
                phx-value-field="status"
                class="flex items-center gap-1 hover:text-gray-900 dark:hover:text-white transition-colors"
              >
                Status <.sort_icon field="status" current_sort={@sort_by} current_order={@sort_order} />
              </button>
            </th>
            <th scope="col" class="px-4 py-3">
              <span class="sr-only">Actions</span>
            </th>
          </tr>
        </thead>
        <tbody id="agents-table" phx-update="stream">
          <tr
            :for={{id, agent} <- @agents_stream}
            id={id}
            class="bg-white border-b dark:bg-gray-800 dark:border-gray-700 hover:bg-gray-50 dark:hover:bg-gray-600 cursor-pointer transition-colors"
            data-testid="agent-row"
            data-agent-name={String.downcase(agent.name)}
            data-filter-classification={agent.classification}
            data-filter-tier={agent.tier}
          >
            <th scope="row" class="px-4 py-3 font-medium text-gray-900 whitespace-nowrap dark:text-white">
              <div class="flex items-center gap-3">
                <div class={[
                  "w-8 h-8 rounded-full flex items-center justify-center text-xs font-medium shrink-0",
                  get_agent_avatar_class(agent.classification)
                ]}>
                  {get_agent_avatar_text(agent)}
                </div>
                <div>
                  <span class="font-medium">{agent.name}</span>
                  <div class="text-xs text-gray-500 dark:text-gray-400 truncate max-w-[200px] font-normal">
                    ID: {agent.id}
                  </div>
                </div>
              </div>
            </th>
            <td class="px-4 py-3">
              <span class={[
                "px-2 py-0.5 text-xs font-medium rounded-full whitespace-nowrap",
                get_classification_badge_class(agent.classification)
              ]}>
                {format_classification(agent.classification)}
              </span>
            </td>
            <td class="px-4 py-3 hidden lg:table-cell max-w-xs">
              <p class="text-gray-500 dark:text-gray-400 line-clamp-2 text-sm">
                {agent.specialization || "General Purpose"}
              </p>
            </td>
            <td class="px-4 py-3">
              <%= if agent.tier do %>
                <span class="bg-purple-100 text-purple-800 text-xs font-medium px-2 py-0.5 rounded-full dark:bg-purple-900 dark:text-purple-300">
                  Tier {agent.tier}
                </span>
              <% else %>
                <span class="text-gray-400 dark:text-gray-500">--</span>
              <% end %>
            </td>
            <td class="px-4 py-3 hidden xl:table-cell">
              <%= if agent.capabilities && agent.capabilities != [] do %>
                <div class="flex flex-wrap gap-1">
                  <%= for capability <- Enum.take(agent.capabilities, 2) do %>
                    <span class="bg-green-100 text-green-800 text-xs font-medium px-1.5 py-0.5 rounded dark:bg-green-900 dark:text-green-300">
                      {String.slice(capability, 0, 18)}{if String.length(capability) > 18, do: "..."}
                    </span>
                  <% end %>
                  <%= if Enum.count(agent.capabilities) > 2 do %>
                    <span class="text-xs text-gray-400 dark:text-gray-500 px-1.5 py-0.5">
                      +{Enum.count(agent.capabilities) - 2}
                    </span>
                  <% end %>
                </div>
              <% else %>
                <span class="text-gray-400 dark:text-gray-500">--</span>
              <% end %>
            </td>
            <td class="px-4 py-3">
              <div class="flex items-center gap-1.5">
                <div class={["h-2 w-2 rounded-full", get_status_dot_class(agent.status)]}></div>
                <span class="text-sm text-gray-700 dark:text-gray-300">{format_status(agent.status)}</span>
              </div>
            </td>
            <td class="px-4 py-3">
              <button
                phx-click="show_agent"
                phx-value-agent_id={agent.id}
                class="text-sm font-medium text-blue-600 hover:text-blue-800 dark:text-blue-500 dark:hover:text-blue-400 transition-colors"
              >
                View
              </button>
            </td>
          </tr>
        </tbody>
      </table>
    </div>
    """
  end

  defp agents_grid(assigns) do
    ~H"""
    <div
      id="agents-grid"
      phx-update="stream"
      class="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 gap-4"
    >
      <div
        :for={{id, agent} <- @agents_stream}
        id={id}
        class="p-4 bg-white rounded-lg border border-gray-200 shadow-sm hover:shadow-md hover:border-blue-300 dark:bg-gray-800 dark:border-gray-700 dark:hover:border-blue-600 transition-all cursor-pointer"
        phx-click="show_agent"
        phx-value-agent_id={agent.id}
        data-testid="agent-card"
        data-agent-name={String.downcase(agent.name)}
        data-filter-classification={agent.classification}
        data-filter-tier={agent.tier}
      >
        <div class="flex items-start justify-between mb-2">
          <div class="flex items-center gap-2">
            <div class={[
              "w-8 h-8 rounded-full flex items-center justify-center text-xs font-medium shrink-0",
              get_agent_avatar_class(agent.classification)
            ]}>
              {get_agent_avatar_text(agent)}
            </div>
            <h3 class="text-lg font-semibold text-gray-900 dark:text-white">{agent.name}</h3>
          </div>
          <span class={[
            "px-2 py-0.5 text-xs font-medium rounded-full whitespace-nowrap ml-2 shrink-0",
            status_badge_class(agent.status)
          ]}>
            {format_status(agent.status)}
          </span>
        </div>
        <p class="text-sm text-gray-500 dark:text-gray-400 line-clamp-3 mb-3">
          {agent.specialization || "General Purpose"}
        </p>
        <div class="flex flex-wrap gap-2 items-center">
          <span class={[
            "px-2 py-0.5 text-xs font-medium rounded-full",
            get_classification_badge_class(agent.classification)
          ]}>
            {format_classification(agent.classification)}
          </span>
          <%= if agent.tier do %>
            <span class="bg-purple-100 text-purple-800 text-xs font-medium px-2 py-0.5 rounded-full dark:bg-purple-900 dark:text-purple-300">
              Tier {agent.tier}
            </span>
          <% end %>
          <%= if agent.capabilities && agent.capabilities != [] do %>
            <span class="bg-gray-100 text-gray-800 text-xs font-medium px-1.5 py-0.5 rounded dark:bg-gray-700 dark:text-gray-300">
              {Enum.count(agent.capabilities)} capabilities
            </span>
          <% end %>
        </div>
      </div>
    </div>
    """
  end

  defp agents_list(assigns) do
    ~H"""
    <div
      id="agents-list"
      phx-update="stream"
      class="bg-white rounded-lg border border-gray-200 dark:bg-gray-800 dark:border-gray-700 overflow-hidden"
    >
      <div
        :for={{id, agent} <- @agents_stream}
        id={id}
        class="px-4 py-3 flex items-center gap-4 cursor-pointer transition-colors border-b border-gray-200 dark:border-gray-700 last:border-b-0 hover:bg-gray-50 dark:hover:bg-gray-700"
        phx-click="show_agent"
        phx-value-agent_id={agent.id}
        data-testid="agent-row"
        data-agent-name={String.downcase(agent.name)}
        data-filter-classification={agent.classification}
        data-filter-tier={agent.tier}
      >
        <div class={[
          "w-8 h-8 rounded-full flex items-center justify-center text-xs font-medium shrink-0",
          get_agent_avatar_class(agent.classification)
        ]}>
          {get_agent_avatar_text(agent)}
        </div>
        <div class="flex-1 min-w-0">
          <div class="flex items-center gap-3">
            <span class="font-medium text-gray-900 dark:text-white truncate">{agent.name}</span>
            <span class={[
              "px-2 py-0.5 text-xs font-medium rounded-full whitespace-nowrap shrink-0",
              get_classification_badge_class(agent.classification)
            ]}>
              {format_classification(agent.classification)}
            </span>
            <%= if agent.tier do %>
              <span class="bg-purple-100 text-purple-800 text-xs font-medium px-2 py-0.5 rounded-full dark:bg-purple-900 dark:text-purple-300 whitespace-nowrap shrink-0">
                Tier {agent.tier}
              </span>
            <% end %>
            <div class="flex items-center gap-1.5 shrink-0">
              <div class={["h-2 w-2 rounded-full", get_status_dot_class(agent.status)]}></div>
              <span class="text-xs text-gray-500 dark:text-gray-400">{format_status(agent.status)}</span>
            </div>
          </div>
          <p class="text-sm text-gray-500 dark:text-gray-400 truncate mt-0.5">
            {agent.specialization || "General Purpose"}
          </p>
        </div>
        <.icon name="hero-chevron-right" class="w-4 h-4 text-gray-400 dark:text-gray-500 shrink-0" />
      </div>
    </div>
    """
  end

  defp sort_icon(assigns) do
    ~H"""
    <%= if @current_sort == @field do %>
      <%= if @current_order == "asc" do %>
        <.icon name="hero-chevron-up" class="w-3 h-3 text-blue-600 dark:text-blue-400" />
      <% else %>
        <.icon name="hero-chevron-down" class="w-3 h-3 text-blue-600 dark:text-blue-400" />
      <% end %>
    <% else %>
      <.icon name="hero-chevron-up-down" class="w-3 h-3 text-gray-400 dark:text-gray-500" />
    <% end %>
    """
  end

  defp pagination_controls(assigns) do
    total_pages = get_total_pages(assigns.filtered_agents, assigns.per_page)
    pages = get_page_numbers(assigns.page, total_pages)

    assigns =
      assigns
      |> assign(:total_pages, total_pages)
      |> assign(:pages, pages)

    ~H"""
    <%= if @total_pages > 1 do %>
      <nav
        class="mt-6 flex items-center justify-center gap-1"
        aria-label="Page navigation"
        data-testid="pagination-controls"
      >
        <%!-- Previous --%>
        <button
          phx-click="paginate"
          phx-value-page={@page - 1}
          disabled={@page <= 1}
          data-testid="prev-page"
          class={[
            "px-3 py-2 text-sm font-medium rounded-lg transition-colors",
            if(@page <= 1,
              do: "text-gray-400 dark:text-gray-600 cursor-not-allowed",
              else:
                "text-gray-700 hover:text-gray-900 hover:bg-gray-100 dark:text-gray-400 dark:hover:text-white dark:hover:bg-gray-700"
            )
          ]}
        >
          Previous
        </button>

        <%!-- Page Numbers --%>
        <%= for page_item <- @pages do %>
          <%= if page_item == "..." do %>
            <span class="px-2 py-2 text-gray-400 dark:text-gray-500 text-sm">...</span>
          <% else %>
            <button
              phx-click="paginate"
              phx-value-page={page_item}
              class={[
                "px-3 py-2 text-sm font-medium rounded-lg transition-colors",
                if(page_item == @page,
                  do: "text-blue-700 bg-blue-50 dark:bg-blue-900 dark:text-blue-300",
                  else: "text-gray-700 hover:bg-gray-100 dark:text-gray-400 dark:hover:bg-gray-700 dark:hover:text-white"
                )
              ]}
              {if page_item == @page, do: [{"data-current-page", page_item}, {"aria-current", "page"}], else: []}
            >
              {page_item}
            </button>
          <% end %>
        <% end %>

        <%!-- Next --%>
        <button
          phx-click="paginate"
          phx-value-page={@page + 1}
          disabled={@page >= @total_pages}
          data-testid="next-page"
          class={[
            "px-3 py-2 text-sm font-medium rounded-lg transition-colors",
            if(@page >= @total_pages,
              do: "text-gray-400 dark:text-gray-600 cursor-not-allowed",
              else:
                "text-gray-700 hover:text-gray-900 hover:bg-gray-100 dark:text-gray-400 dark:hover:text-white dark:hover:bg-gray-700"
            )
          ]}
        >
          Next
        </button>
      </nav>
    <% end %>
    """
  end

  defp get_page_numbers(_current_page, total_pages) when total_pages <= 0, do: []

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

  defp get_agent_avatar_class("INTELLIGENCE_COMMANDER"), do: "bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-300"

  defp get_agent_avatar_class("COORDINATOR"),
    do: "bg-purple-100 text-purple-800 dark:bg-purple-900 dark:text-purple-300"

  defp get_agent_avatar_class("TACTICAL_SQUAD"),
    do: "bg-orange-100 text-orange-800 dark:bg-orange-900 dark:text-orange-300"

  defp get_agent_avatar_class("OSINT_SOURCE_AGENT"),
    do: "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-300"

  defp get_agent_avatar_class(_), do: "bg-blue-100 text-blue-800 dark:bg-blue-900 dark:text-blue-300"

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
    do: "bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-300"

  defp get_classification_badge_class("COORDINATOR"),
    do: "bg-purple-100 text-purple-800 dark:bg-purple-900 dark:text-purple-300"

  defp get_classification_badge_class("TACTICAL_SQUAD"),
    do: "bg-orange-100 text-orange-800 dark:bg-orange-900 dark:text-orange-300"

  defp get_classification_badge_class("OSINT_SOURCE_AGENT"),
    do: "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-300"

  defp get_classification_badge_class("STANDARD"), do: "bg-blue-100 text-blue-800 dark:bg-blue-900 dark:text-blue-300"
  defp get_classification_badge_class(_), do: "bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-300"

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

  # Performance monitoring helpers
  defp schedule_performance_update do
    Process.send_after(self(), :update_performance, 5_000)
  end

  defp load_performance_data(agents) do
    # Get performance data from PrismaticAgents.Orchestrator
    orchestrator_metrics =
      case apply(PrismaticAgents.Orchestrator, :get_health_metrics, []) do
        {:ok, metrics} -> metrics
        _ -> %{}
      end

    # Get health data from PrismaticAgents.Health.Monitor
    health_data =
      case apply(Monitor, :system_performance, []) do
        {:ok, perf} -> perf
        _ -> %{}
      end

    # Calculate agent-level performance metrics
    agent_metrics =
      Enum.map(agents, fn agent ->
        %{
          id: agent.id,
          name: agent.name,
          response_time_avg: calculate_avg_response_time(agent),
          success_rate: calculate_success_rate(agent),
          load_factor: calculate_load_factor(agent),
          health_status: get_agent_health_status(agent.id)
        }
      end)

    %{
      orchestrator: orchestrator_metrics,
      health: health_data,
      agents: agent_metrics,
      summary: %{
        total_tasks: Map.get(orchestrator_metrics, :total_tasks, 0),
        success_rate: Map.get(orchestrator_metrics, :success_rate, 0.0),
        avg_execution_time: Map.get(orchestrator_metrics, :average_execution_time, 0),
        active_agents: get_in(orchestrator_metrics, [:agent_states, :active]) || 0
      }
    }
  end

  defp load_health_data do
    case apply(Monitor, :system_health, []) do
      {:ok, health} ->
        %{
          overall_status: Map.get(health, :overall_status, :unknown),
          total_agents: Map.get(health, :total_agents, 0),
          healthy: Map.get(health, :healthy_agents, 0),
          degraded: Map.get(health, :degraded_agents, 0),
          unhealthy: Map.get(health, :unhealthy_agents, 0),
          stale: Map.get(health, :stale_agents, 0)
        }

      _ ->
        %{
          overall_status: :unknown,
          total_agents: 0,
          healthy: 0,
          degraded: 0,
          unhealthy: 0,
          stale: 0
        }
    end
  end

  defp calculate_avg_response_time(agent) do
    # Calculate from agent metadata (task_count, total_duration)
    if agent.task_count > 0 and Map.has_key?(agent, :total_duration) do
      round(agent.total_duration / agent.task_count)
    else
      0
    end
  end

  defp calculate_success_rate(agent) do
    # Calculate from agent metadata (success_count, task_count)
    if agent.task_count > 0 do
      success_count = Map.get(agent, :success_count, 0)
      Float.round(success_count / agent.task_count * 100, 1)
    else
      100.0
    end
  end

  defp calculate_load_factor(agent) do
    # Simple load calculation based on task count and status
    base_load = min(agent.task_count / 100.0, 1.0)

    status_factor =
      case agent.status do
        "ACTIVE" -> 0.5
        _ -> 0.0
      end

    Float.round(base_load + status_factor, 2)
  end

  defp get_agent_health_status(agent_id) do
    case apply(Monitor, :check_agent, [agent_id]) do
      {:ok, health} -> Map.get(health, :status, :unknown)
      _ -> :unknown
    end
  end

  defp update_performance_metrics(socket, data) do
    # Merge new performance data
    current_perf = socket.assigns.performance_data
    updated_perf = Map.merge(current_perf, data)

    assign(socket, :performance_data, updated_perf)
  end

  defp update_agent_health(socket, agent_id, status) do
    # Update health status for specific agent
    current_health = socket.assigns.health_data
    updated_health = Map.update(current_health, agent_id, status, fn _ -> status end)

    assign(socket, :health_data, updated_health)
  end
end
