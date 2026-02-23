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
end
