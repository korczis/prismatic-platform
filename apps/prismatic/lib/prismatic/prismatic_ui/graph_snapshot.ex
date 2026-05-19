# DOCS:OK
# KNOW:INTERNAL
# TACH:EXEMPT - Pure value object
defmodule Prismatic.PrismaticUI.GraphSnapshot do
  @moduledoc """
  Graph topology snapshot for Cytoscape / relationship widgets.

  Nodes and edges are normalized maps (not nested structs) so they can be
  serialized directly to `data-payload` JSON for the JS hook.
  """

  alias Prismatic.PrismaticUI.Provenance

  @enforce_keys [:nodes, :edges]
  defstruct [
    :nodes,
    :edges,
    :selected_node_id,
    :provenance,
    :captured_at,
    layout: :preset,
    clusters: [],
    filters: %{},
    confidence: 0.0
  ]

  @type node_map :: %{
          required(:id) => String.t() | atom(),
          required(:label) => String.t(),
          optional(:type) => atom(),
          optional(:status) => atom(),
          optional(:weight) => number(),
          optional(:confidence) => float(),
          optional(:metadata) => map(),
          optional(:provenance) => Provenance.t() | nil
        }

  @type edge_map :: %{
          required(:id) => String.t() | atom(),
          required(:source) => String.t() | atom(),
          required(:target) => String.t() | atom(),
          optional(:label) => String.t() | nil,
          optional(:type) => atom(),
          optional(:weight) => number(),
          optional(:confidence) => float(),
          optional(:direction) => :directed | :undirected,
          optional(:metadata) => map()
        }

  @type t :: %__MODULE__{
          nodes: [node_map()],
          edges: [edge_map()],
          layout: atom(),
          clusters: [map()],
          filters: map(),
          selected_node_id: String.t() | atom() | nil,
          confidence: float(),
          provenance: Provenance.t() | nil,
          captured_at: DateTime.t() | nil
        }

  @doc "Builds a graph snapshot."
  @spec new(map() | keyword()) :: t()
  def new(attrs) when is_list(attrs), do: new(Map.new(attrs))

  def new(%{} = attrs) do
    %__MODULE__{
      nodes: Map.get(attrs, :nodes, []),
      edges: Map.get(attrs, :edges, []),
      layout: Map.get(attrs, :layout, :preset),
      clusters: Map.get(attrs, :clusters, []),
      filters: Map.get(attrs, :filters, %{}),
      selected_node_id: Map.get(attrs, :selected_node_id),
      confidence: Map.get(attrs, :confidence, 0.0),
      provenance: Map.get(attrs, :provenance),
      captured_at: Map.get(attrs, :captured_at, DateTime.utc_now())
    }
  end

  @doc "Returns the number of nodes."
  @spec node_count(t()) :: non_neg_integer()
  def node_count(%__MODULE__{nodes: nodes}), do: length(nodes)

  @doc "Returns the number of edges."
  @spec edge_count(t()) :: non_neg_integer()
  def edge_count(%__MODULE__{edges: edges}), do: length(edges)

  @doc "True when the snapshot has no topology to render."
  @spec empty?(t()) :: boolean()
  def empty?(%__MODULE__{nodes: [], edges: []}), do: true
  def empty?(_), do: false
end
