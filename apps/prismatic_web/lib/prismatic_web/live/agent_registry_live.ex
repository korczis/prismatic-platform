defmodule PrismaticWeb.AgentRegistryLive do
  @moduledoc """
  LiveView for the Prismatic Platform Agent Registry interface.

  Provides a comprehensive web interface for browsing, searching, and
  managing all registered agents in the system.
  """

  use PrismaticWeb, :live_view

  alias PrismaticWeb.Contexts.AgentRegistry

  @impl true
  def mount(_params, _session, socket) do
    agents = AgentRegistry.list_agents()
    stats = AgentRegistry.get_agent_stats()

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
     |> assign(:tiers, get_unique_tiers(agents))}
  end

  @impl true
  def handle_params(params, _url, socket) do
    case params do
      %{"id" => agent_id} ->
        agent = AgentRegistry.get_agent(agent_id)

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

    {:noreply,
     socket
     |> assign(:search_query, query)
     |> assign(:filtered_agents, filtered_agents)}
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

    {:noreply,
     socket
     |> assign(:selected_classification, classification)
     |> assign(:filtered_agents, filtered_agents)}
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

    {:noreply,
     socket
     |> assign(:selected_tier, tier)
     |> assign(:filtered_agents, filtered_agents)}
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

    {:noreply,
     socket
     |> assign(:selected_status, status)
     |> assign(:filtered_agents, filtered_agents)}
  end

  @impl true
  def handle_event("show_agent", %{"agent_id" => agent_id}, socket) do
    agent = AgentRegistry.get_agent(agent_id)

    {:noreply,
     socket
     |> assign(:selected_agent, agent)
     |> assign(:show_details, true)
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
    {:noreply,
     socket
     |> assign(:search_query, "")
     |> assign(:selected_classification, "all")
     |> assign(:selected_tier, "all")
     |> assign(:selected_status, "all")
     |> assign(:filtered_agents, socket.assigns.agents)}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-50 dark:bg-gray-900">
      <!-- Header -->
      <div class="bg-white dark:bg-gray-800 shadow-sm border-b border-gray-200 dark:border-gray-700">
        <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8">
          <div class="py-6">
            <div class="flex items-center justify-between">
              <div>
                <h1 class="text-3xl font-bold text-gray-900 dark:text-white">
                  🤖 Agent Registry
                </h1>
                <p class="mt-2 text-gray-600 dark:text-gray-400">
                  Comprehensive directory of all Prismatic Platform agents
                </p>
              </div>
              
    <!-- Stats Overview -->
              <div class="flex space-x-6">
                <div class="text-center">
                  <div class="text-2xl font-bold text-blue-600 dark:text-blue-400">
                    {@stats.total}
                  </div>
                  <div class="text-sm text-gray-500 dark:text-gray-400">Total Agents</div>
                </div>
                <div class="text-center">
                  <div class="text-2xl font-bold text-green-600 dark:text-green-400">
                    {@stats.by_status["ACTIVE"] || 0}
                  </div>
                  <div class="text-sm text-gray-500 dark:text-gray-400">Active</div>
                </div>
                <div class="text-center">
                  <div class="text-2xl font-bold text-purple-600 dark:text-purple-400">
                    {map_size(@stats.by_classification)}
                  </div>
                  <div class="text-sm text-gray-500 dark:text-gray-400">Classifications</div>
                </div>
              </div>
            </div>
          </div>
        </div>
      </div>

      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-8">
        <!-- Search and Filters -->
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700 p-6 mb-8">
          <div class="grid grid-cols-1 lg:grid-cols-5 gap-4">
            <!-- Search -->
            <div class="lg:col-span-2">
              <label class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-2">
                Search Agents
              </label>
              <form phx-submit="search" phx-change="search">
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
                class="w-full rounded-md border-gray-300 dark:border-gray-600 dark:bg-gray-700 dark:text-white shadow-sm focus:border-blue-500 focus:ring-blue-500"
              >
                <option value="all" selected={@selected_classification == "all"}>
                  All Classifications
                </option>
                <%= for classification <- @classifications do %>
                  <option value={classification} selected={@selected_classification == classification}>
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
                class="w-full rounded-md border-gray-300 dark:border-gray-600 dark:bg-gray-700 dark:text-white shadow-sm focus:border-blue-500 focus:ring-blue-500"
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
                class="w-full rounded-md border-gray-300 dark:border-gray-600 dark:bg-gray-700 dark:text-white shadow-sm focus:border-blue-500 focus:ring-blue-500"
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
          
    <!-- Clear Filters -->
          <div class="mt-4 flex justify-between items-center">
            <div class="text-sm text-gray-500 dark:text-gray-400">
              Showing {length(@filtered_agents)} of {@stats.total} agents
            </div>
            <button
              phx-click="clear_filters"
              class="text-sm text-blue-600 dark:text-blue-400 hover:text-blue-800 dark:hover:text-blue-300"
            >
              Clear all filters
            </button>
          </div>
        </div>
        
    <!-- Agent Grid -->
        <div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-6">
          <%= for agent <- @filtered_agents do %>
            <div
              class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700 hover:shadow-md transition-shadow cursor-pointer"
              phx-click="show_agent"
              phx-value-agent_id={agent.id}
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
          <% end %>
        </div>
        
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
                  <svg class="w-6 h-6" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                    <path
                      stroke-linecap="round"
                      stroke-linejoin="round"
                      stroke-width="2"
                      d="M6 18L18 6M6 6l12 12"
                    >
                    </path>
                  </svg>
                </button>
              </div>
              
    <!-- Agent Details -->
              <.agent_detail_view agent={@selected_agent} />
            </div>
          </div>
        </div>
      <% end %>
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
    |> AgentRegistry.search_agents()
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
end
