defmodule Prismatic.Evidence.Schemas.EvidenceNodeSchema do
  @moduledoc """
  Ecto schema for evidence nodes in the Evidence Graph Layer.

  This schema provides persistent storage for evidence nodes in PostgreSQL,
  supporting the append-only semantics of the Evidence Graph.

  ## Table: evidence_nodes

  Stores normalized evidence node data with:
  - Multi-tenant isolation via tenant_id
  - Full-text search support via GIN indexes on attributes
  - Efficient type-based queries via type index
  - Source attribution for provenance tracking

  ## Indexes

  - `idx_evidence_nodes_tenant_id` - Multi-tenant queries
  - `idx_evidence_nodes_type` - Type-based filtering
  - `idx_evidence_nodes_source` - Source-based filtering
  - `idx_evidence_nodes_investigation_id` - Investigation scoping
  - `idx_evidence_nodes_attributes` - GIN index for JSONB queries
  - `idx_evidence_nodes_status` - Status filtering

  """

  use Ecto.Schema
  import Ecto.Changeset
  import Ecto.Query

  alias Prismatic.Evidence.Schemas.EvidenceRelationSchema
  alias Prismatic.Repo

  @primary_key {:id, :binary_id, autogenerate: false}
  @foreign_key_type :binary_id
  @timestamps_opts [type: :utc_datetime]

  @valid_node_types ~w(
    person company domain email address phone ip
    document credential social_profile financial vehicle property
  )a

  @valid_sources ~w(
    ares or whois github linkedin breach_data llm
    manual osint_engine czech_court isir
  )a

  @valid_statuses ~w(active inactive superseded)a

  schema "evidence_nodes" do
    field :tenant_id, :string
    field :investigation_id, :string
    field :type, Ecto.Enum, values: @valid_node_types
    field :source, Ecto.Enum, values: @valid_sources
    field :attributes, :map, default: %{}
    field :confidence, :float
    field :status, Ecto.Enum, values: @valid_statuses, default: :active
    field :version, :integer, default: 1
    field :metadata, :map, default: %{}

    has_many :outgoing_relations, EvidenceRelationSchema, foreign_key: :source_node_id
    has_many :incoming_relations, EvidenceRelationSchema, foreign_key: :target_node_id

    timestamps()
  end

  @required_fields [:id, :tenant_id, :investigation_id, :type, :source, :attributes, :confidence]
  @optional_fields [:status, :version, :metadata]

  @doc """
  Creates a changeset for inserting or updating an evidence node.

  ## Parameters

  - `node` - The evidence node schema (or empty struct for insert)
  - `attrs` - Attributes to set

  ## Validations

  - Required fields: id, tenant_id, investigation_id, type, source, attributes, confidence
  - Confidence must be between 0.0 and 1.0
  - Type must be a valid node type
  - Source must be a valid source type

  """
  @spec changeset(%__MODULE__{}, map()) :: Ecto.Changeset.t()
  def changeset(node, attrs) do
    node
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> validate_inclusion(:type, @valid_node_types)
    |> validate_inclusion(:source, @valid_sources)
    |> validate_inclusion(:status, @valid_statuses)
    |> validate_number(:confidence, greater_than_or_equal_to: 0.0, less_than_or_equal_to: 1.0)
    |> validate_length(:tenant_id, min: 1)
    |> validate_length(:investigation_id, min: 1)
  end

  @doc """
  Inserts a new evidence node.

  ## Examples

      {:ok, node} = EvidenceNodeSchema.insert(%{
        id: "evnode-123",
        tenant_id: "tenant-456",
        investigation_id: "inv-789",
        type: :company,
        source: :ares,
        attributes: %{name: "Acme Corp"},
        confidence: 0.9
      })

  """
  @spec insert(map()) :: {:ok, %__MODULE__{}} | {:error, Ecto.Changeset.t()}
  def insert(attrs) do
    %__MODULE__{}
    |> changeset(attrs)
    |> Repo.insert()
  end

  @doc """
  Gets an evidence node by ID.

  ## Examples

      {:ok, node} = EvidenceNodeSchema.get("evnode-123")
      {:error, :not_found} = EvidenceNodeSchema.get("nonexistent")

  """
  @spec get(binary()) :: {:ok, %__MODULE__{}} | {:error, :not_found}
  def get(id) do
    case Repo.get(__MODULE__, id) do
      nil -> {:error, :not_found}
      node -> {:ok, node}
    end
  end

  @doc """
  Gets an evidence node by ID, scoped by tenant.

  Ensures multi-tenant isolation.

  ## Examples

      {:ok, node} = EvidenceNodeSchema.get_by_tenant("evnode-123", "tenant-456")

  """
  @spec get_by_tenant(binary(), binary()) :: {:ok, %__MODULE__{}} | {:error, :not_found}
  def get_by_tenant(id, tenant_id) do
    query =
      from n in __MODULE__,
        where: n.id == ^id and n.tenant_id == ^tenant_id

    case Repo.one(query) do
      nil -> {:error, :not_found}
      node -> {:ok, node}
    end
  end

  @doc """
  Lists evidence nodes for an investigation.

  ## Parameters

  - `investigation_id` - Investigation identifier
  - `opts` - Query options:
    - `:tenant_id` - Required tenant filter
    - `:type` - Filter by node type
    - `:source` - Filter by source
    - `:status` - Filter by status
    - `:min_confidence` - Minimum confidence threshold
    - `:limit` - Maximum results
    - `:offset` - Results offset

  ## Examples

      nodes = EvidenceNodeSchema.list_by_investigation("inv-123", tenant_id: "tenant-456")
      companies = EvidenceNodeSchema.list_by_investigation("inv-123",
        tenant_id: "tenant-456",
        type: :company
      )

  """
  @spec list_by_investigation(binary(), keyword()) :: [%__MODULE__{}]
  def list_by_investigation(investigation_id, opts \\ []) do
    tenant_id = Keyword.fetch!(opts, :tenant_id)

    base_query =
      from n in __MODULE__,
        where: n.investigation_id == ^investigation_id and n.tenant_id == ^tenant_id,
        order_by: [desc: n.inserted_at]

    base_query
    |> apply_filters(opts)
    |> apply_pagination(opts)
    |> Repo.all()
  end

  @doc """
  Lists evidence nodes by type for an investigation.

  ## Examples

      companies = EvidenceNodeSchema.list_by_type(:company, "inv-123", "tenant-456")

  """
  @spec list_by_type(atom(), binary(), binary()) :: [%__MODULE__{}]
  def list_by_type(type, investigation_id, tenant_id) do
    query =
      from n in __MODULE__,
        where:
          n.type == ^type and
            n.investigation_id == ^investigation_id and
            n.tenant_id == ^tenant_id,
        order_by: [desc: n.inserted_at],
        limit: 1000

    Repo.all(query)
  end

  @doc """
  Marks a node as superseded (append-only delete).

  ## Examples

      {:ok, node} = EvidenceNodeSchema.supersede("evnode-123")

  """
  @spec supersede(binary()) :: {:ok, %__MODULE__{}} | {:error, term()}
  def supersede(id) do
    case get(id) do
      {:ok, node} ->
        node
        |> change(%{status: :superseded, version: node.version + 1})
        |> Repo.update()

      error ->
        error
    end
  end

  @doc """
  Updates node attributes (creates new version).

  ## Examples

      {:ok, node} = EvidenceNodeSchema.update_attributes("evnode-123", %{role: "CTO"})

  """
  @spec update_attributes(binary(), map()) :: {:ok, %__MODULE__{}} | {:error, term()}
  def update_attributes(id, new_attributes) do
    case get(id) do
      {:ok, node} ->
        merged_attributes = Map.merge(node.attributes, new_attributes)

        # Store history in metadata
        history = Map.get(node.metadata, "attribute_history", [])

        updated_history = [
          %{"attributes" => node.attributes, "updated_at" => DateTime.to_iso8601(node.updated_at)}
          | history
        ]

        updated_metadata = Map.put(node.metadata, "attribute_history", updated_history)

        node
        |> change(%{
          attributes: merged_attributes,
          metadata: updated_metadata,
          version: node.version + 1
        })
        |> Repo.update()

      error ->
        error
    end
  end

  @doc """
  Counts nodes by type for an investigation.

  ## Examples

      counts = EvidenceNodeSchema.count_by_type("inv-123", "tenant-456")
      # => %{company: 5, person: 12, email: 8}

  """
  @spec count_by_type(binary(), binary()) :: map()
  def count_by_type(investigation_id, tenant_id) do
    query =
      from n in __MODULE__,
        where: n.investigation_id == ^investigation_id and n.tenant_id == ^tenant_id,
        group_by: n.type,
        select: {n.type, count(n.id)},
        limit: 1000

    query
    |> Repo.all()
    |> Map.new()
  end

  @doc """
  Searches nodes by attributes using JSONB queries.

  ## Examples

      # Find companies with specific name
      nodes = EvidenceNodeSchema.search_by_attributes("inv-123", "tenant-456", %{
        "name" => "Acme"
      })

  """
  @spec search_by_attributes(binary(), binary(), map()) :: [%__MODULE__{}]
  def search_by_attributes(investigation_id, tenant_id, attribute_filters) do
    base_query =
      from n in __MODULE__,
        where: n.investigation_id == ^investigation_id and n.tenant_id == ^tenant_id

    query =
      Enum.reduce(attribute_filters, base_query, fn {key, value}, q ->
        from n in q,
          where: fragment("? @> ?", n.attributes, ^%{key => value})
      end)

    query
    |> limit(1000)
    |> Repo.all()
  end

  # Private functions

  @spec apply_filters(Ecto.Query.t(), keyword()) :: Ecto.Query.t()
  defp apply_filters(query, opts) do
    Enum.reduce(opts, query, fn
      {:type, type}, q when not is_nil(type) ->
        from n in q, where: n.type == ^type

      {:source, source}, q when not is_nil(source) ->
        from n in q, where: n.source == ^source

      {:status, status}, q when not is_nil(status) ->
        from n in q, where: n.status == ^status

      {:min_confidence, min}, q when is_float(min) ->
        from n in q, where: n.confidence >= ^min

      _other, q ->
        q
    end)
  end

  @spec apply_pagination(Ecto.Query.t(), keyword()) :: Ecto.Query.t()
  defp apply_pagination(query, opts) do
    query
    |> maybe_limit(Keyword.get(opts, :limit))
    |> maybe_offset(Keyword.get(opts, :offset))
  end

  @spec maybe_limit(Ecto.Query.t(), integer() | nil) :: Ecto.Query.t()
  defp maybe_limit(query, nil), do: from(q in query, limit: 1000)
  defp maybe_limit(query, limit), do: from(q in query, limit: ^limit)

  @spec maybe_offset(Ecto.Query.t(), integer() | nil) :: Ecto.Query.t()
  defp maybe_offset(query, nil), do: query
  defp maybe_offset(query, offset), do: from(q in query, offset: ^offset)
end
