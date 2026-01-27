defmodule PrismaticMycelialNx.Core.Behaviours.Edge do
  @moduledoc """
  Behaviour for graph edges in the dependency system.

  Edges connect nodes in the DAG and can carry weight and metadata
  for advanced graph algorithms.

  ## Required Callbacks

  - `source/1` - Source node identifier
  - `target/1` - Target node identifier

  ## Optional Callbacks

  - `weight/1` - Edge weight for weighted algorithms
  - `metadata/1` - Additional edge metadata

  ## Example Implementation

      defmodule MyApp.DependencyEdge do
        use PrismaticMycelialNx.Core.Behaviours.Edge

        defstruct [:source, :target, :weight, :metadata]

        @impl true
        def source(%__MODULE__{source: s}), do: s

        @impl true
        def target(%__MODULE__{target: t}), do: t

        @impl true
        def weight(%__MODULE__{weight: w}), do: w || 1.0

        @impl true
        def metadata(%__MODULE__{metadata: m}), do: m || %{}
      end

  ## Graph Algorithm Integration

      edges
      |> Enum.map(fn e -> {Edge.source(e), Edge.target(e), Edge.weight(e)} end)
      |> build_weighted_graph()
  """

  @type t :: struct()
  @type node_id :: term()

  @doc """
  Returns the source node identifier.

  ## Examples

      iex> MyEdge.source(%MyEdge{source: "node-a", target: "node-b"})
      "node-a"
  """
  @callback source(t()) :: node_id()

  @doc """
  Returns the target node identifier.

  ## Examples

      iex> MyEdge.target(%MyEdge{source: "node-a", target: "node-b"})
      "node-b"
  """
  @callback target(t()) :: node_id()

  @doc """
  Returns the edge weight.

  Used in weighted graph algorithms like critical path analysis.

  ## Returns

  Numeric weight (default: 1.0).

  ## Examples

      iex> MyEdge.weight(%MyEdge{weight: 2.5})
      2.5
  """
  @callback weight(t()) :: number()

  @doc """
  Returns edge metadata.

  ## Examples

      iex> MyEdge.metadata(%MyEdge{metadata: %{type: :dependency}})
      %{type: :dependency}
  """
  @callback metadata(t()) :: map()

  @optional_callbacks [weight: 1, metadata: 1]

  @doc """
  Injects default implementations when used.
  """
  defmacro __using__(_opts) do
    quote do
      @behaviour PrismaticMycelialNx.Core.Behaviours.Edge

      @impl true
      def weight(_edge), do: 1.0

      @impl true
      def metadata(_edge), do: %{}

      defoverridable weight: 1, metadata: 1
    end
  end
end
