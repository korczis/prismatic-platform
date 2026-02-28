defmodule Prismatic.OSINT.PersonRelationship do
  @moduledoc """
  Ecto schema for relationships between persons (family, business, political).
  """
  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "person_relationships" do
    belongs_to :person_a, Prismatic.OSINT.PersonProfile
    belongs_to :person_b, Prismatic.OSINT.PersonProfile

    field :relationship_type, :string
    field :relationship_subtype, :string
    field :relationship_description, :string
    field :strength_score, :integer, default: 50
    field :relationship_start_date, :date
    field :relationship_end_date, :date
    field :is_current, :boolean, default: true
    field :evidence_sources, {:array, :string}, default: []
    field :evidence_documents, {:array, :binary_id}, default: []
    field :verified, :boolean, default: false
    field :verification_date, :utc_datetime
    field :notes, :string
    field :metadata, :map

    timestamps(type: :utc_datetime)
  end

  @spec changeset(term(), term()) :: term()
  def changeset(relationship, attrs) do
    relationship
    |> cast(attrs, [
      :person_a_id,
      :person_b_id,
      :relationship_type,
      :relationship_subtype,
      :relationship_description,
      :strength_score,
      :relationship_start_date,
      :relationship_end_date,
      :is_current,
      :evidence_sources,
      :evidence_documents,
      :verified,
      :verification_date,
      :notes,
      :metadata
    ])
    |> validate_required([:person_a_id, :person_b_id, :relationship_type])
    |> validate_number(:strength_score, greater_than_or_equal_to: 0, less_than_or_equal_to: 100)
    |> foreign_key_constraint(:person_a_id)
    |> foreign_key_constraint(:person_b_id)
  end
end
