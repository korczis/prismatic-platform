defmodule Sparkline.Repo.Migrations.CreateRiskAssessments do
  use Ecto.Migration

  def change do
    create table(:risk_assessments, primary_key: false) do
      add :id, :binary_id, primary_key: true

      add :workspace_id, references(:workspaces, type: :binary_id, on_delete: :delete_all),
        null: false

      add :domain, :string, null: false
      add :assessed_at, :utc_datetime_usec, null: false
      add :score, :float, null: false
      # minimal, low, medium, high, critical
      add :level, :string, null: false
      # A, B, C, D, F
      add :grade, :string, null: false
      # 300-900 scale
      add :numeric_grade, :integer, null: false
      add :factors, :map, default: %{}
      add :evidence, {:array, :map}, default: []
      # improving, stable, degrading
      add :trend, :string
      add :trend_data, {:array, :map}, default: []
      add :recommendations, {:array, :string}, default: []
      add :next_review, :utc_datetime_usec
      add :metadata, :map, default: %{}
      add :cached_until, :utc_datetime_usec

      timestamps(type: :utc_datetime_usec)
    end

    # Indexes for fast lookups
    create index(:risk_assessments, [:workspace_id])
    create index(:risk_assessments, [:domain])
    create index(:risk_assessments, [:assessed_at])
    create index(:risk_assessments, [:workspace_id, :domain])
    create index(:risk_assessments, [:workspace_id, :domain, :assessed_at])
    create index(:risk_assessments, [:cached_until])
    create index(:risk_assessments, [:level])
    create index(:risk_assessments, [:grade])

    # Unique constraint to prevent duplicate assessments at the same timestamp
    create unique_index(:risk_assessments, [:workspace_id, :domain, :assessed_at],
             name: :risk_assessments_workspace_domain_timestamp_index
           )

    # Check constraints
    create constraint(:risk_assessments, :score_range, check: "score >= 0.0 AND score <= 1.0")

    create constraint(:risk_assessments, :numeric_grade_range,
             check: "numeric_grade >= 300 AND numeric_grade <= 900"
           )

    create constraint(:risk_assessments, :valid_level,
             check: "level IN ('minimal', 'low', 'medium', 'high', 'critical')"
           )

    create constraint(:risk_assessments, :valid_grade,
             check: "grade IN ('A', 'B', 'C', 'D', 'F')"
           )

    create constraint(:risk_assessments, :valid_trend,
             check: "trend IS NULL OR trend IN ('improving', 'stable', 'degrading')"
           )
  end
end
