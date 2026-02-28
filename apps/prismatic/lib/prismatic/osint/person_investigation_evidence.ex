defmodule Prismatic.OSINT.PersonInvestigationEvidence do
  @moduledoc """
  Ecto schema for evidence collected during person investigations.
  """
  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "person_investigation_evidence" do
    belongs_to :person, Prismatic.OSINT.PersonProfile

    field :evidence_type, :string
    field :title, :string
    field :description, :string
    field :file_path, :string
    field :file_url, :string
    field :file_type, :string
    field :file_size_bytes, :integer
    field :file_hash, :string
    field :source_type, :string
    field :source_name, :string
    field :source_url, :string
    field :acquisition_date, :date
    field :classification_level, :string, default: "public"
    field :legal_status, :string
    field :verified, :boolean, default: false
    field :verified_by, :binary_id
    field :verification_date, :utc_datetime
    field :verification_notes, :string
    field :metadata, :map
    field :tags, {:array, :string}, default: []
    field :extracted_text, :string
    field :extracted_data, :map
    field :created_by, :binary_id

    timestamps(type: :utc_datetime)
  end

  @spec changeset(term(), term()) :: term()
  def changeset(evidence, attrs) do
    evidence
    |> cast(attrs, [
      :person_id,
      :evidence_type,
      :title,
      :description,
      :file_path,
      :file_url,
      :file_type,
      :file_size_bytes,
      :file_hash,
      :source_type,
      :source_name,
      :source_url,
      :acquisition_date,
      :classification_level,
      :legal_status,
      :verified,
      :verified_by,
      :verification_date,
      :verification_notes,
      :metadata,
      :tags,
      :extracted_text,
      :extracted_data,
      :created_by
    ])
    |> validate_required([:person_id, :evidence_type, :title])
    |> foreign_key_constraint(:person_id)
  end
end
