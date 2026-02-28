defmodule PrismaticStorageKuzudb.Graph do
  @moduledoc """
  Graph operations for KuzuDB adapter.

  Provides high-level functions for common graph operations including
  path finding, traversal, pattern matching, and relationship analysis.

  ## ⚠️ DEPRECATED

  **Status**: DEPRECATED - Use `PrismaticStorageKuzudb.GraphAlgorithms` instead
  **Reason**: `GraphAlgorithms` provides more comprehensive and optimized graph functionality

  This module is maintained for backward compatibility but will be removed in a future version.
  All new development should use `PrismaticStorageKuzudb.GraphAlgorithms` which provides:
  - Advanced algorithms (PageRank, centrality measures, community detection)
  - Better performance with query optimization
  - OSINT-specific graph intelligence
  - Comprehensive error handling
  """

  @deprecated "Use PrismaticStorageKuzudb.GraphAlgorithms instead"

  # Note: This module is deprecated in favor of PrismaticStorageKuzudb.GraphAlgorithms
  # which provides more comprehensive and optimized graph functionality

  require Logger

  @doc """
  Finds the shortest path between two nodes.

  Returns the shortest path with all intermediate nodes and relationships.
  """
  def shortest_path(adapter, from_key, to_key, opts \\ []) do
    timeout = Keyword.get(opts, :timeout, adapter.config.timeout)
    max_depth = Keyword.get(opts, :max_depth, 10)

    cypher_query = """
    MATCH path = shortestPath((a {id: $from})-[*..#{max_depth}]->(b {id: $to}))
    RETURN [node in nodes(path) | {id: node.id, properties: node.properties}] AS nodes,
           [rel in relationships(path) | {type: type(rel), properties: rel}] AS relationships
    """

    PrismaticStorageKuzudb.query(
      adapter,
      cypher_query,
      timeout: timeout,
      params: %{"from" => from_key, "to" => to_key}
    )
  end

  @doc """
  Gets all nodes within N hops from a starting node.

  Useful for finding neighbors, friends of friends, etc.
  """
  def neighborhood(adapter, start_key, max_depth, opts \\ []) do
    timeout = Keyword.get(opts, :timeout, adapter.config.timeout)

    cypher_query = """
    MATCH (start {id: $start})-[*0..#{max_depth}]-(neighbor)
    RETURN DISTINCT neighbor {id: neighbor.id, properties: neighbor.properties, depth: length(path)} AS neighbors
    ORDER BY depth
    """

    PrismaticStorageKuzudb.query(
      adapter,
      cypher_query,
      timeout: timeout,
      params: %{"start" => start_key}
    )
  end

  @doc """
  Finds common neighbors between two nodes.

  Useful for finding mutual connections, shared interests, etc.
  """
  def common_neighbors(adapter, key1, key2, opts \\ []) do
    timeout = Keyword.get(opts, :timeout, adapter.config.timeout)

    cypher_query = """
    MATCH (a {id: $key1})-[*]-(common)-[*]-(b {id: $key2})
    RETURN DISTINCT common {id: common.id, properties: common.properties} AS neighbors
    """

    PrismaticStorageKuzudb.query(
      adapter,
      cypher_query,
      timeout: timeout,
      params: %{"key1" => key1, "key2" => key2}
    )
  end

  @doc """
  Finds all cycles in the graph starting from a node.

  Useful for detecting circular dependencies, loops, etc.
  """
  def find_cycles(adapter, start_key, opts \\ []) do
    timeout = Keyword.get(opts, :timeout, adapter.config.timeout)
    max_depth = Keyword.get(opts, :max_depth, 5)

    cypher_query = """
    MATCH (start {id: $start})
    MATCH path = (start)-[*2..#{max_depth}]-(start)
    RETURN [node in nodes(path) | node.id] AS cycle
    """

    PrismaticStorageKuzudb.query(
      adapter,
      cypher_query,
      timeout: timeout,
      params: %{"start" => start_key}
    )
  end

  @doc """
  Counts the degree (number of connections) of a node.

  Degree can be restricted to specific relationship types.
  """
  def node_degree(adapter, node_key, opts \\ []) do
    timeout = Keyword.get(opts, :timeout, adapter.config.timeout)
    rel_type = Keyword.get(opts, :relationship_type, nil)

    cypher_query =
      if rel_type do
        "MATCH (n {id: $key})-[r:#{String.upcase(rel_type)}]-() RETURN COUNT(DISTINCT r) AS degree"
      else
        "MATCH (n {id: $key})-[r]-() RETURN COUNT(DISTINCT r) AS degree"
      end

    # Handle KuzuDB query results for node degree
    case PrismaticStorageKuzudb.query(
           adapter,
           cypher_query,
           timeout: timeout,
           params: %{"key" => node_key}
         ) do
      {:ok, [[{:int64, degree}]]} when is_integer(degree) -> {:ok, degree}
      {:ok, [%{"degree" => degree}]} when is_integer(degree) -> {:ok, degree}
      {:ok, []} -> {:ok, 0}
      {:error, reason} -> {:error, reason}
    end
  end

  @doc """
  Finds the most connected nodes (hubs) in the graph.

  Useful for identifying important or influential nodes.
  """
  def find_hubs(adapter, limit \\ 10, opts \\ []) do
    timeout = Keyword.get(opts, :timeout, adapter.config.timeout)

    cypher_query = """
    MATCH (n)-[r]-()
    WITH n, COUNT(DISTINCT r) AS degree
    RETURN n {id: n.id, properties: n.properties, degree: degree} AS hub
    ORDER BY degree DESC
    LIMIT #{limit}
    """

    PrismaticStorageKuzudb.query(adapter, cypher_query, timeout: timeout)
  end

  @doc """
  Analyzes graph density (percentage of possible connections).
  """
  def graph_density(adapter, opts \\ []) do
    timeout = Keyword.get(opts, :timeout, adapter.config.timeout)

    cypher_query = """
    MATCH (n)
    WITH COUNT(n) AS node_count
    MATCH (a)-[r]-()
    WITH node_count, COUNT(DISTINCT r) AS edge_count
    RETURN CASE WHEN node_count > 1
      THEN ROUND(CAST(edge_count AS float) / (node_count * (node_count - 1)) * 100, 2)
      ELSE 0
    END AS density_percent
    """

    # Handle KuzuDB query results for graph density
    case PrismaticStorageKuzudb.query(adapter, cypher_query, timeout: timeout) do
      {:ok, [[{:float64, density}]]} when is_float(density) -> {:ok, density}
      {:ok, [[{:int64, density}]]} when is_integer(density) -> {:ok, density / 1.0}
      {:ok, [%{"density_percent" => density}]} when is_number(density) -> {:ok, density / 1.0}
      {:ok, []} -> {:ok, 0.0}
      {:error, reason} -> {:error, reason}
    end
  end

  @doc """
  Performs a topological sort of directed acyclic graph.

  Useful for task scheduling, dependency resolution, etc.
  """
  def topological_sort(adapter, opts \\ []) do
    timeout = Keyword.get(opts, :timeout, adapter.config.timeout)

    cypher_query = """
    MATCH (n)
    WITH n, SIZE([(n)<-[*]-()]) AS in_degree
    ORDER BY in_degree
    RETURN COLLECT(n {id: n.id, properties: n.properties}) AS sorted
    """

    PrismaticStorageKuzudb.query(adapter, cypher_query, timeout: timeout)
  end

  @doc """
  Finds connected components in an undirected graph.
  """
  def connected_components(adapter, opts \\ []) do
    timeout = Keyword.get(opts, :timeout, adapter.config.timeout)

    cypher_query = """
    MATCH (n)
    WITH n, APOC.algo.shortestPath(n) AS component
    WITH component, COLLECT(n.id) AS nodes
    RETURN DISTINCT nodes AS component
    """

    PrismaticStorageKuzudb.query(adapter, cypher_query, timeout: timeout)
  end

  @doc """
  Gets subgraph induced by a set of nodes.

  Returns all nodes and relationships within the specified node set.
  """
  def induce_subgraph(adapter, node_keys, opts \\ []) do
    timeout = Keyword.get(opts, :timeout, adapter.config.timeout)

    cypher_query = """
    WITH #{inspect(node_keys)} AS keys
    MATCH (a)-[r]-(b)
    WHERE a.id IN keys AND b.id IN keys
    RETURN {
      nodes: COLLECT(DISTINCT a {id: a.id, properties: a.properties}),
      relationships: COLLECT(DISTINCT r {type: type(r), properties: r})
    } AS subgraph
    """

    PrismaticStorageKuzudb.query(adapter, cypher_query, timeout: timeout)
  end

  @doc """
  Performs depth-first search from a starting node.
  """
  def depth_first_search(adapter, start_key, max_depth \\ 10, opts \\ []) do
    timeout = Keyword.get(opts, :timeout, adapter.config.timeout)

    cypher_query = """
    MATCH path = (start {id: $start})-[*0..#{max_depth}]->(n)
    WITH nodes(path) AS nodes
    RETURN COLLECT(DISTINCT [node in nodes | node.id]) AS paths
    """

    PrismaticStorageKuzudb.query(
      adapter,
      cypher_query,
      timeout: timeout,
      params: %{"start" => start_key}
    )
  end

  @doc """
  Performs breadth-first search from a starting node.
  """
  def breadth_first_search(adapter, start_key, max_depth \\ 10, opts \\ []) do
    timeout = Keyword.get(opts, :timeout, adapter.config.timeout)

    cypher_query = """
    MATCH (start {id: $start})
    CALL apoc.path.expandConfig(start, {
      relationshipFilter: "",
      minLevel: 0,
      maxLevel: #{max_depth},
      bfs: true
    })
    YIELD path
    RETURN [node in nodes(path) | node {id: node.id, properties: node.properties}] AS bfs_result
    """

    PrismaticStorageKuzudb.query(
      adapter,
      cypher_query,
      timeout: timeout,
      params: %{"start" => start_key}
    )
  end

  @doc """
  Finds bridge edges that, if removed, would disconnect the graph.
  """
  def find_bridges(adapter, opts \\ []) do
    timeout = Keyword.get(opts, :timeout, adapter.config.timeout)

    cypher_query = """
    MATCH (a)-[r]-(b)
    WITH a, b, r
    MATCH path = shortestPath((a)-[*]-(b))
    WHERE length(path) > 1 AND r IN relationships(path)
    RETURN {from: a.id, to: b.id, type: type(r)} AS bridge
    """

    PrismaticStorageKuzudb.query(adapter, cypher_query, timeout: timeout)
  end
end
