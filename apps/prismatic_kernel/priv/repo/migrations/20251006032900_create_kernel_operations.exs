defmodule PrismaticKernel.Repo.Migrations.CreateKernelOperations do
  use Ecto.Migration

  def change do
    # Create kernel_operations table
    create table(:kernel_operations, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :operation_id, :string, null: false
      add :operation_type, :string, null: false
      add :mode, :string, null: false
      add :status, :string, null: false, default: "pending"
      add :issue_type, :string
      add :issue_description, :text
      add :proposed_solution, :map, default: %{}
      add :implementation_steps, :map, default: %{}
      add :verification_steps, :map, default: %{}
      add :rollback_plan, :map, default: %{}
      add :started_at, :utc_datetime_usec, null: false
      add :completed_at, :utc_datetime_usec
      add :success, :boolean
      add :results, :map, default: %{}
      add :requires_approval, :boolean, default: false
      add :approved_by, :string
      add :approved_at, :utc_datetime_usec

      timestamps(type: :utc_datetime_usec)
    end

    create unique_index(:kernel_operations, [:operation_id])
    create index(:kernel_operations, [:operation_type])
    create index(:kernel_operations, [:mode])
    create index(:kernel_operations, [:status])
    create index(:kernel_operations, [:issue_type])
    create index(:kernel_operations, [:started_at])
    create index(:kernel_operations, [:completed_at])
    create index(:kernel_operations, [:success])
    create index(:kernel_operations, [:requires_approval])

    # Create diagnostic_results table
    create table(:diagnostic_results, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :operation_id, references(:kernel_operations, type: :binary_id, on_delete: :delete_all), null: false
      add :diagnostic_type, :string, null: false
      add :component, :string, null: false
      add :status, :string, null: false
      add :score, :decimal, precision: 5, scale: 2
      add :details, :map, default: %{}
      add :recommendations, :map, default: %{}
      add :executed_at, :utc_datetime_usec, null: false
      add :duration_ms, :integer

      timestamps(type: :utc_datetime_usec)
    end

    create index(:diagnostic_results, [:operation_id])
    create index(:diagnostic_results, [:diagnostic_type])
    create index(:diagnostic_results, [:component])
    create index(:diagnostic_results, [:status])
    create index(:diagnostic_results, [:score])
    create index(:diagnostic_results, [:executed_at])

    # Create rollback_points table
    create table(:rollback_points, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :operation_id, references(:kernel_operations, type: :binary_id, on_delete: :delete_all), null: false
      add :snapshot_type, :string, null: false
      add :snapshot_data, :map, default: %{}
      add :description, :text
      add :git_commit_hash, :string
      add :git_branch, :string
      add :backed_up_files, :map, default: %{}
      add :schema_version, :string
      add :migration_version, :string

      timestamps(type: :utc_datetime_usec)
    end

    create index(:rollback_points, [:operation_id])
    create index(:rollback_points, [:snapshot_type])
    create index(:rollback_points, [:git_commit_hash])
    create index(:rollback_points, [:git_branch])
  end
end
