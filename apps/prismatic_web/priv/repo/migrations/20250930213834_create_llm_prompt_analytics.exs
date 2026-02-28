defmodule PrismaticWeb.Repo.Migrations.CreateLlmPromptAnalytics do
  @moduledoc """
  Creates LLM prompt analytics table.

  NOTE: This migration is designed to be idempotent and safe to run
  against a database that may already have the llm_prompt_analytics table
  with a different schema.
  """
  use Ecto.Migration

  def change do
    create_if_not_exists table(:llm_prompt_analytics, primary_key: false) do
      add(:id, :binary_id, primary_key: true)

      # Foreign key and date (unique together)
      add(:prompt_id, references(:llm_prompts, type: :binary_id, on_delete: :delete_all), null: false)
      add(:date, :date, null: false)

      # Usage metrics
      add(:total_uses, :integer, default: 0)
      add(:successful_uses, :integer, default: 0)
      add(:failed_uses, :integer, default: 0)

      # Performance metrics
      add(:avg_tokens, :decimal, precision: 10, scale: 2)
      add(:avg_response_time_ms, :integer)
      add(:total_cost, :decimal, precision: 12, scale: 8)

      # Quality metrics
      add(:avg_rating, :decimal, precision: 3, scale: 2)
      add(:total_ratings, :integer, default: 0)

      timestamps(type: :utc_datetime)
    end

    # Safe index creation with exception handling for missing columns
    # CRITICAL: Create unique index BEFORE hypertable conversion
    # TimescaleDB requires partition column (date) to be FIRST in unique indexes
    execute(
      "DO $$ BEGIN CREATE UNIQUE INDEX IF NOT EXISTS llm_prompt_analytics_date_prompt_id_index ON llm_prompt_analytics (date, prompt_id); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS llm_prompt_analytics_date_index ON llm_prompt_analytics (date); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS llm_prompt_analytics_prompt_id_index ON llm_prompt_analytics (prompt_id); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS llm_prompt_analytics_total_uses_index ON llm_prompt_analytics (total_uses); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS llm_prompt_analytics_avg_rating_index ON llm_prompt_analytics (avg_rating); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS llm_prompt_analytics_date_total_uses_index ON llm_prompt_analytics (date, total_uses); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )
  end
end
