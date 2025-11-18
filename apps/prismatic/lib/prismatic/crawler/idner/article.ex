defmodule Prismatic.Crawler.Idner.Article do
  @moduledoc """
  Alias module for idner.cz articles.

  This module provides a namespace-specific alias to the generic
  Prismatic.Crawler.Schema.Article schema, making it clear when
  working with idner.cz-specific article data.

  All functionality is delegated to the underlying Article schema.
  This pattern allows for:
  - Clear namespace separation
  - Future idner.cz-specific customizations
  - Consistent naming in the codebase

  See `Prismatic.Crawler.Schema.Article` for full documentation.
  """

  # Delegate all schema functionality to the generic Article schema
  defdelegate changeset(article, attrs), to: Prismatic.Crawler.Schema.Article

  # Re-export the schema
  use Ecto.Schema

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

    # Relationship to places (many-to-many)
    many_to_many :places, Prismatic.Crawler.Schema.Place,
      join_through: "crawler_articles_places",
      on_replace: :delete

    timestamps(type: :utc_datetime)
  end

  @type t :: %__MODULE__{
          id: binary() | nil,
          title: String.t() | nil,
          content: String.t() | nil,
          summary: String.t() | nil,
          author: String.t() | nil,
          published_at: DateTime.t() | nil,
          source_url: String.t() | nil,
          image_url: String.t() | nil,
          category: String.t() | nil,
          tags: [String.t()],
          metadata: map(),
          places: term(),
          inserted_at: DateTime.t() | nil,
          updated_at: DateTime.t() | nil
        }

  @doc """
  Returns the underlying Ecto schema module.

  This is useful for queries and other operations that need the actual schema module.
  """
  def __schema_module__, do: Prismatic.Crawler.Schema.Article

  @doc """
  Helper function to create a new article struct.

  ## Examples

      iex> Prismatic.Crawler.Idner.Article.new(%{title: "Test", source_url: "https://example.com"})
      %Prismatic.Crawler.Schema.Article{title: "Test", source_url: "https://example.com"}
  """
  @spec new(term()) :: t()
  def new(attrs \\ %{}) do
    struct(Prismatic.Crawler.Schema.Article, attrs)
  end
end
