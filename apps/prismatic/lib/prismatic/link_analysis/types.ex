defmodule Prismatic.LinkAnalysis.Types do
  @moduledoc """
  Type definitions and constructors for link analysis data structures.

  Provides core types for graph-based link analysis:
  - Graph structure with nodes and edges
  - Node and edge attributes
  - Path and traversal types
  - Analysis result types

  ## TODO
  - Add complete type specifications
  - Implement graph validation
  - Add serialization support
  """

  @type node_id :: String.t() | integer()
  @type edge_id :: String.t() | integer()

  @type graph_node :: %{
          id: node_id(),
          type: atom(),
          attributes: map(),
          metadata: map()
        }

  @type graph_edge :: %{
          id: edge_id(),
          source: node_id(),
          target: node_id(),
          type: atom(),
          weight: float(),
          attributes: map()
        }

  @type graph :: %{
          nodes: %{node_id() => graph_node()},
          edges: %{edge_id() => graph_edge()},
          metadata: map()
        }

  @type path :: list(node_id())

  @doc """
  Creates an empty graph structure.

  ## Returns
  - An empty graph with no nodes or edges

  ## Examples
      iex> Prismatic.LinkAnalysis.Types.empty_graph()
      %{nodes: %{}, edges: %{}, metadata: %{created_at: ~U[...]}}

  ## TODO
  - Add graph metadata initialization
  - Add validation for graph structure
  """
  @spec empty_graph() :: graph()
  def empty_graph do
    %{
      nodes: %{},
      edges: %{},
      metadata: %{
        created_at: DateTime.utc_now(),
        node_count: 0,
        edge_count: 0
      }
    }
  end

  @doc """
  Creates a new node.

  ## Parameters
  - `id` - Unique identifier for the node
  - `type` - Node type (atom)
  - `attributes` - Node attributes (optional)

  ## Returns
  - A new node structure

  ## TODO
  - Add node validation
  - Add attribute schema support
  """
  @spec new_node(node_id(), atom(), map()) :: graph_node()
  def new_node(id, type, attributes \\ %{}) do
    %{
      id: id,
      type: type,
      attributes: attributes,
      metadata: %{created_at: DateTime.utc_now()}
    }
  end

  @doc """
  Creates a new edge.

  ## Parameters
  - `id` - Unique identifier for the edge
  - `source` - Source node ID
  - `target` - Target node ID
  - `type` - Edge type (atom)
  - `opts` - Optional parameters (weight, attributes)

  ## Returns
  - A new edge structure

  ## TODO
  - Add edge validation
  - Add weight normalization
  """
  @spec new_edge(edge_id(), node_id(), node_id(), atom(), keyword()) :: graph_edge()
  def new_edge(id, source, target, type, opts \\ []) do
    %{
      id: id,
      source: source,
      target: target,
      type: type,
      weight: Keyword.get(opts, :weight, 1.0),
      attributes: Keyword.get(opts, :attributes, %{})
    }
  end

  @doc """
  Adds a node to a graph.

  ## Parameters
  - `graph` - The graph to add the node to
  - `graph_node` - The node to add

  ## Returns
  - Updated graph with the new node

  ## TODO
  - Add duplicate node handling
  - Update graph metadata
  """
  @spec add_node(graph(), graph_node()) :: graph()
  def add_node(graph, graph_node) do
    %{
      graph
      | nodes: Map.put(graph.nodes, graph_node.id, graph_node),
        metadata: Map.update!(graph.metadata, :node_count, &(&1 + 1))
    }
  end

  @doc """
  Adds an edge to a graph.

  ## Parameters
  - `graph` - The graph to add the edge to
  - `graph_edge` - The edge to add

  ## Returns
  - Updated graph with the new edge

  ## TODO
  - Validate source and target nodes exist
  - Add duplicate edge handling
  """
  @spec add_edge(graph(), graph_edge()) :: graph()
  def add_edge(graph, graph_edge) do
    %{
      graph
      | edges: Map.put(graph.edges, graph_edge.id, graph_edge),
        metadata: Map.update!(graph.metadata, :edge_count, &(&1 + 1))
    }
  end
end
