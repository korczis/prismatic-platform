defmodule PrismaticWeb.Repo.Migrations.UpdateLlmSchemaForHub do
  @moduledoc false
  use Ecto.Migration

  def up do
    # Update conversations table to use agent_ref (string reference to .claude/* agents)
    # Drop foreign key constraint first
    execute("ALTER TABLE llm_conversations DROP CONSTRAINT IF EXISTS llm_conversations_agent_id_fkey")
    execute("ALTER TABLE llm_conversations DROP CONSTRAINT IF EXISTS llm_conversations_society_id_fkey")
    execute("ALTER TABLE llm_conversations DROP CONSTRAINT IF EXISTS agent_or_society_not_both")

    # Remove agent_id and society_id columns
    alter table(:llm_conversations) do
      remove_if_exists(:agent_id, :binary_id)
      remove_if_exists(:society_id, :binary_id)
    end

    # Add agent_ref column (references .claude/agents/*.md files)
    alter table(:llm_conversations) do
      add(:agent_ref, :string, null: false)
    end

    # Add index on agent_ref
    create(index(:llm_conversations, [:agent_ref]))

    # Add threads table as specified in requirements
    create table(:llm_threads, primary_key: false) do
      add(:id, :binary_id, primary_key: true)
      add(:conversation_id, references(:llm_conversations, type: :binary_id, on_delete: :delete_all), null: false)
      add(:topic, :string, null: false)
      add(:summary, :text)
      add(:status, :string, null: false, default: "active")
      add(:order_idx, :integer, null: false, default: 0)
      timestamps()
    end

    create(index(:llm_threads, [:conversation_id]))
    create(index(:llm_threads, [:status]))
    create(index(:llm_threads, [:conversation_id, :order_idx]))

    # Update turns table to reference threads instead of conversations directly
    alter table(:llm_turns) do
      add(:thread_id, references(:llm_threads, type: :binary_id, on_delete: :delete_all))
      add(:provider, :string)
      add(:model, :string)
      add(:usage, :map, default: %{})
      add(:latency_ms, :integer)
      add(:error_kind, :string)
      add(:started_at, :utc_datetime)
      add(:finished_at, :utc_datetime)
    end

    create(index(:llm_turns, [:thread_id]))
    create(index(:llm_turns, [:provider]))
    create(index(:llm_turns, [:model]))
    create(index(:llm_turns, [:error_kind]))
    create(index(:llm_turns, [:started_at]))

    # Add valid values constraints
    create(constraint(:llm_threads, :valid_status, check: "status IN ('active', 'archived')"))
    create(constraint(:llm_turns, :valid_provider, check: "provider IN ('openai', 'anthropic', 'ollama', 'lmstudio')"))

    # Add telemetry events table
    create table(:llm_telemetry_events, primary_key: false) do
      add(:id, :binary_id, primary_key: true)
      add(:turn_id, references(:llm_turns, type: :binary_id, on_delete: :delete_all))
      add(:event_type, :string, null: false)
      add(:event_name, :string, null: false)
      add(:measurements, :map, default: %{})
      add(:metadata, :map, default: %{})
      timestamps(updated_at: false)
    end

    create(index(:llm_telemetry_events, [:turn_id]))
    create(index(:llm_telemetry_events, [:event_type, :event_name]))
    create(index(:llm_telemetry_events, [:inserted_at]))

    # Add memory table for context management
    create table(:llm_memories, primary_key: false) do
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

    create(index(:llm_memories, [:conversation_id]))
    create(index(:llm_memories, [:type]))
    create(index(:llm_memories, [:importance_score]))
    create(index(:llm_memories, [:last_accessed_at]))

    create(constraint(:llm_memories, :valid_type, check: "type IN ('short', 'long', 'vector', 'episodic')"))

    # Add runs table for tracking chat sessions
    create table(:llm_runs, primary_key: false) do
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

    create(index(:llm_runs, [:conversation_id]))
    create(index(:llm_runs, [:status]))
    create(index(:llm_runs, [:started_at]))

    create(constraint(:llm_runs, :valid_status, check: "status IN ('running', 'completed', 'failed', 'cancelled')"))
  end

  def down do
    # Drop new tables
    drop(table(:llm_runs))
    drop(table(:llm_memories))
    drop(table(:llm_telemetry_events))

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
    drop(table(:llm_threads))

    # Remove agent_ref and restore original columns
    alter table(:llm_conversations) do
      remove_if_exists(:agent_ref, :string)
      add(:agent_id, references(:llm_agents, type: :binary_id, on_delete: :delete_all))
      add(:society_id, references(:llm_societies, type: :binary_id, on_delete: :delete_all))
    end

    # Restore original constraint
    create(
      constraint(:llm_conversations, :agent_or_society_not_both, check: "(agent_id IS NULL) != (society_id IS NULL)")
    )
  end
end
