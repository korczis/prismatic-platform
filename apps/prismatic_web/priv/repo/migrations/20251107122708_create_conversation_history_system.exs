defmodule PrismaticWeb.Repo.Migrations.CreateConversationHistorySystem do
  @moduledoc """
  Creates comprehensive conversation history system for LLM chat tracking.

  PLAT-317: Conversation History System

  ## Schema Overview

  - **conversations**: Top-level chat sessions with metadata
  - **messages**: Individual messages with role, content, and turn tracking
  - **message_parts**: Structured message components (text, tool calls, chunks)
  - **attachments**: File attachments associated with messages
  - **message_usage**: Token usage and performance metrics per message

  ## Features

  - Parent message tracking for conversation threading
  - Turn number sequencing for message ordering
  - JSONB metadata for flexible extensibility
  - Comprehensive indexing for performance
  - GIN indexes for JSONB search operations
  - Cascading deletes for data cleanup
  """

  use Ecto.Migration

  def up do
    # Create conversations table
    create_if_not_exists table(:conversations, primary_key: false) do
      add(:id, :binary_id, primary_key: true)
      add(:title, :string, null: false, comment: "Conversation title or summary")

      add(:origin, :string,
        null: false,
        comment: "Origin of conversation (web, api, cli, etc.)"
      )

      add(:meta, :jsonb,
        null: false,
        default: fragment("'{}'::jsonb"),
        comment: "Flexible metadata (user_id, session_id, context, etc.)"
      )

      timestamps(type: :utc_datetime_usec)
    end

    create_if_not_exists(index(:conversations, [:origin]))
    create_if_not_exists(index(:conversations, [:inserted_at]))

    # GIN index for JSONB metadata searches
    execute("CREATE INDEX conversations_meta_gin_idx ON conversations USING GIN (meta jsonb_path_ops)")

    # Create messages table
    create_if_not_exists table(:messages, primary_key: false) do
      add(:id, :binary_id, primary_key: true)

      add(:conversation_id, references(:conversations, type: :binary_id, on_delete: :delete_all),
        null: false,
        comment: "Parent conversation"
      )

      add(:role, :string,
        null: false,
        comment: "Message role: user, assistant, system, tool"
      )

      add(:content, :text, null: false, comment: "Main message content")

      add(:parent_id, references(:messages, type: :binary_id, on_delete: :nilify_all),
        comment: "Parent message for threading"
      )

      add(:turn_no, :integer,
        null: false,
        comment: "Turn number within conversation (sequential ordering)"
      )

      add(:meta, :jsonb,
        null: false,
        default: fragment("'{}'::jsonb"),
        comment: "Flexible metadata (provider, model, temperature, etc.)"
      )

      timestamps(type: :utc_datetime_usec)
    end

    # Indexes for messages
    create(
      unique_index(:messages, [:conversation_id, :turn_no],
        name: :messages_conversation_turn_idx,
        comment: "Enforce unique turn numbers per conversation"
      )
    )

    create_if_not_exists(index(:messages, [:conversation_id, :inserted_at]))
    create_if_not_exists(index(:messages, [:parent_id], where: "parent_id IS NOT NULL"))
    create_if_not_exists(index(:messages, [:role]))

    # GIN index for JSONB metadata searches
    execute("CREATE INDEX messages_meta_gin_idx ON messages USING GIN (meta jsonb_path_ops)")

    # Check constraint for valid roles
    execute("""
    ALTER TABLE messages
    ADD CONSTRAINT messages_role_check
    CHECK (role IN ('user', 'assistant', 'system', 'tool'))
    """)

    # Create message_parts table
    create_if_not_exists table(:message_parts, primary_key: false) do
      add(:id, :binary_id, primary_key: true)

      add(:message_id, references(:messages, type: :binary_id, on_delete: :delete_all),
        null: false,
        comment: "Parent message"
      )

      add(:kind, :string,
        null: false,
        comment: "Part type: text, tool_call, tool_result, function_call, chunk"
      )

      add(:payload, :jsonb,
        null: false,
        default: fragment("'{}'::jsonb"),
        comment: "Part-specific data (tool name, arguments, result, etc.)"
      )

      add(:idx, :integer,
        null: false,
        comment: "Ordering index within message (0-based)"
      )

      timestamps(type: :utc_datetime_usec, updated_at: false)
    end

    # Indexes for message_parts
    create(
      unique_index(:message_parts, [:message_id, :idx],
        name: :message_parts_message_idx_uniq,
        comment: "Enforce unique indexes per message"
      )
    )

    create_if_not_exists(index(:message_parts, [:kind]))

    # GIN index for payload searches
    execute("CREATE INDEX message_parts_payload_gin_idx ON message_parts USING GIN (payload jsonb_path_ops)")

    # Check constraint for valid kinds
    execute("""
    ALTER TABLE message_parts
    ADD CONSTRAINT message_parts_kind_check
    CHECK (kind IN ('text', 'tool_call', 'tool_result', 'function_call', 'chunk'))
    """)

    # Create attachments table
    create_if_not_exists table(:attachments, primary_key: false) do
      add(:id, :binary_id, primary_key: true)

      add(:message_id, references(:messages, type: :binary_id, on_delete: :delete_all),
        null: false,
        comment: "Parent message"
      )

      add(:filename, :string, null: false, comment: "Original filename")
      add(:mime_type, :string, null: false, comment: "MIME type (image/png, text/plain, etc.)")
      add(:size_bytes, :bigint, null: false, comment: "File size in bytes")

      add(:sha256, :string,
        null: false,
        comment: "SHA256 hash for deduplication and integrity"
      )

      add(:storage_ref, :string,
        null: false,
        comment: "Storage reference (S3 key, filesystem path, etc.)"
      )

      add(:meta, :jsonb,
        null: false,
        default: fragment("'{}'::jsonb"),
        comment: "Additional metadata (alt text, dimensions, duration, etc.)"
      )

      timestamps(type: :utc_datetime_usec)
    end

    # Indexes for attachments
    create_if_not_exists(index(:attachments, [:message_id]))
    create_if_not_exists(index(:attachments, [:sha256], comment: "Deduplication index"))
    create_if_not_exists(index(:attachments, [:mime_type]))

    # GIN index for attachment metadata
    execute("CREATE INDEX attachments_meta_gin_idx ON attachments USING GIN (meta jsonb_path_ops)")

    # Create message_usage table
    create_if_not_exists table(:message_usage, primary_key: false) do
      add(:id, :binary_id, primary_key: true)

      add(:message_id, references(:messages, type: :binary_id, on_delete: :delete_all),
        null: false,
        comment: "Parent message"
      )

      add(:tokens_input, :integer, null: false, default: 0, comment: "Input tokens consumed")

      add(:tokens_output, :integer,
        null: false,
        default: 0,
        comment: "Output tokens generated"
      )

      add(:provider, :string, null: false, comment: "LLM provider (openai, anthropic, etc.)")
      add(:model, :string, null: false, comment: "Model name (gpt-4, claude-3-opus, etc.)")

      add(:latency_ms, :integer,
        null: false,
        comment: "Response latency in milliseconds"
      )

      add(:meta, :jsonb,
        null: false,
        default: fragment("'{}'::jsonb"),
        comment: "Additional metrics (cost, cache hits, rate limits, etc.)"
      )

      timestamps(type: :utc_datetime_usec, updated_at: false)
    end

    # Indexes for message_usage
    create(
      unique_index(:message_usage, [:message_id],
        name: :message_usage_message_id_idx,
        comment: "One usage record per message"
      )
    )

    create_if_not_exists(index(:message_usage, [:provider]))
    create_if_not_exists(index(:message_usage, [:model]))
    create_if_not_exists(index(:message_usage, [:inserted_at]))

    # Composite index for analytics queries
    create_if_not_exists(index(:message_usage, [:provider, :model, :inserted_at], name: :message_usage_analytics_idx))

    # GIN index for usage metadata
    execute("CREATE INDEX message_usage_meta_gin_idx ON message_usage USING GIN (meta jsonb_path_ops)")

    # Add check constraints for positive values
    execute("""
    ALTER TABLE message_usage
    ADD CONSTRAINT message_usage_tokens_positive_check
    CHECK (tokens_input >= 0 AND tokens_output >= 0)
    """)

    execute("""
    ALTER TABLE message_usage
    ADD CONSTRAINT message_usage_latency_positive_check
    CHECK (latency_ms >= 0)
    """)

    execute("""
    ALTER TABLE attachments
    ADD CONSTRAINT attachments_size_positive_check
    CHECK (size_bytes > 0)
    """)
  end

  def down do
    drop(table(:message_usage))
    drop(table(:attachments))
    drop(table(:message_parts))
    drop(table(:messages))
    drop(table(:conversations))
  end
end
