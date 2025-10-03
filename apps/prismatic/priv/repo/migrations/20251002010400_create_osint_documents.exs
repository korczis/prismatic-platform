defmodule Prismatic.Repo.Migrations.CreateOsintDocuments do
  use Ecto.Migration

  def up do
    create table(:osint_documents, primary_key: false) do
      add :id, :uuid, primary_key: true, default: fragment("uuid_generate_v4()")
      add :investigation_id, references(:osint_investigations, type: :uuid, on_delete: :delete_all)

      # Document Classification
      add :document_type, :string, null: false, size: 100
      add :document_category, :string, null: false, size: 50
      add :document_subcategory, :string, size: 50
      add :media_type, :string, size: 50

      # Basic Information
      add :title, :string, null: false, size: 500
      add :subtitle, :string, size: 500
      add :description, :text
      add :summary, :text
      add :full_text, :text
      add :language, :string, size: 10, default: "cs"

      # Document Identification
      add :document_number, :string, size: 100
      add :registry_number, :string, size: 100
      add :case_number, :string, size: 100
      add :file_number, :string, size: 100
      add :reference_number, :string, size: 100
      add :isbn, :string, size: 20
      add :issn, :string, size: 20
      add :doi, :string, size: 100

      # File Information
      add :file_path, :string, size: 1000
      add :file_url, :string, size: 1000
      add :file_urls, {:array, :string}, default: []
      add :file_name, :string, size: 500
      add :file_extension, :string, size: 20
      add :file_size_bytes, :bigint
      add :file_hash_md5, :string, size: 32
      add :file_hash_sha256, :string, size: 64
      add :mime_type, :string, size: 100

      # Temporal Information
      add :document_date, :date
      add :publication_date, :date
      add :issue_date, :date
      add :filing_date, :date
      add :effective_date, :date
      add :expiration_date, :date
      add :last_modified_date, :date

      # Source Information
      add :source_type, :string, size: 50
      add :source_name, :string, size: 200
      add :source_url, :string, size: 1000
      add :source_organization, :string, size: 200
      add :source_reliability, :string, size: 20
      add :acquisition_method, :string, size: 50
      add :acquisition_date, :date

      # Author and Publisher
      add :author, :string, size: 200
      add :authors, {:array, :string}, default: []
      add :publisher, :string, size: 200
      add :publishing_organization, :string, size: 200
      add :editor, :string, size: 200

      # Associated Entities
      add :related_persons, {:array, :uuid}, default: []
      add :related_organizations, {:array, :uuid}, default: []
      add :related_events, {:array, :uuid}, default: []
      add :mentioned_persons, {:array, :map}, default: []
      add :mentioned_organizations, {:array, :map}, default: []

      # Court Documents
      add :court_name, :string, size: 200
      add :court_type, :string, size: 50
      add :judge_name, :string, size: 200
      add :parties, {:array, :map}, default: []
      add :plaintiffs, {:array, :string}, default: []
      add :defendants, {:array, :string}, default: []
      add :judgment_type, :string, size: 100
      add :legal_outcome, :string, size: 100

      # Commercial Register Documents
      add :ico, :string, size: 20
      add :company_name, :string, size: 500
      add :registration_type, :string, size: 100
      add :registration_section, :string, size: 50
      add :registration_insert, :string, size: 50

      # Media Documents
      add :media_outlet, :string, size: 200
      add :journalist, :string, size: 200
      add :article_type, :string, size: 50
      add :section, :string, size: 100
      add :page_number, :integer
      add :word_count, :integer

      # Social Media
      add :social_platform, :string, size: 50
      add :social_profile_url, :string, size: 500
      add :post_id, :string, size: 200
      add :likes_count, :integer
      add :shares_count, :integer
      add :comments_count, :integer
      add :engagement_score, :integer

      # Financial Documents
      add :financial_year, :integer
      add :quarter, :integer
      add :financial_period, :string, size: 50
      add :currency, :string, size: 3, default: "CZK"
      add :financial_figures, :map, default: %{}

      # Content Analysis
      add :keywords, {:array, :string}, default: []
      add :entities_extracted, :map, default: %{}
      add :sentiment_score, :decimal, precision: 3, scale: 2
      add :sentiment_label, :string, size: 20
      add :topics, {:array, :string}, default: []
      add :named_entities, :map, default: %{}

      # Classification and Categorization
      add :confidentiality_level, :string, size: 20
      add :access_level, :string, size: 20
      add :classification, {:array, :string}, default: []
      add :tags, {:array, :string}, default: []
      add :categories, {:array, :string}, default: []

      # Importance and Relevance
      add :relevance_score, :decimal, precision: 3, scale: 2
      add :importance_level, :string, size: 20
      add :priority, :string, size: 20
      add :significance_score, :decimal, precision: 3, scale: 2

      # Verification and Quality
      add :verification_status, :string, size: 20, default: "unverified"
      add :authenticity_verified, :boolean, default: false
      add :verification_method, :string, size: 100
      add :verified_by, :string, size: 100
      add :verification_date, :date
      add :data_quality_score, :decimal, precision: 3, scale: 2
      add :ocr_quality_score, :decimal, precision: 3, scale: 2

      # Processing Status
      add :processing_status, :string, size: 50
      add :indexed, :boolean, default: false
      add :indexed_at, :utc_datetime_usec
      add :analyzed, :boolean, default: false
      add :analyzed_at, :utc_datetime_usec
      add :extracted, :boolean, default: false
      add :extracted_at, :utc_datetime_usec

      # Storage Information
      add :storage_location, :string, size: 500
      add :storage_provider, :string, size: 50
      add :backup_location, :string, size: 500
      add :archive_status, :string, size: 20

      # Access and Usage
      add :access_count, :integer, default: 0
      add :download_count, :integer, default: 0
      add :last_accessed_at, :utc_datetime_usec
      add :last_accessed_by, :string, size: 100

      # Legal and Compliance
      add :legal_hold, :boolean, default: false
      add :retention_period_days, :integer
      add :retention_expires_at, :date
      add :copyright_status, :string, size: 50
      add :license, :string, size: 100

      # Relationships
      add :parent_document_id, references(:osint_documents, type: :uuid)
      add :related_documents, {:array, :uuid}, default: []
      add :attachments, {:array, :uuid}, default: []
      add :versions, {:array, :map}, default: []

      # Evidence and Investigation
      add :is_evidence, :boolean, default: false
      add :evidence_type, :string, size: 50
      add :evidence_quality, :string, size: 20
      add :chain_of_custody, {:array, :map}, default: []
      add :exhibits, {:array, :map}, default: []

      # Data Provenance
      add :data_sources, :map, default: %{}
      add :provenance_chain, {:array, :map}, default: []
      add :collection_metadata, :map, default: %{}

      # Investigation Metadata
      add :investigation_status, :string, size: 50
      add :investigation_priority, :string, size: 20
      add :requires_review, :boolean, default: false
      add :reviewed_by, :string, size: 100
      add :reviewed_at, :utc_datetime_usec
      add :notes, :text
      add :internal_notes, :text

      # OCR and Extraction
      add :ocr_text, :text
      add :extracted_data, :map, default: %{}
      add :extraction_confidence, :decimal, precision: 3, scale: 2

      # Thumbnail and Preview
      add :thumbnail_url, :string, size: 1000
      add :preview_url, :string, size: 1000
      add :preview_available, :boolean, default: false

      # Raw Data
      add :raw_data, :map, default: %{}
      add :metadata, :map, default: %{}
      add :attributes, :map, default: %{}

      timestamps(type: :utc_datetime_usec)
    end

    # Indexes
    create index(:osint_documents, [:investigation_id])
    create index(:osint_documents, [:document_type])
    create index(:osint_documents, [:document_category])
    create index(:osint_documents, [:document_date])
    create index(:osint_documents, [:publication_date])
    create index(:osint_documents, [:source_type])
    create index(:osint_documents, [:verification_status])
    create index(:osint_documents, [:processing_status])
    create index(:osint_documents, [:file_hash_sha256], where: "file_hash_sha256 IS NOT NULL", unique: true)
    create index(:osint_documents, [:document_number], where: "document_number IS NOT NULL")
    create index(:osint_documents, [:case_number], where: "case_number IS NOT NULL")
    create index(:osint_documents, [:ico], where: "ico IS NOT NULL")
    create index(:osint_documents, [:parent_document_id], where: "parent_document_id IS NOT NULL")

    # Composite indexes
    create index(:osint_documents, [:investigation_id, :document_type])
    create index(:osint_documents, [:document_category, :document_date])
    create index(:osint_documents, [:is_evidence, :evidence_quality])

    # Array indexes
    create index(:osint_documents, [:related_persons], using: :gin)
    create index(:osint_documents, [:related_organizations], using: :gin)
    create index(:osint_documents, [:tags], using: :gin)
    create index(:osint_documents, [:keywords], using: :gin)
    create index(:osint_documents, [:topics], using: :gin)

    # Full-text search
    execute """
    CREATE INDEX idx_osint_documents_fulltext ON osint_documents
    USING GIN(to_tsvector('simple',
      coalesce(title, '') || ' ' ||
      coalesce(description, '') || ' ' ||
      coalesce(summary, '') || ' ' ||
      coalesce(full_text, '') || ' ' ||
      coalesce(author, '') || ' ' ||
      coalesce(document_number, '')
    ))
    """

    # OCR text search
    execute """
    CREATE INDEX idx_osint_documents_ocr_text ON osint_documents
    USING GIN(to_tsvector('simple', coalesce(ocr_text, '')))
    WHERE ocr_text IS NOT NULL
    """

    # GIN indexes for JSONB
    create index(:osint_documents, [:entities_extracted], using: :gin)
    create index(:osint_documents, [:named_entities], using: :gin)
    create index(:osint_documents, [:extracted_data], using: :gin)
    create index(:osint_documents, [:data_sources], using: :gin)
    create index(:osint_documents, [:metadata], using: :gin)

    # Constraints
    create constraint(:osint_documents, :valid_document_category,
             check: "document_category IN ('legal', 'financial', 'media', 'official', 'social_media', 'research', 'internal', 'other')"
           )

    create constraint(:osint_documents, :valid_media_type,
             check: "media_type IN ('text', 'pdf', 'image', 'video', 'audio', 'spreadsheet', 'presentation', 'web_page', 'social_post', 'other')"
           )

    create constraint(:osint_documents, :valid_verification_status,
             check: "verification_status IN ('verified', 'unverified', 'disputed', 'pending', 'fake')"
           )

    create constraint(:osint_documents, :valid_processing_status,
             check: "processing_status IN ('pending', 'processing', 'completed', 'failed', 'skipped')"
           )

    create constraint(:osint_documents, :valid_confidentiality_level,
             check: "confidentiality_level IN ('public', 'internal', 'confidential', 'restricted', 'classified')"
           )

    create constraint(:osint_documents, :valid_importance_level,
             check: "importance_level IN ('critical', 'high', 'medium', 'low', 'informational')"
           )

    create constraint(:osint_documents, :valid_evidence_quality,
             check: "evidence_quality IN ('primary', 'secondary', 'circumstantial', 'hearsay', 'questionable')"
           )

    create constraint(:osint_documents, :valid_source_reliability,
             check: "source_reliability IN ('high', 'medium', 'low', 'questionable', 'unverified')"
           )

    # Update trigger
    execute """
    CREATE TRIGGER update_osint_documents_updated_at
    BEFORE UPDATE ON osint_documents
    FOR EACH ROW
    EXECUTE FUNCTION update_updated_at_column();
    """
  end

  def down do
    execute "DROP TRIGGER IF EXISTS update_osint_documents_updated_at ON osint_documents"
    execute "DROP INDEX IF EXISTS idx_osint_documents_fulltext"
    execute "DROP INDEX IF EXISTS idx_osint_documents_ocr_text"

    drop constraint(:osint_documents, :valid_source_reliability)
    drop constraint(:osint_documents, :valid_evidence_quality)
    drop constraint(:osint_documents, :valid_importance_level)
    drop constraint(:osint_documents, :valid_confidentiality_level)
    drop constraint(:osint_documents, :valid_processing_status)
    drop constraint(:osint_documents, :valid_verification_status)
    drop constraint(:osint_documents, :valid_media_type)
    drop constraint(:osint_documents, :valid_document_category)

    drop table(:osint_documents)
  end
end
