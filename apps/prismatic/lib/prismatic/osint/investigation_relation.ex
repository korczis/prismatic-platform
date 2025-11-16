defmodule Prismatic.OSINT.InvestigationRelation do
  @moduledoc """
  Ecto schema for investigation relations (case correlations).

  Represents relationships between investigations, enabling:

  - **Case correlation** - Link related investigations
  - **Intelligence mapping** - Build investigation networks
  - **Automatic discovery** - Find connected cases

  ## Relation Types

  - `email_to_domain` - Email investigation → Domain investigation
  - `domain_to_company` - Domain investigation → Company investigation
  - `ip_to_domain` - IP investigation → Domain investigation
  - `person_to_company` - Person investigation → Company investigation
  - `related` - Generic relation
  - `duplicate` - Duplicate investigations
  - `supersedes` - One investigation supersedes another

  ## Example

      # Create relation between email and domain investigations
      %InvestigationRelation{}
      |> InvestigationRelation.changeset(%{
        source_investigation_id: email_investigation.id,
        target_investigation_id: domain_investigation.id,
        relation_type: "email_to_domain",
        confidence: 100
      })
      |> Repo.insert()
  """

  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "investigation_relations" do
    belongs_to :source_investigation, Prismatic.OSINT.Investigation
    belongs_to :target_investigation, Prismatic.OSINT.Investigation

    field :relation_type, :string
    field :relation_metadata, :map, default: %{}
    field :confidence, :integer, default: 100

    timestamps(type: :utc_datetime)
  end

  @doc """
  Changeset for creating/updating investigation relations.
  """
  @spec changeset(term(), term()) :: term()
  def changeset(relation, attrs) do
    relation
    |> cast(attrs, [
      :source_investigation_id,
      :target_investigation_id,
      :relation_type,
      :relation_metadata,
      :confidence
    ])
    |> validate_required([
      :source_investigation_id,
      :target_investigation_id,
      :relation_type
    ])
    |> validate_number(:confidence, greater_than_or_equal_to: 0, less_than_or_equal_to: 100)
    |> unique_constraint([:source_investigation_id, :target_investigation_id, :relation_type])
    |> foreign_key_constraint(:source_investigation_id)
    |> foreign_key_constraint(:target_investigation_id)
  end
end
