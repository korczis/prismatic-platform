defmodule PrismaticWeb.Repo.Migrations.CreateLlmPromptAnalytics do
  use Ecto.Migration

  def change do
    create table(:llm_prompt_analytics, primary_key: false) do
      add :id, :binary_id, primary_key: true

      # Foreign key and date (unique together)
      add :prompt_id, references(:llm_prompts, type: :binary_id, on_delete: :delete_all), null: false
      add :date, :date, null: false

      # Usage metrics
      add :total_uses, :integer, default: 0
      add :successful_uses, :integer, default: 0
      add :failed_uses, :integer, default: 0

      # Performance metrics
      add :avg_tokens, :decimal, precision: 10, scale: 2
      add :avg_response_time_ms, :integer
      add :total_cost, :decimal, precision: 12, scale: 8

      # Quality metrics
      add :avg_rating, :decimal, precision: 3, scale: 2
      add :total_ratings, :integer, default: 0

      timestamps(type: :utc_datetime)
    end

    # NOTE: Unique constraint and indexes are created AFTER hypertable conversion
    # See migration 20250930215050_enable_timescaledb_and_convert_analytics.exs
    # TimescaleDB requires unique indexes to include partitioning column and be created after hypertable

    # Core indexes (non-unique, created before hypertable)
    create index(:llm_prompt_analytics, [:date])
    create index(:llm_prompt_analytics, [:prompt_id])

    # Recommended indexes from architectural review
    create index(:llm_prompt_analytics, [:total_uses])  # For popularity queries
    create index(:llm_prompt_analytics, [:avg_rating])  # For quality rankings
    create index(:llm_prompt_analytics, [:date, :total_uses])  # For trending analysis
  end
end
