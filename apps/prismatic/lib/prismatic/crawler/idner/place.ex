defmodule Prismatic.Crawler.Idner.Place do
  @moduledoc """
  Alias module for idner.cz places/locations.

  This module provides a namespace-specific alias to the generic
  Prismatic.Crawler.Schema.Place schema, making it clear when
  working with idner.cz-specific place data.

  All functionality is delegated to the underlying Place schema.
  This pattern allows for:
  - Clear namespace separation
  - Future idner.cz-specific customizations
  - Consistent naming in the codebase

  See `Prismatic.Crawler.Schema.Place` for full documentation.
  """

  # Delegate all schema functionality to the generic Place schema
  defdelegate changeset(place, attrs), to: Prismatic.Crawler.Schema.Place

  # Re-export the schema
  use Ecto.Schema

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

  @type t :: %__MODULE__{
          id: binary() | nil,
          name: String.t() | nil,
          address: String.t() | nil,
          city: String.t() | nil,
          region: String.t() | nil,
          postal_code: String.t() | nil,
          country: String.t(),
          latitude: float() | nil,
          longitude: float() | nil,
          place_type: String.t() | nil,
          description: String.t() | nil,
          source_url: String.t() | nil,
          metadata: map(),
          articles: term(),
          inserted_at: DateTime.t() | nil,
          updated_at: DateTime.t() | nil
        }

  @doc """
  Returns the underlying Ecto schema module.

  This is useful for queries and other operations that need the actual schema module.
  """
  def __schema_module__, do: Prismatic.Crawler.Schema.Place

  @doc """
  Helper function to create a new place struct.

  ## Examples

      iex> Prismatic.Crawler.Idner.Place.new(%{name: "Prague", country: "Czech Republic"})
      %Prismatic.Crawler.Schema.Place{name: "Prague", country: "Czech Republic"}
  """
  @spec new(term()) :: t()
  def new(attrs \\ %{}) do
    struct(Prismatic.Crawler.Schema.Place, attrs)
  end
end
