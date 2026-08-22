defmodule Prismatic.Repo.Migrations.CreateConversationsArchive do
  @moduledoc """
  Creates the AI Conversation Intelligence Archive tables in PostgreSQL.

  PostgreSQL is the single source of truth for canonical conversation
  records. Raw provider payloads live outside the database in a
  content-addressed blob store (`PRISMATIC_CONVERSATIONS_DATA_DIR`);
  `conversations_raw_blobs` holds only their metadata/hash.

  Tables:
  - conversations_sources: registered provider/account origins
  - conversations_import_runs: one row per pipeline execution
  - conversations_raw_blobs: content-addressed raw evidence metadata
  - conversations_conversations: canonical conversation containers
  - conversations_messages: DAG nodes (parent_id self-reference)
  - conversations_content_blocks: typed, ordered message content
  - conversations_attachments: attachment metadata, deduplicated by blob hash
  """

  use Ecto.Migration

  def up do
    # -------------------------------------------------------
    # conversations_sources
    # -------------------------------------------------------
    create table(:conversations_sources, primary_key: false) do
      add :id, :uuid, primary_key: true, default: fragment("gen_random_uuid()")
      add :provider, :string, null: false
      add :provider_variant, :string, null: false
      add :account_ref, :string
      add :workspace_ref, :string
      add :external_id, :string
      add :source_kind, :string, null: false
      add :capabilities, :map, default: %{}
      add :first_seen_at, :utc_datetime_usec
      add :last_seen_at, :utc_datetime_usec
      add :metadata, :map, default: %{}

      timestamps(type: :utc_datetime_usec)
    end

    create unique_index(:conversations_sources, [:provider, :provider_variant, :account_ref],
             name: :conversations_sources_identity_idx
           )

    create index(:conversations_sources, [:provider])

    # -------------------------------------------------------
    # conversations_import_runs
    # -------------------------------------------------------
    create table(:conversations_import_runs, primary_key: false) do
      add :id, :uuid, primary_key: true, default: fragment("gen_random_uuid()")
      add :source_id, references(:conversations_sources, type: :uuid, on_delete: :restrict), null: false
      add :status, :string, null: false, default: "pending"
      add :source_hash, :string
      add :parser_version, :string
      add :schema_version, :string
      add :dry_run, :boolean, null: false, default: false
      add :started_at, :utc_datetime_usec
      add :completed_at, :utc_datetime_usec
      add :stats, :map, default: %{}
      add :error, :text

      timestamps(type: :utc_datetime_usec)
    end

    create index(:conversations_import_runs, [:source_id])
    create index(:conversations_import_runs, [:status])

    # -------------------------------------------------------
    # conversations_raw_blobs (sha256 is the primary key)
    # -------------------------------------------------------
    create table(:conversations_raw_blobs, primary_key: false) do
      add :sha256, :string, primary_key: true
      add :byte_size, :bigint, null: false
      add :mime_type, :string
      add :first_import_run_id, references(:conversations_import_runs, type: :uuid, on_delete: :nilify_all)
      add :metadata, :map, default: %{}

      timestamps(type: :utc_datetime_usec, updated_at: false)
    end

    # -------------------------------------------------------
    # conversations_conversations
    # -------------------------------------------------------
    create table(:conversations_conversations, primary_key: false) do
      add :id, :uuid, primary_key: true, default: fragment("gen_random_uuid()")
      add :source_id, references(:conversations_sources, type: :uuid, on_delete: :restrict), null: false
      add :import_run_id, references(:conversations_import_runs, type: :uuid, on_delete: :nilify_all)
      add :canonical_fingerprint, :string
      add :provider, :string, null: false
      add :provider_conversation_id, :string
      add :title, :text
      add :provider_created_at, :utc_datetime_usec
      add :provider_updated_at, :utc_datetime_usec
      add :first_observed_at, :utc_datetime_usec, null: false
      add :last_observed_at, :utc_datetime_usec, null: false
      add :state, :string, null: false, default: "present"
      add :metadata, :map, default: %{}
      add :raw_blob_sha256, references(:conversations_raw_blobs, column: :sha256, type: :string, on_delete: :nilify_all)

      timestamps(type: :utc_datetime_usec)
    end

    create unique_index(:conversations_conversations, [:source_id, :provider_conversation_id],
             name: :conversations_conversations_identity_idx
           )

    create index(:conversations_conversations, [:provider])
    create index(:conversations_conversations, [:state])
    create index(:conversations_conversations, [:import_run_id])

    execute "CREATE INDEX conversations_conversations_metadata_gin ON conversations_conversations USING gin (metadata)"

    # -------------------------------------------------------
    # conversations_messages (DAG: parent_id self-reference)
    # -------------------------------------------------------
    create table(:conversations_messages, primary_key: false) do
      add :id, :uuid, primary_key: true, default: fragment("gen_random_uuid()")
      add :conversation_id, references(:conversations_conversations, type: :uuid, on_delete: :delete_all), null: false
      add :parent_id, references(:conversations_messages, type: :uuid, on_delete: :nilify_all)
      add :provider_message_id, :string
      add :role, :string, null: false
      add :author, :string
      add :provider_created_at, :utc_datetime_usec
      add :provider_updated_at, :utc_datetime_usec
      add :sequence, :integer
      add :branch_path, :string
      add :is_active_branch, :boolean, null: false, default: true
      add :model, :string
      add :status, :string, null: false, default: "unknown"
      add :content_fingerprint, :string
      add :raw_blob_sha256, references(:conversations_raw_blobs, column: :sha256, type: :string, on_delete: :nilify_all)
      add :metadata, :map, default: %{}

      timestamps(type: :utc_datetime_usec)
    end

    create unique_index(:conversations_messages, [:conversation_id, :provider_message_id],
             name: :conversations_messages_identity_idx
           )

    create index(:conversations_messages, [:conversation_id])
    create index(:conversations_messages, [:parent_id])
    create index(:conversations_messages, [:conversation_id, :branch_path])

    # -------------------------------------------------------
    # conversations_content_blocks
    # -------------------------------------------------------
    create table(:conversations_content_blocks, primary_key: false) do
      add :id, :uuid, primary_key: true, default: fragment("gen_random_uuid()")
      add :message_id, references(:conversations_messages, type: :uuid, on_delete: :delete_all), null: false
      add :kind, :string, null: false
      add :position, :integer, null: false
      add :text, :text
      add :data, :map, default: %{}
      add :mime_type, :string
      add :attachment_sha256, references(:conversations_raw_blobs, column: :sha256, type: :string, on_delete: :nilify_all)
      add :metadata, :map, default: %{}

      timestamps(type: :utc_datetime_usec)
    end

    create index(:conversations_content_blocks, [:message_id, :position])
    create index(:conversations_content_blocks, [:kind])

    execute "CREATE INDEX conversations_content_blocks_text_fts ON conversations_content_blocks USING gin (to_tsvector('english', coalesce(text, '')))"

    # -------------------------------------------------------
    # conversations_attachments
    # -------------------------------------------------------
    create table(:conversations_attachments, primary_key: false) do
      add :id, :uuid, primary_key: true, default: fragment("gen_random_uuid()")
      add :conversation_id, references(:conversations_conversations, type: :uuid, on_delete: :delete_all), null: false
      add :message_id, references(:conversations_messages, type: :uuid, on_delete: :delete_all)
      add :import_run_id, references(:conversations_import_runs, type: :uuid, on_delete: :nilify_all)
      add :raw_blob_sha256, references(:conversations_raw_blobs, column: :sha256, type: :string, on_delete: :nilify_all)
      add :mime_type, :string
      add :byte_size, :bigint
      add :original_filename, :text
      add :provider_asset_id, :string
      add :availability, :string, null: false, default: "unknown"
      add :metadata, :map, default: %{}

      timestamps(type: :utc_datetime_usec)
    end

    create index(:conversations_attachments, [:conversation_id])
    create index(:conversations_attachments, [:raw_blob_sha256])
  end

  def down do
    drop table(:conversations_attachments)
    drop table(:conversations_content_blocks)
    drop table(:conversations_messages)
    drop table(:conversations_conversations)
    drop table(:conversations_raw_blobs)
    drop table(:conversations_import_runs)
    drop table(:conversations_sources)
  end
end
