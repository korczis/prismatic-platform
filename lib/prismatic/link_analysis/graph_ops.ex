defmodule Prismatic.LinkAnalysis.GraphOps do
  @moduledoc """
  Behaviour for graph operations and entity resolution.

  Handles entity normalization, merging, deduplication, and
  other graph manipulation operations.
  """

  alias Prismatic.LinkAnalysis.Types

  @doc """
  Normalize entities to resolve duplicates and standardize formats.

  Applies normalization rules based on entity type (email, domain, etc.).
  """
  @callback normalize(graph :: Types.graph()) ::
    {:ok, Types.graph()} |
    {:error, term()}

  @doc """
  Find merge candidates - entities that likely represent the same real-world entity.

  Returns groups of entities that should potentially be merged.
  """
  @callback merge_candidates(graph :: Types.graph()) ::
    {:ok, [[Types.entity_id()]]} |
    {:error, term()}

  @doc """
  Merge multiple entities into a single entity.

  Combines attributes, metrics, and re-wires all edges to the target entity.
  """
  @callback merge!(
    graph :: Types.graph(),
    entity_ids :: [Types.entity_id()],
    target_id :: Types.entity_id()
  ) ::
    {:ok, Types.graph_diff()} |
    {:error, term()}

  @doc """
  Remove duplicate edges between the same entities.

  Consolidates multiple edges of the same type into single weighted edges.
  """
  @callback dedup_edges(graph :: Types.graph()) ::
    {:ok, Types.graph_diff()} |
    {:error, term()}

  @doc """
  Resolve entity references and create proper edges.

  Converts textual references in attributes to graph edges.
  """
  @callback resolve_references(graph :: Types.graph()) ::
    {:ok, Types.graph_diff()} |
    {:error, term()}

  @doc """
  Calculate centrality and importance metrics for entities.

  Updates node metrics with centrality scores (degree, betweenness, etc.).
  """
  @callback calculate_centrality(graph :: Types.graph()) ::
    {:ok, %{Types.entity_id() => %{
      degree: non_neg_integer(),
      betweenness: float(),
      closeness: float(),
      pagerank: float()
    }}} |
    {:error, term()}

  @doc """
  Detect communities or clusters in the graph.

  Groups entities into communities based on connection patterns.
  """
  @callback detect_communities(graph :: Types.graph()) ::
    {:ok, %{Types.entity_id() => String.t()}} |
    {:error, term()}

  @doc """
  Validate graph structure and data consistency.

  Checks for orphaned edges, invalid references, and data integrity issues.
  """
  @callback validate(graph :: Types.graph()) ::
    {:ok, :valid} |
    {:error, %{
      errors: [String.t()],
      warnings: [String.t()]
    }}

  @doc """
  Apply layout algorithm to compute node positions.

  Returns position coordinates for graph visualization.
  """
  @callback layout(
    graph :: Types.graph(),
    algorithm :: :force_directed | :hierarchical | :circular | :grid,
    opts :: map()
  ) ::
    {:ok, %{Types.entity_id() => %{x: float(), y: float()}}} |
    {:error, term()}

  @optional_callbacks [
    calculate_centrality: 1,
    detect_communities: 1,
    layout: 3
  ]
end