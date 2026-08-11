defmodule Prismatic.Repo.Migrations.CreateGlossaryTerms do
  use Ecto.Migration

  def change do
    create table(:glossary_terms, primary_key: false) do
      add(:id, :binary_id, primary_key: true)
      add(:slug, :string, null: false)
      add(:title, :string, null: false)
      add(:definition, :text, null: false)
      add(:domain, :string)
      add(:complexity_level, :string, default: "beginner")
      add(:ui_config, :map, default: %{})
      add(:tags, {:array, :string}, default: [])
      add(:related_terms, {:array, :string}, default: [])

      timestamps(type: :utc_datetime)
    end

    create(unique_index(:glossary_terms, [:slug], name: :glossary_terms_slug_index))
    create(index(:glossary_terms, [:domain]))
    create(index(:glossary_terms, [:complexity_level]))
    create(index(:glossary_terms, [:tags], using: :gin))

    # Add GIN index for UI config searches
    execute(
      "CREATE INDEX glossary_terms_ui_config_gin_index ON glossary_terms USING GIN (ui_config)",
      "DROP INDEX glossary_terms_ui_config_gin_index"
    )

    # Add full-text search index for title and definition
    execute(
      "CREATE INDEX glossary_terms_search_index ON glossary_terms USING GIN (to_tsvector('english', title || ' ' || definition))",
      "DROP INDEX glossary_terms_search_index"
    )
  end
end
