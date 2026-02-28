defmodule PrismaticWeb.Repo.Migrations.CreateLlmTablesSimple do
  @moduledoc """
  Creates essential LLM tables for MVP functionality.

  NOTE: This migration is designed to be idempotent and safe to run
  against a database that may already have these tables created by
  Prismatic.Repo with a different schema.

  Tables may already exist with different schemas:
  - llm_societies: May already exist
  - llm_agents: May have different columns (no tags, different memory_policy type)
  - llm_conversations: May already exist with indexes
  - llm_turns: Uses thread_id instead of conversation_id
  - llm_costs: Uses run_id instead of turn_id, different column names
  """

  use Ecto.Migration

  def change do
    # LLM Societies - groups of agents
    # Table may already exist - use create_if_not_exists
    create_if_not_exists table(:llm_societies, primary_key: false) do
      add(:id, :binary_id, primary_key: true)
      add(:name, :string, null: false)
      add(:description, :text)
      add(:tags, {:array, :string}, default: [])
      add(:settings, :map, default: %{})

      timestamps()
    end

    # Only create indexes if they don't exist
    execute(
      "CREATE INDEX IF NOT EXISTS llm_societies_name_index ON llm_societies (name)",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS llm_societies_tags_index ON llm_societies USING gin (tags); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

    # LLM Agents - individual AI providers
    # Table may already exist with different schema
    create_if_not_exists table(:llm_agents, primary_key: false) do
      add(:id, :binary_id, primary_key: true)
      add(:society_id, references(:llm_societies, type: :binary_id, on_delete: :delete_all))
      add(:name, :string, null: false)
      add(:role, :text)
      add(:provider, :string, null: false)
      add(:model, :string, null: false)
      add(:system_prompt, :text)
      add(:params, :map, default: %{})
      add(:memory_policy, :string, null: false, default: "short")
      add(:tags, {:array, :string}, default: [])

      timestamps()
    end

    # Safe index creation with IF NOT EXISTS
    execute(
      "CREATE INDEX IF NOT EXISTS llm_agents_society_id_index ON llm_agents (society_id)",
      "SELECT 1"
    )

    execute(
      "CREATE INDEX IF NOT EXISTS llm_agents_provider_index ON llm_agents (provider)",
      "SELECT 1"
    )

    execute(
      "CREATE INDEX IF NOT EXISTS llm_agents_model_index ON llm_agents (model)",
      "SELECT 1"
    )

    # Tags index - may fail if column doesn't exist
    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS llm_agents_tags_index ON llm_agents USING gin (tags); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

    # LLM Conversations - chat sessions
    # Table may already exist
    create_if_not_exists table(:llm_conversations, primary_key: false) do
      add(:id, :binary_id, primary_key: true)
      add(:agent_id, references(:llm_agents, type: :binary_id, on_delete: :delete_all))
      add(:society_id, references(:llm_societies, type: :binary_id, on_delete: :delete_all))
      add(:title, :string, null: false)
      add(:status, :string, null: false, default: "active")
      add(:tags, {:array, :string}, default: [])
      add(:created_by, :string)

      timestamps()
    end

    execute(
      "CREATE INDEX IF NOT EXISTS llm_conversations_agent_id_index ON llm_conversations (agent_id)",
      "SELECT 1"
    )

    execute(
      "CREATE INDEX IF NOT EXISTS llm_conversations_society_id_index ON llm_conversations (society_id)",
      "SELECT 1"
    )

    execute(
      "CREATE INDEX IF NOT EXISTS llm_conversations_status_index ON llm_conversations (status)",
      "SELECT 1"
    )

    execute(
      "CREATE INDEX IF NOT EXISTS llm_conversations_created_by_index ON llm_conversations (created_by)",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS llm_conversations_tags_index ON llm_conversations USING gin (tags); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

    # Ensure conversation belongs to either agent OR society, not both
    execute(
      "DO $$ BEGIN
        IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'agent_or_society_not_both') THEN
          ALTER TABLE llm_conversations ADD CONSTRAINT agent_or_society_not_both CHECK ((agent_id IS NULL) != (society_id IS NULL));
        END IF;
      EXCEPTION WHEN OTHERS THEN NULL;
      END $$;",
      "SELECT 1"
    )

    # LLM Turns - individual messages
    # NOTE: Existing table uses thread_id, not conversation_id
    # This table may already exist with different schema
    create_if_not_exists table(:llm_turns, primary_key: false) do
      add(:id, :binary_id, primary_key: true)
      add(:conversation_id, references(:llm_conversations, type: :binary_id, on_delete: :delete_all), null: false)
      add(:role, :string, null: false)
      add(:content, :text, null: false)
      add(:metadata, :map, default: %{})

      timestamps()
    end

    # Safe index creation - handle both conversation_id and thread_id schemas
    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS llm_turns_conversation_id_index ON llm_turns (conversation_id); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "CREATE INDEX IF NOT EXISTS llm_turns_role_index ON llm_turns (role)",
      "SELECT 1"
    )

    execute(
      "CREATE INDEX IF NOT EXISTS llm_turns_inserted_at_index ON llm_turns (inserted_at)",
      "SELECT 1"
    )

    # LLM Costs - detailed cost tracking
    # NOTE: Existing table uses run_id, not turn_id, and has different column names
    create_if_not_exists table(:llm_costs, primary_key: false) do
      add(:id, :binary_id, primary_key: true)
      add(:turn_id, references(:llm_turns, type: :binary_id, on_delete: :delete_all), null: false)
      add(:provider, :string, null: false)
      add(:model, :string, null: false)
      add(:input_tokens, :integer, null: false)
      add(:output_tokens, :integer, null: false)
      add(:unit_price_input, :decimal, precision: 12, scale: 8, null: false)
      add(:unit_price_output, :decimal, precision: 12, scale: 8, null: false)
      add(:total_price, :decimal, precision: 10, scale: 6, null: false)
      add(:currency, :string, size: 3, null: false)

      timestamps()
    end

    # Safe index creation - handle both turn_id and run_id schemas
    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS llm_costs_turn_id_index ON llm_costs (turn_id); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "CREATE INDEX IF NOT EXISTS llm_costs_provider_index ON llm_costs (provider)",
      "SELECT 1"
    )

    execute(
      "CREATE INDEX IF NOT EXISTS llm_costs_model_index ON llm_costs (model)",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS llm_costs_currency_index ON llm_costs (currency); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "CREATE INDEX IF NOT EXISTS llm_costs_inserted_at_index ON llm_costs (inserted_at)",
      "SELECT 1"
    )

    # Add check constraints for valid enum values - with safe exception handling
    execute(
      "DO $$ BEGIN
        IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'valid_provider') THEN
          ALTER TABLE llm_agents ADD CONSTRAINT valid_provider CHECK (provider IN ('openai', 'anthropic', 'ollama', 'lmstudio'));
        END IF;
      EXCEPTION WHEN OTHERS THEN NULL;
      END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN
        IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'valid_status') THEN
          ALTER TABLE llm_conversations ADD CONSTRAINT valid_status CHECK (status IN ('active', 'archived'));
        END IF;
      EXCEPTION WHEN OTHERS THEN NULL;
      END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN
        IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'valid_role') THEN
          ALTER TABLE llm_turns ADD CONSTRAINT valid_role CHECK (role IN ('system', 'user', 'assistant', 'tool'));
        END IF;
      EXCEPTION WHEN OTHERS THEN NULL;
      END $$;",
      "SELECT 1"
    )
  end
end
