defmodule PrismaticIrPvm.Repo.Migrations.CreateDarwinFitnessStats do
  @moduledoc """
  Creates the darwin_fitness_stats table for persistent fitness statistics storage.

  This table stores aggregated fitness metrics for lineages, enabling durable
  persistence and complex queries over fitness data for evolutionary optimization.
  """

  use Ecto.Migration

  def change do
    create table(:darwin_fitness_stats, primary_key: false) do
      add :id, :uuid, primary_key: true, default: fragment("gen_random_uuid()")
      add :lineage_id, :string, null: false, size: 100
      add :success_count, :integer, default: 0
      add :failure_count, :integer, default: 0
      add :average_latency_ms, :float, default: 0.0
      add :p95_latency_ms, :float, default: 0.0
      add :min_latency_ms, :float
      add :max_latency_ms, :float
      add :average_cost_units, :float, default: 0.0
      add :total_cost_units, :float, default: 0.0
      add :ir_lint_error_count, :integer, default: 0
      add :ir_lint_warning_count, :integer, default: 0
      add :epistemic_quality_score, :float, default: 0.0
      add :fitness_score, :float, default: 0.0
      add :sample_count, :integer, default: 0
      add :metadata, :jsonb, default: "{}"

      timestamps(type: :utc_datetime_usec, inserted_at: :created_at)
    end

    # Unique index on lineage_id (one stats record per lineage)
    create unique_index(:darwin_fitness_stats, [:lineage_id])

    # Index on fitness_score for ranking
    create index(:darwin_fitness_stats, [:fitness_score])

    # Index on sample_count for reliability filtering
    create index(:darwin_fitness_stats, [:sample_count])

    # Composite index on (fitness_score, sample_count)
    create index(:darwin_fitness_stats, [:fitness_score, :sample_count])
  end
end
