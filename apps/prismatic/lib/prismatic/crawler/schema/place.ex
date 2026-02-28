defmodule Prismatic.Crawler.Schema.Place do
  @moduledoc """
  Schema for crawled places/locations from idner.cz.

  Stores place information including name, address, coordinates,
  and associated article references.
  """
  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "crawler_places" do
    field :name, :string
    field :address, :string
    field :city, :string
    field :region, :string
    field :postal_code, :string
    field :country, :string, default: "Czech Republic"
    field :latitude, :float
    field :longitude, :float
    field :place_type, :string
    field :description, :string
    field :source_url, :string
    field :metadata, :map, default: %{}

    # Relationship to articles (many-to-many)
    many_to_many :articles, Prismatic.Crawler.Schema.Article,
      join_through: "crawler_articles_places",
      on_replace: :delete

    timestamps(type: :utc_datetime)
  end

  @doc false
  @spec changeset(term(), term()) :: term()
  def changeset(place, attrs) do
    place
    |> cast(attrs, [
      :name,
      :address,
      :city,
      :region,
      :postal_code,
      :country,
      :latitude,
      :longitude,
      :place_type,
      :description,
      :source_url,
      :metadata
    ])
    |> validate_required([:name])
    |> validate_length(:name, max: 300)
    |> unique_constraint(:source_url, name: :crawler_places_source_url_index)
  end
end
