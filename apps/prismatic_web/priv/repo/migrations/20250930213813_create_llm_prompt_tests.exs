defmodule PrismaticWeb.Repo.Migrations.CreateLlmPromptTests do
  @moduledoc """
  Creates LLM prompt tests table.

  NOTE: This migration is designed to be idempotent and safe to run
  against a database that may already have the llm_prompt_tests table
  with a different schema.
  """
  use Ecto.Migration

  def change do
    create_if_not_exists table(:llm_prompt_tests, primary_key: false) do
      add(:id, :binary_id, primary_key: true)

      # Foreign key with cascade delete
      add(:prompt_id, references(:llm_prompts, type: :binary_id, on_delete: :delete_all), null: false)

      # Test definition
      add(:test_name, :string, null: false)
      # Test variables and context
      add(:test_input, :map)
      add(:expected_output, :text)

      # Test execution settings
      # openai, anthropic, ollama, lmstudio
      add(:provider, :string)
      # gpt-4, claude-3, llama2, etc.
      add(:model, :string)
      add(:temperature, :decimal, precision: 3, scale: 2, default: 0.7)
      add(:max_tokens, :integer)

      # Test results
      add(:actual_output, :text)
      add(:passed, :boolean)

      # Performance metrics
      add(:tokens_used, :integer)
      add(:cost, :decimal, precision: 12, scale: 8)
      add(:response_time_ms, :integer)

      # Test tracking (recommended by architectural review)
      # Track who created the test
      add(:created_by, :string)
      add(:last_run_at, :utc_datetime)

      timestamps(type: :utc_datetime)
    end

    # Safe index creation with exception handling for missing columns
    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS llm_prompt_tests_prompt_id_index ON llm_prompt_tests (prompt_id); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS llm_prompt_tests_passed_index ON llm_prompt_tests (passed); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS llm_prompt_tests_inserted_at_index ON llm_prompt_tests (inserted_at); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS llm_prompt_tests_provider_model_index ON llm_prompt_tests (provider, model); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS llm_prompt_tests_passed_inserted_at_index ON llm_prompt_tests (passed, inserted_at); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS llm_prompt_tests_last_run_at_index ON llm_prompt_tests (last_run_at); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )
  end
end
