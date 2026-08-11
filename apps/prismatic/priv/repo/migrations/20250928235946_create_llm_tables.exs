defmodule Prismatic.Repo.Migrations.CreateLlmTables do
  use Ecto.Migration

  def change do
    # First, fix the missing error tracker column
    alter table(:error_tracker_errors) do
      add_if_not_exists(:last_occurrence_at, :utc_datetime)
    end

    # Create llm_societies table
    create_if_not_exists table(:llm_societies, primary_key: false) do
      add(:id, :binary_id, primary_key: true)
      add(:name, :string, null: false)
      add(:description, :string)
      add(:tags, {:array, :string}, default: [])
      add(:settings, :map, default: %{})
      add(:is_active, :boolean, default: true)

      timestamps(type: :utc_datetime)
    end

    create_if_not_exists(index(:llm_societies, [:name]))
    create_if_not_exists(index(:llm_societies, [:is_active]))

    # Create llm_agents table
    create_if_not_exists table(:llm_agents, primary_key: false) do
      add(:id, :binary_id, primary_key: true)
      add(:society_id, references(:llm_societies, type: :binary_id, on_delete: :delete_all))
      add(:name, :string, null: false)
      add(:description, :string)
      add(:provider, :string, null: false)
      add(:model, :string, null: false)
      add(:system_prompt, :text)
      add(:memory_policy, :map, default: %{})
      add(:provider_config, :map, default: %{})
      add(:is_active, :boolean, default: true)

      timestamps(type: :utc_datetime)
    end

    create_if_not_exists(index(:llm_agents, [:society_id]))
    create_if_not_exists(index(:llm_agents, [:name]))
    create_if_not_exists(index(:llm_agents, [:provider]))
    create_if_not_exists(index(:llm_agents, [:is_active]))

    # Create llm_conversations table
    create_if_not_exists table(:llm_conversations, primary_key: false) do
      add(:id, :binary_id, primary_key: true)
      add(:agent_id, references(:llm_agents, type: :binary_id, on_delete: :delete_all))
      add(:society_id, references(:llm_societies, type: :binary_id, on_delete: :delete_all))
      add(:title, :string, null: false)
      add(:status, :string, default: "active")
      add(:tags, {:array, :string}, default: [])
      add(:created_by, :string)

      timestamps(type: :utc_datetime)
    end

    create_if_not_exists(index(:llm_conversations, [:agent_id]))
    create_if_not_exists(index(:llm_conversations, [:society_id]))
    create_if_not_exists(index(:llm_conversations, [:status]))
    create_if_not_exists(index(:llm_conversations, [:created_by]))

    # Create llm_threads table
    create_if_not_exists table(:llm_threads, primary_key: false) do
      add(:id, :binary_id, primary_key: true)

      add(
        :conversation_id,
        references(:llm_conversations, type: :binary_id, on_delete: :delete_all),
        null: false
      )

      add(:title, :string)
      add(:status, :string, default: "active")
      add(:metadata, :map, default: %{})

      timestamps(type: :utc_datetime)
    end

    create_if_not_exists(index(:llm_threads, [:conversation_id]))
    create_if_not_exists(index(:llm_threads, [:status]))

    # Create llm_turns table
    create_if_not_exists table(:llm_turns, primary_key: false) do
      add(:id, :binary_id, primary_key: true)

      add(:thread_id, references(:llm_threads, type: :binary_id, on_delete: :delete_all),
        null: false
      )

      add(:role, :string, null: false)
      add(:content, :text, null: false)
      add(:token_count, :integer)
      add(:metadata, :map, default: %{})

      timestamps(type: :utc_datetime)
    end

    create_if_not_exists(index(:llm_turns, [:thread_id]))
    create_if_not_exists(index(:llm_turns, [:role]))

    # Create llm_runs table
    create_if_not_exists table(:llm_runs, primary_key: false) do
      add(:id, :binary_id, primary_key: true)
      add(:agent_id, references(:llm_agents, type: :binary_id, on_delete: :delete_all))

      add(
        :conversation_id,
        references(:llm_conversations, type: :binary_id, on_delete: :delete_all)
      )

      add(:thread_id, references(:llm_threads, type: :binary_id, on_delete: :delete_all))
      add(:status, :string, default: "pending")
      add(:input_tokens, :integer)
      add(:output_tokens, :integer)
      add(:total_tokens, :integer)
      add(:duration_ms, :integer)
      add(:cost_usd, :decimal, precision: 10, scale: 6)
      add(:metadata, :map, default: %{})
      add(:error_message, :text)

      timestamps(type: :utc_datetime)
    end

    create_if_not_exists(index(:llm_runs, [:agent_id]))
    create_if_not_exists(index(:llm_runs, [:conversation_id]))
    create_if_not_exists(index(:llm_runs, [:thread_id]))
    create_if_not_exists(index(:llm_runs, [:status]))

    # Create llm_costs table
    create_if_not_exists table(:llm_costs, primary_key: false) do
      add(:id, :binary_id, primary_key: true)
      add(:run_id, references(:llm_runs, type: :binary_id, on_delete: :delete_all), null: false)
      add(:provider, :string, null: false)
      add(:model, :string, null: false)
      add(:input_tokens, :integer, null: false)
      add(:output_tokens, :integer, null: false)
      add(:cost_per_input_token, :decimal, precision: 15, scale: 10)
      add(:cost_per_output_token, :decimal, precision: 15, scale: 10)
      add(:total_cost_usd, :decimal, precision: 10, scale: 6, null: false)

      timestamps(type: :utc_datetime)
    end

    create_if_not_exists(index(:llm_costs, [:run_id]))
    create_if_not_exists(index(:llm_costs, [:provider]))
    create_if_not_exists(index(:llm_costs, [:model]))

    # Create llm_memories table
    create_if_not_exists table(:llm_memories, primary_key: false) do
      add(:id, :binary_id, primary_key: true)

      add(:agent_id, references(:llm_agents, type: :binary_id, on_delete: :delete_all),
        null: false
      )

      add(
        :conversation_id,
        references(:llm_conversations, type: :binary_id, on_delete: :delete_all)
      )

      add(:memory_type, :string, null: false)
      add(:content, :text, null: false)
      add(:importance, :integer, default: 5)
      add(:last_accessed_at, :utc_datetime)
      add(:access_count, :integer, default: 0)
      add(:metadata, :map, default: %{})

      timestamps(type: :utc_datetime)
    end

    create_if_not_exists(index(:llm_memories, [:agent_id]))
    create_if_not_exists(index(:llm_memories, [:conversation_id]))
    create_if_not_exists(index(:llm_memories, [:memory_type]))
    create_if_not_exists(index(:llm_memories, [:importance]))
    create_if_not_exists(index(:llm_memories, [:last_accessed_at]))

    # Create llm_prompts table
    create_if_not_exists table(:llm_prompts, primary_key: false) do
      add(:id, :binary_id, primary_key: true)
      add(:name, :string, null: false)
      add(:content, :text, null: false)
      add(:description, :string)
      add(:category, :string)
      add(:tags, {:array, :string}, default: [])
      add(:version, :string, default: "1.0")
      add(:is_active, :boolean, default: true)
      add(:usage_count, :integer, default: 0)

      timestamps(type: :utc_datetime)
    end

    create_if_not_exists(index(:llm_prompts, [:name]))
    create_if_not_exists(index(:llm_prompts, [:category]))
    create_if_not_exists(index(:llm_prompts, [:is_active]))
    create_if_not_exists(unique_index(:llm_prompts, [:name, :version]))

    # Create llm_telemetry_events table
    create_if_not_exists table(:llm_telemetry_events, primary_key: false) do
      add(:id, :binary_id, primary_key: true)
      add(:event_type, :string, null: false)
      add(:agent_id, references(:llm_agents, type: :binary_id, on_delete: :delete_all))

      add(
        :conversation_id,
        references(:llm_conversations, type: :binary_id, on_delete: :delete_all)
      )

      add(:run_id, references(:llm_runs, type: :binary_id, on_delete: :delete_all))
      add(:event_data, :map, default: %{})
      add(:timestamp, :utc_datetime, null: false)

      timestamps(type: :utc_datetime)
    end

    create_if_not_exists(index(:llm_telemetry_events, [:event_type]))
    create_if_not_exists(index(:llm_telemetry_events, [:agent_id]))
    create_if_not_exists(index(:llm_telemetry_events, [:conversation_id]))
    create_if_not_exists(index(:llm_telemetry_events, [:run_id]))
    create_if_not_exists(index(:llm_telemetry_events, [:timestamp]))
  end
end
