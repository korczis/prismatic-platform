defmodule Prismatic.Repo.Migrations.CreateLlmPromptAnalytics do
  use Ecto.Migration

  def change do
    create table(:llm_prompt_analytics, primary_key: false) do
      add(:id, :binary_id)

      # Prompt ID and date (unique together, composite primary key for TimescaleDB)
      # Note: No FK constraint - llm_prompts table is in different database (prismatic_web)
      # Referential integrity handled at application level
      add(:prompt_id, :binary_id, null: false)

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

    # CRITICAL: Create composite primary key including partition column
    # TimescaleDB requires partition column (date) to be part of PRIMARY KEY
    execute("ALTER TABLE llm_prompt_analytics ADD PRIMARY KEY (date, prompt_id)")

    # Add regular index on id for lookups
    create(index(:llm_prompt_analytics, [:id]))

    # Core indexes (non-unique)
    create(index(:llm_prompt_analytics, [:date]))
    create(index(:llm_prompt_analytics, [:prompt_id]))

    # Recommended indexes from architectural review
    # For popularity queries
    create(index(:llm_prompt_analytics, [:total_uses]))
    # For quality rankings
    create(index(:llm_prompt_analytics, [:avg_rating]))
    # For trending analysis
    create(index(:llm_prompt_analytics, [:date, :total_uses]))
  end
end
