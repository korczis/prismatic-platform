defmodule Prismatic.Evidence.Schemas.EvidenceRelationSchema do
  @moduledoc """
  Ecto schema for evidence relations in the Evidence Graph Layer.

  This schema provides persistent storage for evidence relations (edges)
  in PostgreSQL, supporting the append-only semantics of the Evidence Graph.

  ## Table: evidence_relations

  Stores edges between evidence nodes with:
  - Source and target node references
  - Edge type classification
  - Confidence scoring
  - Evidence vault references for audit trail
  - Relation-specific metadata

  ## Indexes

  - `idx_evidence_relations_source_node_id` - Outgoing edge queries
  - `idx_evidence_relations_target_node_id` - Incoming edge queries
  - `idx_evidence_relations_edge_type` - Edge type filtering
  - `idx_evidence_relations_confidence` - Confidence filtering

  """

  use Ecto.Schema
  import Ecto.Changeset
  import Ecto.Query

  alias Prismatic.Repo
  alias Prismatic.Evidence.Schemas.EvidenceNodeSchema

  @primary_key {:id, :binary_id, autogenerate: false}
  @foreign_key_type :binary_id
  @timestamps_opts [type: :utc_datetime]

  @valid_edge_types ~w(
    represents owns controls linked_to employed_by member_of
    located_at communicates_with registered_to associated_with
    derived_from references supersedes
  )a

  schema "evidence_relations" do
    field :edge_type, Ecto.Enum, values: @valid_edge_types
    field :confidence, :float
    field :evidence_ref, :string
    field :metadata, :map, default: %{}

    belongs_to :source_node, EvidenceNodeSchema, type: :binary_id
    belongs_to :target_node, EvidenceNodeSchema, type: :binary_id

    timestamps()
  end

  @required_fields [:id, :source_node_id, :target_node_id, :edge_type, :confidence]
  @optional_fields [:evidence_ref, :metadata]

  @doc """
  Creates a changeset for inserting or updating an evidence relation.

  ## Parameters

  - `relation` - The evidence relation schema (or empty struct for insert)
  - `attrs` - Attributes to set

  ## Validations

  - Required fields: id, source_node_id, target_node_id, edge_type, confidence
  - Confidence must be between 0.0 and 1.0
  - Edge type must be a valid edge type
  - Source and target nodes must be different

  """
  @spec changeset(%__MODULE__{}, map()) :: Ecto.Changeset.t()
  def changeset(relation, attrs) do
    relation
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> validate_inclusion(:edge_type, @valid_edge_types)
    |> validate_number(:confidence, greater_than_or_equal_to: 0.0, less_than_or_equal_to: 1.0)
    |> validate_different_nodes()
    |> foreign_key_constraint(:source_node_id)
    |> foreign_key_constraint(:target_node_id)
  end

  @doc """
  Inserts a new evidence relation.

  ## Examples

      {:ok, relation} = EvidenceRelationSchema.insert(%{
        id: "evrel-123",
        source_node_id: "evnode-456",
        target_node_id: "evnode-789",
        edge_type: :owns,
        confidence: 0.85
      })

  """
  @spec insert(map()) :: {:ok, %__MODULE__{}} | {:error, Ecto.Changeset.t()}
  def insert(attrs) do
    %__MODULE__{}
    |> changeset(attrs)
    |> Repo.insert()
  end

  @doc """
  Gets an evidence relation by ID.

  ## Examples

      {:ok, relation} = EvidenceRelationSchema.get("evrel-123")
      {:error, :not_found} = EvidenceRelationSchema.get("nonexistent")

  """
  @spec get(binary()) :: {:ok, %__MODULE__{}} | {:error, :not_found}
  def get(id) do
    case Repo.get(__MODULE__, id) do
      nil -> {:error, :not_found}
      relation -> {:ok, relation}
    end
  end

  @doc """
  Lists all outgoing relations from a node.

  ## Parameters

  - `source_node_id` - Source node identifier
  - `opts` - Query options:
    - `:edge_type` - Filter by edge type
    - `:min_confidence` - Minimum confidence threshold
    - `:limit` - Maximum results

  ## Examples

      relations = EvidenceRelationSchema.list_outgoing("evnode-123")
      ownership = EvidenceRelationSchema.list_outgoing("evnode-123", edge_type: :owns)

  """
  @spec list_outgoing(binary(), keyword()) :: [%__MODULE__{}]
  def list_outgoing(source_node_id, opts \\ []) do
    base_query =
      from r in __MODULE__,
        where: r.source_node_id == ^source_node_id,
        order_by: [desc: r.confidence, desc: r.inserted_at]

    base_query
    |> apply_filters(opts)
    |> apply_limit(opts)
    |> Repo.all()
  end

  @doc """
  Lists all incoming relations to a node.

  ## Parameters

  - `target_node_id` - Target node identifier
  - `opts` - Query options (same as list_outgoing)

  ## Examples

      relations = EvidenceRelationSchema.list_incoming("evnode-456")

  """
  @spec list_incoming(binary(), keyword()) :: [%__MODULE__{}]
  def list_incoming(target_node_id, opts \\ []) do
    base_query =
      from r in __MODULE__,
        where: r.target_node_id == ^target_node_id,
        order_by: [desc: r.confidence, desc: r.inserted_at]

    base_query
    |> apply_filters(opts)
    |> apply_limit(opts)
    |> Repo.all()
  end

  @doc """
  Lists relations by edge type.

  ## Examples

      ownership_relations = EvidenceRelationSchema.list_by_type(:owns)

  """
  @spec list_by_type(atom(), keyword()) :: [%__MODULE__{}]
  def list_by_type(edge_type, opts \\ []) do
    base_query =
      from r in __MODULE__,
        where: r.edge_type == ^edge_type,
        order_by: [desc: r.inserted_at]

    base_query
    |> apply_filters(opts)
    |> apply_limit(opts)
    |> Repo.all()
  end

  @doc """
  Updates relation confidence.

  ## Examples

      {:ok, relation} = EvidenceRelationSchema.update_confidence("evrel-123", 0.95)

  """
  @spec update_confidence(binary(), float()) :: {:ok, %__MODULE__{}} | {:error, term()}
  def update_confidence(id, new_confidence) when is_float(new_confidence) do
    case get(id) do
      {:ok, relation} ->
        # Store previous confidence in metadata for audit trail
        history = Map.get(relation.metadata, "confidence_history", [])

        updated_history = [
          %{
            "confidence" => relation.confidence,
            "updated_at" => DateTime.to_iso8601(DateTime.utc_now() |> DateTime.truncate(:second))
          }
          | history
        ]

        updated_metadata = Map.put(relation.metadata, "confidence_history", updated_history)

        relation
        |> change(%{confidence: new_confidence, metadata: updated_metadata})
        |> Repo.update()

      error ->
        error
    end
  end

  @doc """
  Counts relations by edge type.

  ## Examples

      counts = EvidenceRelationSchema.count_by_type()
      # => %{owns: 15, controls: 8, linked_to: 23}

  """
  @spec count_by_type() :: map()
  def count_by_type do
    query =
      from r in __MODULE__,
        group_by: r.edge_type,
        select: {r.edge_type, count(r.id)},
        limit: 1000

    query
    |> Repo.all()
    |> Map.new()
  end

  @doc """
  Gets all relations between two nodes.

  ## Examples

      relations = EvidenceRelationSchema.get_between("evnode-123", "evnode-456")

  """
  @spec get_between(binary(), binary()) :: [%__MODULE__{}]
  def get_between(node_id_1, node_id_2) do
    query =
      from r in __MODULE__,
        where:
          (r.source_node_id == ^node_id_1 and r.target_node_id == ^node_id_2) or
            (r.source_node_id == ^node_id_2 and r.target_node_id == ^node_id_1),
        order_by: [desc: r.inserted_at],
        limit: 1000

    Repo.all(query)
  end

  @doc """
  Performs graph traversal from a starting node.

  Returns all reachable node IDs within the specified depth.

  ## Parameters

  - `start_node_id` - Starting node identifier
  - `opts` - Traversal options:
    - `:depth` - Maximum traversal depth (default: 3)
    - `:direction` - :outgoing, :incoming, or :both (default: :outgoing)
    - `:edge_types` - Filter by edge types

  ## Examples

      {:ok, reachable} = EvidenceRelationSchema.traverse("evnode-123", depth: 2)

  """
  @spec traverse(binary(), keyword()) :: {:ok, [binary()]}
  def traverse(start_node_id, opts \\ []) do
    max_depth = Keyword.get(opts, :depth, 3)
    direction = Keyword.get(opts, :direction, :outgoing)
    edge_types = Keyword.get(opts, :edge_types, nil)

    visited = MapSet.new([start_node_id])
    queue = [{start_node_id, 0}]

    result = do_traverse(queue, visited, max_depth, direction, edge_types)

    {:ok, MapSet.to_list(result) -- [start_node_id]}
  end

  # Private functions

  @spec validate_different_nodes(Ecto.Changeset.t()) :: Ecto.Changeset.t()
  defp validate_different_nodes(changeset) do
    source_id = get_field(changeset, :source_node_id)
    target_id = get_field(changeset, :target_node_id)

    if source_id && target_id && source_id == target_id do
      add_error(changeset, :target_node_id, "must be different from source node")
    else
      changeset
    end
  end

  @spec apply_filters(Ecto.Query.t(), keyword()) :: Ecto.Query.t()
  defp apply_filters(query, opts) do
    Enum.reduce(opts, query, fn
      {:edge_type, edge_type}, q when not is_nil(edge_type) ->
        from r in q, where: r.edge_type == ^edge_type

      {:edge_types, edge_types}, q when is_list(edge_types) ->
        from r in q, where: r.edge_type in ^edge_types

      {:min_confidence, min}, q when is_float(min) ->
        from r in q, where: r.confidence >= ^min

      _other, q ->
        q
    end)
  end

  @spec apply_limit(Ecto.Query.t(), keyword()) :: Ecto.Query.t()
  defp apply_limit(query, opts) do
    case Keyword.get(opts, :limit) do
      nil -> from(q in query, limit: 1000)
      limit -> from(q in query, limit: ^limit)
    end
  end

  @spec do_traverse([{binary(), integer()}], MapSet.t(), integer(), atom(), [atom()] | nil) ::
          MapSet.t()
  defp do_traverse([], visited, _max_depth, _direction, _edge_types), do: visited

  defp do_traverse([{_node_id, depth} | rest], visited, max_depth, direction, edge_types)
       when depth >= max_depth do
    do_traverse(rest, visited, max_depth, direction, edge_types)
  end

  defp do_traverse([{node_id, depth} | rest], visited, max_depth, direction, edge_types) do
    neighbors = get_neighbors(node_id, direction, edge_types)

    new_neighbors = Enum.reject(neighbors, &MapSet.member?(visited, &1))
    new_visited = Enum.reduce(new_neighbors, visited, &MapSet.put(&2, &1))
    new_queue = rest ++ Enum.map(new_neighbors, fn id -> {id, depth + 1} end)

    do_traverse(new_queue, new_visited, max_depth, direction, edge_types)
  end

  @spec get_neighbors(binary(), atom(), [atom()] | nil) :: [binary()]
  defp get_neighbors(node_id, direction, edge_types) do
    case direction do
      :outgoing ->
        get_outgoing_neighbors(node_id, edge_types)

      :incoming ->
        get_incoming_neighbors(node_id, edge_types)

      :both ->
        outgoing = get_outgoing_neighbors(node_id, edge_types)
        incoming = get_incoming_neighbors(node_id, edge_types)
        Enum.uniq(outgoing ++ incoming)
    end
  end

  @spec get_outgoing_neighbors(binary(), [atom()] | nil) :: [binary()]
  defp get_outgoing_neighbors(node_id, nil) do
    query =
      from r in __MODULE__,
        where: r.source_node_id == ^node_id,
        select: r.target_node_id,
        limit: 1000

    Repo.all(query)
  end

  defp get_outgoing_neighbors(node_id, edge_types) do
    query =
      from r in __MODULE__,
        where: r.source_node_id == ^node_id and r.edge_type in ^edge_types,
        select: r.target_node_id,
        limit: 1000

    Repo.all(query)
  end

  @spec get_incoming_neighbors(binary(), [atom()] | nil) :: [binary()]
  defp get_incoming_neighbors(node_id, nil) do
    query =
      from r in __MODULE__,
        where: r.target_node_id == ^node_id,
        select: r.source_node_id,
        limit: 1000

    Repo.all(query)
  end

  defp get_incoming_neighbors(node_id, edge_types) do
    query =
      from r in __MODULE__,
        where: r.target_node_id == ^node_id and r.edge_type in ^edge_types,
        select: r.source_node_id,
        limit: 1000

    Repo.all(query)
  end
end
