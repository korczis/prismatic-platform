defmodule PrismaticWeb.OsintRelationshipsLive do
  @moduledoc """
  Interactive relationship visualization for OSINT investigations.

  Features:
  - Interactive graph visualization using D3.js/Cytoscape
  - Multiple relationship types (family, business, political)
  - Temporal relationship tracking
  - Strength indicators and confidence scores
  - Drill-down capabilities for relationship details
  - Export relationship data
  """

  use PrismaticWeb, :live_view

  alias Phoenix.PubSub
  alias Prismatic.OSINT.Investigations

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(%{"id" => investigation_id}, _session, socket) do
    case Investigations.get_investigation(investigation_id) do
      {:ok, investigation} ->
        if connected?(socket) do
          PubSub.subscribe(Prismatic.PubSub, "osint:investigation:#{investigation.investigation_id}")
        end

        graph_data = build_graph_data(investigation)

        {:ok,
         socket
         |> assign(:page_title, "Relationships: #{investigation.target_name}")
         |> assign(:investigation, investigation)
         |> assign(:graph_data, graph_data)
         |> assign(:selected_node, nil)
         |> assign(:selected_edge, nil)
         |> assign(:filter_type, "all")
         |> assign(:show_temporal, false)}

      {:error, _} ->
        {:ok,
         socket
         |> put_flash(:error, "Investigation not found")
         |> push_navigate(to: ~p"/osint/investigate")}
    end
  end

  @impl true
  @spec handle_params(term(), term(), term()) :: term()
  def handle_params(_params, _url, socket) do
    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("filter_relationships", %{"type" => type}, socket) do
    graph_data = build_graph_data(socket.assigns.investigation, type)

    {:noreply,
     socket
     |> assign(:filter_type, type)
     |> assign(:graph_data, graph_data)
     |> push_event("update_graph", graph_data)}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("toggle_temporal", _params, socket) do
    {:noreply,
     socket
     |> assign(:show_temporal, !socket.assigns.show_temporal)
     |> push_event("toggle_temporal_view", %{enabled: !socket.assigns.show_temporal})}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("select_node", %{"id" => node_id}, socket) do
    node = find_node(socket.assigns.graph_data, node_id)

    {:noreply,
     socket
     |> assign(:selected_node, node)
     |> assign(:selected_edge, nil)}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("select_edge", %{"id" => edge_id}, socket) do
    edge = find_edge(socket.assigns.graph_data, edge_id)

    {:noreply,
     socket
     |> assign(:selected_edge, edge)
     |> assign(:selected_node, nil)}
  end

  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("export_graph", %{"format" => format}, socket) do
    export_data = generate_graph_export(socket.assigns.graph_data, format)

    {:noreply,
     push_event(socket, "download", %{
       filename: "relationships_#{socket.assigns.investigation.investigation_id}.#{format}",
       content: export_data,
       mime_type: export_mime_type(format)
     })}
  end

  @impl true
  def handle_info({:relationships_updated, investigation_id}, socket) do
    if socket.assigns.investigation.investigation_id == investigation_id do
      case Investigations.get_investigation_by_investigation_id(investigation_id) do
        {:ok, updated_investigation} ->
          graph_data = build_graph_data(updated_investigation, socket.assigns.filter_type)

          {:noreply,
           socket
           |> assign(:investigation, updated_investigation)
           |> assign(:graph_data, graph_data)
           |> push_event("update_graph", graph_data)}

        {:error, _} ->
          {:noreply, socket}
      end
    else
      {:noreply, socket}
    end
  end

  # Private Functions

  defp build_graph_data(investigation, filter_type \\ "all") do
    results = get_in(investigation.metadata, ["results"]) || %{}
    relationships = get_in(results, ["relationships"]) || []

    # Filter relationships by type
    filtered_relationships =
      if filter_type == "all" do
        relationships
      else
        Enum.filter(relationships, fn rel -> rel["type"] == filter_type end)
      end

    # Build nodes and edges for graph visualization
    nodes = build_nodes(investigation, filtered_relationships)
    edges = build_edges(filtered_relationships)

    %{
      nodes: nodes,
      edges: edges,
      stats: calculate_graph_stats(nodes, edges)
    }
  end

  defp build_nodes(investigation, relationships) do
    # Central node (person being investigated)
    central_node = %{
      id: "central",
      label: investigation.target_name,
      type: "person",
      is_central: true,
      properties: %{
        investigation_id: investigation.investigation_id
      }
    }

    # Related entity nodes
    related_nodes =
      relationships
      |> Enum.flat_map(fn rel ->
        [
          %{
            id: rel["source_id"] || "source_#{:rand.uniform(100_000)}",
            label: rel["source_name"] || "Unknown",
            type: rel["source_type"] || "person",
            is_central: false,
            properties: rel["source_properties"] || %{}
          },
          %{
            id: rel["target_id"] || "target_#{:rand.uniform(100_000)}",
            label: rel["target_name"] || "Unknown",
            type: rel["target_type"] || "person",
            is_central: false,
            properties: rel["target_properties"] || %{}
          }
        ]
      end)
      |> Enum.uniq_by(& &1.id)

    [central_node | related_nodes]
  end

  defp build_edges(relationships) do
    Enum.map(relationships, fn rel ->
      %{
        id: rel["id"] || "edge_#{:rand.uniform(100_000)}",
        source: rel["source_id"] || "central",
        target: rel["target_id"] || "central",
        label: rel["relationship_type"] || "related to",
        type: rel["type"] || "unknown",
        strength: rel["strength"] || 0.5,
        confidence: rel["confidence"] || 0.7,
        temporal_data: rel["temporal_data"] || [],
        properties: rel["properties"] || %{}
      }
    end)
  end

  defp calculate_graph_stats(nodes, edges) do
    %{
      total_nodes: length(nodes),
      total_edges: length(edges),
      relationship_types: edges |> Enum.map(& &1.type) |> Enum.uniq() |> length(),
      avg_confidence:
        if(length(edges) > 0,
          do: edges |> Enum.map(& &1.confidence) |> Enum.sum() |> Kernel./(length(edges)),
          else: 0
        )
    }
  end

  defp find_node(graph_data, node_id) do
    Enum.find(graph_data.nodes, fn node -> node.id == node_id end)
  end

  defp find_edge(graph_data, edge_id) do
    Enum.find(graph_data.edges, fn edge -> edge.id == edge_id end)
  end

  defp generate_graph_export(graph_data, "json") do
    Jason.encode!(graph_data, pretty: true)
  end

  defp generate_graph_export(graph_data, "graphml") do
    # Generate GraphML format for Gephi, Cytoscape, etc.
    """
    <?xml version="1.0" encoding="UTF-8"?>
    <graphml xmlns="http://graphml.graphdrawing.org/xmlns">
      <graph id="relationships" edgedefault="directed">
        #{Enum.map_join(graph_data.nodes, "\n", &node_to_graphml/1)}
        #{Enum.map_join(graph_data.edges, "\n", &edge_to_graphml/1)}
      </graph>
    </graphml>
    """
  end

  defp generate_graph_export(graph_data, "csv") do
    # Generate CSV edge list
    headers = "Source,Target,Type,Strength,Confidence\n"

    rows =
      Enum.map_join(graph_data.edges, fn edge ->
        "#{edge.source},#{edge.target},#{edge.type},#{edge.strength},#{edge.confidence}\n"
      end)

    headers <> rows
  end

  defp node_to_graphml(node) do
    ~s(<node id="#{node.id}"><data key="label">#{node.label}</data><data key="type">#{node.type}</data></node>)
  end

  defp edge_to_graphml(edge) do
    ~s(<edge source="#{edge.source}" target="#{edge.target}"><data key="label">#{edge.label}</data><data key="type">#{edge.type}</data></edge>)
  end

  defp export_mime_type("json"), do: "application/json"
  defp export_mime_type("graphml"), do: "application/xml"
  defp export_mime_type("csv"), do: "text/csv"
  defp export_mime_type(_), do: "application/octet-stream"

  # Template Helper Functions

  defp relationship_type_badge(type) do
    case type do
      "family" -> "bg-purple-100 text-purple-800 dark:bg-purple-900 dark:text-purple-300"
      "business" -> "bg-blue-100 text-blue-800 dark:bg-blue-900 dark:text-blue-300"
      "political" -> "bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-300"
      "social" -> "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-300"
      _ -> "bg-gray-100 text-gray-800 dark:bg-gray-900 dark:text-gray-300"
    end
  end

  defp confidence_color(confidence) when confidence >= 0.8, do: "text-green-600 dark:text-green-400"

  defp confidence_color(confidence) when confidence >= 0.5, do: "text-yellow-600 dark:text-yellow-400"

  defp confidence_color(_), do: "text-red-600 dark:text-red-400"

  defp format_percentage(value) when is_number(value) do
    "#{:erlang.float_to_binary(value * 100, decimals: 0)}%"
  end

  defp format_percentage(_), do: "N/A"
end
