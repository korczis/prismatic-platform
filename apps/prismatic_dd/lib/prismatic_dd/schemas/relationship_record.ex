defmodule PrismaticDd.Schemas.RelationshipRecord do
  @moduledoc """
  Ecto schema for persisting DD relationships to PostgreSQL.

  Provides write-through persistence alongside the existing
  ETS + JSON file storage in Graph.Store.
  """

  use Ecto.Schema
  import Ecto.Changeset

  alias PrismaticDd.Graph.Relationship

  @primary_key {:id, :string, autogenerate: false}
  @foreign_key_type :string

  schema "dd_relationships" do
    field :from_id, :string
    field :to_id, :string
    field :type, :string
    field :attributes, :map, default: %{}
    field :metadata, :map, default: %{}

    timestamps(type: :utc_datetime)
  end

  @required_fields ~w(id from_id to_id type)a
  @optional_fields ~w(attributes metadata)a

  @valid_types ~w(owns owned_by director_of has_director shareholder_of has_shareholder
                  partner_with employee_of employs employed_at related_to invested_in
                  has_investor founded founded_by family_of associated_with)

  @doc """
  Changeset for creating/updating relationship records.
  """
  @spec changeset(%__MODULE__{} | Ecto.Changeset.t(), map()) :: Ecto.Changeset.t()
  def changeset(record, attrs) do
    record
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> validate_inclusion(:type, @valid_types)
    |> unique_constraint([:from_id, :to_id, :type], name: :dd_relationships_from_id_to_id_type_index)
  end

  @doc """
  Converts a PrismaticDd.Graph.Relationship struct to a changeset.
  """
  @spec from_relationship(Relationship.t()) :: Ecto.Changeset.t()
  def from_relationship(%{__struct__: Relationship} = rel) do
    attrs = %{
      id: rel.id,
      from_id: rel.from_id,
      to_id: rel.to_id,
      type: to_string(rel.type),
      attributes: rel.attributes || %{},
      metadata: rel.metadata || %{}
    }

    changeset(%__MODULE__{}, attrs)
  end

  @doc """
  Converts a RelationshipRecord back to a Relationship struct.
  """
  @spec to_relationship(%__MODULE__{}) :: Relationship.t()
  def to_relationship(%__MODULE__{} = record) do
    struct!(Relationship,
      id: record.id,
      from_id: record.from_id,
      to_id: record.to_id,
      type: safe_to_atom(record.type),
      attributes: record.attributes || %{},
      metadata: record.metadata || %{},
      created_at: record.inserted_at,
      updated_at: record.updated_at
    )
  end

  @valid_type_atoms ~w(owns owned_by director_of has_director shareholder_of has_shareholder
                       partner_with employee_of employs employed_at related_to invested_in
                       has_investor founded founded_by family_of associated_with)a

  defp safe_to_atom(str) when is_binary(str) do
    atom = String.to_existing_atom(str)
    if atom in @valid_type_atoms, do: atom, else: :related_to
  rescue
    ArgumentError -> :related_to
  end
  defp safe_to_atom(atom) when is_atom(atom), do: atom
end
