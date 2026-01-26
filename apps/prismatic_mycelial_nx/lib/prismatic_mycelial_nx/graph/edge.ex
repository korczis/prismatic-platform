defmodule PrismaticMycelialNx.Graph.Edge do
  @moduledoc """
  Graph edge structure for the DAG.

  Represents a directed edge between two nodes with optional
  weight and metadata.

  ## Fields

  - `:source` - Source node identifier (required)
  - `:target` - Target node identifier (required)
  - `:weight` - Edge weight for weighted algorithms (default: 1.0)
  - `:metadata` - Arbitrary metadata map

  ## Usage

      # Simple edge
      edge = Edge.new("node-a", "node-b")

      # Weighted edge
      edge = Edge.new("a", "b", weight: 2.5)

      # With metadata
      edge = Edge.new("a", "b", metadata: %{type: :dependency, critical: true})

  ## Graph Algorithm Integration

      edges
      |> Enum.map(&{Edge.source(&1), Edge.target(&1), Edge.weight(&1)})
      |> build_weighted_graph()
  """

  use PrismaticMycelialNx.Core.Behaviours.Edge

  @enforce_keys [:source, :target]
  defstruct [
    :source,
    :target,
    weight: 1.0,
    metadata: %{}
  ]

  @type node_id :: term()

  @type t :: %__MODULE__{
          source: node_id(),
          target: node_id(),
          weight: number(),
          metadata: map()
        }

  # ============================================================================
  # Constructor
  # ============================================================================

  @doc """
  Creates a new edge.

  ## Parameters

  - `source` - Source node identifier
  - `target` - Target node identifier
  - `opts` - Options:
    - `:weight` - Edge weight (default: 1.0)
    - `:metadata` - Edge metadata (default: %{})

  ## Examples

      iex> Edge.new("a", "b")
      %Edge{source: "a", target: "b", weight: 1.0, metadata: %{}}

      iex> Edge.new("a", "b", weight: 2.5, metadata: %{critical: true})
      %Edge{source: "a", target: "b", weight: 2.5, metadata: %{critical: true}}
  """
  @spec new(node_id(), node_id(), keyword()) :: t()
  def new(source, target, opts \\ []) do
    %__MODULE__{
      source: source,
      target: target,
      weight: Keyword.get(opts, :weight, 1.0),
      metadata: Keyword.get(opts, :metadata, %{})
    }
  end

  # ============================================================================
  # Behaviour Implementation
  # ============================================================================

  @impl true
  def source(%__MODULE__{source: s}), do: s

  @impl true
  def target(%__MODULE__{target: t}), do: t

  @impl true
  def weight(%__MODULE__{weight: w}), do: w

  @impl true
  def metadata(%__MODULE__{metadata: m}), do: m

  # ============================================================================
  # Edge Operations
  # ============================================================================

  @doc """
  Reverses the edge direction.

  ## Examples

      iex> edge = Edge.new("a", "b")
      iex> Edge.reverse(edge)
      %Edge{source: "b", target: "a"}
  """
  @spec reverse(t()) :: t()
  def reverse(%__MODULE__{} = edge) do
    %{edge | source: edge.target, target: edge.source}
  end

  @doc """
  Updates edge weight.

  ## Examples

      iex> edge = Edge.new("a", "b", weight: 1.0)
      iex> Edge.update_weight(edge, 2.5)
      %Edge{source: "a", target: "b", weight: 2.5}
  """
  @spec update_weight(t(), number()) :: t()
  def update_weight(%__MODULE__{} = edge, new_weight) do
    %{edge | weight: new_weight}
  end

  @doc """
  Updates edge metadata.

  ## Examples

      iex> edge = Edge.new("a", "b")
      iex> Edge.put_metadata(edge, :critical, true)
      %Edge{source: "a", target: "b", metadata: %{critical: true}}
  """
  @spec put_metadata(t(), atom(), term()) :: t()
  def put_metadata(%__MODULE__{} = edge, key, value) do
    %{edge | metadata: Map.put(edge.metadata, key, value)}
  end

  @doc """
  Gets metadata value.

  ## Examples

      iex> edge = Edge.new("a", "b", metadata: %{critical: true})
      iex> Edge.get_metadata(edge, :critical)
      true
  """
  @spec get_metadata(t(), atom(), term()) :: term()
  def get_metadata(%__MODULE__{} = edge, key, default \\ nil) do
    Map.get(edge.metadata, key, default)
  end

  @doc """
  Creates a tuple representation for graph algorithms.

  ## Examples

      iex> edge = Edge.new("a", "b", weight: 2.0)
      iex> Edge.to_tuple(edge)
      {"a", "b", 2.0}
  """
  @spec to_tuple(t()) :: {node_id(), node_id(), number()}
  def to_tuple(%__MODULE__{} = edge) do
    {edge.source, edge.target, edge.weight}
  end

  @doc """
  Creates an edge from a tuple.

  ## Examples

      iex> Edge.from_tuple({"a", "b"})
      %Edge{source: "a", target: "b"}

      iex> Edge.from_tuple({"a", "b", 2.5})
      %Edge{source: "a", target: "b", weight: 2.5}
  """
  @spec from_tuple({node_id(), node_id()} | {node_id(), node_id(), number()}) :: t()
  def from_tuple({source, target}) do
    new(source, target)
  end

  def from_tuple({source, target, weight}) do
    new(source, target, weight: weight)
  end
end

# Protocol implementations
defimpl PrismaticMycelialNx.Core.Protocols.Hashable, for: PrismaticMycelialNx.Graph.Edge do
  def content_hash(edge) do
    data = {edge.source, edge.target, edge.weight}
    :crypto.hash(:sha256, :erlang.term_to_binary(data, [:deterministic]))
  end

  def hash_algorithm(_edge), do: :sha256
  def hash_includes(_edge), do: [:source, :target, :weight]
end

defimpl Inspect, for: PrismaticMycelialNx.Graph.Edge do
  import Inspect.Algebra

  def inspect(edge, opts) do
    concat([
      "#Edge<",
      to_doc(edge.source, opts),
      " -> ",
      to_doc(edge.target, opts),
      if(edge.weight != 1.0, do: ", weight: #{edge.weight}", else: ""),
      ">"
    ])
  end
end
