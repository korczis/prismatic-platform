defmodule PrismaticWeb.Repo.Migrations.CreateLlmTablesSimple do
  @moduledoc """
  Creates essential LLM tables for MVP functionality.

  This migration creates the core tables needed for LLM Hub MVP:
  - Societies (groups of agents)
  - Agents (individual LLM providers)
  - Conversations (chat sessions)
  - Turns (individual messages)
  - Costs (token usage tracking)
  """

  use Ecto.Migration

  def change do
    # LLM Societies - groups of agents
    create table(:llm_societies, primary_key: false) do
      add(:id, :binary_id, primary_key: true)
      add(:name, :string, null: false)
      add(:description, :text)
      add(:tags, {:array, :string}, default: [])
      add(:settings, :map, default: %{})

      timestamps()
    end

    create(index(:llm_societies, [:name]))
    create(index(:llm_societies, [:tags], using: "gin"))

    # LLM Agents - individual AI providers
    create table(:llm_agents, primary_key: false) do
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

    create(index(:llm_agents, [:society_id]))
    create(index(:llm_agents, [:provider]))
    create(index(:llm_agents, [:model]))
    create(index(:llm_agents, [:tags], using: "gin"))

    # LLM Conversations - chat sessions
    create table(:llm_conversations, primary_key: false) do
      add(:id, :binary_id, primary_key: true)
      add(:agent_id, references(:llm_agents, type: :binary_id, on_delete: :delete_all))
      add(:society_id, references(:llm_societies, type: :binary_id, on_delete: :delete_all))
      add(:title, :string, null: false)
      add(:status, :string, null: false, default: "active")
      add(:tags, {:array, :string}, default: [])
      add(:created_by, :string)

      timestamps()
    end

    create(index(:llm_conversations, [:agent_id]))
    create(index(:llm_conversations, [:society_id]))
    create(index(:llm_conversations, [:status]))
    create(index(:llm_conversations, [:created_by]))
    create(index(:llm_conversations, [:tags], using: "gin"))

    # Ensure conversation belongs to either agent OR society, not both
    create(
      constraint(:llm_conversations, :agent_or_society_not_both, check: "(agent_id IS NULL) != (society_id IS NULL)")
    )

    # LLM Turns - individual messages
    create table(:llm_turns, primary_key: false) do
      add(:id, :binary_id, primary_key: true)
      add(:conversation_id, references(:llm_conversations, type: :binary_id, on_delete: :delete_all), null: false)
      add(:role, :string, null: false)
      add(:content, :text, null: false)
      add(:metadata, :map, default: %{})

      timestamps()
    end

    create(index(:llm_turns, [:conversation_id]))
    create(index(:llm_turns, [:role]))
    create(index(:llm_turns, [:inserted_at]))

    # LLM Costs - detailed cost tracking
    create table(:llm_costs, primary_key: false) do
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

    create(index(:llm_costs, [:turn_id]))
    create(index(:llm_costs, [:provider]))
    create(index(:llm_costs, [:model]))
    create(index(:llm_costs, [:currency]))
    create(index(:llm_costs, [:inserted_at]))

    # Add check constraints for valid enum values
    create(constraint(:llm_agents, :valid_provider, check: "provider IN ('openai', 'anthropic', 'ollama', 'lmstudio')"))

    create(
      constraint(:llm_agents, :valid_memory_policy,
        check: "memory_policy IN ('none', 'short', 'long', 'vector', 'episodic')"
      )
    )

    create(constraint(:llm_conversations, :valid_status, check: "status IN ('active', 'archived')"))

    create(constraint(:llm_turns, :valid_role, check: "role IN ('system', 'user', 'assistant', 'tool')"))
  end
end
