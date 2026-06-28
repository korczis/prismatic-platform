defmodule Prismatic.Repo.Migrations.CreateWebDocuments do
  use Ecto.Migration

  def change do
    create table(:web_documents, primary_key: false) do
      add(:id, :binary_id, primary_key: true)

      # Core URL and identification
      add(:url, :text, null: false)
      add(:canonical_url, :text, null: false)
      add(:content_hash, :string, null: false)
      add(:domain, :string, null: false)
      add(:subdomain, :string)
      add(:path, :text, null: false)
      add(:query_params, :map)

      # HTTP response metadata
      add(:status_code, :integer, null: false)
      add(:content_type, :string)

      # Content and extraction
      add(:title, :text)
      add(:content, :text)
      add(:summary, :text)
      add(:word_count, :integer, default: 0)
      add(:language, :string)

      # Structured data (JSON fields)
      add(:metadata, :map, default: %{})
      add(:links, {:array, :map}, default: [])
      add(:images, {:array, :map}, default: [])

      # Quality and deduplication
      add(:quality_score, :float)
      add(:is_duplicate, :boolean, default: false)
      add(:duplicate_of, :binary_id)

      # Tags for categorization
      add(:tags, {:array, :string}, default: [])

      # Timestamps
      add(:crawled_at, :utc_datetime, null: false)
      add(:indexed_at, :utc_datetime)

      timestamps(type: :utc_datetime)
    end

    # Indexes for performance
    create(unique_index(:web_documents, [:canonical_url]))
    create(index(:web_documents, [:content_hash]))
    create(index(:web_documents, [:domain]))
    create(index(:web_documents, [:crawled_at]))
    create(index(:web_documents, [:quality_score]))
    create(index(:web_documents, [:is_duplicate]))
    create(index(:web_documents, [:duplicate_of]))

    # GIN index for JSON fields
    create(index(:web_documents, [:metadata], using: :gin))

    # GIN index for tags array
    create(index(:web_documents, [:tags], using: :gin))

    # Full-text search indexes (optional - could use Meilisearch instead)
    # Uncomment if you want PostgreSQL full-text search as well
    # execute "CREATE INDEX web_documents_title_fts ON web_documents USING gin(to_tsvector('english', title))"
    # execute "CREATE INDEX web_documents_content_fts ON web_documents USING gin(to_tsvector('english', content))"
  end
end
