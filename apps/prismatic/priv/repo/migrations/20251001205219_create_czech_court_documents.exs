defmodule Prismatic.Repo.Migrations.CreateCzechCourtDocuments do
  use Ecto.Migration

  def up do
    create table(:czech_court_documents, primary_key: false) do
      add :id, :uuid, primary_key: true, default: fragment("uuid_generate_v4()")

      add :investigation_id,
          references(:osint_investigations, type: :uuid, on_delete: :delete_all),
          null: false

      add :case_id, references(:czech_court_cases, type: :uuid, on_delete: :delete_all),
        null: false

      add :court_id, references(:czech_courts, type: :uuid, on_delete: :nilify_all)

      # Document identification
      add :document_number, :string, size: 100
      add :document_type, :string, null: false, size: 50
      add :document_category, :string, size: 50
      add :ecli, :string, size: 100

      # Document metadata
      add :title, :string, size: 500
      add :description, :text
      add :author, :string, size: 255
      add :issuing_authority, :string, size: 255

      # Dates
      add :document_date, :date
      add :filing_date, :date
      add :publication_date, :date
      add :effective_date, :date

      # Document content
      add :content_text, :text
      add :content_html, :text
      add :summary, :text
      add :key_points, :map, default: %{}

      # File storage
      add :file_path, :string, size: 500
      add :file_url, :string, size: 500
      add :file_size_bytes, :bigint
      add :file_hash, :string, size: 64
      add :file_format, :string, size: 20
      add :mime_type, :string, size: 100

      # Processing status
      add :download_status, :string, default: "pending", size: 20
      add :parse_status, :string, default: "pending", size: 20
      add :parse_confidence, :decimal, precision: 3, scale: 2
      add :ocr_applied, :boolean, default: false
      add :ocr_quality, :decimal, precision: 3, scale: 2

      # Content analysis
      add :page_count, :integer
      add :word_count, :integer
      add :language, :string, default: "cs", size: 10
      add :has_attachments, :boolean, default: false
      add :attachment_count, :integer, default: 0

      # Entities and relationships
      add :entity_count, :integer, default: 0
      add :mentioned_entities, :map, default: %{}

      # Security and privacy
      add :is_public, :boolean, default: true
      add :is_redacted, :boolean, default: false
      add :redaction_level, :string, default: "none", size: 20
      add :access_restrictions, :map, default: %{}

      # Raw data and metadata
      add :raw_metadata, :map, default: %{}
      add :parse_metadata, :map, default: %{}
      add :ai_metadata, :map, default: %{}

      timestamps(type: :utc_datetime_usec)
    end

    # Create indexes
    create index(:czech_court_documents, [:investigation_id])
    create index(:czech_court_documents, [:case_id])
    create index(:czech_court_documents, [:court_id])
    create index(:czech_court_documents, [:document_type])
    create index(:czech_court_documents, [:document_date])
    create index(:czech_court_documents, [:filing_date])
    create index(:czech_court_documents, [:file_hash])
    create index(:czech_court_documents, [:download_status, :parse_status])
    create index(:czech_court_documents, [:is_public], where: "is_public = true")

    # GIN indexes for JSONB
    create index(:czech_court_documents, [:mentioned_entities], using: :gin)
    create index(:czech_court_documents, [:key_points], using: :gin)

    # Full-text search index
    execute """
    CREATE INDEX idx_czech_court_documents_search ON czech_court_documents
    USING GIN(to_tsvector('simple',
      coalesce(title, '') || ' ' ||
      coalesce(document_number, '') || ' ' ||
      coalesce(content_text, '')
    ))
    """

    # Create constraints
    create constraint(:czech_court_documents, :valid_document_type,
             check:
               "document_type IN ('petition', 'ruling', 'judgment', 'order', 'motion', 'transcript', 'notice', 'other')"
           )

    create constraint(:czech_court_documents, :valid_download_status,
             check: "download_status IN ('pending', 'downloaded', 'failed', 'deleted')"
           )

    create constraint(:czech_court_documents, :valid_parse_status,
             check: "parse_status IN ('pending', 'parsing', 'parsed', 'failed')"
           )

    # Create update trigger
    execute """
    CREATE TRIGGER update_czech_court_documents_updated_at
    BEFORE UPDATE ON czech_court_documents
    FOR EACH ROW
    EXECUTE FUNCTION update_updated_at_column();
    """
  end

  def down do
    execute "DROP TRIGGER IF EXISTS update_czech_court_documents_updated_at ON czech_court_documents"
    execute "DROP INDEX IF EXISTS idx_czech_court_documents_search"

    drop constraint(:czech_court_documents, :valid_parse_status)
    drop constraint(:czech_court_documents, :valid_download_status)
    drop constraint(:czech_court_documents, :valid_document_type)

    drop table(:czech_court_documents)
  end
end
