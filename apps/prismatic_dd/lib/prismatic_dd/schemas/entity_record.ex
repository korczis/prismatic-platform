defmodule PrismaticDd.Schemas.EntityRecord do
  @moduledoc """
  Ecto schema for DD entities in PostgreSQL fortress.

  PostgreSQL is the single source of truth. Graph-like design supports
  extensible attributes and relationships without schema changes.

  ## Fields

  - `type` - Entity type (person, company, domain, asset, document)
  - `source_group` - Which OSINT group this entity came from
  - `source_id` - Original ID from the source system (for dedup)
  - `content_hash` - SHA256 of normalized attributes (for diff detection)
  - `fetch_version` - Increments on each fetch cycle
  - `status` - Entity lifecycle: active, stale, archived, merged
  - `identifiers` - Map of identifier types to values (ICO, birth_date, etc.)
  - `attributes` - Flexible key-value storage (graph-like extensibility)
  - `metadata` - Processing metadata (timestamps, source info, etc.)
  """

  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, Ecto.UUID, autogenerate: true}
  @foreign_key_type Ecto.UUID

  @type t :: %__MODULE__{}

  @source_groups ~w(forbes parliament senate local_gov sanctions pep top_firms ares_sweep isir court_parties)
  @entity_types ~w(person company domain asset document)
  @statuses ~w(active stale archived merged)

  schema "dd_entities" do
    field :type, :string
    field :name, :string
    field :source_group, :string
    field :source_id, :string
    field :content_hash, :string
    field :fetch_version, :integer, default: 1
    field :status, :string, default: "active"
    field :identifiers, :map, default: %{}
    field :attributes, :map, default: %{}
    field :metadata, :map, default: %{}

    has_many :outgoing_relationships, PrismaticDd.Schemas.RelationshipRecord,
      foreign_key: :from_entity_id

    has_many :incoming_relationships, PrismaticDd.Schemas.RelationshipRecord,
      foreign_key: :to_entity_id

    has_many :entity_attributes, PrismaticDd.Schemas.EntityAttribute,
      foreign_key: :entity_id

    timestamps(type: :utc_datetime_usec)
  end

  @required_fields ~w(type name source_group)a
  @optional_fields ~w(source_id content_hash fetch_version status identifiers attributes metadata)a

  @doc """
  Changeset for creating/updating entity records.
  """
  @spec changeset(t() | Ecto.Changeset.t(), map()) :: Ecto.Changeset.t()
  def changeset(record, attrs) do
    record
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> validate_inclusion(:type, @entity_types)
    |> validate_inclusion(:source_group, @source_groups)
    |> validate_inclusion(:status, @statuses)
    |> validate_length(:name, min: 1, max: 500)
    |> unique_constraint([:source_group, :source_id], name: :dd_entities_source_idx)
  end

  @doc """
  Returns valid source groups.
  """
  @spec source_groups() :: [String.t()]
  def source_groups, do: @source_groups

  @doc """
  Returns valid entity types.
  """
  @spec entity_types() :: [String.t()]
  def entity_types, do: @entity_types

  @doc """
  Computes content hash from entity attributes for diff detection.
  """
  @spec compute_content_hash(map()) :: String.t()
  def compute_content_hash(attrs) when is_map(attrs) do
    attrs
    |> Jason.encode!()
    |> then(&:crypto.hash(:sha256, &1))
    |> Base.encode16(case: :lower)
  end

  @doc """
  Creates an Ecto changeset from a `PrismaticDd.Entity` struct for persistence.
  """
  @spec from_entity(PrismaticDd.Entity.t(), String.t() | nil) :: Ecto.Changeset.t()
  def from_entity(%PrismaticDd.Entity{} = entity, group) do
    attrs = %{
      id: entity.id,
      type: to_string(entity.type),
      name: entity.name,
      source_group: group || "unknown",
      identifiers: entity.identifiers || %{},
      attributes: entity.attributes || %{},
      metadata: entity.metadata || %{}
    }

    changeset(struct(__MODULE__), attrs)
  end

  @doc """
  Converts an `EntityRecord` schema struct to a `PrismaticDd.Entity` struct.
  """
  @spec to_entity(t()) :: PrismaticDd.Entity.t()
  def to_entity(%__MODULE__{} = record) do
    %PrismaticDd.Entity{
      id: record.id,
      type: safe_to_entity_type(record.type),
      name: record.name,
      identifiers: record.identifiers || %{},
      attributes: record.attributes || %{},
      documents: [],
      analysis: %{},
      metadata: record.metadata || %{},
      created_at: record.inserted_at,
      updated_at: record.updated_at
    }
  end

  @valid_entity_type_atoms ~w(person company domain asset document)a

  defp safe_to_entity_type(nil), do: :person

  defp safe_to_entity_type(val) when is_atom(val) do
    if val in @valid_entity_type_atoms, do: val, else: :person
  end

  defp safe_to_entity_type(str) when is_binary(str) do
    atom = String.to_existing_atom(str)
    if atom in @valid_entity_type_atoms, do: atom, else: :person
  rescue
    ArgumentError -> :person
  end
end
