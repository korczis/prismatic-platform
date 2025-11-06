defmodule Prismatic.Repo.Migrations.AddCzechCrawlerIndexes do
  use Ecto.Migration

  @disable_ddl_transaction true
  @disable_migration_lock true

  def up do
    # Enable pg_trgm extension for trigram text search (if not already enabled)
    execute("CREATE EXTENSION IF NOT EXISTS pg_trgm")

    # Index for crawler_source metadata queries (GIN index for JSONB)
    create_if_not_exists index(:catch_evidence, [:meta],
                           using: "GIN",
                           where: "(meta -> 'crawler_source') IS NOT NULL",
                           name: :catch_evidence_crawler_source_gin_idx,
                           concurrently: true
                         )

    # Index for data_classification queries (B-tree index on extracted field)
    create_if_not_exists index(:catch_evidence, ["(meta ->> 'data_classification')"],
                           name: :catch_evidence_data_classification_idx,
                           concurrently: true
                         )

    # Index for inserted_at DESC (for timeline queries)
    create_if_not_exists index(:catch_evidence, [desc: :inserted_at],
                           where: "(meta -> 'crawler_source') IS NOT NULL",
                           name: :catch_evidence_inserted_at_desc_idx,
                           concurrently: true
                         )

    # Trigram index for full-text search on extracted_text
    execute(
      "CREATE INDEX CONCURRENTLY IF NOT EXISTS catch_evidence_extracted_text_trgm_idx ON catch_evidence USING GIN (extracted_text gin_trgm_ops)"
    )

    # Index for source_url in metadata (for search queries)
    create_if_not_exists index(:catch_evidence, ["(meta ->> 'source_url')"],
                           name: :catch_evidence_source_url_idx,
                           concurrently: true
                         )

    # Composite index for timeline queries (inserted_at + data_classification)
    create_if_not_exists index(
                           :catch_evidence,
                           [
                             "date_trunc('hour', inserted_at)",
                             "(meta ->> 'data_classification')"
                           ],
                           where: "(meta -> 'crawler_source') IS NOT NULL",
                           name: :catch_evidence_timeline_composite_idx,
                           concurrently: true
                         )

    # Index for IČO (Czech business ID) queries
    create_if_not_exists index(:catch_evidence, ["(meta ->> 'ico')"],
                           name: :catch_evidence_ico_idx,
                           concurrently: true
                         )
  end

  def down do
    drop_if_exists index(:catch_evidence, [:meta], name: :catch_evidence_crawler_source_gin_idx)

    drop_if_exists index(:catch_evidence, ["(meta ->> 'data_classification')"],
                     name: :catch_evidence_data_classification_idx
                   )

    drop_if_exists index(:catch_evidence, [desc: :inserted_at],
                     name: :catch_evidence_inserted_at_desc_idx
                   )

    execute("DROP INDEX CONCURRENTLY IF EXISTS catch_evidence_extracted_text_trgm_idx")

    drop_if_exists index(:catch_evidence, ["(meta ->> 'source_url')"],
                     name: :catch_evidence_source_url_idx
                   )

    drop_if_exists index(
                     :catch_evidence,
                     ["date_trunc('hour', inserted_at)", "(meta ->> 'data_classification')"],
                     name: :catch_evidence_timeline_composite_idx
                   )

    drop_if_exists index(:catch_evidence, ["(meta ->> 'ico')"], name: :catch_evidence_ico_idx)
  end
end
