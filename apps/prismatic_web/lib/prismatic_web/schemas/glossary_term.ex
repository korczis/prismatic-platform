defmodule PrismaticWeb.Schemas.GlossaryTerm do
  @moduledoc """
  Legacy Ecto schema for glossary terms.

  NOTE: The glossary system has migrated to Meilisearch-backed storage.
  Terms are now indexed from promo site markdown files via
  `Prismatic.Glossary.GlossaryIndexer`. This schema is retained only
  for database migration compatibility.

  For glossary operations, use `PrismaticWeb.Contexts.GlossaryContext`
  which delegates to `Prismatic.Glossary.GlossaryIndexer`.
  """

  use Ecto.Schema

  import Ecto.Changeset

  @type t :: %__MODULE__{
          id: binary() | nil,
          slug: String.t(),
          title: String.t(),
          definition: String.t(),
          domain: String.t() | nil,
          complexity_level: String.t(),
          ui_config: map(),
          tags: list(String.t()),
          related_terms: list(String.t()),
          inserted_at: DateTime.t() | nil,
          updated_at: DateTime.t() | nil
        }

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id
  schema "glossary_terms" do
    field(:slug, :string)
    field(:title, :string)
    field(:definition, :string)
    field(:domain, :string)
    field(:complexity_level, :string, default: "beginner")
    field(:ui_config, :map, default: %{})
    field(:tags, {:array, :string}, default: [])
    field(:related_terms, {:array, :string}, default: [])

    timestamps(type: :utc_datetime)
  end

  @doc false
  @spec changeset(t(), map()) :: Ecto.Changeset.t()
  def changeset(glossary_term, attrs) do
    glossary_term
    |> cast(attrs, [
      :slug,
      :title,
      :definition,
      :domain,
      :complexity_level,
      :ui_config,
      :tags,
      :related_terms
    ])
    |> validate_required([:slug, :title, :definition])
    |> unique_constraint(:slug, name: :glossary_terms_slug_index)
  end
end
