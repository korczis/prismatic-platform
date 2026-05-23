defmodule PrismaticIrPvm.Repo.Migrations.CreateDarwinFitnessSamples do
  @moduledoc """
  Creates the darwin_fitness_samples table for persistent fitness sample storage.

  This table stores individual execution outcomes for lineages, enabling detailed
  analysis and historical fitness tracking for evolutionary optimization.
  """

  use Ecto.Migration

  def change do
    create table(:darwin_fitness_samples, primary_key: false) do
      add :id, :uuid, primary_key: true, default: fragment("gen_random_uuid()")
      add :lineage_id, :string, null: false, size: 100
      add :task_type, :string, null: false, size: 100
      add :success, :boolean, default: false
      add :latency_ms, :float
      add :cost_units, :integer
      add :ir_lint_errors, :integer, default: 0
      add :ir_lint_warnings, :integer, default: 0
      add :session_id, :string, size: 100
      add :recorded_at, :utc_datetime_usec

      add :metadata, :jsonb, default: "{}"

      timestamps(type: :utc_datetime_usec, inserted_at: :created_at, updated_at: false)
    end

    # Index on lineage_id for per-lineage queries
    create index(:darwin_fitness_samples, [:lineage_id])

    # Index on (lineage_id, recorded_at) for time-range queries
    create index(:darwin_fitness_samples, [:lineage_id, :recorded_at])

    # Index on session_id for session-based queries
    create index(:darwin_fitness_samples, [:session_id])

    # Index on task_type for task-based analysis
    create index(:darwin_fitness_samples, [:task_type])

    # Index on success for quick filtering of success/failure
    create index(:darwin_fitness_samples, [:success])
  end
end
