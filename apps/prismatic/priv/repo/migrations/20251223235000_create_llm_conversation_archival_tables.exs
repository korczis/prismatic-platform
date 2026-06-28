defmodule Prismatic.Repo.Migrations.CreateLlmConversationArchivalTables do
  @moduledoc """
  Creates archival tables for LLM conversation memory system.

  Implements Phase 3 requirements:
  - Compressed storage for archived conversations
  - Fast session lookup with TTL-based expiry
  - Automatic archival tracking

  Part of ARCHER SUPREME Conversation Memory Layer implementation.
  """

  use Ecto.Migration

  def change do
    # ==========================================================================
    # Archived Conversations Table (Cold Storage)
    # ==========================================================================

    create_if_not_exists table(:llm_archived_conversations, primary_key: false) do
      add(:id, :binary_id, primary_key: true)
      add(:session_id, :string, null: false)

      # Compressed conversation data (JSON blob)
      add(:compressed_data, :binary, null: false)
      add(:compression_type, :string, default: "gzip")

      # Metadata
      add(:message_count, :integer, null: false)
      add(:total_tokens, :integer, default: 0)
      add(:first_message_at, :utc_datetime)
      add(:last_message_at, :utc_datetime)
      add(:archived_at, :utc_datetime, null: false)

      # User/context tracking
      add(:user_id, :string)
      add(:provider, :string)
      add(:model, :string)
      add(:metadata, :map, default: %{})

      timestamps(type: :utc_datetime)
    end

    create_if_not_exists(unique_index(:llm_archived_conversations, [:session_id]))
    create_if_not_exists(index(:llm_archived_conversations, [:archived_at]))
    create_if_not_exists(index(:llm_archived_conversations, [:user_id]))
    create_if_not_exists(index(:llm_archived_conversations, [:last_message_at]))

    # ==========================================================================
    # Session Index Table (Fast Lookup)
    # ==========================================================================

    create_if_not_exists table(:llm_session_index, primary_key: false) do
      add(:id, :binary_id, primary_key: true)
      add(:session_id, :string, null: false)

      # Storage location
      # "ets", "database", "archived"
      add(:storage_type, :string, null: false)
      add(:is_active, :boolean, default: true)

      # TTL management
      add(:expires_at, :utc_datetime)
      add(:last_accessed_at, :utc_datetime)

      # Quick access metadata
      add(:message_count, :integer, default: 0)
      add(:total_tokens, :integer, default: 0)
      add(:user_id, :string)

      timestamps(type: :utc_datetime)
    end

    create_if_not_exists(unique_index(:llm_session_index, [:session_id]))
    create_if_not_exists(index(:llm_session_index, [:storage_type]))
    create_if_not_exists(index(:llm_session_index, [:is_active]))
    create_if_not_exists(index(:llm_session_index, [:expires_at]))
    create_if_not_exists(index(:llm_session_index, [:last_accessed_at]))
    create_if_not_exists(index(:llm_session_index, [:user_id]))

    # ==========================================================================
    # Archival Jobs Table (Background Processing)
    # ==========================================================================

    create_if_not_exists table(:llm_archival_jobs, primary_key: false) do
      add(:id, :binary_id, primary_key: true)
      add(:session_id, :string, null: false)

      # Job status
      # pending, processing, completed, failed
      add(:status, :string, null: false, default: "pending")
      add(:error_message, :text)

      # Processing info
      add(:scheduled_at, :utc_datetime)
      add(:started_at, :utc_datetime)
      add(:completed_at, :utc_datetime)
      add(:retry_count, :integer, default: 0)

      # Metrics
      add(:original_size_bytes, :integer)
      add(:compressed_size_bytes, :integer)
      add(:compression_ratio, :float)

      timestamps(type: :utc_datetime)
    end

    create_if_not_exists(index(:llm_archival_jobs, [:session_id]))
    create_if_not_exists(index(:llm_archival_jobs, [:status]))
    create_if_not_exists(index(:llm_archival_jobs, [:scheduled_at]))
  end
end
