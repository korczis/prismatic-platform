defmodule Prismatic.OSINT.PersonCourtInvolvement do
  @moduledoc """
  Ecto schema for court case involvement from Justice.cz.
  """
  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "person_court_involvement" do
    belongs_to :person, Prismatic.OSINT.PersonProfile

    field :case_number, :string
    field :court_name, :string
    field :court_type, :string
    field :role, :string
    field :involvement_type, :string
    field :case_type, :string
    field :case_subject, :string
    field :case_description, :string
    field :filing_date, :date
    field :hearing_dates, {:array, :date}, default: []
    field :verdict_date, :date
    field :verdict, :string
    field :verdict_summary, :string
    field :penalties, {:array, :string}, default: []
    field :damages_awarded, :decimal
    field :case_status, :string, default: "open"
    field :source_url, :string
    field :source_document_id, :binary_id
    field :related_persons, {:array, :binary_id}, default: []
    field :metadata, :map, default: %{}

    timestamps(type: :utc_datetime)
  end

  @spec changeset(term(), term()) :: term()
  def changeset(involvement, attrs) do
    involvement
    |> cast(attrs, [
      :person_id,
      :case_number,
      :court_name,
      :court_type,
      :role,
      :involvement_type,
      :case_type,
      :case_subject,
      :case_description,
      :filing_date,
      :hearing_dates,
      :verdict_date,
      :verdict,
      :verdict_summary,
      :penalties,
      :damages_awarded,
      :case_status,
      :source_url,
      :source_document_id,
      :related_persons,
      :metadata
    ])
    |> validate_required([:person_id, :case_number, :court_name, :role])
    |> foreign_key_constraint(:person_id)
  end
end
