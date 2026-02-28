defmodule Prismatic.Crawler.Schema.Article do
  @moduledoc """
  Schema for crawled articles from idner.cz.

  Stores article metadata including title, content, publication date,
  author, tags, and source URL for deduplication.
  """
  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "crawler_articles" do
    field :title, :string
    field :content, :string
    field :summary, :string
    field :author, :string
    field :published_at, :utc_datetime
    field :source_url, :string
    field :image_url, :string
    field :category, :string
    field :tags, {:array, :string}, default: []
    field :metadata, :map, default: %{}

    timestamps(type: :utc_datetime)
  end

  @doc false
  @spec changeset(term(), term()) :: term()
  def changeset(article, attrs) do
    article
    |> cast(attrs, [
      :title,
      :content,
      :summary,
      :author,
      :published_at,
      :source_url,
      :image_url,
      :category,
      :tags,
      :metadata
    ])
    |> validate_required([:title, :source_url])
    |> validate_length(:title, max: 500)
    |> unique_constraint(:source_url, name: :crawler_articles_source_url_index)
  end
end
