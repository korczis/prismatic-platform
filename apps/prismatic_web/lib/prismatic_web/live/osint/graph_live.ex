defmodule PrismaticWeb.OSINT.GraphLive do
  @moduledoc """
  OSINT Intelligence Graph Visualization

  Interactive network graph showing relationships between intelligence entities.
  Supports real-time updates, filtering, and drill-down analysis.
  """

  use PrismaticWeb, :live_view

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    # Load initial graph data
    graph_data = load_graph_data()

    socket =
      socket
      |> assign(:page_title, "OSINT Intelligence Graph")
      |> assign(:current_page, :osint)
      |> assign(:graph_data, graph_data)
      |> assign(:selected_node, nil)
      |> assign(:filter_type, "all")
      |> assign(:zoom_level, 1.0)
      |> assign(:layout_type, "force-directed")
      |> assign(:stats, calculate_stats(graph_data))

    {:ok, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("node_clicked", %{"id" => node_id}, socket) do
    node = find_node(socket.assigns.graph_data, node_id)
    {:noreply, assign(socket, :selected_node, node)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("filter_changed", %{"type" => filter_type}, socket) do
    filtered_data = filter_graph_data(socket.assigns.graph_data, filter_type)

    socket =
      socket
      |> assign(:filter_type, filter_type)
      |> assign(:graph_data, filtered_data)
      |> assign(:stats, calculate_stats(filtered_data))

    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("layout_changed", %{"layout" => layout_type}, socket) do
    {:noreply, assign(socket, :layout_type, layout_type)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("zoom_in", _params, socket) do
    new_zoom = min(socket.assigns.zoom_level + 0.2, 3.0)
    {:noreply, assign(socket, :zoom_level, new_zoom)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("zoom_out", _params, socket) do
    new_zoom = max(socket.assigns.zoom_level - 0.2, 0.5)
    {:noreply, assign(socket, :zoom_level, new_zoom)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("reset_graph", _params, socket) do
    socket =
      socket
      |> assign(:selected_node, nil)
      |> assign(:zoom_level, 1.0)
      |> assign(:filter_type, "all")
      |> assign(:graph_data, load_graph_data())

    {:noreply, socket}
  end

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <div class="space-y-6">
      <!-- Header -->
      <div class="bg-white dark:bg-gray-900 shadow-lg rounded-lg border border-gray-200 dark:border-gray-700">
        <div class="px-6 py-4 border-b border-gray-200 dark:border-gray-700">
          <div class="flex items-center justify-between">
            <div>
              <h1 class="text-2xl font-bold text-gray-900 dark:text-white flex items-center">
                <svg
                  class="w-8 h-8 mr-3 text-blue-600"
                  fill="none"
                  viewBox="0 0 24 24"
                  stroke="currentColor"
                >
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M9 20l-5.447-2.724A1 1 0 013 16.382V5.618a1 1 0 011.447-.894L9 7m0 13l6-3m-6 3V7m6 10l4.553 2.276A1 1 0 0021 18.382V7.618a1 1 0 00-.553-.894L15 4m0 13V4m0 0L9 7"
                  >
                  </path>
                </svg>
                OSINT Intelligence Graph
              </h1>
              <p class="mt-2 text-sm text-gray-600 dark:text-gray-400">
                Interactive network visualization of intelligence relationships and connections
              </p>
            </div>
            <div class="flex items-center space-x-3">
              <span class="inline-flex items-center px-3 py-1 rounded-full text-xs font-medium bg-blue-100 text-blue-800 dark:bg-blue-900 dark:text-blue-200">
                {@stats.total_nodes} Entities
              </span>
              <span class="inline-flex items-center px-3 py-1 rounded-full text-xs font-medium bg-purple-100 text-purple-800 dark:bg-purple-900 dark:text-purple-200">
                {@stats.total_edges} Connections
              </span>
            </div>
          </div>
        </div>
        
    <!-- Controls Panel -->
        <div class="px-6 py-4 bg-gray-50 dark:bg-gray-800 border-b border-gray-200 dark:border-gray-700">
          <div class="flex items-center justify-between">
            <!-- Filter Controls -->
            <div class="flex items-center space-x-4">
              <label class="text-sm font-medium text-gray-700 dark:text-gray-300">Filter:</label>
              <select
                phx-change="filter_changed"
                name="type"
                class="px-3 py-2 border border-gray-300 dark:border-gray-600 rounded-lg bg-white dark:bg-gray-700 text-gray-900 dark:text-white text-sm focus:ring-2 focus:ring-blue-500"
              >
                <option value="all" selected={@filter_type == "all"}>All Entities</option>
                <option value="person" selected={@filter_type == "person"}>People</option>
                <option value="organization" selected={@filter_type == "organization"}>
                  Organizations
                </option>
                <option value="location" selected={@filter_type == "location"}>Locations</option>
                <option value="email" selected={@filter_type == "email"}>Email</option>
                <option value="domain" selected={@filter_type == "domain"}>Domains</option>
              </select>

              <label class="text-sm font-medium text-gray-700 dark:text-gray-300 ml-4">Layout:</label>
              <select
                phx-change="layout_changed"
                name="layout"
                class="px-3 py-2 border border-gray-300 dark:border-gray-600 rounded-lg bg-white dark:bg-gray-700 text-gray-900 dark:text-white text-sm focus:ring-2 focus:ring-blue-500"
              >
                <option value="force-directed" selected={@layout_type == "force-directed"}>
                  Force-Directed
                </option>
                <option value="hierarchical" selected={@layout_type == "hierarchical"}>
                  Hierarchical
                </option>
                <option value="circular" selected={@layout_type == "circular"}>Circular</option>
                <option value="radial" selected={@layout_type == "radial"}>Radial</option>
              </select>
            </div>
            
    <!-- Zoom Controls -->
            <div class="flex items-center space-x-2">
              <button
                phx-click="zoom_out"
                class="p-2 text-gray-600 dark:text-gray-300 hover:bg-gray-200 dark:hover:bg-gray-600 rounded-lg transition-colors"
              >
                <svg class="w-5 h-5" fill="none" viewBox="0 0 24 24" stroke="currentColor">
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M21 21l-6-6m2-5a7 7 0 11-14 0 7 7 0 0114 0zM13 10H7"
                  >
                  </path>
                </svg>
              </button>
              <span class="text-sm font-medium text-gray-700 dark:text-gray-300 min-w-16 text-center">
                {trunc(@zoom_level * 100)}%
              </span>
              <button
                phx-click="zoom_in"
                class="p-2 text-gray-600 dark:text-gray-300 hover:bg-gray-200 dark:hover:bg-gray-600 rounded-lg transition-colors"
              >
                <svg class="w-5 h-5" fill="none" viewBox="0 0 24 24" stroke="currentColor">
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M21 21l-6-6m2-5a7 7 0 11-14 0 7 7 0 0114 0zM10 7v3m0 0v3m0-3h3m-3 0H7"
                  >
                  </path>
                </svg>
              </button>
              <button
                phx-click="reset_graph"
                class="ml-2 px-4 py-2 text-sm font-medium text-white bg-blue-600 hover:bg-blue-700 rounded-lg transition-colors"
              >
                Reset View
              </button>
            </div>
          </div>
        </div>
        
    <!-- Graph Visualization -->
        <div class="p-6">
          <div class="relative bg-white dark:bg-gray-800 border-2 border-gray-200 dark:border-gray-700 rounded-xl overflow-hidden">
            <div
              id="intelligence-graph"
              phx-hook="IntelligenceGraph"
              data-graph={Jason.encode!(@graph_data)}
              data-layout={@layout_type}
              data-zoom={@zoom_level}
              class="w-full"
              style="height: 600px;"
            >
              <!-- Graph will be rendered here by JavaScript hook -->
              <div class="flex items-center justify-center h-full">
                <div class="text-center">
                  <div class="animate-spin rounded-full h-16 w-16 border-b-2 border-blue-600 mx-auto mb-4"></div>
                  <p class="text-gray-600 dark:text-gray-400">Loading intelligence graph...</p>
                </div>
              </div>
            </div>
          </div>
        </div>
      </div>
      
    <!-- Selected Node Details -->
      <%= if @selected_node do %>
        <div class="bg-white dark:bg-gray-900 shadow-lg rounded-lg border border-gray-200 dark:border-gray-700">
          <div class="px-6 py-4 border-b border-gray-200 dark:border-gray-700">
            <h2 class="text-xl font-bold text-gray-900 dark:text-white flex items-center">
              <svg
                class="w-6 h-6 mr-2 text-blue-600"
                fill="none"
                viewBox="0 0 24 24"
                stroke="currentColor"
              >
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="M13 16h-1v-4h-1m1-4h.01M21 12a9 9 0 11-18 0 9 9 0 0118 0z"
                >
                </path>
              </svg>
              Node Details: {@selected_node.label}
            </h2>
          </div>
          <div class="p-6">
            <div class="grid grid-cols-1 md:grid-cols-2 gap-6">
              <div>
                <h3 class="text-sm font-medium text-gray-700 dark:text-gray-300 mb-2">Properties</h3>
                <dl class="space-y-2">
                  <div class="flex justify-between">
                    <dt class="text-sm text-gray-600 dark:text-gray-400">Type:</dt>
                    <dd class="text-sm font-medium text-gray-900 dark:text-white">
                      {@selected_node.type}
                    </dd>
                  </div>
                  <div class="flex justify-between">
                    <dt class="text-sm text-gray-600 dark:text-gray-400">Connections:</dt>
                    <dd class="text-sm font-medium text-gray-900 dark:text-white">
                      {@selected_node.connection_count}
                    </dd>
                  </div>
                  <div class="flex justify-between">
                    <dt class="text-sm text-gray-600 dark:text-gray-400">Trust Score:</dt>
                    <dd class="text-sm font-medium text-gray-900 dark:text-white">
                      {@selected_node.trust_score}%
                    </dd>
                  </div>
                </dl>
              </div>
              <div>
                <h3 class="text-sm font-medium text-gray-700 dark:text-gray-300 mb-2">
                  Intelligence Summary
                </h3>
                <p class="text-sm text-gray-600 dark:text-gray-400">
                  {@selected_node.description}
                </p>
              </div>
            </div>
          </div>
        </div>
      <% end %>
      
    <!-- Graph Statistics -->
      <div class="grid grid-cols-1 md:grid-cols-4 gap-6">
        <div class="bg-white dark:bg-gray-900 shadow-lg rounded-lg border border-gray-200 dark:border-gray-700 p-6">
          <div class="flex items-center justify-between mb-2">
            <h3 class="text-sm font-medium text-gray-700 dark:text-gray-300">Total Entities</h3>
            <svg class="w-5 h-5 text-blue-600" fill="currentColor" viewBox="0 0 20 20">
              <path d="M9 6a3 3 0 11-6 0 3 3 0 016 0zM17 6a3 3 0 11-6 0 3 3 0 016 0zM12.93 17c.046-.327.07-.66.07-1a6.97 6.97 0 00-1.5-4.33A5 5 0 0119 16v1h-6.07zM6 11a5 5 0 015 5v1H1v-1a5 5 0 015-5z">
              </path>
            </svg>
          </div>
          <p class="text-3xl font-bold text-gray-900 dark:text-white">{@stats.total_nodes}</p>
        </div>

        <div class="bg-white dark:bg-gray-900 shadow-lg rounded-lg border border-gray-200 dark:border-gray-700 p-6">
          <div class="flex items-center justify-between mb-2">
            <h3 class="text-sm font-medium text-gray-700 dark:text-gray-300">Connections</h3>
            <svg class="w-5 h-5 text-purple-600" fill="none" viewBox="0 0 24 24" stroke="currentColor">
              <path
                stroke-linecap="round"
                stroke-linejoin="round"
                stroke-width="2"
                d="M13.828 10.172a4 4 0 00-5.656 0l-4 4a4 4 0 105.656 5.656l1.102-1.101m-.758-4.899a4 4 0 005.656 0l4-4a4 4 0 00-5.656-5.656l-1.1 1.1"
              >
              </path>
            </svg>
          </div>
          <p class="text-3xl font-bold text-gray-900 dark:text-white">{@stats.total_edges}</p>
        </div>

        <div class="bg-white dark:bg-gray-900 shadow-lg rounded-lg border border-gray-200 dark:border-gray-700 p-6">
          <div class="flex items-center justify-between mb-2">
            <h3 class="text-sm font-medium text-gray-700 dark:text-gray-300">Clusters</h3>
            <svg class="w-5 h-5 text-green-600" fill="none" viewBox="0 0 24 24" stroke="currentColor">
              <path
                stroke-linecap="round"
                stroke-linejoin="round"
                stroke-width="2"
                d="M19 11H5m14 0a2 2 0 012 2v6a2 2 0 01-2 2H5a2 2 0 01-2-2v-6a2 2 0 012-2m14 0V9a2 2 0 00-2-2M5 11V9a2 2 0 012-2m0 0V5a2 2 0 012-2h6a2 2 0 012 2v2M7 7h10"
              >
              </path>
            </svg>
          </div>
          <p class="text-3xl font-bold text-gray-900 dark:text-white">{@stats.clusters}</p>
        </div>

        <div class="bg-white dark:bg-gray-900 shadow-lg rounded-lg border border-gray-200 dark:border-gray-700 p-6">
          <div class="flex items-center justify-between mb-2">
            <h3 class="text-sm font-medium text-gray-700 dark:text-gray-300">Avg. Degree</h3>
            <svg class="w-5 h-5 text-orange-600" fill="none" viewBox="0 0 24 24" stroke="currentColor">
              <path
                stroke-linecap="round"
                stroke-linejoin="round"
                stroke-width="2"
                d="M9 19v-6a2 2 0 00-2-2H5a2 2 0 00-2 2v6a2 2 0 002 2h2a2 2 0 002-2zm0 0V9a2 2 0 012-2h2a2 2 0 012 2v10m-6 0a2 2 0 002 2h2a2 2 0 002-2m0 0V5a2 2 0 012-2h2a2 2 0 012 2v14a2 2 0 01-2 2h-2a2 2 0 01-2-2z"
              >
              </path>
            </svg>
          </div>
          <p class="text-3xl font-bold text-gray-900 dark:text-white">
            {Float.round(@stats.avg_degree, 1)}
          </p>
        </div>
      </div>
    </div>
    """
  end

  # Private Functions

  defp load_graph_data do
    # Sample graph data - in production, this would come from the OSINT database
    %{
      nodes: [
        %{
          id: "1",
          label: "John Doe",
          type: "person",
          connection_count: 5,
          trust_score: 85,
          description: "Primary investigation target"
        },
        %{
          id: "2",
          label: "Acme Corp",
          type: "organization",
          connection_count: 8,
          trust_score: 72,
          description: "Technology company"
        },
        %{
          id: "3",
          label: "jane@example.com",
          type: "email",
          connection_count: 3,
          trust_score: 90,
          description: "Contact email"
        },
        %{
          id: "4",
          label: "example.com",
          type: "domain",
          connection_count: 6,
          trust_score: 78,
          description: "Corporate domain"
        },
        %{
          id: "5",
          label: "New York",
          type: "location",
          connection_count: 4,
          trust_score: 95,
          description: "Business location"
        },
        %{
          id: "6",
          label: "Jane Smith",
          type: "person",
          connection_count: 7,
          trust_score: 88,
          description: "Business partner"
        },
        %{
          id: "7",
          label: "Tech Startup Inc",
          type: "organization",
          connection_count: 5,
          trust_score: 65,
          description: "Startup company"
        },
        %{
          id: "8",
          label: "contact@startup.io",
          type: "email",
          connection_count: 2,
          trust_score: 82,
          description: "Startup contact"
        }
      ],
      edges: [
        %{from: "1", to: "2", label: "works_at", weight: 1.0},
        %{from: "1", to: "3", label: "uses_email", weight: 0.9},
        %{from: "2", to: "4", label: "owns_domain", weight: 1.0},
        %{from: "2", to: "5", label: "located_in", weight: 0.8},
        %{from: "1", to: "6", label: "knows", weight: 0.7},
        %{from: "6", to: "7", label: "works_at", weight: 1.0},
        %{from: "7", to: "8", label: "uses_email", weight: 0.9},
        %{from: "2", to: "7", label: "partners_with", weight: 0.6},
        %{from: "4", to: "5", label: "hosted_in", weight: 0.5}
      ]
    }
  end

  defp find_node(graph_data, node_id) do
    Enum.find(graph_data.nodes, fn node -> node.id == node_id end)
  end

  defp filter_graph_data(graph_data, "all"), do: graph_data

  defp filter_graph_data(graph_data, filter_type) do
    filtered_nodes = Enum.filter(graph_data.nodes, fn node -> node.type == filter_type end)
    node_ids = MapSet.new(filtered_nodes, & &1.id)

    filtered_edges =
      Enum.filter(graph_data.edges, fn edge ->
        MapSet.member?(node_ids, edge.from) and MapSet.member?(node_ids, edge.to)
      end)

    %{nodes: filtered_nodes, edges: filtered_edges}
  end

  defp calculate_stats(graph_data) do
    total_nodes = length(graph_data.nodes)
    total_edges = length(graph_data.edges)
    avg_degree = if total_nodes > 0, do: total_edges * 2 / total_nodes, else: 0.0

    %{
      total_nodes: total_nodes,
      total_edges: total_edges,
      clusters: estimate_clusters(graph_data),
      avg_degree: avg_degree
    }
  end

  defp estimate_clusters(_graph_data) do
    # Simplified cluster estimation - in production, use proper graph algorithms
    :rand.uniform(5) + 2
  end
end
