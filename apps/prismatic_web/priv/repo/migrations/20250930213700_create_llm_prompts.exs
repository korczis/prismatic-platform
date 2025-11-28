defmodule PrismaticWeb.Repo.Migrations.CreateLlmPrompts do
  @moduledoc """
  Creates LLM prompts table.

  NOTE: This migration is designed to be idempotent and safe to run
  against a database that may already have the llm_prompts table
  with a different schema.
  """
  use Ecto.Migration

  def change do
    create_if_not_exists table(:llm_prompts, primary_key: false) do
      add(:id, :binary_id, primary_key: true)

      # Core fields
      add(:slug, :string, null: false)
      add(:version, :integer, default: 1, null: false)
      add(:title, :string, null: false)
      add(:body, :text, null: false)

      # Metadata
      add(:front_matter, :map, default: "{}")
      add(:status, :string, default: "draft", null: false)

      timestamps(type: :utc_datetime)
    end

    # Safe index creation with exception handling for missing columns
    execute(
      "DO $$ BEGIN CREATE UNIQUE INDEX IF NOT EXISTS llm_prompts_slug_version_index ON llm_prompts (slug, version); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS llm_prompts_slug_index ON llm_prompts (slug); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS llm_prompts_status_index ON llm_prompts (status); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS llm_prompts_inserted_at_index ON llm_prompts (inserted_at); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )
  end
end
