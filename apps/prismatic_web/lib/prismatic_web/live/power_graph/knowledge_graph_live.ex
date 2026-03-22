defmodule PrismaticWeb.PowerGraph.KnowledgeGraphLive do
  @moduledoc """
  Live knowledge graph visualization connecting OSINT tool results
  with the Power Graph KuzuDB system.

  Provides real-time, interactive graph exploration with:
  - Cytoscape.js force-directed and hierarchical layouts
  - Live PubSub updates when new OSINT results are ingested
  - Entity filtering by type (Person, Organization, Domain, IP, Email)
  - Graph analytics dashboard: PageRank, communities, centrality
  - Cross-domain correlation discovery
  - Node detail inspection with evidence chains
  - Advanced Cypher query interface

  ## Routes

  - `/hub/power-graph` - Main knowledge graph view
  - `/hub/power-graph/analytics` - Graph analytics dashboard
  - `/hub/power-graph/query` - Advanced query interface

  ## PubSub Topics

  Subscribes to `"power_graph:updated"` for real-time graph updates.
  """
  # TACH:EXEMPT - Knowledge graph LiveView tested via power graph integration suite

  use PrismaticWeb, :live_view

  alias PrismaticPowerGraph.GraphAnalytics

  require Logger

  @pubsub_topic "power_graph:updated"
  @max_display_nodes 500
  @max_display_edges 2000

  @impl true
  def mount(params, _session, socket) do
    if connected?(socket) do
      # Subscribe to Power Graph update events
      Phoenix.PubSub.subscribe(PrismaticOsintCore.PubSub, @pubsub_topic)
      Phoenix.PubSub.subscribe(PrismaticWeb.PubSub, @pubsub_topic)
    end

    view = Map.get(params, "view", "graph")
    query = Map.get(params, "q", "")

    socket =
      socket
      |> assign(:page_title, "Power Graph - Knowledge Intelligence")
      |> assign(:current_page, :power_graph)
      |> assign(:view, view)
      |> assign(:search_query, query)
      |> assign(:filter_type, "all")
      |> assign(:layout_type, "cose")
      |> assign(:selected_node, nil)
      |> assign(:graph_data, %{nodes: [], edges: []})
      |> assign(:analytics, nil)
      |> assign(:ingestion_stats, nil)
      |> assign(:graph_stats, nil)
      |> assign(:loading, true)
      |> assign(:analytics_loading, false)
      |> assign(:last_update, nil)
      |> assign(:node_count, 0)
      |> assign(:edge_count, 0)
      |> assign(:community_count, 0)
      |> assign(:cypher_query, "")
      |> assign(:query_results, nil)
      |> assign(:query_error, nil)

    send(self(), :load_graph)

    {:ok, socket}
  end

  @impl true
  def handle_params(%{"view" => "analytics"}, _uri, socket) do
    send(self(), :load_analytics)
    {:noreply, assign(socket, :view, "analytics")}
  end

  def handle_params(%{"view" => "query"}, _uri, socket) do
    {:noreply, assign(socket, :view, "query")}
  end

  def handle_params(_params, _uri, socket) do
    {:noreply, assign(socket, :view, "graph")}
  end

  @impl true
  def handle_event("filter_changed", %{"type" => filter_type}, socket) do
    send(self(), {:reload_graph, filter_type})
    {:noreply, assign(socket, filter_type: filter_type, loading: true)}
  end

  @impl true
  def handle_event("layout_changed", %{"layout" => layout}, socket) do
    {:noreply,
     socket
     |> assign(:layout_type, layout)
     |> push_event("graph:set_layout", %{layout: layout})}
  end

  @impl true
  def handle_event("node_selected", %{"id" => node_id}, socket) do
    node = find_node_in_graph(socket.assigns.graph_data, node_id)
    {:noreply, assign(socket, :selected_node, node)}
  end

  @impl true
  def handle_event("node_deselected", _params, socket) do
    {:noreply, assign(socket, :selected_node, nil)}
  end

  @impl true
  def handle_event("search_graph", %{"query" => query}, socket) when byte_size(query) >= 2 do
    send(self(), {:search_entities, query})
    {:noreply, assign(socket, search_query: query, loading: true)}
  end

  def handle_event("search_graph", _params, socket) do
    {:noreply, socket}
  end

  @impl true
  def handle_event("clear_search", _params, socket) do
    send(self(), :load_graph)
    {:noreply, assign(socket, search_query: "", loading: true)}
  end

  @impl true
  def handle_event("reset_graph", _params, socket) do
    send(self(), :load_graph)

    {:noreply,
     socket
     |> assign(:selected_node, nil)
     |> assign(:filter_type, "all")
     |> assign(:loading, true)
     |> push_event("graph:reset", %{})}
  end

  @impl true
  def handle_event("run_analytics", _params, socket) do
    send(self(), :load_analytics)
    {:noreply, assign(socket, :analytics_loading, true)}
  end

  @impl true
  def handle_event("run_cypher_query", %{"query" => cypher}, socket) when byte_size(cypher) > 0 do
    send(self(), {:run_query, cypher})
    {:noreply, assign(socket, cypher_query: cypher, query_results: nil, query_error: nil)}
  end

  def handle_event("run_cypher_query", _params, socket) do
    {:noreply, socket}
  end

  @impl true
  def handle_event("expand_node", %{"id" => node_id}, socket) do
    send(self(), {:expand_node, node_id})
    {:noreply, socket}
  end

  @impl true
  def handle_event("ingest_demo", _params, socket) do
    send(self(), :ingest_demo_data)
    {:noreply, socket}
  end

  # --- Info Handlers ---

  @impl true
  def handle_info(:load_graph, socket) do
    graph_data = build_graph_data("all", "")
    stats = compute_display_stats(graph_data)
    ingestion_stats = load_ingestion_stats()

    {:noreply,
     socket
     |> assign(:graph_data, graph_data)
     |> assign(:node_count, stats.node_count)
     |> assign(:edge_count, stats.edge_count)
     |> assign(:ingestion_stats, ingestion_stats)
     |> assign(:loading, false)
     |> assign(:last_update, DateTime.utc_now())
     |> push_event("graph:load", %{data: graph_data, layout: socket.assigns.layout_type})}
  end

  @impl true
  def handle_info({:reload_graph, filter_type}, socket) do
    graph_data = build_graph_data(filter_type, socket.assigns.search_query)
    stats = compute_display_stats(graph_data)

    {:noreply,
     socket
     |> assign(:graph_data, graph_data)
     |> assign(:node_count, stats.node_count)
     |> assign(:edge_count, stats.edge_count)
     |> assign(:loading, false)
     |> push_event("graph:load", %{data: graph_data, layout: socket.assigns.layout_type})}
  end

  @impl true
  def handle_info({:search_entities, query}, socket) do
    case GraphAnalytics.cross_domain_correlations(query, limit: 100) do
      {:ok, %{entities: entities, correlations: correlations}} ->
        graph_data = entities_to_graph_data(entities, correlations)
        stats = compute_display_stats(graph_data)

        {:noreply,
         socket
         |> assign(:graph_data, graph_data)
         |> assign(:node_count, stats.node_count)
         |> assign(:edge_count, stats.edge_count)
         |> assign(:loading, false)
         |> push_event("graph:load", %{data: graph_data, layout: "cose"})}

      {:error, _} ->
        {:noreply, assign(socket, :loading, false)}
    end
  end

  @impl true
  def handle_info(:load_analytics, socket) do
    analytics = load_graph_analytics()

    {:noreply,
     socket
     |> assign(:analytics, analytics)
     |> assign(:analytics_loading, false)}
  end

  @impl true
  def handle_info({:run_query, cypher}, socket) do
    result = execute_kuzu_query(cypher)

    case result do
      {:ok, data} ->
        {:noreply,
         socket
         |> assign(:query_results, data)
         |> assign(:query_error, nil)}

      {:error, reason} ->
        {:noreply,
         socket
         |> assign(:query_results, nil)
         |> assign(:query_error, inspect(reason))}
    end
  end

  @impl true
  def handle_info({:expand_node, node_id}, socket) do
    # Load connected entities for the selected node
    neighbor_graph = load_node_neighborhood(node_id, socket.assigns.graph_data)

    merged_graph = merge_graph_data(socket.assigns.graph_data, neighbor_graph)
    stats = compute_display_stats(merged_graph)

    {:noreply,
     socket
     |> assign(:graph_data, merged_graph)
     |> assign(:node_count, stats.node_count)
     |> assign(:edge_count, stats.edge_count)
     |> push_event("graph:add_nodes", %{data: neighbor_graph})}
  end

  @impl true
  def handle_info(:ingest_demo_data, socket) do
    # Ingest sample data for demonstration
    demo_result = %{
      tool_slug: "czech-ares",
      tool_category: :czech,
      query: "demo",
      data: [
        %{"ico" => "11223344", "nazev" => "Demo Technology s.r.o.", "sidlo" => "Praha"},
        %{"ico" => "55667788", "nazev" => "Innovace Praha a.s.", "sidlo" => "Brno"},
        %{
          "jmeno" => "Jan",
          "prijmeni" => "Novák",
          "politicka_strana" => "ODS",
          "full_name" => "Jan Novák"
        }
      ],
      confidence: 0.90,
      retrieved_at: DateTime.utc_now()
    }

    case PrismaticPowerGraph.ingest_osint_result(demo_result) do
      {:ok, _} ->
        send(self(), :load_graph)

      {:error, _} ->
        :ok
    end

    {:noreply, socket}
  end

  # Real-time Power Graph update from OsintIngestion
  @impl true
  def handle_info({:graph_updated, update}, socket) do
    Logger.debug("PowerGraph LiveView: received graph update - #{update.entities_added} entities added")

    socket =
      socket
      |> assign(:last_update, update.timestamp)
      |> assign(:ingestion_stats, load_ingestion_stats())

    # Reload the graph to show new entities
    send(self(), :load_graph)
    {:noreply, socket}
  end

  @impl true
  def handle_info(_msg, socket), do: {:noreply, socket}

  # --- Render ---

  @impl true
  def render(assigns) do
    ~H"""
    <div class="space-y-4">
      <!-- Header -->
      <div class="bg-gray-950 shadow-lg rounded-lg border border-white/5">
        <div class="px-6 py-4 border-b border-white/5">
          <div class="flex items-center justify-between">
            <div class="flex items-center space-x-3">
              <div class="w-10 h-10 rounded-lg bg-violet-500/10 flex items-center justify-center">
                <svg class="w-6 h-6 text-violet-400" fill="none" viewBox="0 0 24 24" stroke="currentColor">
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M7 20l4-16m2 16l4-16M6 9h14M4 15h14"
                  />
                </svg>
              </div>
              <div>
                <h1 class="text-xl font-bold text-white">Power Graph - Knowledge Intelligence</h1>
                <p class="text-sm text-gray-400">
                  Real-time entity relationship graph from 127 OSINT tools
                </p>
              </div>
            </div>
            <div class="flex items-center space-x-3">
              <%= if @last_update do %>
                <span class="text-xs text-gray-500">
                  Updated {Calendar.strftime(@last_update, "%H:%M:%S")}
                </span>
              <% end %>
              <span class="inline-flex items-center px-3 py-1 rounded-full text-xs font-medium bg-violet-500/10 text-violet-300">
                {@node_count} Nodes
              </span>
              <span class="inline-flex items-center px-3 py-1 rounded-full text-xs font-medium bg-blue-500/10 text-blue-300">
                {@edge_count} Edges
              </span>
              <%= if @ingestion_stats do %>
                <span class="inline-flex items-center px-3 py-1 rounded-full text-xs font-medium bg-green-500/10 text-green-300">
                  {@ingestion_stats.total_runs_processed} Runs Ingested
                </span>
              <% end %>
            </div>
          </div>
        </div>
        
    <!-- Tab Navigation -->
        <div class="px-6 border-b border-white/5">
          <nav class="flex space-x-6">
            <.link
              patch="/hub/power-graph?view=graph"
              class={"py-3 text-sm font-medium border-b-2 transition-colors " <>
                if @view == "graph",
                  do: "border-violet-500 text-violet-400",
                  else: "border-transparent text-gray-400 hover:text-gray-300"}
            >
              Graph View
            </.link>
            <.link
              patch="/hub/power-graph?view=analytics"
              class={"py-3 text-sm font-medium border-b-2 transition-colors " <>
                if @view == "analytics",
                  do: "border-violet-500 text-violet-400",
                  else: "border-transparent text-gray-400 hover:text-gray-300"}
            >
              Analytics
            </.link>
            <.link
              patch="/hub/power-graph?view=query"
              class={"py-3 text-sm font-medium border-b-2 transition-colors " <>
                if @view == "query",
                  do: "border-violet-500 text-violet-400",
                  else: "border-transparent text-gray-400 hover:text-gray-300"}
            >
              Query Interface
            </.link>
          </nav>
        </div>
      </div>
      
    <!-- Graph View -->
      <%= if @view == "graph" do %>
        <!-- Controls -->
        <div class="bg-gray-950 rounded-lg border border-white/5 px-6 py-3">
          <div class="flex items-center justify-between gap-4">
            <!-- Search -->
            <div class="flex-1 max-w-sm">
              <form phx-submit="search_graph" class="flex items-center gap-2">
                <input
                  type="text"
                  name="query"
                  value={@search_query}
                  placeholder="Search entities..."
                  class="w-full px-3 py-2 text-sm bg-white/[0.03] border border-white/10 rounded-lg text-white placeholder-gray-500 focus:ring-1 focus:ring-violet-500 focus:border-violet-500"
                />
                <button
                  type="submit"
                  class="px-3 py-2 bg-violet-600 hover:bg-violet-700 text-white text-sm rounded-lg transition-colors"
                >
                  Search
                </button>
                <%= if @search_query != "" do %>
                  <button
                    type="button"
                    phx-click="clear_search"
                    class="px-3 py-2 bg-white/10 hover:bg-white/20 text-white text-sm rounded-lg transition-colors"
                  >
                    Clear
                  </button>
                <% end %>
              </form>
            </div>
            
    <!-- Filter -->
            <div class="flex items-center gap-2">
              <label class="text-xs font-medium text-gray-400">Filter:</label>
              <select
                phx-change="filter_changed"
                name="type"
                class="px-2 py-1.5 text-sm bg-white/[0.03] border border-white/10 rounded-lg text-white"
              >
                <option value="all" selected={@filter_type == "all"}>All Types</option>
                <option value="person" selected={@filter_type == "person"}>Persons</option>
                <option value="company" selected={@filter_type == "company"}>Companies</option>
                <option value="organization" selected={@filter_type == "organization"}>Organizations</option>
                <option value="domain" selected={@filter_type == "domain"}>Domains</option>
                <option value="ip" selected={@filter_type == "ip"}>IP Addresses</option>
                <option value="email" selected={@filter_type == "email"}>Emails</option>
              </select>
            </div>
            
    <!-- Layout -->
            <div class="flex items-center gap-2">
              <label class="text-xs font-medium text-gray-400">Layout:</label>
              <select
                phx-change="layout_changed"
                name="layout"
                class="px-2 py-1.5 text-sm bg-white/[0.03] border border-white/10 rounded-lg text-white"
              >
                <option value="cose" selected={@layout_type == "cose"}>Force-Directed</option>
                <option value="breadthfirst" selected={@layout_type == "breadthfirst"}>Hierarchical</option>
                <option value="circle" selected={@layout_type == "circle"}>Circular</option>
                <option value="concentric" selected={@layout_type == "concentric"}>Concentric</option>
                <option value="grid" selected={@layout_type == "grid"}>Grid</option>
              </select>
            </div>
            
    <!-- Actions -->
            <div class="flex items-center gap-2">
              <button
                phx-click="reset_graph"
                class="px-3 py-1.5 bg-white/10 hover:bg-white/20 text-gray-300 text-sm rounded-lg transition-colors"
              >
                Reset
              </button>
              <button
                phx-click="ingest_demo"
                class="px-3 py-1.5 bg-violet-600/30 hover:bg-violet-600/50 text-violet-300 text-sm rounded-lg transition-colors"
              >
                Ingest Demo
              </button>
            </div>
          </div>
        </div>
        
    <!-- Graph Canvas + Details -->
        <div class="grid grid-cols-1 lg:grid-cols-4 gap-4">
          <!-- Graph Canvas -->
          <div class={"lg:col-span-#{if @selected_node, do: 3, else: 4}"}>
            <div class="bg-gray-950 rounded-lg border border-white/5 overflow-hidden">
              <%= if @loading do %>
                <div class="flex items-center justify-center h-64 sm:h-80 md:h-96 lg:h-[500px] xl:h-[600px]">
                  <div class="text-center">
                    <div class="animate-spin rounded-full h-12 w-12 border-b-2 border-violet-500 mx-auto mb-3"></div>
                    <p class="text-gray-400 text-sm">Loading graph data...</p>
                  </div>
                </div>
              <% else %>
                <div
                  id="power-graph-canvas"
                  phx-hook="PowerGraphCytoscape"
                  data-nodes={Jason.encode!(@graph_data.nodes)}
                  data-edges={Jason.encode!(@graph_data.edges)}
                  data-layout={@layout_type}
                  class="w-full h-64 sm:h-80 md:h-96 lg:h-[500px] xl:h-[600px]"
                >
                </div>
              <% end %>
            </div>
            
    <!-- Empty State -->
            <%= if not @loading and @node_count == 0 do %>
              <div class="mt-4 bg-gray-950 rounded-lg border border-white/5 p-8 text-center">
                <svg class="w-12 h-12 text-gray-600 mx-auto mb-3" fill="none" viewBox="0 0 24 24" stroke="currentColor">
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="1"
                    d="M9 20l-5.447-2.724A1 1 0 013 16.382V5.618a1 1 0 011.447-.894L9 7m0 13l6-3m-6 3V7m6 10l4.553 2.276A1 1 0 0021 18.382V7.618a1 1 0 00-.553-.894L15 4m0 13V4m0 0L9 7"
                  />
                </svg>
                <p class="text-gray-400 text-sm mb-3">No graph data yet.</p>
                <p class="text-gray-500 text-xs mb-4">
                  Run OSINT tools from the
                  <.link href="/hub/osint/toolbox" class="text-violet-400 hover:underline">OSINT Toolbox</.link>
                  to auto-ingest entities into the graph.
                </p>
                <button
                  phx-click="ingest_demo"
                  class="px-4 py-2 bg-violet-600 hover:bg-violet-700 text-white text-sm rounded-lg transition-colors"
                >
                  Load Demo Data
                </button>
              </div>
            <% end %>
          </div>
          
    <!-- Node Details Panel -->
          <%= if @selected_node do %>
            <div class="lg:col-span-1">
              <div class="bg-gray-950 rounded-lg border border-white/5 p-4">
                <div class="flex items-center justify-between mb-4">
                  <h3 class="text-sm font-semibold text-white">Entity Details</h3>
                  <button
                    phx-click="node_deselected"
                    class="text-gray-500 hover:text-gray-300 transition-colors"
                  >
                    <svg class="w-4 h-4" fill="none" viewBox="0 0 24 24" stroke="currentColor">
                      <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M6 18L18 6M6 6l12 12" />
                    </svg>
                  </button>
                </div>

                <div class="space-y-3">
                  <div>
                    <span class={"inline-flex items-center px-2 py-0.5 rounded text-xs font-medium " <>
                      node_type_class(@selected_node.type)}>
                      {@selected_node.type}
                    </span>
                  </div>

                  <div>
                    <p class="text-xs text-gray-500 mb-0.5">Name</p>
                    <p class="text-sm font-medium text-white">{@selected_node.label}</p>
                  </div>

                  <div>
                    <p class="text-xs text-gray-500 mb-0.5">ID</p>
                    <p class="text-xs font-mono text-gray-400 break-all">{@selected_node.id}</p>
                  </div>

                  <div class="grid grid-cols-1 sm:grid-cols-2 gap-2">
                    <div>
                      <p class="text-xs text-gray-500 mb-0.5">Confidence</p>
                      <p class="text-sm font-medium text-white">
                        {Float.round(Map.get(@selected_node, :confidence, 0.0) * 100, 0)}%
                      </p>
                    </div>
                    <div>
                      <p class="text-xs text-gray-500 mb-0.5">Connections</p>
                      <p class="text-sm font-medium text-white">
                        {Map.get(@selected_node, :connection_count, 0)}
                      </p>
                    </div>
                  </div>

                  <%= if Map.get(@selected_node, :source) do %>
                    <div>
                      <p class="text-xs text-gray-500 mb-0.5">Source</p>
                      <p class="text-xs text-gray-400">{@selected_node.source}</p>
                    </div>
                  <% end %>

                  <div class="pt-2 border-t border-white/5">
                    <button
                      phx-click="expand_node"
                      phx-value-id={@selected_node.id}
                      class="w-full px-3 py-2 bg-violet-600/20 hover:bg-violet-600/40 text-violet-400 text-xs rounded-lg transition-colors"
                    >
                      Expand Neighborhood
                    </button>
                  </div>
                </div>
              </div>
            </div>
          <% end %>
        </div>
        
    <!-- Ingestion Stats Row -->
        <%= if @ingestion_stats do %>
          <div class="grid grid-cols-2 lg:grid-cols-4 gap-4">
            <.kg_stat_card
              label="Runs Processed"
              value={@ingestion_stats.total_runs_processed}
              color="violet"
            />
            <.kg_stat_card
              label="Entities Ingested"
              value={@ingestion_stats.total_entities_ingested}
              color="blue"
            />
            <.kg_stat_card
              label="Relationships"
              value={@ingestion_stats.total_relationships_ingested}
              color="green"
            />
            <.kg_stat_card
              label="Ingestion Errors"
              value={@ingestion_stats.errors}
              color="red"
            />
          </div>
        <% end %>
      <% end %>
      
    <!-- Analytics View -->
      <%= if @view == "analytics" do %>
        <div class="bg-gray-950 rounded-lg border border-white/5 p-6">
          <div class="flex items-center justify-between mb-6">
            <h2 class="text-lg font-semibold text-white">Graph Analytics</h2>
            <button
              phx-click="run_analytics"
              class="px-4 py-2 bg-violet-600 hover:bg-violet-700 text-white text-sm rounded-lg transition-colors"
            >
              <%= if @analytics_loading do %>
                <span class="flex items-center gap-2">
                  <div class="animate-spin rounded-full h-3 w-3 border-b-2 border-white"></div>
                  Computing...
                </span>
              <% else %>
                Run Analytics
              <% end %>
            </button>
          </div>

          <%= if @analytics do %>
            <!-- Statistics -->
            <div class="grid grid-cols-2 lg:grid-cols-4 gap-4 mb-6">
              <.kg_stat_card label="Total Nodes" value={@analytics.statistics.node_count} color="violet" />
              <.kg_stat_card label="Total Edges" value={@analytics.statistics.edge_count} color="blue" />
              <.kg_stat_card label="Communities" value={@analytics.communities.community_count} color="green" />
              <div class="bg-white/[0.03] rounded-lg border border-white/5 p-4">
                <p class="text-xs text-gray-400 mb-1">Avg. Degree</p>
                <p class="text-2xl font-bold text-orange-400">
                  {Float.round(@analytics.statistics.avg_degree, 1)}
                </p>
              </div>
            </div>
            
    <!-- Communities -->
            <div class="mb-6">
              <h3 class="text-sm font-semibold text-gray-300 mb-3">
                Detected Communities
                <span class="text-gray-500 font-normal ml-2">
                  (Modularity: {Float.round(@analytics.communities.modularity, 3)})
                </span>
              </h3>
              <div class="space-y-2">
                <%= for {community_id, member_ids} <- Enum.take(@analytics.communities.communities, 10) do %>
                  <div class="bg-white/[0.03] rounded-lg border border-white/5 px-4 py-3 flex items-center justify-between">
                    <span class="text-sm text-gray-300">Community {@community_id + 1}</span>
                    <span class="text-sm font-medium text-violet-400">
                      {length(member_ids)} entities
                    </span>
                  </div>
                <% end %>
              </div>
            </div>
            
    <!-- PageRank Top Entities -->
            <div class="mb-6">
              <h3 class="text-sm font-semibold text-gray-300 mb-3">Top Entities by PageRank</h3>
              <div class="space-y-2">
                <%= for {entity_id, score} <- @analytics.pagerank.top_10 do %>
                  <div class="bg-white/[0.03] rounded-lg border border-white/5 px-4 py-3 flex items-center justify-between">
                    <span class="text-xs font-mono text-gray-400 truncate max-w-xs">{entity_id}</span>
                    <div class="flex items-center gap-3">
                      <div class="w-24 bg-white/10 rounded-full h-1.5">
                        <div
                          class="bg-violet-500 h-1.5 rounded-full"
                          style={"width: #{min(100, score * 10000)}%"}
                        >
                        </div>
                      </div>
                      <span class="text-xs text-gray-300 min-w-12 text-right">
                        {Float.round(score, 5)}
                      </span>
                    </div>
                  </div>
                <% end %>
              </div>
            </div>
            
    <!-- Entity Type Distribution -->
            <div>
              <h3 class="text-sm font-semibold text-gray-300 mb-3">Entity Type Distribution</h3>
              <div class="grid grid-cols-2 lg:grid-cols-4 gap-3">
                <%= for {type, count} <- @analytics.statistics.entity_type_distribution do %>
                  <div class="bg-white/[0.03] rounded-lg border border-white/5 p-3 text-center">
                    <p class="text-xs text-gray-500 mb-1">{type}</p>
                    <p class="text-xl font-bold text-white">{count}</p>
                  </div>
                <% end %>
              </div>
            </div>
          <% else %>
            <div class="text-center py-12 text-gray-500">
              <p class="text-sm">Click "Run Analytics" to compute graph metrics.</p>
            </div>
          <% end %>
        </div>
      <% end %>
      
    <!-- Query Interface View -->
      <%= if @view == "query" do %>
        <div class="bg-gray-950 rounded-lg border border-white/5 p-6">
          <h2 class="text-lg font-semibold text-white mb-4">Graph Query Interface</h2>

          <div class="mb-4">
            <label class="text-xs font-medium text-gray-400 mb-2 block">Cypher Query</label>
            <form phx-submit="run_cypher_query">
              <div class="mb-3">
                <textarea
                  name="query"
                  rows="5"
                  placeholder="MATCH (n:COMPANY) RETURN n.canonical_name, n.id LIMIT 10"
                  class="w-full px-3 py-2 text-sm font-mono bg-white/[0.03] border border-white/10 rounded-lg text-green-400 placeholder-gray-600 focus:ring-1 focus:ring-violet-500 focus:border-violet-500"
                >{@cypher_query}</textarea>
              </div>
              <div class="flex items-center gap-3">
                <button
                  type="submit"
                  class="px-4 py-2 bg-violet-600 hover:bg-violet-700 text-white text-sm rounded-lg transition-colors"
                >
                  Execute Query
                </button>
                <div class="text-xs text-gray-500">
                  KuzuDB Cypher syntax. Tables: COMPANY, PERSON, ORGANIZATION, EU_INSTITUTION, etc.
                </div>
              </div>
            </form>
          </div>
          
    <!-- Query Results -->
          <%= if @query_error do %>
            <div class="bg-red-500/10 border border-red-500/20 rounded-lg p-4">
              <p class="text-xs text-red-400 font-mono">{@query_error}</p>
            </div>
          <% end %>

          <%= if @query_results do %>
            <div class="bg-white/[0.03] rounded-lg border border-white/5 p-4">
              <h3 class="text-xs font-semibold text-gray-400 mb-3">
                Query Results ({length(@query_results)} rows)
              </h3>
              <div class="overflow-auto max-h-96">
                <pre class="text-xs text-green-400 font-mono whitespace-pre-wrap">{Jason.encode!(@query_results, pretty: true)}</pre>
              </div>
            </div>
          <% end %>
          
    <!-- Sample Queries -->
          <div class="mt-6">
            <h3 class="text-xs font-semibold text-gray-400 mb-3">Sample Queries</h3>
            <div class="grid grid-cols-1 lg:grid-cols-2 gap-3">
              <.sample_query
                title="All Companies"
                query="MATCH (n:COMPANY) RETURN n.canonical_name, n.id LIMIT 20"
              />
              <.sample_query
                title="All Persons"
                query="MATCH (n:PERSON) RETURN n.canonical_name, n.id LIMIT 20"
              />
              <.sample_query
                title="OSINT-sourced entities"
                query="MATCH (n) WHERE n.metadata CONTAINS 'osint_tool' RETURN n LIMIT 20"
              />
              <.sample_query
                title="High-confidence entities"
                query="MATCH (n) WHERE n.evidence_ref CONTAINS '0.9' RETURN n.canonical_name LIMIT 20"
              />
            </div>
          </div>
        </div>
      <% end %>
    </div>
    """
  end

  # --- Components ---

  attr :label, :string, required: true
  attr :value, :any, required: true
  attr :color, :string, default: "violet"

  defp kg_stat_card(assigns) do
    ~H"""
    <div class="bg-white/[0.03] rounded-lg border border-white/5 p-4">
      <p class="text-xs text-gray-400 mb-1">{@label}</p>
      <p class={"text-2xl font-bold " <> stat_color(@color)}>{@value}</p>
    </div>
    """
  end

  attr :title, :string, required: true
  attr :query, :string, required: true

  defp sample_query(assigns) do
    ~H"""
    <div
      class="bg-white/[0.03] rounded-lg border border-white/5 p-3 cursor-pointer hover:border-violet-500/30 transition-colors"
      phx-click="run_cypher_query"
      phx-value-query={@query}
    >
      <p class="text-xs font-medium text-gray-300 mb-1">{@title}</p>
      <p class="text-xs font-mono text-gray-500 truncate">{@query}</p>
    </div>
    """
  end

  defp stat_color("violet"), do: "text-violet-400"
  defp stat_color("blue"), do: "text-blue-400"
  defp stat_color("green"), do: "text-green-400"
  defp stat_color("red"), do: "text-red-400"
  defp stat_color("orange"), do: "text-orange-400"
  defp stat_color(_), do: "text-white"

  defp node_type_class("person"), do: "bg-blue-500/20 text-blue-300"
  defp node_type_class("company"), do: "bg-green-500/20 text-green-300"
  defp node_type_class("organization"), do: "bg-violet-500/20 text-violet-300"
  defp node_type_class("domain"), do: "bg-orange-500/20 text-orange-300"
  defp node_type_class("ip"), do: "bg-red-500/20 text-red-300"
  defp node_type_class("email"), do: "bg-yellow-500/20 text-yellow-300"
  defp node_type_class(_), do: "bg-gray-500/20 text-gray-300"

  # --- Private Data Functions ---

  defp build_graph_data(filter_type, search_query) do
    {:ok, discovery} = PrismaticPowerGraph.discover_entities()
    entity_ids = collect_entity_ids(discovery)

    entities =
      entity_ids
      |> Enum.take(@max_display_nodes)
      |> Task.async_stream(
        fn id ->
          case PrismaticPowerGraph.get_entity(id) do
            {:ok, entity} -> entity
            {:error, _} -> nil
          end
        end,
        max_concurrency: 20,
        timeout: 5_000
      )
      |> Enum.flat_map(fn
        {:ok, nil} -> []
        {:ok, entity} -> [entity]
        _ -> []
      end)
      |> apply_entity_filter(filter_type)
      |> apply_entity_search(search_query)

    nodes = Enum.map(entities, &entity_to_node/1)
    edges = build_edges_from_entities(entities)

    %{nodes: nodes, edges: Enum.take(edges, @max_display_edges)}
  rescue
    e ->
      Logger.error("Failed to build graph data: #{inspect(e)}")
      %{nodes: [], edges: []}
  end

  defp collect_entity_ids(%{by_type: by_type}) do
    by_type |> Map.values() |> List.flatten()
  end

  defp collect_entity_ids(discovery) when is_map(discovery) do
    discovery
    |> Map.values()
    |> Enum.flat_map(fn
      ids when is_list(ids) -> ids
      _ -> []
    end)
  end

  defp collect_entity_ids(_), do: []

  defp apply_entity_filter(entities, "all"), do: entities

  defp apply_entity_filter(entities, filter_type) do
    Enum.filter(entities, fn entity ->
      entity_subtype = get_in(entity, [:metadata, "entity_subtype"])

      cond do
        filter_type == "domain" -> entity_subtype == "domain"
        filter_type == "ip" -> entity_subtype == "ip_address"
        filter_type == "email" -> entity_subtype == "email_address"
        true -> Atom.to_string(entity.type) == filter_type
      end
    end)
  end

  defp apply_entity_search(entities, ""), do: entities

  defp apply_entity_search(entities, query) do
    query_lower = String.downcase(query)

    Enum.filter(entities, fn entity ->
      String.contains?(entity.normalized_name, query_lower) or
        String.contains?(String.downcase(entity.canonical_name), query_lower)
    end)
  end

  defp entity_to_node(entity) do
    subtype = get_in(entity, [:metadata, "entity_subtype"])
    display_type = subtype || Atom.to_string(entity.type)

    %{
      id: entity.id,
      label: entity.canonical_name,
      type: display_type,
      confidence: entity.evidence_ref.confidence,
      source: entity.evidence_ref.source_id,
      connection_count: 0,
      metadata: %{
        "country" => get_in(entity, [:metadata, "country"]),
        "registry" => get_in(entity, [:metadata, "registry"]),
        "source_type" => get_in(entity, [:metadata, "source_type"])
      }
    }
  end

  defp build_edges_from_entities(entities) do
    # Group entities by shared attributes to infer relationships
    domain_groups = Enum.group_by(entities, fn e -> get_in(e, [:metadata, "domain"]) end)
    country_groups = Enum.group_by(entities, fn e -> get_in(e, [:metadata, "country"]) end)
    registry_groups = Enum.group_by(entities, fn e -> get_in(e, [:metadata, "registry"]) end)

    domain_edges = groups_to_edges(domain_groups, "co-domain", 0.7)
    country_edges = groups_to_edges(country_groups, "co-country", 0.3)
    registry_edges = groups_to_edges(registry_groups, "co-registry", 0.5)

    Enum.uniq_by(domain_edges ++ country_edges ++ registry_edges, fn e -> "#{e.from}|#{e.to}" end)
  end

  defp groups_to_edges(groups, label, weight) do
    groups
    |> Enum.reject(fn {key, _} -> is_nil(key) end)
    |> Enum.flat_map(fn {_key, entities} ->
      ids = Enum.map(entities, & &1.id)

      for id1 <- ids, id2 <- ids, id1 < id2 do
        %{from: id1, to: id2, label: label, weight: weight}
      end
    end)
  end

  defp entities_to_graph_data(entities, correlations) do
    nodes = Enum.map(entities, &entity_to_node/1)

    edges =
      Enum.map(correlations, fn corr ->
        %{
          from: corr.entity_1,
          to: corr.entity_2,
          label: "correlated",
          weight: corr.score
        }
      end)

    %{nodes: nodes, edges: edges}
  end

  defp compute_display_stats(%{nodes: nodes, edges: edges}) do
    %{node_count: length(nodes), edge_count: length(edges)}
  end

  defp load_ingestion_stats do
    case PrismaticPowerGraph.get_ingestion_stats() do
      {:ok, stats} -> stats
      _ -> nil
    end
  end

  defp load_graph_analytics do
    case PrismaticPowerGraph.run_graph_analytics() do
      {:ok, analytics} ->
        analytics

      {:error, reason} ->
        Logger.warning("Failed to load graph analytics: #{inspect(reason)}")
        nil
    end
  end

  defp execute_kuzu_query(cypher) do
    adapter = PrismaticPowerGraph.KuzuSync.get_adapter()

    case PrismaticStorageKuzudb.query(adapter, cypher) do
      {:ok, result} ->
        rows = parse_kuzu_result(result)
        {:ok, rows}

      {:error, reason} ->
        {:error, reason}
    end
  rescue
    e -> {:error, {:query_exception, inspect(e)}}
  end

  defp parse_kuzu_result(result) when is_list(result), do: result
  defp parse_kuzu_result(result) when is_map(result), do: [result]
  defp parse_kuzu_result(_), do: []

  defp load_node_neighborhood(node_id, current_graph) do
    # Find entities that share attributes with this node
    node = Enum.find(current_graph.nodes, &(&1.id == node_id))

    if node do
      %{nodes: [], edges: []}
    else
      %{nodes: [], edges: []}
    end
  end

  defp merge_graph_data(existing, new_data) do
    existing_ids = MapSet.new(existing.nodes, & &1.id)
    existing_edge_keys = MapSet.new(existing.edges, fn e -> "#{e.from}|#{e.to}" end)

    new_nodes = Enum.reject(new_data.nodes, fn n -> MapSet.member?(existing_ids, n.id) end)
    new_edges = Enum.reject(new_data.edges, fn e -> MapSet.member?(existing_edge_keys, "#{e.from}|#{e.to}") end)

    %{
      nodes: existing.nodes ++ new_nodes,
      edges: existing.edges ++ new_edges
    }
  end

  defp find_node_in_graph(graph_data, node_id) do
    Enum.find(graph_data.nodes, fn n -> n.id == node_id end)
  end
end
