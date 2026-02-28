defmodule Prismatic.OSINT.PersonMediaMention do
  @moduledoc """
  Ecto schema for media mentions from Czech news sources.
  """
  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "person_media_mentions" do
    belongs_to :person, Prismatic.OSINT.PersonProfile

    field :title, :string
    field :publication, :string
    field :author, :string
    field :published_date, :date
    field :excerpt, :string
    field :full_text, :string
    field :article_url, :string
    field :article_type, :string
    field :topics, {:array, :string}, default: []
    field :sentiment, :string
    field :sentiment_score, :decimal
    field :context_type, :string
    field :key_quotes, {:array, :string}, default: []
    field :publication_reach, :integer
    field :engagement_metrics, :map
    field :crawled_at, :utc_datetime
    field :last_verified, :utc_datetime

    timestamps(type: :utc_datetime, updated_at: false)
  end

  @spec changeset(term(), term()) :: term()
  def changeset(mention, attrs) do
    mention
    |> cast(attrs, [
      :person_id,
      :title,
      :publication,
      :author,
      :published_date,
      :excerpt,
      :full_text,
      :article_url,
      :article_type,
      :topics,
      :sentiment,
      :sentiment_score,
      :context_type,
      :key_quotes,
      :publication_reach,
      :engagement_metrics,
      :crawled_at,
      :last_verified
    ])
    |> validate_required([:person_id, :title, :publication, :article_url])
    |> foreign_key_constraint(:person_id)
  end
end
