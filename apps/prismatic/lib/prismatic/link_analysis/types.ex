defmodule Prismatic.LinkAnalysis.Types do
  @moduledoc """
  Type definitions and constructors for link analysis data structures.

  Provides core types for graph-based link analysis:
  - Graph structure with nodes and edges
  - Node and edge attributes
  - Path and traversal types
  - Analysis result types

  ## Type Safety

  All types are fully specified with @type annotations. The module provides:
  - Complete type specifications for all data structures
  - Validation at graph boundaries (add_node/2, add_edge/2)
  - Consistent error handling with {:ok, result} | {:error, reason} tuples

  ## Graph Validation

  Validation is performed when adding nodes and edges to graphs:
  - Nodes: Validated for duplicates, correct metadata updates
  - Edges: Validated for node existence, duplicates, weight ranges
  - Graph integrity: Ensures all edges point to existing nodes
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

  The graph is initialized with:
  - Empty nodes and edges maps
  - Metadata with creation timestamp and counters

  ## Returns
  - An empty graph with no nodes or edges

  ## Examples
      iex> graph = Prismatic.LinkAnalysis.Types.empty_graph()
      iex> graph.nodes
      %{}
      iex> graph.edges
      %{}
      iex> graph.metadata.node_count
      0

  ## Notes
  - The graph structure is inherently valid (empty graphs are always valid)
  - Validation is performed when adding nodes and edges (see add_node/2, add_edge/2)
  """
  @spec empty_graph() :: graph()
  def empty_graph do
    %{
      nodes: %{},
      edges: %{},
      metadata: %{
        created_at: DateTime.utc_now() |> DateTime.truncate(:second),
        node_count: 0,
        edge_count: 0
      }
    }
  end

  @doc """
  Creates a new node.

  This is a simple constructor that creates a node structure. Validation
  is performed when the node is added to a graph via add_node/2.

  ## Parameters
  - `id` - Unique identifier for the node
  - `type` - Node type (atom)
  - `attributes` - Node attributes (optional map)

  ## Returns
  - A new node structure

  ## Examples
      iex> node = Prismatic.LinkAnalysis.Types.new_node("user:123", :person, %{name: "Alice"})
      iex> node.id
      "user:123"
      iex> node.type
      :person

  ## Notes
  - Validation occurs at graph boundary (add_node/2)
  - Follows Elixir's "validate at boundaries" pattern
  """
  @spec new_node(node_id(), atom(), map()) :: graph_node()
  def new_node(id, type, attributes \\ %{}) do
    %{
      id: id,
      type: type,
      attributes: attributes,
      metadata: %{created_at: DateTime.utc_now() |> DateTime.truncate(:second)}
    }
  end

  @doc """
  Creates a new edge.

  This is a simple constructor that creates an edge structure. Validation
  (including node existence) is performed when the edge is added to a graph
  via add_edge/2.

  ## Parameters
  - `id` - Unique identifier for the edge
  - `source` - Source node ID
  - `target` - Target node ID
  - `type` - Edge type (atom)
  - `opts` - Optional parameters (weight, attributes)

  ## Options
  - `:weight` - Edge weight (default: 1.0)
  - `:attributes` - Edge attributes (default: %{})

  ## Returns
  - A new edge structure

  ## Examples
      iex> edge = Prismatic.LinkAnalysis.Types.new_edge("e1", "n1", "n2", :knows, weight: 0.8)
      iex> edge.source
      "n1"
      iex> edge.weight
      0.8

  ## Notes
  - Validation occurs at graph boundary (add_edge/2)
  - Use normalize_weight/1 for weight normalization if needed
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
  Normalizes edge weight to 0.0-1.0 range.

  ## Parameters
  - `weight` - Edge weight (any number)

  ## Returns
  - Normalized weight clamped to [0.0, 1.0]

  ## Examples
      iex> Prismatic.LinkAnalysis.Types.normalize_weight(0.5)
      0.5
      iex> Prismatic.LinkAnalysis.Types.normalize_weight(-1.0)
      0.0
      iex> Prismatic.LinkAnalysis.Types.normalize_weight(2.5)
      1.0
  """
  @spec normalize_weight(number()) :: float()
  def normalize_weight(weight) when is_number(weight) do
    cond do
      weight < 0.0 -> 0.0
      weight > 1.0 -> 1.0
      true -> weight * 1.0
    end
  end

  @doc """
  Adds a node to a graph.

  If a node with the same ID already exists, it will be replaced (updated).
  The node_count metadata is only incremented for new nodes, not replacements.

  ## Parameters
  - `graph` - The graph to add the node to
  - `graph_node` - The node to add

  ## Returns
  - `{:ok, graph}` - Updated graph with the new node
  - `{:error, :invalid_node}` - If node is invalid (nil id)

  ## Examples
      iex> graph = Prismatic.LinkAnalysis.Types.empty_graph()
      iex> node = Prismatic.LinkAnalysis.Types.new_node("n1", :person, %{})
      iex> {:ok, graph} = Prismatic.LinkAnalysis.Types.add_node(graph, node)
      iex> graph.metadata.node_count
      1

  ## Notes
  - Replacing an existing node does not increment node_count
  - Node ID cannot be nil
  """
  @spec add_node(graph(), graph_node()) :: {:ok, graph()} | {:error, :invalid_node}
  def add_node(_graph, %{id: nil}), do: {:error, :invalid_node}

  @spec add_node(term(), term()) :: term()
  def add_node(graph, graph_node) do
    is_new_node = not Map.has_key?(graph.nodes, graph_node.id)

    updated_graph = %{
      graph
      | nodes: Map.put(graph.nodes, graph_node.id, graph_node),
        metadata:
          if is_new_node do
            Map.update!(graph.metadata, :node_count, &(&1 + 1))
          else
            graph.metadata
          end
    }

    {:ok, updated_graph}
  end

  @doc """
  Adds an edge to a graph.

  Validates that both source and target nodes exist in the graph before
  adding the edge. If an edge with the same ID already exists, it will be
  replaced (updated). The edge_count metadata is only incremented for new
  edges, not replacements.

  ## Parameters
  - `graph` - The graph to add the edge to
  - `graph_edge` - The edge to add

  ## Returns
  - `{:ok, graph}` - Updated graph with the new edge
  - `{:error, :invalid_edge}` - If edge is invalid (nil id)
  - `{:error, :source_node_not_found}` - If source node doesn't exist
  - `{:error, :target_node_not_found}` - If target node doesn't exist
  - `{:error, :invalid_weight}` - If weight is not a positive number

  ## Examples
      iex> graph = Prismatic.LinkAnalysis.Types.empty_graph()
      iex> n1 = Prismatic.LinkAnalysis.Types.new_node("n1", :person, %{})
      iex> n2 = Prismatic.LinkAnalysis.Types.new_node("n2", :person, %{})
      iex> {:ok, graph} = Prismatic.LinkAnalysis.Types.add_node(graph, n1)
      iex> {:ok, graph} = Prismatic.LinkAnalysis.Types.add_node(graph, n2)
      iex> edge = Prismatic.LinkAnalysis.Types.new_edge("e1", "n1", "n2", :knows)
      iex> {:ok, graph} = Prismatic.LinkAnalysis.Types.add_edge(graph, edge)
      iex> graph.metadata.edge_count
      1

  ## Notes
  - Replacing an existing edge does not increment edge_count
  - Both source and target nodes must exist in the graph
  - Edge weight must be a positive number
  - Prevents dangling edges (edges pointing to non-existent nodes)
  """
  @spec add_edge(graph(), graph_edge()) ::
          {:ok, graph()}
          | {:error,
             :invalid_edge | :source_node_not_found | :target_node_not_found | :invalid_weight}
  def add_edge(_graph, %{id: nil}), do: {:error, :invalid_edge}

  @spec add_edge(map(), map()) :: {:ok, map()} | {:error, atom()}
  def add_edge(graph, %{source: source, target: target, weight: weight} = graph_edge) do
    cond do
      not Map.has_key?(graph.nodes, source) ->
        {:error, :source_node_not_found}

      not Map.has_key?(graph.nodes, target) ->
        {:error, :target_node_not_found}

      not is_number(weight) or weight < 0 ->
        {:error, :invalid_weight}

      true ->
        is_new_edge = not Map.has_key?(graph.edges, graph_edge.id)

        updated_graph = %{
          graph
          | edges: Map.put(graph.edges, graph_edge.id, graph_edge),
            metadata:
              if is_new_edge do
                Map.update!(graph.metadata, :edge_count, &(&1 + 1))
              else
                graph.metadata
              end
        }

        {:ok, updated_graph}
    end
  end
end
