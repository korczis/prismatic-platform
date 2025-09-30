defmodule PrismaticWeb.Repo.Migrations.CreateLlmPromptTests do
  use Ecto.Migration

  def change do
    create table(:llm_prompt_tests, primary_key: false) do
      add :id, :binary_id, primary_key: true

      # Foreign key with cascade delete
      add :prompt_id, references(:llm_prompts, type: :binary_id, on_delete: :delete_all), null: false

      # Test definition
      add :test_name, :string, null: false
      add :test_input, :map  # Test variables and context
      add :expected_output, :text

      # Test execution settings
      add :provider, :string  # openai, anthropic, ollama, lmstudio
      add :model, :string     # gpt-4, claude-3, llama2, etc.
      add :temperature, :decimal, precision: 3, scale: 2, default: 0.7
      add :max_tokens, :integer

      # Test results
      add :actual_output, :text
      add :passed, :boolean

      # Performance metrics
      add :tokens_used, :integer
      add :cost, :decimal, precision: 12, scale: 8
      add :response_time_ms, :integer

      # Test tracking (recommended by architectural review)
      add :created_by, :string  # Track who created the test
      add :last_run_at, :utc_datetime

      timestamps(type: :utc_datetime)
    end

    # Core indexes
    create index(:llm_prompt_tests, [:prompt_id])
    create index(:llm_prompt_tests, [:passed])
    create index(:llm_prompt_tests, [:inserted_at])

    # Recommended indexes from architectural review
    create index(:llm_prompt_tests, [:provider, :model])  # For provider comparison
    create index(:llm_prompt_tests, [:passed, :inserted_at])  # For test success trends
    create index(:llm_prompt_tests, [:last_run_at])  # For finding stale tests
  end
end
