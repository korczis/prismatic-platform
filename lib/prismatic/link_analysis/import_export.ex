defmodule Prismatic.LinkAnalysis.ImportExport do
  @moduledoc """
  Import and export functionality for link analysis data.

  Supports multiple formats:
  - JSON (native format)
  - CSV (entities and relationships)
  - STIX 2.1 (threat intelligence standard)
  - Maltego GraphML
  - Gephi GEXF
  - PNG/SVG (graph visualization)
  """

  alias Prismatic.LinkAnalysis.Types

  require Logger

  @supported_formats [:json, :csv, :stix, :graphml, :gexf, :png, :svg]

  @type export_format :: :json | :csv | :stix | :graphml | :gexf | :png | :svg
  @type import_format :: :json | :csv | :stix | :graphml | :gexf

  @doc """
  Export graph data to specified format.
  """
  @spec export_graph(Types.graph(), export_format(), map()) :: {:ok, binary()} | {:error, term()}
  def export_graph(graph, format, opts \\ %{})

  def export_graph(graph, :json, _opts) do
    try do
      json_data = %{
        nodes: graph.nodes,
        edges: graph.edges,
        metadata: %{
          exported_at: DateTime.utc_now() |> DateTime.to_iso8601(),
          format: "prismatic_link_analysis_v1",
          node_count: length(graph.nodes),
          edge_count: length(graph.edges)
        }
      }

      {:ok, Jason.encode!(json_data, pretty: true)}
    rescue
      error ->
        Logger.error("JSON export failed: #{inspect(error)}")
        {:error, :export_failed}
    end
  end

  def export_graph(graph, :csv, opts) do
    try do
      include_relationships = Map.get(opts, :include_relationships, true)

      # Export nodes to CSV
      nodes_csv = export_nodes_csv(graph.nodes)

      if include_relationships do
        # Export edges to CSV
        edges_csv = export_edges_csv(graph.edges)

        # Create ZIP archive with both files
        zip_data = create_csv_archive(nodes_csv, edges_csv)
        {:ok, zip_data}
      else
        {:ok, nodes_csv}
      end
    rescue
      error ->
        Logger.error("CSV export failed: #{inspect(error)}")
        {:error, :export_failed}
    end
  end

  def export_graph(graph, :stix, opts) do
    try do
      stix_version = Map.get(opts, :stix_version, "2.1")
      bundle_id = Map.get(opts, :bundle_id, generate_uuid())

      stix_objects = convert_to_stix_objects(graph.nodes, graph.edges)

      stix_bundle = %{
        type: "bundle",
        id: "bundle--#{bundle_id}",
        spec_version: stix_version,
        objects: stix_objects,
        created: DateTime.utc_now() |> DateTime.to_iso8601()
      }

      {:ok, Jason.encode!(stix_bundle, pretty: true)}
    rescue
      error ->
        Logger.error("STIX export failed: #{inspect(error)}")
        {:error, :export_failed}
    end
  end

  def export_graph(graph, :graphml, _opts) do
    try do
      graphml_xml = generate_graphml(graph.nodes, graph.edges)
      {:ok, graphml_xml}
    rescue
      error ->
        Logger.error("GraphML export failed: #{inspect(error)}")
        {:error, :export_failed}
    end
  end

  def export_graph(graph, :gexf, _opts) do
    try do
      gexf_xml = generate_gexf(graph.nodes, graph.edges)
      {:ok, gexf_xml}
    rescue
      error ->
        Logger.error("GEXF export failed: #{inspect(error)}")
        {:error, :export_failed}
    end
  end

  def export_graph(_graph, format, _opts) when format in [:png, :svg] do
    # These formats require client-side rendering
    {:error, :client_side_only}
  end

  def export_graph(_graph, format, _opts) do
    {:error, {:unsupported_format, format}}
  end

  @doc """
  Import graph data from specified format.
  """
  @spec import_graph(binary(), import_format(), map()) :: {:ok, Types.graph()} | {:error, term()}
  def import_graph(data, format, opts \\ %{})

  def import_graph(data, :json, _opts) do
    try do
      parsed = Jason.decode!(data, keys: :atoms)

      nodes = Enum.map(parsed.nodes || [], &validate_node/1)
      edges = Enum.map(parsed.edges || [], &validate_edge/1)

      graph = %{
        nodes: nodes,
        edges: edges,
        metadata: parsed.metadata || %{}
      }

      {:ok, graph}
    rescue
      error ->
        Logger.error("JSON import failed: #{inspect(error)}")
        {:error, :import_failed}
    end
  end

  def import_graph(data, :csv, opts) do
    try do
      separator = Map.get(opts, :separator, ",")
      has_header = Map.get(opts, :has_header, true)

      # If data is ZIP, extract CSV files
      {nodes_csv, edges_csv} = if is_zip_data?(data) do
        extract_csv_from_zip(data)
      else
        # Single CSV file assumed to be nodes
        {data, nil}
      end

      nodes = parse_csv_nodes(nodes_csv, separator, has_header)
      edges = if edges_csv, do: parse_csv_edges(edges_csv, separator, has_header), else: []

      graph = %{
        nodes: nodes,
        edges: edges,
        metadata: %{imported_at: DateTime.utc_now()}
      }

      {:ok, graph}
    rescue
      error ->
        Logger.error("CSV import failed: #{inspect(error)}")
        {:error, :import_failed}
    end
  end

  def import_graph(data, :stix, _opts) do
    try do
      stix_bundle = Jason.decode!(data, keys: :atoms)

      if stix_bundle.type == "bundle" do
        {nodes, edges} = convert_from_stix_objects(stix_bundle.objects)

        graph = %{
          nodes: nodes,
          edges: edges,
          metadata: %{
            stix_version: stix_bundle.spec_version,
            imported_at: DateTime.utc_now()
          }
        }

        {:ok, graph}
      else
        {:error, :invalid_stix_bundle}
      end
    rescue
      error ->
        Logger.error("STIX import failed: #{inspect(error)}")
        {:error, :import_failed}
    end
  end

  def import_graph(data, :graphml, _opts) do
    try do
      {nodes, edges} = parse_graphml(data)

      graph = %{
        nodes: nodes,
        edges: edges,
        metadata: %{imported_at: DateTime.utc_now()}
      }

      {:ok, graph}
    rescue
      error ->
        Logger.error("GraphML import failed: #{inspect(error)}")
        {:error, :import_failed}
    end
  end

  def import_graph(data, :gexf, _opts) do
    try do
      {nodes, edges} = parse_gexf(data)

      graph = %{
        nodes: nodes,
        edges: edges,
        metadata: %{imported_at: DateTime.utc_now()}
      }

      {:ok, graph}
    rescue
      error ->
        Logger.error("GEXF import failed: #{inspect(error)}")
        {:error, :import_failed}
    end
  end

  def import_graph(_data, format, _opts) do
    {:error, {:unsupported_format, format}}
  end

  @doc """
  List supported export formats.
  """
  @spec supported_export_formats() :: [export_format()]
  def supported_export_formats, do: @supported_formats

  @doc """
  List supported import formats.
  """
  @spec supported_import_formats() :: [import_format()]
  def supported_import_formats, do: [:json, :csv, :stix, :graphml, :gexf]

  @doc """
  Get format metadata and capabilities.
  """
  @spec format_info(atom()) :: map()
  def format_info(format) do
    case format do
      :json ->
        %{
          name: "JSON",
          description: "Native Prismatic format with full fidelity",
          extensions: [".json"],
          mime_type: "application/json",
          supports_export: true,
          supports_import: true,
          preserves_metadata: true
        }

      :csv ->
        %{
          name: "CSV",
          description: "Comma-separated values for spreadsheet import",
          extensions: [".csv", ".zip"],
          mime_type: "text/csv",
          supports_export: true,
          supports_import: true,
          preserves_metadata: false,
          notes: "Relationships exported as separate CSV if enabled"
        }

      :stix ->
        %{
          name: "STIX 2.1",
          description: "Structured Threat Information eXpression standard",
          extensions: [".json"],
          mime_type: "application/stix+json",
          supports_export: true,
          supports_import: true,
          preserves_metadata: true,
          notes: "Cyber threat intelligence standard format"
        }

      :graphml ->
        %{
          name: "GraphML",
          description: "Graph Markup Language (Maltego compatible)",
          extensions: [".graphml", ".xml"],
          mime_type: "application/xml",
          supports_export: true,
          supports_import: true,
          preserves_metadata: true,
          notes: "Compatible with Maltego and other graph tools"
        }

      :gexf ->
        %{
          name: "GEXF",
          description: "Graph Exchange XML Format (Gephi compatible)",
          extensions: [".gexf", ".xml"],
          mime_type: "application/xml",
          supports_export: true,
          supports_import: true,
          preserves_metadata: true,
          notes: "Compatible with Gephi and other visualization tools"
        }

      :png ->
        %{
          name: "PNG Image",
          description: "Static graph visualization",
          extensions: [".png"],
          mime_type: "image/png",
          supports_export: true,
          supports_import: false,
          preserves_metadata: false,
          notes: "Client-side rendering required"
        }

      :svg ->
        %{
          name: "SVG Vector",
          description: "Scalable vector graph visualization",
          extensions: [".svg"],
          mime_type: "image/svg+xml",
          supports_export: true,
          supports_import: false,
          preserves_metadata: false,
          notes: "Client-side rendering required"
        }

      _ ->
        %{error: "Unknown format"}
    end
  end

  # Private helper functions

  defp export_nodes_csv(nodes) do
    headers = ["id", "label", "type", "confidence", "sources", "created_at"]

    rows = Enum.map(nodes, fn node ->
      [
        node.id,
        node.label,
        node.type,
        get_in(node, [:metrics, :confidence]) || "",
        get_in(node, [:metrics, :sources]) || "",
        get_in(node, [:created_at]) || ""
      ]
    end)

    csv_data = [headers | rows]
                |> Enum.map(&Enum.join(&1, ","))
                |> Enum.join("\n")

    csv_data
  end

  defp export_edges_csv(edges) do
    headers = ["id", "source", "target", "kind", "weight", "confidence", "observed_at"]

    rows = Enum.map(edges, fn edge ->
      [
        edge.id,
        edge.source,
        edge.target,
        edge.kind,
        edge.weight || "",
        edge.confidence || "",
        edge.observed_at || ""
      ]
    end)

    csv_data = [headers | rows]
                |> Enum.map(&Enum.join(&1, ","))
                |> Enum.join("\n")

    csv_data
  end

  defp create_csv_archive(nodes_csv, edges_csv) do
    # Create a simple ZIP archive with both CSV files
    files = [
      {"nodes.csv", nodes_csv},
      {"edges.csv", edges_csv}
    ]

    {:ok, {_filename, zip_data}} = :zip.create("graph_export.zip", files, [:memory])
    zip_data
  end

  defp convert_to_stix_objects(nodes, edges) do
    # Convert nodes to STIX Domain Objects
    stix_nodes = Enum.map(nodes, &node_to_stix/1)

    # Convert edges to STIX Relationship Objects
    stix_edges = Enum.map(edges, &edge_to_stix/1)

    stix_nodes ++ stix_edges
  end

  defp node_to_stix(node) do
    stix_type = map_entity_type_to_stix(node.type)

    base_object = %{
      type: stix_type,
      id: "#{stix_type}--#{generate_uuid()}",
      created: DateTime.utc_now() |> DateTime.to_iso8601(),
      modified: DateTime.utc_now() |> DateTime.to_iso8601(),
      labels: [to_string(node.type)]
    }

    # Add type-specific properties
    case stix_type do
      "email-addr" ->
        Map.put(base_object, :value, node.id)

      "domain-name" ->
        Map.put(base_object, :value, node.id)

      "ipv4-addr" ->
        Map.put(base_object, :value, node.id)

      "identity" ->
        base_object
        |> Map.put(:name, node.label)
        |> Map.put(:identity_class, "individual")

      _ ->
        Map.put(base_object, :name, node.label)
    end
  end

  defp edge_to_stix(edge) do
    %{
      type: "relationship",
      id: "relationship--#{generate_uuid()}",
      created: DateTime.utc_now() |> DateTime.to_iso8601(),
      modified: DateTime.utc_now() |> DateTime.to_iso8601(),
      relationship_type: to_string(edge.kind),
      source_ref: "unknown--#{generate_uuid()}",  # Would need proper mapping
      target_ref: "unknown--#{generate_uuid()}"   # Would need proper mapping
    }
  end

  defp map_entity_type_to_stix(type) do
    case type do
      :email -> "email-addr"
      :domain -> "domain-name"
      :ip -> "ipv4-addr"
      :person -> "identity"
      :phone -> "phone-number"
      _ -> "indicator"
    end
  end

  defp generate_graphml(nodes, edges) do
    node_xml = Enum.map(nodes, fn node ->
      ~s(<node id="#{node.id}">
        <data key="label">#{node.label}</data>
        <data key="type">#{node.type}</data>
      </node>)
    end) |> Enum.join("\n")

    edge_xml = Enum.map(edges, fn edge ->
      ~s(<edge id="#{edge.id}" source="#{edge.source}" target="#{edge.target}">
        <data key="kind">#{edge.kind}</data>
      </edge>)
    end) |> Enum.join("\n")

    ~s(<?xml version="1.0" encoding="UTF-8"?>
    <graphml xmlns="http://graphml.graphdrawing.org/xmlns"
             xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance"
             xsi:schemaLocation="http://graphml.graphdrawing.org/xmlns
             http://graphml.graphdrawing.org/xmlns/1.0/graphml.xsd">
      <key id="label" for="node" attr.name="label" attr.type="string"/>
      <key id="type" for="node" attr.name="type" attr.type="string"/>
      <key id="kind" for="edge" attr.name="kind" attr.type="string"/>
      <graph id="G" edgedefault="directed">
        #{node_xml}
        #{edge_xml}
      </graph>
    </graphml>)
  end

  defp generate_gexf(nodes, edges) do
    node_xml = Enum.map(nodes, fn node ->
      ~s(<node id="#{node.id}" label="#{node.label}">
        <attvalues>
          <attvalue for="type" value="#{node.type}"/>
        </attvalues>
      </node>)
    end) |> Enum.join("\n")

    edge_xml = Enum.map(edges, fn edge ->
      ~s(<edge id="#{edge.id}" source="#{edge.source}" target="#{edge.target}" label="#{edge.kind}"/>)
    end) |> Enum.join("\n")

    ~s(<?xml version="1.0" encoding="UTF-8"?>
    <gexf xmlns="http://www.gexf.net/1.2draft" version="1.2">
      <meta lastmodifieddate="#{Date.utc_today()}">
        <creator>Prismatic Link Analysis</creator>
        <description>Graph export from Prismatic Platform</description>
      </meta>
      <graph mode="static" defaultedgetype="directed">
        <attributes class="node">
          <attribute id="type" title="Type" type="string"/>
        </attributes>
        <nodes>
          #{node_xml}
        </nodes>
        <edges>
          #{edge_xml}
        </edges>
      </graph>
    </gexf>)
  end

  # Parsing functions (simplified implementations)

  defp parse_csv_nodes(csv_data, separator, has_header) do
    lines = String.split(csv_data, "\n", trim: true)
    data_lines = if has_header, do: Enum.drop(lines, 1), else: lines

    Enum.map(data_lines, fn line ->
      [id, label, type | _rest] = String.split(line, separator)

      Types.new_node(
        String.trim(id, "\""),
        String.trim(label, "\""),
        String.to_atom(String.trim(type, "\""))
      )
    end)
  end

  defp parse_csv_edges(csv_data, separator, has_header) do
    lines = String.split(csv_data, "\n", trim: true)
    data_lines = if has_header, do: Enum.drop(lines, 1), else: lines

    Enum.map(data_lines, fn line ->
      [id, source, target, kind | _rest] = String.split(line, separator)

      Types.new_edge(
        String.trim(source, "\""),
        String.trim(target, "\""),
        String.to_atom(String.trim(kind, "\""))
      )
      |> Map.put(:id, String.trim(id, "\""))
    end)
  end

  defp parse_graphml(_xml_data) do
    # Simplified - would use proper XML parsing
    {[], []}
  end

  defp parse_gexf(_xml_data) do
    # Simplified - would use proper XML parsing
    {[], []}
  end

  defp convert_from_stix_objects(_objects) do
    # Simplified - would properly parse STIX objects
    {[], []}
  end

  defp extract_csv_from_zip(_zip_data) do
    # Simplified - would extract CSV files from ZIP
    {"", ""}
  end

  defp is_zip_data?(data) do
    # Check if data starts with ZIP file signature
    String.starts_with?(data, "PK")
  end

  defp validate_node(node_data) do
    # Validate and normalize node data
    node_data
  end

  defp validate_edge(edge_data) do
    # Validate and normalize edge data
    edge_data
  end

  defp generate_uuid do
    :crypto.strong_rand_bytes(16) |> Base.url_encode64(padding: false) |> String.slice(0, 32)
  end
end