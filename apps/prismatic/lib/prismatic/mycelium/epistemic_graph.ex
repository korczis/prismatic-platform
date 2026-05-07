defmodule Prismatic.Mycelium.EpistemicGraph do
  @moduledoc """
  Epistemic Graph - Knowledge representation system for the Prismatic Platform.

  This module provides a graph-based structure for representing beliefs, observations,
  actions, hypotheses, and generalizations with confidence tracking, provenance,
  and relationship modeling.

  ## Core Concepts

  - **Node**: Represents a piece of knowledge (belief, observation, action, hypothesis, generalization)
  - **Edge**: Represents a relationship between nodes (supports, contradicts, derives, explains, observes)
  - **Confidence**: Quantified certainty level (0.0-1.0)
  - **Entropy**: Quantified uncertainty/disorder (0.0-1.0)
  - **Provenance**: Traceable origin and influence chain

  ## Usage

      # Create a belief node
      {:ok, node} = EpistemicGraph.insert_node(:belief, %{claim: "Sky is blue"},
        confidence: 0.95, source: :observation_agent)

      # Create a supporting observation
      {:ok, obs} = EpistemicGraph.insert_node(:observation, %{data: "Blue wavelength detected"},
        confidence: 0.98, source: :sensor_123)

      # Link observation supporting belief
      {:ok, edge} = EpistemicGraph.link_nodes(obs.id, node.id, :supports, 0.9)

  ## Node Types

  - `:belief` - Accepted claim or proposition
  - `:observation` - Raw data or measurement
  - `:action` - Performed operation or intervention
  - `:hypothesis` - Tentative explanation requiring validation
  - `:generalization` - Pattern abstracted from multiple instances

  ## Edge Relations

  - `:supports` - Evidence strengthening a claim
  - `:contradicts` - Evidence weakening a claim
  - `:derives` - Logical consequence relationship
  - `:explains` - Causal or explanatory relationship
  - `:observes` - Measurement or detection relationship
  """

  alias Prismatic.Mycelium.EpistemicGraph.{Edge, Node}

  @type node_type :: :belief | :observation | :action | :hypothesis | :generalization
  @type relation_type :: :supports | :contradicts | :derives | :explains | :observes
  @type confidence :: float()
  @type entropy :: float()
  @type node_id :: binary()

  @doc """
  Inserts a new node into the epistemic graph.

  ## Parameters

  - `type` - Node type (`:belief`, `:observation`, `:action`, `:hypothesis`, `:generalization`)
  - `content` - Any serializable term representing the node's data
  - `opts` - Optional parameters:
    - `:confidence` - Confidence level (0.0-1.0), defaults to 0.5
    - `:entropy` - Uncertainty level (0.0-1.0), defaults to 0.5
    - `:source` - Source identifier (atom)
    - `:context` - Reference to case/session
    - `:provenance` - List of `{source, weight, description}` tuples
    - `:metadata` - Additional metadata map

  ## Returns

  - `{:ok, %Node{}}` on success
  - `{:error, term()}` on validation failure

  ## Examples

      iex> insert_node(:belief, %{claim: "Database is healthy"}, confidence: 0.95)
      {:ok, %Node{type: :belief, confidence: 0.95, ...}}

      iex> insert_node(:invalid_type, %{})
      {:error, :invalid_node_type}
  """
  @callback insert_node(node_type(), any(), keyword()) ::
              {:ok, Node.t()} | {:error, term()}

  @doc """
  Creates a directed edge linking two nodes.

  ## Parameters

  - `from_id` - Source node ID
  - `to_id` - Target node ID
  - `relation` - Relationship type (`:supports`, `:contradicts`, `:derives`, `:explains`, `:observes`)
  - `weight` - Influence weight (0.0-1.0), defaults to 1.0
  - `meta` - Optional metadata map

  ## Returns

  - `{:ok, %Edge{}}` on success
  - `{:error, term()}` on validation failure or missing nodes

  ## Examples

      # Example:
      # {:ok, edge} = link_nodes(obs_id, belief_id, :supports, 0.8)
      # {:ok, %Edge{relation: :supports, weight: 0.8, ...}}

      # Error case:
      # link_nodes("invalid", belief_id, :supports)
      # {:error, :node_not_found}
  """
  @callback link_nodes(node_id(), node_id(), relation_type(), float(), map()) ::
              {:ok, Edge.t()} | {:error, term()}

  @doc """
  Retrieves a node by ID.

  ## Parameters

  - `id` - Node UUID

  ## Returns

  - `{:ok, %Node{}}` if found
  - `{:error, :not_found}` if missing

  ## Examples

      # Example:
      # get_node("550e8400-e29b-41d4-a716-446655440000")
      # {:ok, %Node{id: "550e8400-e29b-41d4-a716-446655440000", ...}}
  """
  @callback get_node(node_id()) :: {:ok, Node.t()} | {:error, :not_found}

  @doc """
  Retrieves all edges connected to a node (incoming or outgoing).

  ## Parameters

  - `node_id` - Node UUID

  ## Returns

  - `{:ok, [%Edge{}]}` list of edges (may be empty)

  ## Examples

      iex> get_edges(node_id)
      {:ok, [%Edge{from: ^node_id, ...}, %Edge{to: ^node_id, ...}]}
  """
  @callback get_edges(node_id()) :: {:ok, [Edge.t()]}

  @doc """
  Lists nodes matching optional filters.

  ## Parameters

  - `filters` - Map of filter criteria:
    - `:type` - Node type filter
    - `:source` - Source filter
    - `:min_confidence` - Minimum confidence threshold
    - `:max_entropy` - Maximum entropy threshold
    - `:context` - Context filter
    - `:since` - DateTime filter (nodes created after)

  ## Returns

  - `{:ok, [%Node{}]}` list of matching nodes

  ## Examples

      # Example:
      # list_nodes(%{type: :belief, min_confidence: 0.9})
      # {:ok, [%Node{type: :belief, confidence: 0.95}, ...]}
  """
  @callback list_nodes(map()) :: {:ok, [Node.t()]}

  @doc """
  Deletes a node and all connected edges.

  ## Parameters

  - `id` - Node UUID

  ## Returns

  - `:ok` on success
  - `{:error, term()}` on failure

  ## Examples

      iex> delete_node(node_id)
      :ok
  """
  @callback delete_node(node_id()) :: :ok | {:error, term()}

  @doc """
  Updates the confidence level of a node.

  ## Parameters

  - `id` - Node UUID
  - `new_confidence` - New confidence value (0.0-1.0)

  ## Returns

  - `{:ok, %Node{}}` with updated confidence
  - `{:error, term()}` on validation failure

  ## Examples

      iex> update_confidence(node_id, 0.85)
      {:ok, %Node{confidence: 0.85, ...}}
  """
  @callback update_confidence(node_id(), confidence()) ::
              {:ok, Node.t()} | {:error, term()}
end
