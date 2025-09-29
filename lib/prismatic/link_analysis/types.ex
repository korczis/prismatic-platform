defmodule Prismatic.LinkAnalysis.Types do
  @moduledoc """
  Core data types for Visual Link Analysis system.

  Provides Maltego-grade entity and relationship modeling with
  comprehensive type system for graph analysis.
  """

  @typedoc "Unique entity identifier"
  @type entity_id :: String.t()

  @typedoc "Edge identifier"
  @type edge_id :: String.t()

  @typedoc "Entity types supported in the graph"
  @type entity_type ::
    :person | :org | :domain | :ip | :email | :phone |
    :asset | :address | :account | :txn | :doc | String.t()

  @typedoc "Relationship kinds between entities"
  @type edge_kind ::
    :owns | :controls | :works_for | :connected_to | :communicates_with |
    :transacts | :resolves_to | :mentions | :references | String.t()

  @typedoc "Graph node with complete metadata"
  @type node :: %{
    id: entity_id(),
    label: String.t(),
    type: entity_type(),
    metrics: %{
      confidence: float(),
      sources: non_neg_integer(),
      recency: float()
    },
    attrs: map(),
    position: %{x: float(), y: float()} | nil,
    pinned: boolean(),
    hidden: boolean(),
    created_at: DateTime.t(),
    updated_at: DateTime.t()
  }

  @typedoc "Graph edge with temporal and weight information"
  @type edge :: %{
    id: edge_id(),
    source: entity_id(),
    target: entity_id(),
    kind: edge_kind(),
    weight: float() | nil,
    observed_at: DateTime.t() | nil,
    attrs: map(),
    created_at: DateTime.t(),
    bidirectional: boolean()
  }

  @typedoc "Complete graph structure"
  @type graph :: %{
    nodes: [node()],
    edges: [edge()],
    metadata: %{
      case_id: String.t() | nil,
      created_at: DateTime.t(),
      node_count: non_neg_integer(),
      edge_count: non_neg_integer()
    }
  }

  @typedoc "Incremental graph updates"
  @type graph_diff :: %{
    nodes: [node()],
    edges: [edge()],
    remove: %{
      nodes: [entity_id()],
      edges: [edge_id()]
    },
    metadata: map()
  }

  @typedoc "Path between entities"
  @type path :: %{
    nodes: [entity_id()],
    edges: [edge_id()],
    length: non_neg_integer(),
    total_weight: float(),
    types: [entity_type()]
  }

  @typedoc "Search result"
  @type search_result :: %{
    id: entity_id(),
    label: String.t(),
    type: entity_type(),
    confidence: float(),
    snippet: String.t() | nil
  }

  @typedoc "Filter specification"
  @type filter_spec :: %{
    entity_types: [entity_type()] | nil,
    edge_kinds: [edge_kind()] | nil,
    confidence_min: float() | nil,
    time_window: %{start: DateTime.t(), end: DateTime.t()} | nil,
    degree_max: non_neg_integer() | nil,
    sources_min: non_neg_integer() | nil
  }

  @typedoc "Transform/operation options"
  @type transform_opts :: %{
    degree_limit: non_neg_integer(),
    fan_out_cap: non_neg_integer(),
    include_types: [entity_type()] | nil,
    exclude_types: [entity_type()] | nil,
    time_window: %{start: DateTime.t(), end: DateTime.t()} | nil,
    confidence_threshold: float()
  }

  @doc """
  Create a new node with default values.
  """
  @spec new_node(entity_id(), String.t(), entity_type()) :: node()
  def new_node(id, label, type) do
    now = DateTime.utc_now()

    %{
      id: id,
      label: label,
      type: type,
      metrics: %{
        confidence: 0.5,
        sources: 0,
        recency: 0.0
      },
      attrs: %{},
      position: nil,
      pinned: false,
      hidden: false,
      created_at: now,
      updated_at: now
    }
  end

  @doc """
  Create a new edge with default values.
  """
  @spec new_edge(entity_id(), entity_id(), edge_kind()) :: edge()
  def new_edge(source, target, kind) do
    id = "#{source}--#{kind}--#{target}"
    now = DateTime.utc_now()

    %{
      id: id,
      source: source,
      target: target,
      kind: kind,
      weight: 1.0,
      observed_at: now,
      attrs: %{},
      created_at: now,
      bidirectional: false
    }
  end

  @doc """
  Create an empty graph.
  """
  @spec empty_graph(String.t() | nil) :: graph()
  def empty_graph(case_id \\ nil) do
    %{
      nodes: [],
      edges: [],
      metadata: %{
        case_id: case_id,
        created_at: DateTime.utc_now(),
        node_count: 0,
        edge_count: 0
      }
    }
  end

  @doc """
  Create an empty graph diff.
  """
  @spec empty_diff() :: graph_diff()
  def empty_diff do
    %{
      nodes: [],
      edges: [],
      remove: %{
        nodes: [],
        edges: []
      },
      metadata: %{}
    }
  end

  @doc """
  Validate entity type.
  """
  @spec valid_entity_type?(term()) :: boolean()
  def valid_entity_type?(type) when type in [:person, :org, :domain, :ip, :email, :phone, :asset, :address, :account, :txn, :doc], do: true
  def valid_entity_type?(type) when is_binary(type), do: String.length(type) < 50
  def valid_entity_type?(_), do: false

  @doc """
  Validate edge kind.
  """
  @spec valid_edge_kind?(term()) :: boolean()
  def valid_edge_kind?(kind) when kind in [:owns, :controls, :works_for, :connected_to, :communicates_with, :transacts, :resolves_to, :mentions, :references], do: true
  def valid_edge_kind?(kind) when is_binary(kind), do: String.length(kind) < 50
  def valid_edge_kind?(_), do: false

  @doc """
  Normalize entity ID for consistent matching.
  """
  @spec normalize_entity_id(String.t(), entity_type()) :: String.t()
  def normalize_entity_id(id, :email), do: String.downcase(String.trim(id))
  def normalize_entity_id(id, :domain), do: String.downcase(String.trim(id))
  def normalize_entity_id(id, :phone), do: String.replace(id, ~r/\D/, "")
  def normalize_entity_id(id, _type), do: String.trim(id)

  @doc """
  Calculate default confidence based on available data.
  """
  @spec calculate_confidence(map()) :: float()
  def calculate_confidence(attrs) do
    base_confidence = 0.3

    # Boost confidence based on available attributes
    boosts = [
      if Map.has_key?(attrs, :verified), do: 0.3, else: 0.0,
      if Map.has_key?(attrs, :official_source), do: 0.2, else: 0.0,
      if Map.has_key?(attrs, :multiple_sources), do: 0.15, else: 0.0,
      if map_size(attrs) > 3, do: 0.1, else: 0.0
    ]

    total_confidence = base_confidence + Enum.sum(boosts)
    min(1.0, total_confidence)
  end
end