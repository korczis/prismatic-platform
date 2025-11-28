defmodule PrismaticWeb.Repo.Migrations.CreateDemoRuns do
  @moduledoc false
  use Ecto.Migration

  def change do
    create_if_not_exists table(:demo_runs, primary_key: false) do
      add(:id, :uuid, primary_key: true)
      add(:run_id, :string, null: false)
      add(:scenario_key, :string, null: false)
      add(:scenario_name, :string, null: false)

      # Execution metadata
      add(:status, :string, null: false, default: "running")
      # real or mock
      add(:mode, :string, null: false, default: "real")
      add(:duration_ms, :integer)
      add(:step_count, :integer)

      # Performance scores (stored as JSON for flexibility)
      add(:scores, :map, default: %{})

      # Timeline data (stored as JSON)
      add(:timeline, :map, default: %{})

      # Correlation analysis data (stored as JSON)
      add(:correlation_data, :map, default: %{})
      add(:correlation_stats, :map, default: %{})

      # Heatmap visualization data (stored as JSON)
      add(:heatmap_data, :map, default: %{})

      # Live metrics snapshot
      add(:live_metrics, :map, default: %{})

      # Execution logs (array of strings)
      add(:execution_logs, {:array, :string}, default: [])

      # Prompt queue integration
      add(:prompt_uuids, {:array, :string}, default: [])
      add(:enqueued_count, :integer, default: 0)
      add(:completed_count, :integer, default: 0)
      add(:failed_count, :integer, default: 0)

      # Aggregate performance metrics
      add(:avg_task_success, :float)
      add(:avg_response_coherence, :float)
      add(:p95_latency, :integer)

      # Timestamp tracking
      add(:started_at, :utc_datetime)
      add(:completed_at, :utc_datetime)

      timestamps(type: :utc_datetime)
    end

    # Indexes for querying
    create_if_not_exists(index(:demo_runs, [:scenario_key]))
    create_if_not_exists(index(:demo_runs, [:status]))
    create_if_not_exists(index(:demo_runs, [:started_at]))
    create_if_not_exists(index(:demo_runs, [:completed_at]))
    create_if_not_exists(index(:demo_runs, [:run_id]))

    # Composite index for trend analysis
    create_if_not_exists(index(:demo_runs, [:scenario_key, :completed_at]))

    # Index for performance analysis
    create_if_not_exists(index(:demo_runs, [:avg_task_success, :avg_response_coherence]))
  end
end
