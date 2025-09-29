defmodule Prismatic.LinkAnalysis.Source do
  @moduledoc """
  Behaviour for data sources in Visual Link Analysis.

  Defines the contract for fetching entities, relationships, and
  performing graph operations against various backends (OSINT,
  storage adapters, external APIs).
  """

  alias Prismatic.LinkAnalysis.Types

  @doc """
  Search for entities matching the given query.

  Returns a list of search results with relevance scoring.
  """
  @callback search(query :: String.t(), opts :: Types.transform_opts()) ::
    {:ok, %{hits: [Types.search_result()], total: non_neg_integer()}} |
    {:error, term()}

  @doc """
  Get immediate neighbors of an entity.

  Returns connected nodes and edges with configurable limits.
  """
  @callback neighbors(id :: Types.entity_id(), opts :: Types.transform_opts()) ::
    {:ok, Types.graph_diff()} |
    {:error, term()}

  @doc """
  Get neighbors filtered by specific type.

  Useful for expand-by-type operations in the UI.
  """
  @callback neighbors_by_type(
    id :: Types.entity_id(),
    type :: Types.entity_type(),
    opts :: Types.transform_opts()
  ) ::
    {:ok, Types.graph_diff()} |
    {:error, term()}

  @doc """
  Find paths between two entities.

  Returns shortest paths with optional constraints on types and depth.
  """
  @callback find_paths(
    from_id :: Types.entity_id(),
    to_id :: Types.entity_id(),
    opts :: %{
      max_length: non_neg_integer(),
      max_paths: non_neg_integer(),
      allowed_types: [Types.entity_type()] | nil,
      allowed_kinds: [Types.edge_kind()] | nil
    }
  ) ::
    {:ok, [Types.path()]} |
    {:error, term()}

  @doc """
  Enrich an entity with additional data from external sources.

  Updates metrics and attributes based on OSINT or other enrichment.
  """
  @callback enrich(
    id :: Types.entity_id(),
    kind :: String.t(),
    opts :: map()
  ) ::
    {:ok, %{metrics: map(), attrs: map()}} |
    {:error, term()}

  @doc """
  Get entity details by ID.

  Returns complete entity information including all attributes.
  """
  @callback get_entity(id :: Types.entity_id()) ::
    {:ok, Types.node()} |
    {:error, :not_found} |
    {:error, term()}

  @doc """
  Get entities by their IDs in batch.

  Efficient bulk lookup for multiple entities.
  """
  @callback get_entities([Types.entity_id()]) ::
    {:ok, [Types.node()]} |
    {:error, term()}

  @doc """
  Filter graph based on criteria.

  Server-side filtering for performance with large graphs.
  """
  @callback apply_filter(
    graph :: Types.graph(),
    filter :: Types.filter_spec()
  ) ::
    {:ok, Types.graph_diff()} |
    {:error, term()}

  @doc """
  Get timeline data for entities within a time window.

  Returns temporal information about when relationships were observed.
  """
  @callback timeline_data(
    entity_ids :: [Types.entity_id()],
    time_window :: %{start: DateTime.t(), end: DateTime.t()}
  ) ::
    {:ok, %{
      events: [%{
        timestamp: DateTime.t(),
        entity_id: Types.entity_id(),
        event_type: String.t(),
        description: String.t()
      }],
      histogram: %{buckets: [non_neg_integer()], range: %{start: DateTime.t(), end: DateTime.t()}}
    }} |
    {:error, term()}

  @doc """
  Get statistics about the graph data.

  Provides counts and metrics for UI display.
  """
  @callback get_stats() ::
    {:ok, %{
      entity_count: non_neg_integer(),
      edge_count: non_neg_integer(),
      entity_types: %{Types.entity_type() => non_neg_integer()},
      edge_kinds: %{Types.edge_kind() => non_neg_integer()},
      last_updated: DateTime.t()
    }} |
    {:error, term()}

  @optional_callbacks [
    timeline_data: 2,
    get_stats: 0
  ]
end