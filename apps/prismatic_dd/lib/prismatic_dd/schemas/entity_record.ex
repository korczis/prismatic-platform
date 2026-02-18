defmodule PrismaticDd.Schemas.EntityRecord do
  @moduledoc """
  Ecto schema for persisting DD entities to PostgreSQL.

  Provides write-through persistence alongside the existing
  ETS + JSON file storage in Entity.Store.
  """

  use Ecto.Schema
  import Ecto.Changeset

  alias PrismaticDd.Entity

  @primary_key {:id, :string, autogenerate: false}
  @foreign_key_type :string

  schema "dd_entities" do
    field :type, :string
    field :name, :string
    field :identifiers, :map, default: %{}
    field :attributes, :map, default: %{}
    field :documents, {:array, :map}, default: []
    field :analysis, :map, default: %{}
    field :metadata, :map, default: %{}
    field :group, :string

    timestamps(type: :utc_datetime)
  end

  @required_fields ~w(id type name)a
  @optional_fields ~w(identifiers attributes documents analysis metadata group)a

  @doc """
  Changeset for creating/updating entity records.
  """
  @spec changeset(%__MODULE__{}, map()) :: Ecto.Changeset.t()
  def changeset(record, attrs) do
    record
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> validate_inclusion(:type, ~w(person company domain asset document))
    |> validate_length(:name, min: 1, max: 500)
    |> unique_constraint(:id, name: :dd_entities_pkey)
  end

  @doc """
  Converts a PrismaticDd.Entity struct to an EntityRecord changeset.
  """
  @spec from_entity(Entity.t(), String.t() | nil) :: Ecto.Changeset.t()
  def from_entity(%{__struct__: Entity} = entity, group \\ nil) do
    attrs = %{
      id: entity.id,
      type: to_string(entity.type),
      name: entity.name,
      identifiers: entity.identifiers || %{},
      attributes: entity.attributes || %{},
      documents: entity.documents || [],
      analysis: entity.analysis || %{},
      metadata: entity.metadata || %{},
      group: group
    }

    changeset(%__MODULE__{}, attrs)
  end

  @doc """
  Converts an EntityRecord back to a PrismaticDd.Entity struct.
  """
  @spec to_entity(%__MODULE__{}) :: Entity.t()
  def to_entity(%__MODULE__{} = record) do
    struct!(Entity,
      id: record.id,
      type: safe_to_atom(record.type),
      name: record.name,
      identifiers: record.identifiers || %{},
      attributes: record.attributes || %{},
      documents: record.documents || [],
      analysis: record.analysis || %{},
      metadata: record.metadata || %{},
      created_at: record.inserted_at,
      updated_at: record.updated_at
    )
  end

  @valid_types ~w(person company domain asset document)a

  @spec safe_to_atom(binary() | atom()) :: Entity.entity_type()
  defp safe_to_atom(str) when is_binary(str) do
    atom = String.to_existing_atom(str)
    if atom in @valid_types, do: atom, else: :document
  rescue
    ArgumentError -> :document
  end

  defp safe_to_atom(atom) when is_atom(atom), do: atom
end
