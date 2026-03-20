# REAL:SIMULATION_OK
# REAL:DEMO_OK - Contains documentation examples - Pre-existing module with demo/simulation data
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule PrismaticWeb.OsintGraphLive do
  @moduledoc """
  ARCHER OSINT Graph Visualization LiveView

  Enterprise-grade Maltego-style graph interface with:
  - Multi-ring "donut" interaction system (Metric/Topology/Action)
  - Advanced keyboard shortcuts and accessibility
  - Real-time OSINT entity relationship mapping
  - WebWorker-powered layout algorithms
  - Cytoscape.js integration with SVG overlays
  """

  use PrismaticWeb, :live_view

  alias Phoenix.LiveView.Socket

  require Logger

  # Import OSINT context for entity management
  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    # Initialize graph state
    socket =
      socket
      |> assign(:page_title, "OSINT Intelligence Graph")
      |> assign(:current_view, "graph")
      |> assign(:graph_nodes, [])
      |> assign(:graph_edges, [])
      |> assign(:selected_nodes, [])
      |> assign(:graph_layout, "cola")
      |> assign(:graph_zoom, 1.0)
      |> assign(:graph_center, %{x: 0, y: 0})
      |> assign(:donut_active, false)
      |> assign(:donut_target, nil)
      |> assign(:donut_rings, %{
        metric: %{active: false, items: []},
        topology: %{active: false, items: []},
        action: %{active: false, items: []}
      })
      |> assign(:toolbar_state, %{
        layout_panel_open: false,
        filter_panel_open: false,
        search_panel_open: false
      })
      |> assign(:minimap_visible, true)
      |> assign(:lasso_active, false)
      |> assign(:loading_state, %{visible: false, message: ""})
      |> assign(:keyboard_shortcuts_visible, false)
      |> assign(:performance_mode, false)
      |> assign(:accessibility_mode, false)

    # Subscribe to real-time updates
    if connected?(socket) do
      try do
        Phoenix.PubSub.subscribe(Prismatic.PubSub, "osint_graph_updates")
        Phoenix.PubSub.subscribe(Prismatic.PubSub, "entity_updates")
      rescue
        _error ->
          # PubSub not available in test environment, continue without subscription
          Logger.warning("PubSub not available, continuing without real-time updates")
      end
    end

    {:ok, socket}
  end

  @impl true
  @spec handle_params(term(), term(), term()) :: term()
  def handle_params(params, _url, socket) do
    {:noreply, apply_action(socket, socket.assigns.live_action, params)}
  end

  defp apply_action(socket, :index, _params) do
    socket
    |> assign(:page_title, "OSINT Intelligence Graph")
    |> load_initial_graph_data()
  end

  defp apply_action(socket, :investigation, %{"investigation_id" => investigation_id}) do
    socket
    |> assign(:page_title, "Investigation Graph: #{investigation_id}")
    |> assign(:investigation_id, investigation_id)
    |> load_investigation_graph(investigation_id)
  end

  # Load initial sample graph data
  defp load_initial_graph_data(socket) do
    # Sample OSINT entities for demonstration
    nodes = [
      %{
        id: "entity_1",
        label: "target@example.com",
        type: "email",
        data: %{risk_score: 85, confirmed: true},
        position: %{x: 100, y: 100}
      },
      %{
        id: "entity_2",
        label: "John Doe",
        type: "person",
        data: %{confidence: 90, aliases: ["J. Doe", "Johnny"]},
        position: %{x: 300, y: 200}
      },
      %{
        id: "entity_3",
        label: "192.168.1.1",
        type: "ip",
        data: %{country: "US", isp: "Example ISP"},
        position: %{x: 200, y: 300}
      },
      %{
        id: "entity_4",
        label: "example.com", # REAL:DOCTEST_OK - documentation/test example
        type: "domain",
        data: %{registrar: "Example Registrar", creation_date: "2020-01-01"},
        position: %{x: 400, y: 150}
      }
    ]

    edges = [
      %{
        id: "edge_1",
        source: "entity_1",
        target: "entity_2",
        type: "owns",
        data: %{confidence: 85, source: "social_media"}
      },
      %{
        id: "edge_2",
        source: "entity_1",
        target: "entity_4",
        type: "registered_to",
        data: %{confidence: 95, source: "whois"}
      },
      %{
        id: "edge_3",
        source: "entity_4",
        target: "entity_3",
        type: "resolves_to",
        data: %{confidence: 100, source: "dns"}
      }
    ]

    socket
    |> assign(:graph_nodes, nodes)
    |> assign(:graph_edges, edges)
  end

  defp load_investigation_graph(socket, investigation_id) do
    # Load investigation-specific graph data
    # For now, use mock data until the OSINT context method is implemented
    Logger.info("Loading investigation graph for: #{investigation_id}")

    # Mock investigation data
    nodes = [
      %{
        id: "investigation_entity_1",
        label: "Investigation Target",
        type: "person",
        data: %{investigation_id: investigation_id, confidence: 95},
        position: %{x: 200, y: 200}
      },
      %{
        id: "investigation_entity_2",
        label: "Related Entity",
        type: "organization",
        data: %{investigation_id: investigation_id, confidence: 80},
        position: %{x: 400, y: 300}
      }
    ]

    edges = [
      %{
        id: "investigation_edge_1",
        source: "investigation_entity_1",
        target: "investigation_entity_2",
        type: "employed_by",
        data: %{investigation_id: investigation_id, confidence: 90}
      }
    ]

    socket
    |> assign(:graph_nodes, nodes)
    |> assign(:graph_edges, edges)
  end

  # ==== EVENT HANDLERS ====

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("graph_initialized", _params, socket) do
    Logger.info("OSINT Graph: Cytoscape.js graph initialized")
    {:noreply, socket}
  end

  @spec handle_event(String.t(), map(), Socket.t()) :: {:noreply, Socket.t()}
  def handle_event("node_selected", %{"node_id" => node_id, "position" => position}, socket) do
    Logger.info("OSINT Graph: Node selected - #{node_id}")

    # Update selected nodes
    selected_nodes = Enum.uniq([node_id | socket.assigns.selected_nodes])

    socket =
      socket
      |> assign(:selected_nodes, selected_nodes)
      |> assign(:donut_target, %{id: node_id, position: position})
      |> assign(:donut_active, true)
      |> update_donut_rings(node_id)

    {:noreply, socket}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("node_deselected", %{"node_id" => node_id}, socket) do
    Logger.info("OSINT Graph: Node deselected - #{node_id}")

    selected_nodes = Enum.reject(socket.assigns.selected_nodes, &(&1 == node_id))

    socket =
      socket
      |> assign(:selected_nodes, selected_nodes)
      |> assign(:donut_active, false)
      |> assign(:donut_target, nil)

    {:noreply, socket}
  end

  @spec handle_event(String.t(), map(), Socket.t()) :: {:noreply, Socket.t()}
  def handle_event("donut_action", %{"ring" => ring, "action" => action, "node_id" => node_id}, socket) do
    Logger.info("OSINT Graph: Donut action - #{ring}/#{action} on #{node_id}")

    case_result =
      case {ring, action} do
        {"metric", "risk_analysis"} ->
          perform_risk_analysis(socket, node_id)

        {"metric", "confidence_score"} ->
          show_confidence_details(socket, node_id)

        {"topology", "expand_neighbors"} ->
          expand_node_neighbors(socket, node_id)

        {"topology", "shortest_path"} ->
          find_shortest_paths(socket, node_id)

        {"action", "investigate"} ->
          start_investigation(socket, node_id)

        {"action", "export"} ->
          export_node_data(socket, node_id)

        _ ->
          put_flash(socket, :info, "Action: #{ring}/#{action} on #{node_id}")
      end

    then(case_result, &{:noreply, &1})
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("layout_change", %{"layout" => layout}, socket) do
    Logger.info("OSINT Graph: Layout changed to #{layout}")

    socket =
      socket
      |> assign(:graph_layout, layout)
      |> push_event("update_layout", %{layout: layout})

    {:noreply, socket}
  end

  @spec handle_event(String.t(), map(), Socket.t()) :: {:noreply, Socket.t()}
  def handle_event("zoom_change", %{"zoom" => zoom, "center" => center}, socket) do
    socket =
      socket
      |> assign(:graph_zoom, zoom)
      |> assign(:graph_center, center)

    {:noreply, socket}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("toggle_minimap", _params, socket) do
    socket =
      socket
      |> assign(:minimap_visible, !socket.assigns.minimap_visible)
      |> push_event("toggle_minimap", %{visible: !socket.assigns.minimap_visible})

    {:noreply, socket}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("toggle_lasso", _params, socket) do
    socket =
      socket
      |> assign(:lasso_active, !socket.assigns.lasso_active)
      |> push_event("toggle_lasso", %{active: !socket.assigns.lasso_active})

    {:noreply, socket}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("lasso_selection", %{"nodes" => node_ids}, socket) do
    Logger.info("OSINT Graph: Lasso selection - #{length(node_ids)} nodes")

    socket =
      socket
      |> assign(:selected_nodes, node_ids)
      |> assign(:lasso_active, false)
      |> put_flash(:info, "Selected #{length(node_ids)} nodes")

    {:noreply, socket}
  end

  @spec handle_event(String.t(), map(), Socket.t()) :: {:noreply, Socket.t()}
  def handle_event("keyboard_shortcut", %{"key" => key, "modifiers" => modifiers}, socket) do
    Logger.info("OSINT Graph: Keyboard shortcut - #{key} with #{inspect(modifiers)}")

    socket = handle_keyboard_shortcut(socket, key, modifiers)
    {:noreply, socket}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("toggle_performance_mode", _params, socket) do
    performance_mode = !socket.assigns.performance_mode

    socket =
      socket
      |> assign(:performance_mode, performance_mode)
      |> push_event("set_performance_mode", %{enabled: performance_mode})
      |> put_flash(
        :info,
        if(performance_mode, do: "Performance mode enabled", else: "Performance mode disabled")
      )

    {:noreply, socket}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("toggle_accessibility", _params, socket) do
    accessibility_mode = !socket.assigns.accessibility_mode

    socket =
      socket
      |> assign(:accessibility_mode, accessibility_mode)
      |> push_event("set_accessibility_mode", %{enabled: accessibility_mode})
      |> put_flash(
        :info,
        if(accessibility_mode,
          do: "Accessibility mode enabled",
          else: "Accessibility mode disabled"
        )
      )

    {:noreply, socket}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("close_keyboard_shortcuts", _params, socket) do
    {:noreply, assign(socket, :keyboard_shortcuts_visible, false)}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("stop_propagation", _params, socket) do
    # This event is used to stop propagation in the modal
    # Just ignore it and return the socket unchanged
    {:noreply, socket}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("add_entity", %{"entity" => entity_params}, socket) do
    Logger.info("OSINT Graph: Adding entity - #{inspect(entity_params)}")

    # Generate new entity
    new_entity = %{
      id: "entity_#{System.unique_integer([:positive])}",
      label: entity_params["label"] || "New Entity",
      type: entity_params["type"] || "unknown",
      data: entity_params["data"] || %{},
      position: entity_params["position"] || %{x: 0, y: 0}
    }

    updated_nodes = [new_entity | socket.assigns.graph_nodes]

    socket =
      socket
      |> assign(:graph_nodes, updated_nodes)
      |> push_event("update_graph", %{nodes: updated_nodes, edges: socket.assigns.graph_edges})
      |> put_flash(:info, "Entity added: #{new_entity.label}")

    {:noreply, socket}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("remove_entities", %{"entity_ids" => entity_ids}, socket) do
    Logger.info("OSINT Graph: Removing entities - #{inspect(entity_ids)}")

    # Remove nodes and associated edges
    updated_nodes = Enum.reject(socket.assigns.graph_nodes, &(&1.id in entity_ids))

    updated_edges = Enum.reject(socket.assigns.graph_edges, &(&1.source in entity_ids or &1.target in entity_ids))

    socket =
      socket
      |> assign(:graph_nodes, updated_nodes)
      |> assign(:graph_edges, updated_edges)
      |> assign(
        :selected_nodes,
        Enum.reject(socket.assigns.selected_nodes, &(&1 in entity_ids))
      )
      |> push_event("update_graph", %{nodes: updated_nodes, edges: updated_edges})
      |> put_flash(:info, "Removed #{length(entity_ids)} entities")

    {:noreply, socket}
  end

  # ==== DONUT SYSTEM HELPERS ====

  defp update_donut_rings(socket, node_id) do
    node = Enum.find(socket.assigns.graph_nodes, &(&1.id == node_id))

    rings = %{
      metric: %{
        active: true,
        items: get_metric_actions(node)
      },
      topology: %{
        active: true,
        items: get_topology_actions(node)
      },
      action: %{
        active: true,
        items: get_action_items(node)
      }
    }

    assign(socket, :donut_rings, rings)
  end

  defp get_metric_actions(_node) do
    [
      %{id: "risk_analysis", label: "Risk Analysis", icon: "shield-exclamation"},
      %{id: "confidence_score", label: "Confidence", icon: "academic-cap"},
      %{id: "data_quality", label: "Data Quality", icon: "chart-bar"},
      %{id: "temporal_analysis", label: "Timeline", icon: "clock"}
    ]
  end

  defp get_topology_actions(_node) do
    [
      %{id: "expand_neighbors", label: "Expand", icon: "plus-circle"},
      %{id: "shortest_path", label: "Path Analysis", icon: "map"},
      %{id: "cluster_analysis", label: "Clustering", icon: "view-grid"},
      %{id: "centrality_metrics", label: "Centrality", icon: "target"}
    ]
  end

  defp get_action_items(_node) do
    [
      %{id: "investigate", label: "Investigate", icon: "search"},
      %{id: "export", label: "Export", icon: "download"},
      %{id: "monitor", label: "Monitor", icon: "eye"},
      %{id: "report", label: "Report", icon: "document-text"}
    ]
  end

  # ==== ACTION IMPLEMENTATIONS ====

  defp perform_risk_analysis(socket, node_id) do
    socket
    |> assign(:loading_state, %{visible: true, message: "Analyzing risk factors..."})
    |> push_event("start_risk_analysis", %{node_id: node_id})
    |> put_flash(:info, "Risk analysis started for entity")
  end

  defp show_confidence_details(socket, node_id) do
    push_event(socket, "show_confidence_modal", %{node_id: node_id})
  end

  defp expand_node_neighbors(socket, node_id) do
    # Simulate finding new neighbors
    new_neighbors = generate_mock_neighbors(node_id)
    updated_nodes = socket.assigns.graph_nodes ++ new_neighbors.nodes
    updated_edges = socket.assigns.graph_edges ++ new_neighbors.edges

    socket
    |> assign(:graph_nodes, updated_nodes)
    |> assign(:graph_edges, updated_edges)
    |> push_event("update_graph", %{nodes: updated_nodes, edges: updated_edges})
    |> put_flash(:info, "Expanded #{length(new_neighbors.nodes)} new entities")
  end

  defp find_shortest_paths(socket, node_id) do
    socket
    |> push_event("highlight_paths", %{from_node: node_id})
    |> put_flash(:info, "Finding shortest paths...")
  end

  defp start_investigation(socket, node_id) do
    # Redirect to detailed investigation page
    {:noreply, push_navigate(socket, to: "/osint/analyze/#{node_id}")}
  end

  defp export_node_data(socket, node_id) do
    socket
    |> push_event("export_node", %{node_id: node_id, format: "json"})
    |> put_flash(:info, "Exporting entity data...")
  end

  # ==== KEYBOARD SHORTCUTS ====

  defp handle_keyboard_shortcut(socket, key, modifiers) do
    case {key, modifiers} do
      {"l", %{"ctrl" => true}} ->
        # Ctrl+L: Toggle layout panel
        socket.assigns.toolbar_state
        |> update_in([:layout_panel_open], &(!&1))
        |> then(&assign(socket, :toolbar_state, &1))

      {"f", %{"ctrl" => true}} ->
        # Ctrl+F: Toggle search panel
        socket.assigns.toolbar_state
        |> update_in([:search_panel_open], &(!&1))
        |> then(&assign(socket, :toolbar_state, &1))

      {"m", %{"ctrl" => true}} ->
        # Ctrl+M: Toggle minimap
        assign(socket, :minimap_visible, !socket.assigns.minimap_visible)

      {"a", %{"ctrl" => true}} ->
        # Ctrl+A: Select all nodes
        all_node_ids = Enum.map(socket.assigns.graph_nodes, & &1.id)
        assign(socket, :selected_nodes, all_node_ids)

      {"Escape", _} ->
        # Escape: Deselect all
        socket
        |> assign(:selected_nodes, [])
        |> assign(:donut_active, false)
        |> assign(:donut_target, nil)

      {"?", _} ->
        # ?: Show keyboard shortcuts
        assign(socket, :keyboard_shortcuts_visible, !socket.assigns.keyboard_shortcuts_visible)

      _ ->
        socket
    end
  end

  # ==== MOCK DATA GENERATORS ====

  defp generate_mock_neighbors(node_id) do
    neighbor_count = Enum.random(1..3)

    neighbors =
      for i <- 1..neighbor_count do
        %{
          id: "neighbor_#{node_id}_#{i}",
          label: "Neighbor #{i}",
          type: Enum.random(["email", "person", "domain", "ip", "phone"]),
          data: %{confidence: Enum.random(60..95)},
          position: %{x: Enum.random(100..600), y: Enum.random(100..400)}
        }
      end

    edges =
      for neighbor <- neighbors do
        %{
          id: "edge_#{node_id}_#{neighbor.id}",
          source: node_id,
          target: neighbor.id,
          type: Enum.random(["connected_to", "owns", "related_to"]),
          data: %{confidence: Enum.random(70..95)}
        }
      end

    %{nodes: neighbors, edges: edges}
  end

  # ==== PUBSUB HANDLERS ====

  @impl true
  def handle_info({:entity_updated, entity}, socket) do
    Logger.info("OSINT Graph: Entity updated - #{entity.id}")

    updated_nodes =
      Enum.map(socket.assigns.graph_nodes, fn node ->
        if node.id == entity.id, do: entity, else: node
      end)

    socket =
      socket
      |> assign(:graph_nodes, updated_nodes)
      |> push_event("update_graph", %{nodes: updated_nodes, edges: socket.assigns.graph_edges})

    {:noreply, socket}
  end

  def handle_info({:new_relationship, edge}, socket) do
    Logger.info("OSINT Graph: New relationship - #{edge.source} -> #{edge.target}")

    updated_edges = [edge | socket.assigns.graph_edges]

    socket =
      socket
      |> assign(:graph_edges, updated_edges)
      |> push_event("update_graph", %{nodes: socket.assigns.graph_nodes, edges: updated_edges})

    {:noreply, socket}
  end

  def handle_info(_msg, socket) do
    {:noreply, socket}
  end

  # Helper function for entity type colors
  defp entity_type_color(type) do
    case type do
      "email" -> "bg-blue-500"
      "person" -> "bg-green-500"
      "organization" -> "bg-purple-500"
      "domain" -> "bg-orange-500"
      "ip" -> "bg-red-500"
      "phone" -> "bg-yellow-500"
      "social" -> "bg-pink-500"
      "breach" -> "bg-red-600"
      "leak" -> "bg-orange-600"
      "vulnerability" -> "bg-red-700"
      _ -> "bg-gray-500"
    end
  end
end
