defmodule Prismatic.Repo.Migrations.CreateCzechDocumentEntities do
  use Ecto.Migration

  def up do
    create table(:czech_document_entities, primary_key: false) do
      add :id, :uuid, primary_key: true, default: fragment("uuid_generate_v4()")

      add :document_id, references(:czech_court_documents, type: :uuid, on_delete: :delete_all),
        null: false

      add :entity_id, references(:czech_court_entities, type: :uuid, on_delete: :delete_all),
        null: false

      # Context of mention
      add :mention_type, :string, null: false, size: 50
      add :role, :string, size: 100
      add :importance, :string, default: "normal", size: 20

      # Location in document
      add :page_numbers, {:array, :integer}
      add :paragraph_numbers, {:array, :integer}
      add :mention_count, :integer, default: 1
      add :first_mention_context, :text

      # Extraction metadata
      add :extraction_method, :string, size: 50
      add :extraction_confidence, :decimal, precision: 3, scale: 2
      add :verified_by, :string, size: 100
      add :verified_at, :utc_datetime_usec

      add :metadata, :map, default: %{}

      timestamps(inserted_at: :inserted_at, updated_at: false, type: :utc_datetime_usec)
    end

    # Create unique constraint
    create unique_index(:czech_document_entities, [:document_id, :entity_id, :mention_type])

    # Create indexes
    create index(:czech_document_entities, [:document_id])
    create index(:czech_document_entities, [:entity_id])
    create index(:czech_document_entities, [:mention_type])

    create index(:czech_document_entities, [:importance],
             where: "importance IN ('critical', 'high')"
           )
  end

  def down do
    drop table(:czech_document_entities)
  end
end
