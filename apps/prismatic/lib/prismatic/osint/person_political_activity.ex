defmodule Prismatic.OSINT.PersonPoliticalActivity do
  @moduledoc """
  Ecto schema for political activities (votes, speeches, proposals).
  """
  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "person_political_activities" do
    belongs_to :person, Prismatic.OSINT.PersonProfile

    field :activity_type, :string
    field :activity_date, :date
    field :session_number, :string
    field :voting_record, :map
    field :bill_number, :string
    field :committee_name, :string
    field :title, :string
    field :description, :string
    field :full_text, :string
    field :political_alignment, :string
    field :policy_area, {:array, :string}, default: []
    field :official_url, :string
    field :video_url, :string
    field :document_urls, {:array, :string}, default: []
    field :impact_score, :integer, default: 0
    field :controversy_level, :string

    timestamps(type: :utc_datetime)
  end

  @spec changeset(term(), term()) :: term()
  def changeset(activity, attrs) do
    activity
    |> cast(attrs, [
      :person_id,
      :activity_type,
      :activity_date,
      :session_number,
      :voting_record,
      :bill_number,
      :committee_name,
      :title,
      :description,
      :full_text,
      :political_alignment,
      :policy_area,
      :official_url,
      :video_url,
      :document_urls,
      :impact_score,
      :controversy_level
    ])
    |> validate_required([:person_id, :activity_type, :activity_date])
    |> foreign_key_constraint(:person_id)
  end
end
