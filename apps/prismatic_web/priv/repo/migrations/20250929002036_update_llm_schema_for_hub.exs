defmodule PrismaticWeb.Repo.Migrations.UpdateLlmSchemaForHub do
  @moduledoc """
  Updates LLM schema for hub functionality.

  NOTE: This migration is designed to be idempotent and safe to run
  against a database that may already have these tables created by
  Prismatic.Repo with a different schema.

  Existing tables may have different schemas:
  - llm_threads: May have 'title' instead of 'topic', may lack 'order_idx'
  - llm_conversations: May lack 'agent_ref', may still have agent_id/society_id
  - llm_turns: May already have thread_id, provider, model, etc.
  - llm_telemetry_events: May already exist with different structure
  - llm_memories: May already exist
  - llm_runs: May already exist
  """
  use Ecto.Migration

  def up do
    # Update conversations table to use agent_ref (string reference to .claude/* agents)
    # Drop foreign key constraint first - safe with IF EXISTS
    execute("ALTER TABLE llm_conversations DROP CONSTRAINT IF EXISTS llm_conversations_agent_id_fkey")
    execute("ALTER TABLE llm_conversations DROP CONSTRAINT IF EXISTS llm_conversations_society_id_fkey")
    execute("ALTER TABLE llm_conversations DROP CONSTRAINT IF EXISTS agent_or_society_not_both")

    # Remove agent_id and society_id columns - safe with IF EXISTS
    alter table(:llm_conversations) do
      remove_if_exists(:agent_id, :binary_id)
      remove_if_exists(:society_id, :binary_id)
    end

    # Add agent_ref column - may fail if already exists or if table has NOT NULL constraint
    execute(
      "DO $$ BEGIN ALTER TABLE llm_conversations ADD COLUMN IF NOT EXISTS agent_ref VARCHAR(255) NOT NULL DEFAULT 'default'; EXCEPTION WHEN OTHERS THEN NULL; END $$;"
    )

    # Add index on agent_ref - safe with IF NOT EXISTS
    execute(
      "CREATE INDEX IF NOT EXISTS llm_conversations_agent_ref_index ON llm_conversations (agent_ref)"
    )

    # Add threads table as specified in requirements - may already exist
    create_if_not_exists table(:llm_threads, primary_key: false) do
      add(:id, :binary_id, primary_key: true)
      add(:conversation_id, references(:llm_conversations, type: :binary_id, on_delete: :delete_all), null: false)
      add(:topic, :string, null: false)
      add(:summary, :text)
      add(:status, :string, null: false, default: "active")
      add(:order_idx, :integer, null: false, default: 0)
      timestamps()
    end

    # Safe index creation for threads - with exception handling for missing columns
    execute("CREATE INDEX IF NOT EXISTS llm_threads_conversation_id_index ON llm_threads (conversation_id)")
    execute("CREATE INDEX IF NOT EXISTS llm_threads_status_index ON llm_threads (status)")

    # This index needs order_idx which may not exist - use exception handling
    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS llm_threads_conversation_id_order_idx_index ON llm_threads (conversation_id, order_idx); EXCEPTION WHEN undefined_column THEN NULL; END $$;"
    )

    # Update turns table to reference threads instead of conversations directly
    # All columns may already exist - add IF NOT EXISTS
    execute("DO $$ BEGIN ALTER TABLE llm_turns ADD COLUMN IF NOT EXISTS thread_id UUID REFERENCES llm_threads(id) ON DELETE CASCADE; EXCEPTION WHEN OTHERS THEN NULL; END $$;")
    execute("DO $$ BEGIN ALTER TABLE llm_turns ADD COLUMN IF NOT EXISTS provider VARCHAR(255); EXCEPTION WHEN OTHERS THEN NULL; END $$;")
    execute("DO $$ BEGIN ALTER TABLE llm_turns ADD COLUMN IF NOT EXISTS model VARCHAR(255); EXCEPTION WHEN OTHERS THEN NULL; END $$;")
    execute("DO $$ BEGIN ALTER TABLE llm_turns ADD COLUMN IF NOT EXISTS usage JSONB DEFAULT '{}'; EXCEPTION WHEN OTHERS THEN NULL; END $$;")
    execute("DO $$ BEGIN ALTER TABLE llm_turns ADD COLUMN IF NOT EXISTS latency_ms INTEGER; EXCEPTION WHEN OTHERS THEN NULL; END $$;")
    execute("DO $$ BEGIN ALTER TABLE llm_turns ADD COLUMN IF NOT EXISTS error_kind VARCHAR(255); EXCEPTION WHEN OTHERS THEN NULL; END $$;")
    execute("DO $$ BEGIN ALTER TABLE llm_turns ADD COLUMN IF NOT EXISTS started_at TIMESTAMP; EXCEPTION WHEN OTHERS THEN NULL; END $$;")
    execute("DO $$ BEGIN ALTER TABLE llm_turns ADD COLUMN IF NOT EXISTS finished_at TIMESTAMP; EXCEPTION WHEN OTHERS THEN NULL; END $$;")

    # Safe index creation for turns - with exception handling
    execute("DO $$ BEGIN CREATE INDEX IF NOT EXISTS llm_turns_thread_id_index ON llm_turns (thread_id); EXCEPTION WHEN undefined_column THEN NULL; END $$;")
    execute("DO $$ BEGIN CREATE INDEX IF NOT EXISTS llm_turns_provider_index ON llm_turns (provider); EXCEPTION WHEN undefined_column THEN NULL; END $$;")
    execute("DO $$ BEGIN CREATE INDEX IF NOT EXISTS llm_turns_model_index ON llm_turns (model); EXCEPTION WHEN undefined_column THEN NULL; END $$;")
    execute("DO $$ BEGIN CREATE INDEX IF NOT EXISTS llm_turns_error_kind_index ON llm_turns (error_kind); EXCEPTION WHEN undefined_column THEN NULL; END $$;")
    execute("DO $$ BEGIN CREATE INDEX IF NOT EXISTS llm_turns_started_at_index ON llm_turns (started_at); EXCEPTION WHEN undefined_column THEN NULL; END $$;")

    # Add valid values constraints - safe with exception handling
    execute("DO $$ BEGIN IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'llm_threads_valid_status') THEN ALTER TABLE llm_threads ADD CONSTRAINT llm_threads_valid_status CHECK (status IN ('active', 'archived')); END IF; EXCEPTION WHEN OTHERS THEN NULL; END $$;")
    execute("DO $$ BEGIN IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'llm_turns_valid_provider') THEN ALTER TABLE llm_turns ADD CONSTRAINT llm_turns_valid_provider CHECK (provider IN ('openai', 'anthropic', 'ollama', 'lmstudio')); END IF; EXCEPTION WHEN OTHERS THEN NULL; END $$;")

    # Add telemetry events table
    create_if_not_exists table(:llm_telemetry_events, primary_key: false) do
      add(:id, :binary_id, primary_key: true)
      add(:turn_id, references(:llm_turns, type: :binary_id, on_delete: :delete_all))
      add(:event_type, :string, null: false)
      add(:event_name, :string, null: false)
      add(:measurements, :map, default: %{})
      add(:metadata, :map, default: %{})
      timestamps(updated_at: false)
    end

    execute("DO $$ BEGIN CREATE INDEX IF NOT EXISTS llm_telemetry_events_turn_id_index ON llm_telemetry_events (turn_id); EXCEPTION WHEN undefined_column THEN NULL; END $$;")
    execute("DO $$ BEGIN CREATE INDEX IF NOT EXISTS llm_telemetry_events_event_type_event_name_index ON llm_telemetry_events (event_type, event_name); EXCEPTION WHEN undefined_column THEN NULL; END $$;")
    execute("DO $$ BEGIN CREATE INDEX IF NOT EXISTS llm_telemetry_events_inserted_at_index ON llm_telemetry_events (inserted_at); EXCEPTION WHEN undefined_column THEN NULL; END $$;")

    # Add memory table for context management
    create_if_not_exists table(:llm_memories, primary_key: false) do
      add(:id, :binary_id, primary_key: true)
      add(:conversation_id, references(:llm_conversations, type: :binary_id, on_delete: :delete_all), null: false)
      # short, long, vector, episodic
      add(:type, :string, null: false)
      add(:content, :text, null: false)
      # for vector memory
      add(:embedding, :map)
      add(:importance_score, :float, default: 1.0)
      add(:decay_factor, :float, default: 1.0)
      add(:access_count, :integer, default: 0)
      add(:last_accessed_at, :utc_datetime)
      timestamps()
    end

    execute("DO $$ BEGIN CREATE INDEX IF NOT EXISTS llm_memories_conversation_id_index ON llm_memories (conversation_id); EXCEPTION WHEN undefined_column THEN NULL; END $$;")
    execute("DO $$ BEGIN CREATE INDEX IF NOT EXISTS llm_memories_type_index ON llm_memories (type); EXCEPTION WHEN undefined_column THEN NULL; END $$;")
    execute("DO $$ BEGIN CREATE INDEX IF NOT EXISTS llm_memories_importance_score_index ON llm_memories (importance_score); EXCEPTION WHEN undefined_column THEN NULL; END $$;")
    execute("DO $$ BEGIN CREATE INDEX IF NOT EXISTS llm_memories_last_accessed_at_index ON llm_memories (last_accessed_at); EXCEPTION WHEN undefined_column THEN NULL; END $$;")

    execute("DO $$ BEGIN IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'llm_memories_valid_type') THEN ALTER TABLE llm_memories ADD CONSTRAINT llm_memories_valid_type CHECK (type IN ('short', 'long', 'vector', 'episodic')); END IF; EXCEPTION WHEN OTHERS THEN NULL; END $$;")

    # Add runs table for tracking chat sessions
    create_if_not_exists table(:llm_runs, primary_key: false) do
      add(:id, :binary_id, primary_key: true)
      add(:conversation_id, references(:llm_conversations, type: :binary_id, on_delete: :delete_all), null: false)
      add(:status, :string, null: false, default: "running")
      add(:started_at, :utc_datetime, null: false)
      add(:finished_at, :utc_datetime)
      add(:total_tokens, :integer, default: 0)
      add(:total_cost, :decimal, precision: 10, scale: 6, default: 0.0)
      add(:error_message, :text)
      timestamps()
    end

    execute("DO $$ BEGIN CREATE INDEX IF NOT EXISTS llm_runs_conversation_id_index ON llm_runs (conversation_id); EXCEPTION WHEN undefined_column THEN NULL; END $$;")
    execute("DO $$ BEGIN CREATE INDEX IF NOT EXISTS llm_runs_status_index ON llm_runs (status); EXCEPTION WHEN undefined_column THEN NULL; END $$;")
    execute("DO $$ BEGIN CREATE INDEX IF NOT EXISTS llm_runs_started_at_index ON llm_runs (started_at); EXCEPTION WHEN undefined_column THEN NULL; END $$;")

    execute("DO $$ BEGIN IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'llm_runs_valid_status') THEN ALTER TABLE llm_runs ADD CONSTRAINT llm_runs_valid_status CHECK (status IN ('running', 'completed', 'failed', 'cancelled')); END IF; EXCEPTION WHEN OTHERS THEN NULL; END $$;")
  end

  def down do
    # Drop new tables - safe with IF EXISTS
    execute("DROP TABLE IF EXISTS llm_runs CASCADE")
    execute("DROP TABLE IF EXISTS llm_memories CASCADE")
    execute("DROP TABLE IF EXISTS llm_telemetry_events CASCADE")

    # Remove new columns from turns
    alter table(:llm_turns) do
      remove_if_exists(:thread_id, :binary_id)
      remove_if_exists(:provider, :string)
      remove_if_exists(:model, :string)
      remove_if_exists(:usage, :map)
      remove_if_exists(:latency_ms, :integer)
      remove_if_exists(:error_kind, :string)
      remove_if_exists(:started_at, :utc_datetime)
      remove_if_exists(:finished_at, :utc_datetime)
    end

    # Drop threads table
    execute("DROP TABLE IF EXISTS llm_threads CASCADE")

    # Remove agent_ref and restore original columns
    alter table(:llm_conversations) do
      remove_if_exists(:agent_ref, :string)
    end

    execute("DO $$ BEGIN ALTER TABLE llm_conversations ADD COLUMN IF NOT EXISTS agent_id UUID REFERENCES llm_agents(id) ON DELETE CASCADE; EXCEPTION WHEN OTHERS THEN NULL; END $$;")
    execute("DO $$ BEGIN ALTER TABLE llm_conversations ADD COLUMN IF NOT EXISTS society_id UUID REFERENCES llm_societies(id) ON DELETE CASCADE; EXCEPTION WHEN OTHERS THEN NULL; END $$;")

    # Restore original constraint - safe with exception handling
    execute("DO $$ BEGIN IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'agent_or_society_not_both') THEN ALTER TABLE llm_conversations ADD CONSTRAINT agent_or_society_not_both CHECK ((agent_id IS NULL) != (society_id IS NULL)); END IF; EXCEPTION WHEN OTHERS THEN NULL; END $$;")
  end
end
