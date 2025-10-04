defmodule Prismatic.Repo.Migrations.CreateSocietiesTables do
  use Ecto.Migration

  def change do
    # Societies table
    create table(:societies, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :name, :string, null: false
      add :type, :string, null: false, default: "custom"
      add :status, :string, null: false, default: "created"
      add :description, :string
      add :goals, {:array, :string}, default: []
      add :capabilities, {:array, :string}, default: []
      add :configuration, :map, default: %{}
      add :metadata, :map, default: %{}

      # Performance metrics
      add :total_tasks, :integer, default: 0, null: false
      add :completed_tasks, :integer, default: 0, null: false
      add :failed_tasks, :integer, default: 0, null: false
      add :avg_completion_time_ms, :float

      add :last_active_at, :utc_datetime_usec

      timestamps(type: :utc_datetime_usec)
    end

    create unique_index(:societies, [:name])
    create index(:societies, [:type])
    create index(:societies, [:status])

    # Society Members table
    create table(:society_members, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :society_id, references(:societies, type: :binary_id, on_delete: :delete_all), null: false
      add :agent_id, :string, null: false
      add :role, :string, null: false, default: "worker"
      add :status, :string, null: false, default: "active"
      add :capabilities, {:array, :string}, default: []
      add :configuration, :map, default: %{}

      # Performance tracking
      add :tasks_completed, :integer, default: 0, null: false
      add :tasks_failed, :integer, default: 0, null: false
      add :contribution_score, :float

      add :joined_at, :utc_datetime_usec, null: false
      add :last_active_at, :utc_datetime_usec

      timestamps(type: :utc_datetime_usec)
    end

    create unique_index(:society_members, [:society_id, :agent_id])
    create index(:society_members, [:society_id])
    create index(:society_members, [:agent_id])
    create index(:society_members, [:role])
    create index(:society_members, [:status])

    # Society Tasks table
    create table(:society_tasks, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :society_id, references(:societies, type: :binary_id, on_delete: :delete_all), null: false
      add :title, :string, null: false
      add :description, :text
      add :status, :string, null: false, default: "pending"
      add :priority, :string, null: false, default: "normal"

      add :requirements, :map, default: %{}
      add :plan, :map
      add :result, :map

      add :assigned_members, {:array, :string}, default: []
      add :dependencies, {:array, :binary_id}, default: []

      add :progress_percentage, :integer, default: 0, null: false
      add :estimated_duration_ms, :integer
      add :actual_duration_ms, :integer

      add :started_at, :utc_datetime_usec
      add :completed_at, :utc_datetime_usec

      timestamps(type: :utc_datetime_usec)
    end

    create index(:society_tasks, [:society_id])
    create index(:society_tasks, [:status])
    create index(:society_tasks, [:priority])
    create index(:society_tasks, [:started_at])
    create index(:society_tasks, [:completed_at])

    # Society Runs table
    create table(:society_runs, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :society_id, references(:societies, type: :binary_id, on_delete: :delete_all), null: false
      add :task_id, references(:society_tasks, type: :binary_id, on_delete: :delete_all), null: false
      add :run_number, :integer, null: false
      add :status, :string, null: false, default: "running"

      add :execution_plan, :map, default: %{}
      add :execution_log, {:array, :map}, default: []
      add :decisions_made, {:array, :map}, default: []
      add :agent_contributions, :map, default: %{}

      add :result, :map
      add :error_details, :map

      add :duration_ms, :integer
      add :started_at, :utc_datetime_usec, null: false
      add :completed_at, :utc_datetime_usec

      timestamps(type: :utc_datetime_usec)
    end

    create index(:society_runs, [:society_id])
    create index(:society_runs, [:task_id])
    create index(:society_runs, [:status])
    create index(:society_runs, [:started_at])
    create unique_index(:society_runs, [:task_id, :run_number])

    # Society Artifacts table
    create table(:society_artifacts, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :run_id, references(:society_runs, type: :binary_id, on_delete: :delete_all), null: false
      add :name, :string, null: false
      add :type, :string, null: false, default: "other"
      add :description, :string
      add :content, :text
      add :file_path, :string

      add :metadata, :map, default: %{}
      add :size_bytes, :integer
      add :checksum, :string

      timestamps(type: :utc_datetime_usec)
    end

    create index(:society_artifacts, [:run_id])
    create index(:society_artifacts, [:type])
    create index(:society_artifacts, [:name])
  end
end
