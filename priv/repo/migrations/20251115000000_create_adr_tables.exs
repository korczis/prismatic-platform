defmodule Prismatic.Repo.Migrations.CreateAdrTables do
  use Ecto.Migration

  def change do
    # Create ADRs table
    create table(:adrs, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :number, :integer, null: false
      add :title, :string, null: false, size: 200
      add :status, :string, null: false
      add :category, :string, null: false
      add :impact, :string, null: false
      add :file_path, :string, null: false
      add :authors, {:array, :string}, default: []
      add :reviewers, {:array, :string}, default: []
      add :summary, :text
      add :content, :text
      add :tags, {:array, :string}, default: []

      # Decision tracking
      add :decision_date, :date
      add :implementation_date, :date
      add :review_date, :date

      # Relationships
      add :supersedes_id, references(:adrs, type: :binary_id, on_delete: :nilify_all)
      add :superseded_by_id, references(:adrs, type: :binary_id, on_delete: :nilify_all)

      # Metrics
      add :code_impact_score, :float
      add :implementation_cost, :integer
      add :roi_estimate, :float

      # Cross-references
      add :related_agent_ids, {:array, :string}, default: []
      add :related_command_ids, {:array, :string}, default: []
      add :affected_modules, {:array, :string}, default: []

      # Metadata
      add :metadata, :map, default: %{}

      timestamps(type: :utc_datetime)
    end

    # Indexes for ADRs
    create unique_index(:adrs, [:number])
    create unique_index(:adrs, [:file_path])
    create index(:adrs, [:status])
    create index(:adrs, [:category])
    create index(:adrs, [:impact])
    create index(:adrs, [:decision_date])
    create index(:adrs, [:tags], using: :gin)
    create index(:adrs, [:related_agent_ids], using: :gin)
    create index(:adrs, [:related_command_ids], using: :gin)
    create index(:adrs, [:affected_modules], using: :gin)

    # Create decision_impacts table
    create table(:decision_impacts, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :adr_id, references(:adrs, type: :binary_id, on_delete: :delete_all), null: false

      # Code impact metrics
      add :files_changed, :integer
      add :lines_added, :integer
      add :lines_removed, :integer
      add :modules_affected, {:array, :string}, default: []

      # Test coverage metrics
      add :test_coverage_before, :float
      add :test_coverage_after, :float
      add :tests_added, :integer

      # Quality metrics
      add :quality_score_before, :integer
      add :quality_score_after, :integer
      add :warnings_before, :integer
      add :warnings_after, :integer

      # Performance metrics
      add :performance_baseline, :map
      add :performance_current, :map

      # Validation results
      add :assumptions_validated, {:array, :map}, default: []
      add :risks_realized, {:array, :map}, default: []

      # Success metrics
      add :success_criteria, {:array, :map}, default: []
      add :success_rate, :float

      # Snapshot data
      add :snapshot_timestamp, :utc_datetime, null: false
      add :git_commit_sha, :string
      add :git_branch, :string

      # Metadata
      add :metadata, :map, default: %{}

      timestamps(type: :utc_datetime)
    end

    # Indexes for decision_impacts
    create index(:decision_impacts, [:adr_id])
    create index(:decision_impacts, [:snapshot_timestamp])
    create index(:decision_impacts, [:git_commit_sha])
  end
end
