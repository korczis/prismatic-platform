defmodule PrismaticDd.Schemas.EntityAttribute do
  @moduledoc """
  Flexible key-value attribute storage per entity.

  Enables adding arbitrary attributes without schema changes,
  supporting graph-like extensibility in PostgreSQL. Each attribute
  has source tracking, confidence scoring, and temporal validity.

  ## Examples

      # Net worth from Forbes
      %EntityAttribute{
        entity_id: "uuid...",
        key: "net_worth_czk",
        value: %{"amount" => 45_000_000_000, "year" => 2025},
        source: "forbes_cz",
        confidence: 0.9
      }

      # Political party membership
      %EntityAttribute{
        entity_id: "uuid...",
        key: "party_membership",
        value: %{"party" => "ODS", "role" => "member"},
        source: "parliament",
        valid_from: ~U[2021-10-08 00:00:00Z]
      }
  """

  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, Ecto.UUID, autogenerate: true}
  @foreign_key_type Ecto.UUID

  @type t :: %__MODULE__{}

  schema "dd_entity_attributes" do
    belongs_to :entity, PrismaticDd.Schemas.EntityRecord, foreign_key: :entity_id

    field :key, :string
    field :value, :map
    field :source, :string
    field :confidence, :float, default: 1.0
    field :valid_from, :utc_datetime_usec
    field :valid_until, :utc_datetime_usec

    timestamps(type: :utc_datetime_usec)
  end

  @required_fields ~w(entity_id key value)a
  @optional_fields ~w(source confidence valid_from valid_until)a

  @doc """
  Changeset for creating/updating entity attributes.
  """
  @spec changeset(t() | Ecto.Changeset.t(), map()) :: Ecto.Changeset.t()
  def changeset(record, attrs) do
    record
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> validate_number(:confidence, greater_than_or_equal_to: 0.0, less_than_or_equal_to: 1.0)
    |> foreign_key_constraint(:entity_id)
    |> unique_constraint([:entity_id, :key, :source],
      name: :dd_entity_attributes_unique_idx
    )
  end
end
