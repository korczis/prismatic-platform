defmodule PrismaticWeb.Repo.Migrations.CreateLlmPromptUsage do
  use Ecto.Migration

  def change do
    create table(:llm_prompt_usage, primary_key: false) do
      add :id, :binary_id, primary_key: true

      # Foreign keys with proper cascade/nullify behavior
      add :prompt_id, references(:llm_prompts, type: :binary_id, on_delete: :nilify_all)
      add :conversation_id, references(:llm_conversations, type: :binary_id, on_delete: :delete_all)
      add :turn_id, references(:llm_turns, type: :binary_id, on_delete: :delete_all)
      add :agent_id, references(:llm_agents, type: :binary_id, on_delete: :nilify_all)
      add :agent_name, :string

      # Usage context
      add :context, :map  # Variables used, user input, etc.
      add :rendered_prompt, :text  # Final prompt after variable substitution

      # Performance metrics
      add :tokens_used, :integer
      add :response_time_ms, :integer
      add :success, :boolean, default: true
      add :error_message, :text

      # Cost tracking (using recommended precision)
      add :cost, :decimal, precision: 12, scale: 8

      # Rating and feedback
      add :rating, :integer  # 1-5 stars
      add :feedback, :text

      timestamps(type: :utc_datetime)
    end

    # Core indexes
    create index(:llm_prompt_usage, [:prompt_id])
    create index(:llm_prompt_usage, [:conversation_id])
    create index(:llm_prompt_usage, [:turn_id])
    create index(:llm_prompt_usage, [:agent_id])
    create index(:llm_prompt_usage, [:inserted_at])

    # Recommended indexes from architectural review
    create index(:llm_prompt_usage, [:agent_name])  # For agent-based queries
    create index(:llm_prompt_usage, [:success])  # For success/failure analysis
    create index(:llm_prompt_usage, [:success, :inserted_at])  # For failure trends

    # Partial index for ratings (only index non-null ratings)
    execute(
      "CREATE INDEX llm_prompt_usage_rating_index ON llm_prompt_usage (rating) WHERE rating IS NOT NULL",
      "DROP INDEX llm_prompt_usage_rating_index"
    )
  end
end
