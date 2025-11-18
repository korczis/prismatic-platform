defmodule Prismatic.OSINT.PersonTimelineEvent do
  @moduledoc """
  Ecto schema for timeline events in person investigations.
  """
  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "person_timeline_events" do
    belongs_to :person, Prismatic.OSINT.PersonProfile

    field :event_type, :string
    field :event_date, :date
    field :event_title, :string
    field :event_description, :string
    field :significance_level, :string, default: "medium"
    field :impact_score, :integer, default: 50
    field :related_entities, :map
    field :location, :string
    field :source_type, :string
    field :source_urls, {:array, :string}, default: []
    field :source_documents, {:array, :binary_id}, default: []
    field :verified, :boolean, default: false
    field :confidence_level, :string, default: "medium"
    field :tags, {:array, :string}, default: []
    field :categories, {:array, :string}, default: []

    timestamps(type: :utc_datetime)
  end

  @spec changeset(term(), term()) :: term()
  def changeset(event, attrs) do
    event
    |> cast(attrs, [
      :person_id,
      :event_type,
      :event_date,
      :event_title,
      :event_description,
      :significance_level,
      :impact_score,
      :related_entities,
      :location,
      :source_type,
      :source_urls,
      :source_documents,
      :verified,
      :confidence_level,
      :tags,
      :categories
    ])
    |> validate_required([:person_id, :event_type, :event_date, :event_title])
    |> foreign_key_constraint(:person_id)
  end
end
