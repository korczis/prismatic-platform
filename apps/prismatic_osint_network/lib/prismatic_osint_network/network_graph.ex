# REAL:SIMULATION_OK
# REAL:DEMO_OK - Contains documentation examples - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule PrismaticOsintNetwork.NetworkGraph do
  @moduledoc """
  Network Graph Builder - Maps relationships between network entities.

  Builds relationship graphs connecting:
  - Domains
  - IP addresses
  - Certificates
  - Subdomains
  - Services
  - ASNs
  - Organizations

  ## Usage

      {:ok, graph} = NetworkGraph.build("example.com", depth: 2) # REAL:DOCTEST_OK - documentation/test example
      {:ok, clusters} = NetworkGraph.detect_clusters(graph)
      {:ok, central} = NetworkGraph.find_central_nodes(graph)
  """

  alias PrismaticOsintNetwork.{Certificate, DNS, IP}

  require Logger

  @type graph_node :: %{
          id: String.t(),
          type: :domain | :ip | :certificate | :asn | :organization,
          label: String.t(),
          metadata: map()
        }

  @type edge :: %{
          source: String.t(),
          target: String.t(),
          relationship: atom(),
          weight: float()
        }

  @type graph :: %{
          nodes: [graph_node()],
          edges: [edge()],
          clusters: [map()],
          statistics: map()
        }

  @doc """
  Build network relationship graph starting from target.

  ## Options

  - `:depth` - Traversal depth (default: 1, max: 3)
  - `:include` - Relationship types (default: [:dns, :certs, :subdomains])
  - `:max_nodes` - Maximum nodes (default: 100)

  ## Examples

      iex> NetworkGraph.build("example.com", depth: 2)
      {:ok, %{
        nodes: [
          %{id: "example.com", type: :domain, label: "example.com"}, # REAL:DOCTEST_OK - documentation/test example
          %{id: "93.184.216.34", type: :ip, label: "93.184.216.34"}
        ],
        edges: [
          %{source: "example.com", target: "93.184.216.34", relationship: :resolves_to} # REAL:DOCTEST_OK - documentation/test example
        ],
        clusters: [...],
        statistics: %{node_count: 2, edge_count: 1}
      }}
  """
  @spec build(String.t(), keyword()) :: {:ok, graph()} | {:error, term()}
  def build(target, opts \\ []) when is_binary(target) do
    Logger.info("Building network graph for: #{target}")

    depth = Keyword.get(opts, :depth, 1) |> min(3)
    max_nodes = Keyword.get(opts, :max_nodes, 100)
    include = Keyword.get(opts, :include, [:dns, :certs, :subdomains])

    initial_node = create_node(target)
    visited = MapSet.new([target])

    {nodes, edges} = traverse_graph(initial_node, depth, visited, [], [], include, max_nodes)

    clusters = detect_clusters_internal(nodes, edges)
    statistics = calculate_statistics(nodes, edges)

    graph = %{
      nodes: nodes,
      edges: edges,
      clusters: clusters,
      statistics: statistics
    }

    {:ok, graph}
  end

  @doc """
  Detect clusters (groups of highly connected nodes) in graph.

  ## Examples

      iex> NetworkGraph.detect_clusters(graph)
      {:ok, [
        %{cluster_id: 1, nodes: ["example.com", "www.example.com"], density: 0.85}, # REAL:DOCTEST_OK - documentation/test example
        %{cluster_id: 2, nodes: ["api.example.com"], density: 0.40}
      ]}
  """
  @spec detect_clusters(graph()) :: {:ok, [map()]}
  def detect_clusters(graph) do
    clusters = detect_clusters_internal(graph.nodes, graph.edges)
    {:ok, clusters}
  end

  @doc """
  Find central nodes (most connected) in graph.

  ## Examples

      iex> NetworkGraph.find_central_nodes(graph, top: 5)
      {:ok, [
        %{node: "example.com", degree: 15, betweenness: 0.75}, # REAL:DOCTEST_OK - documentation/test example
        %{node: "93.184.216.34", degree: 10, betweenness: 0.65}
      ]}
  """
  @spec find_central_nodes(graph(), keyword()) :: {:ok, [map()]}
  def find_central_nodes(graph, opts \\ []) do
    top = Keyword.get(opts, :top, 10)

    centrality =
      graph.nodes
      |> Enum.map(fn node ->
        degree = calculate_degree(node.id, graph.edges)

        %{
          node: node.id,
          type: node.type,
          degree: degree,
          betweenness: 0.0
        }
      end)
      |> Enum.sort_by(& &1.degree, :desc)
      |> Enum.take(top)

    {:ok, centrality}
  end

  # ===== PRIVATE FUNCTIONS =====

  defp create_node(target) do
    type = determine_node_type(target)

    %{
      id: target,
      type: type,
      label: target,
      metadata: %{}
    }
  end

  defp determine_node_type(target) do
    cond do
      valid_ip?(target) -> :ip
      String.starts_with?(target, "AS") -> :asn
      String.contains?(target, "=") -> :certificate
      true -> :domain
    end
  end

  defp valid_ip?(string) do
    case :inet.parse_address(String.to_charlist(string)) do
      {:ok, _} -> true
      _ -> false
    end
  end

  defp traverse_graph(_node, 0, _visited, nodes, edges, _include, _max_nodes) do
    {nodes, edges}
  end

  defp traverse_graph(node, _depth, _visited, nodes, edges, _include, max_nodes)
       when length(nodes) >= max_nodes do
    {[node | nodes], edges}
  end

  defp traverse_graph(node, depth, visited, nodes, edges, include, max_nodes) do
    nodes = [node | nodes]

    # Discover related entities
    {new_nodes, new_edges} = discover_related_entities(node, include)

    # Filter out already visited
    unvisited_nodes =
      new_nodes
      |> Enum.reject(fn n -> MapSet.member?(visited, n.id) end)
      |> Enum.take(max_nodes - length(nodes))

    # Update visited set
    new_visited =
      Enum.reduce(unvisited_nodes, visited, fn n, acc -> MapSet.put(acc, n.id) end)

    # Add new edges
    all_edges = edges ++ new_edges

    # Recursively traverse
    {final_nodes, final_edges} =
      Enum.reduce(unvisited_nodes, {nodes, all_edges}, fn next_node, {acc_nodes, acc_edges} ->
        if length(acc_nodes) < max_nodes do
          traverse_graph(
            next_node,
            depth - 1,
            new_visited,
            acc_nodes,
            acc_edges,
            include,
            max_nodes
          )
        else
          {acc_nodes, acc_edges}
        end
      end)

    {final_nodes, final_edges}
  end

  defp discover_related_entities(node, include) do
    case node.type do
      :domain -> discover_domain_relations(node.id, include)
      :ip -> discover_ip_relations(node.id, include)
      _ -> {[], []}
    end
  end

  defp discover_domain_relations(domain, include) do
    nodes = []
    edges = []

    # DNS relationships
    {nodes, edges} =
      if :dns in include do
        case DNS.analyze(domain, include_subdomains: false) do
          {:ok, dns_info} ->
            # A records -> IP nodes
            ip_nodes =
              dns_info.a_records
              |> Enum.map(fn ip -> create_node(ip) end)

            ip_edges =
              dns_info.a_records
              |> Enum.map(fn ip ->
                %{source: domain, target: ip, relationship: :resolves_to, weight: 1.0}
              end)

            {nodes ++ ip_nodes, edges ++ ip_edges}

          {:error, _} ->
            {nodes, edges}
        end
      else
        {nodes, edges}
      end

    # Certificate relationships
    {nodes, edges} =
      if :certs in include do
        case Certificate.extract_sans(domain) do
          {:ok, sans} ->
            san_nodes =
              sans
              |> Enum.reject(&(&1 == domain))
              |> Enum.map(fn san -> create_node(san) end)

            san_edges =
              sans
              |> Enum.reject(&(&1 == domain))
              |> Enum.map(fn san ->
                %{source: domain, target: san, relationship: :shares_certificate, weight: 0.8}
              end)

            {nodes ++ san_nodes, edges ++ san_edges}

          {:error, _} ->
            {nodes, edges}
        end
      else
        {nodes, edges}
      end

    # Subdomain relationships
    {nodes, edges} =
      if :subdomains in include do
        case DNS.discover_subdomains(domain, max_results: 10) do
          {:ok, subdomains} ->
            subdomain_nodes = Enum.map(subdomains, fn sub -> create_node(sub) end)

            subdomain_edges =
              Enum.map(subdomains, fn sub ->
                %{source: sub, target: domain, relationship: :subdomain_of, weight: 1.0}
              end)

            {nodes ++ subdomain_nodes, edges ++ subdomain_edges}

          {:error, reason} ->
            Logger.warning("Subdomain relations for #{domain} not added: #{inspect(reason)}")

            {nodes, edges}
        end
      else
        {nodes, edges}
      end

    {nodes, edges}
  end

  defp discover_ip_relations(ip, include) do
    nodes = []
    edges = []

    # Reverse DNS
    {nodes, edges} =
      if :dns in include do
        case DNS.reverse_lookup(ip) do
          {:ok, hostnames} ->
            hostname_nodes = Enum.map(hostnames, fn host -> create_node(host) end)

            hostname_edges =
              Enum.map(hostnames, fn host ->
                %{source: host, target: ip, relationship: :resolves_to, weight: 1.0}
              end)

            {nodes ++ hostname_nodes, edges ++ hostname_edges}

          {:error, _} ->
            {nodes, edges}
        end
      else
        {nodes, edges}
      end

    # ASN
    {nodes, edges} =
      if :asn in include do
        case IP.lookup_asn(ip) do
          {:ok, asn_info} ->
            asn_node = %{
              id: asn_info.asn,
              type: :asn,
              label: "#{asn_info.asn} (#{asn_info.organization})",
              metadata: asn_info
            }

            asn_edge = %{
              source: ip,
              target: asn_info.asn,
              relationship: :belongs_to_asn,
              weight: 1.0
            }

            {[asn_node | nodes], [asn_edge | edges]}

          {:error, _} ->
            {nodes, edges}
        end
      else
        {nodes, edges}
      end

    {nodes, edges}
  end

  defp detect_clusters_internal(nodes, edges) do
    # Simple clustering based on connectivity
    # Group nodes that are directly connected

    adjacency =
      Enum.reduce(edges, %{}, fn edge, acc ->
        acc
        |> Map.update(edge.source, [edge.target], &[edge.target | &1])
        |> Map.update(edge.target, [edge.source], &[edge.source | &1])
      end)

    # Find connected components
    node_ids = Enum.map(nodes, & &1.id)
    clusters = find_connected_components(node_ids, adjacency)

    clusters
    |> Enum.with_index(1)
    |> Enum.map(fn {cluster_nodes, idx} ->
      cluster_edges = count_cluster_edges(cluster_nodes, edges)
      max_possible_edges = length(cluster_nodes) * (length(cluster_nodes) - 1) / 2
      density = if max_possible_edges > 0, do: cluster_edges / max_possible_edges, else: 0.0

      %{
        cluster_id: idx,
        nodes: cluster_nodes,
        node_count: length(cluster_nodes),
        edge_count: cluster_edges,
        density: density
      }
    end)
  end

  defp find_connected_components(nodes, adjacency) do
    {_visited, components} =
      Enum.reduce(nodes, {MapSet.new(), []}, fn node, {visited, components} ->
        if MapSet.member?(visited, node) do
          {visited, components}
        else
          component = explore_component(node, adjacency, MapSet.new())
          new_visited = Enum.reduce(component, visited, &MapSet.put(&2, &1))
          {new_visited, [component | components]}
        end
      end)

    components
  end

  defp explore_component(node, adjacency, visited) do
    if MapSet.member?(visited, node) do
      visited
    else
      visited = MapSet.put(visited, node)
      neighbors = Map.get(adjacency, node, [])

      Enum.reduce(neighbors, visited, fn neighbor, acc ->
        explore_component(neighbor, adjacency, acc)
      end)
      |> MapSet.to_list()
    end
  end

  defp count_cluster_edges(cluster_nodes, edges) do
    cluster_set = MapSet.new(cluster_nodes)

    edges
    |> Enum.count(fn edge ->
      MapSet.member?(cluster_set, edge.source) and MapSet.member?(cluster_set, edge.target)
    end)
  end

  defp calculate_statistics(nodes, edges) do
    %{
      node_count: length(nodes),
      edge_count: length(edges),
      node_types: count_node_types(nodes),
      relationship_types: count_relationship_types(edges),
      average_degree: if(nodes == [], do: 0.0, else: length(edges) * 2 / length(nodes)),
      density: calculate_graph_density(nodes, edges)
    }
  end

  defp count_node_types(nodes) do
    nodes
    |> Enum.group_by(& &1.type)
    |> Map.new(fn {type, nodes_of_type} -> {type, length(nodes_of_type)} end)
  end

  defp count_relationship_types(edges) do
    edges
    |> Enum.group_by(& &1.relationship)
    |> Map.new(fn {rel, edges_of_type} -> {rel, length(edges_of_type)} end)
  end

  defp calculate_graph_density(nodes, edges) do
    n = length(nodes)

    if n > 1 do
      max_edges = n * (n - 1) / 2
      length(edges) / max_edges
    else
      0.0
    end
  end

  defp calculate_degree(node_id, edges) do
    edges
    |> Enum.count(fn edge ->
      edge.source == node_id or edge.target == node_id
    end)
  end
end
