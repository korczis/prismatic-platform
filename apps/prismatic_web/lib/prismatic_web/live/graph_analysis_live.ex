defmodule PrismaticWeb.GraphAnalysisLive do
  @moduledoc """
  Graph Analysis Live - Interactive entity relationship analysis.

  Features:
  - Interactive entity relationship graph visualization
  - Pattern detection results display
  - Circular ownership detection
  - Connection strength analysis
  - Export capabilities for visualization tools
  - Real-time graph updates via PubSub

  Integrates with:
  - Prismatic.Graph.EntityGraph
  - Prismatic.Graph.PatternDetection
  """

  use PrismaticWeb, :live_view

  alias Phoenix.LiveView.Socket
  alias Prismatic.Graph.EntityGraph
  alias Prismatic.Investigations

  require Logger

  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    socket =
      socket
      |> assign(:page_title, "Graph Analysis")
      |> assign(:entities, [])
      |> assign(:relationships, [])
      |> assign(:selected_entity, nil)
      |> assign(:graph_data, %{nodes: [], edges: []})
      |> assign(:patterns, [])
      |> assign(:filter_entity_type, "all")
      |> assign(:filter_relationship_type, "all")
      |> assign(:min_confidence, 0.5)
      |> assign(:max_depth, 3)
      |> assign(:layout_type, "force")

    if connected?(socket) do
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "graph:updates")
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "graph:patterns")
    end

    {:ok, socket}
  end

  @spec handle_params(term(), term(), term()) :: term()
  def handle_params(%{"investigation_id" => inv_id} = params, _uri, socket) do
    socket =
      socket
      |> assign(:investigation_id, inv_id)
      |> load_investigation_graph(inv_id)
      |> apply_filters(params)

    {:noreply, socket}
  end

  @spec handle_params(term(), term(), term()) :: term()
  def handle_params(%{"entity_id" => entity_id} = params, _uri, socket) do
    socket =
      socket
      |> load_entity_graph(entity_id)
      |> apply_filters(params)

    {:noreply, socket}
  end

  @spec handle_params(term(), term(), term()) :: term()
  def handle_params(params, _uri, socket) do
    {:noreply, apply_filters(socket, params)}
  end

  # Real-time event handlers
  def handle_info({:graph_update, data}, socket) do
    socket =
      socket
      |> update_graph_data(data)
      |> push_event("graph-update", data)

    {:noreply, socket}
  end

  def handle_info({:pattern_detected, pattern}, socket) do
    socket =
      socket
      |> update(:patterns, fn patterns -> [pattern | patterns] end)
      |> put_flash(:info, "New pattern detected: #{pattern.type}")

    {:noreply, socket}
  end

  def handle_info(msg, socket) do
    Logger.debug("GraphAnalysisLive received unhandled message: #{inspect(msg)}")
    {:noreply, socket}
  end

  # Event handlers
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("select_entity", %{"entity_id" => _entity_id}, socket) do
    # Feature not yet implemented - graph entity selection requires backend integration
    {:noreply, put_flash(socket, :info, "Graph entity selection coming soon")}
  end

  @spec handle_event(String.t(), map(), Socket.t()) :: {:noreply, Socket.t()}
  def handle_event("find_path", %{"from" => from_id, "to" => to_id}, socket) do
    max_depth = socket.assigns.max_depth

    case EntityGraph.find_shortest_path(from_id, to_id, max_hops: max_depth) do
      {:ok, path} ->
        # Extract hops safely - path is a map returned from EntityGraph
        hops = Map.get(path, :hops, [])
        hop_count = length(hops)

        socket =
          socket
          |> put_flash(:info, "Path found with #{hop_count} hops")
          |> push_event("highlight-path", %{path: path})

        {:noreply, socket}

      {:error, :no_path} ->
        {:noreply, put_flash(socket, :info, "No path found within #{max_depth} hops")}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Error finding path: #{inspect(reason)}")}
    end
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("detect_patterns", _params, socket) do
    investigation_id = Map.get(socket.assigns, :investigation_id)

    Task.start(fn ->
      patterns = run_pattern_detection(investigation_id)

      Phoenix.PubSub.broadcast(
        Prismatic.PubSub,
        "graph:patterns",
        {:patterns_detected, patterns}
      )
    end)

    socket = put_flash(socket, :info, "Pattern detection started...")
    {:noreply, socket}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("export_graph", %{"format" => format}, socket) do
    # Feature not yet implemented - graph export requires backend integration
    {:noreply, put_flash(socket, :info, "Graph export to #{format} coming soon")}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("update_filters", params, socket) do
    socket =
      socket
      |> assign(:filter_entity_type, params["entity_type"] || "all")
      |> assign(:filter_relationship_type, params["relationship_type"] || "all")
      |> assign(:min_confidence, String.to_float(params["min_confidence"] || "0.5"))
      |> reload_graph()

    {:noreply, socket}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("change_layout", %{"layout" => layout}, socket) do
    socket =
      socket
      |> assign(:layout_type, layout)
      |> push_event("change-layout", %{layout: layout})

    {:noreply, socket}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("set_max_depth", %{"depth" => depth}, socket) do
    {:noreply, assign(socket, :max_depth, String.to_integer(depth))}
  end

  # Private functions
  defp load_investigation_graph(socket, inv_id) do
    case Investigations.get_investigation(inv_id) do
      {:ok, investigation} ->
        entities = list_investigation_entities(inv_id)
        relationships = list_investigation_relationships(inv_id)
        patterns = list_detected_patterns(inv_id)

        graph_data = build_graph_data(entities, relationships, socket.assigns)

        socket
        |> assign(:investigation, investigation)
        |> assign(:entities, entities)
        |> assign(:relationships, relationships)
        |> assign(:patterns, patterns)
        |> assign(:graph_data, graph_data)

      {:error, _} ->
        socket
        |> put_flash(:error, "Investigation not found")
        |> assign(:entities, [])
    end
  end

  defp load_entity_graph(socket, _entity_id) do
    # Feature not yet implemented - entity graph loading requires backend integration
    socket
    |> put_flash(:info, "Entity graph visualization coming soon")
    |> assign(:entities, [])
    |> assign(:relationships, [])
    |> assign(:graph_data, %{nodes: [], edges: []})
  end

  defp reload_graph(socket) do
    entities = socket.assigns.entities
    relationships = socket.assigns.relationships

    graph_data = build_graph_data(entities, relationships, socket.assigns)

    socket
    |> assign(:graph_data, graph_data)
    |> push_event("reload-graph", %{data: graph_data})
  end

  defp apply_filters(socket, params) do
    socket
    |> assign(:filter_entity_type, Map.get(params, "entity_type", "all"))
    |> assign(:filter_relationship_type, Map.get(params, "rel_type", "all"))
    |> assign(:min_confidence, String.to_float(Map.get(params, "min_conf", "0.5")))
  end

  defp build_graph_data(entities, relationships, assigns) do
    filtered_entities = filter_entities(entities, assigns)
    filtered_relationships = filter_relationships(relationships, assigns)

    nodes =
      Enum.map(filtered_entities, fn entity ->
        %{
          id: entity.id,
          label: entity.name || entity.id,
          type: entity.type,
          metadata: entity.metadata || %{}
        }
      end)

    edges =
      Enum.map(filtered_relationships, fn rel ->
        %{
          id: rel.id,
          source: rel.from_entity_id,
          target: rel.to_entity_id,
          type: rel.type,
          confidence: rel.confidence_score || 1.0,
          metadata: rel.metadata || %{}
        }
      end)

    %{nodes: nodes, edges: edges}
  end

  defp filter_entities(entities, %{filter_entity_type: "all"}), do: entities

  defp filter_entities(entities, %{filter_entity_type: type}) do
    Enum.filter(entities, &(&1.type == type))
  end

  defp filter_relationships(relationships, %{filter_relationship_type: "all", min_confidence: min_conf}) do
    Enum.filter(relationships, &((&1.confidence_score || 1.0) >= min_conf))
  end

  defp filter_relationships(relationships, %{filter_relationship_type: type, min_confidence: min_conf}) do
    Enum.filter(relationships, fn rel ->
      rel.type == type && (rel.confidence_score || 1.0) >= min_conf
    end)
  end

  defp update_graph_data(socket, _data) do
    reload_graph(socket)
  end

  # Graph data retrieval stubs - pending integration with KuzuDB Graph API
  defp list_investigation_entities(_inv_id), do: []
  defp list_investigation_relationships(_inv_id), do: []
  defp list_detected_patterns(_inv_id), do: []
  defp run_pattern_detection(_inv_id), do: []
end
