defmodule PrismaticDd.Schemas.RelationshipRecord do
  @moduledoc """
  Ecto schema for DD entity relationships in PostgreSQL fortress.

  Supports temporal relationships (valid_from/valid_until), source tracking,
  and confidence scoring. Extensible via the `attributes` jsonb field.

  ## Relationship Types

  Ownership: owns, owned_by
  Management: director_of, has_director, board_member_of
  Investment: shareholder_of, has_shareholder, invested_in, has_investor
  Employment: employee_of, employs
  Political: represents, member_of, appointed_by
  Family: family_of, spouse_of, parent_of
  Association: related_to, associated_with, partner_with
  Legal: founded, founded_by, sanctions_listed_by
  """

  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, Ecto.UUID, autogenerate: true}
  @foreign_key_type Ecto.UUID

  @type t :: %__MODULE__{}

  @valid_types ~w(
    owns owned_by
    director_of has_director board_member_of
    shareholder_of has_shareholder invested_in has_investor
    employee_of employs
    represents member_of appointed_by
    family_of spouse_of parent_of
    related_to associated_with partner_with
    founded founded_by sanctions_listed_by
  )

  schema "dd_relationships" do
    belongs_to :from_entity, PrismaticDd.Schemas.EntityRecord, foreign_key: :from_entity_id
    belongs_to :to_entity, PrismaticDd.Schemas.EntityRecord, foreign_key: :to_entity_id

    field :type, :string
    field :source, :string
    field :confidence, :float, default: 1.0
    field :valid_from, :utc_datetime_usec
    field :valid_until, :utc_datetime_usec
    field :attributes, :map, default: %{}
    field :metadata, :map, default: %{}

    timestamps(type: :utc_datetime_usec)
  end

  @required_fields ~w(from_entity_id to_entity_id type)a
  @optional_fields ~w(source confidence valid_from valid_until attributes metadata)a

  @doc """
  Changeset for creating/updating relationship records.
  """
  @spec changeset(t() | Ecto.Changeset.t(), map()) :: Ecto.Changeset.t()
  def changeset(record, attrs) do
    record
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> validate_inclusion(:type, @valid_types)
    |> validate_number(:confidence, greater_than_or_equal_to: 0.0, less_than_or_equal_to: 1.0)
    |> foreign_key_constraint(:from_entity_id)
    |> foreign_key_constraint(:to_entity_id)
    |> unique_constraint([:from_entity_id, :to_entity_id, :type],
      name: :dd_relationships_unique_idx
    )
  end

  @doc """
  Returns valid relationship types.
  """
  @spec valid_types() :: [String.t()]
  def valid_types, do: @valid_types

  @doc """
  Creates an Ecto changeset from a `PrismaticDd.Graph.Relationship` struct for persistence.
  """
  @spec from_relationship(PrismaticDd.Graph.Relationship.t()) :: Ecto.Changeset.t()
  def from_relationship(%PrismaticDd.Graph.Relationship{} = rel) do
    attrs = %{
      id: rel.id,
      from_entity_id: rel.from_id,
      to_entity_id: rel.to_id,
      type: to_string(rel.type),
      attributes: rel.attributes || %{},
      metadata: rel.metadata || %{}
    }

    changeset(struct(__MODULE__), attrs)
  end

  @doc """
  Converts a `RelationshipRecord` schema struct to a `PrismaticDd.Graph.Relationship` struct.
  """
  @spec to_relationship(t()) :: PrismaticDd.Graph.Relationship.t()
  def to_relationship(%__MODULE__{} = record) do
    %PrismaticDd.Graph.Relationship{
      id: record.id,
      from_id: record.from_entity_id,
      to_id: record.to_entity_id,
      type: safe_to_rel_type(record.type),
      attributes: record.attributes || %{},
      metadata: record.metadata || %{},
      created_at: record.inserted_at,
      updated_at: record.updated_at
    }
  end

  @valid_rel_type_atoms ~w(owns owned_by director_of has_director shareholder_of has_shareholder
                           partner_with employee_of employs employed_at related_to invested_in
                           has_investor founded founded_by family_of associated_with
                           represents member_of appointed_by spouse_of parent_of
                           sanctions_listed_by board_member_of)a

  defp safe_to_rel_type(nil), do: :related_to

  defp safe_to_rel_type(val) when is_atom(val) do
    if val in @valid_rel_type_atoms, do: val, else: :related_to
  end

  defp safe_to_rel_type(str) when is_binary(str) do
    atom = String.to_existing_atom(str)
    if atom in @valid_rel_type_atoms, do: atom, else: :related_to
  rescue
    ArgumentError -> :related_to
  end
end
