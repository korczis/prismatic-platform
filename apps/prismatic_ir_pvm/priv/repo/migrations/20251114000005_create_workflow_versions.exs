defmodule PrismaticIrPvm.Repo.Migrations.CreateWorkflowVersions do
  use Ecto.Migration

  def up do
    # Create workflow versions table for version control
    create table(:workflow_versions, primary_key: false) do
      add :id, :uuid, primary_key: true
      add :ir_case_id, references(:ir_cases, type: :uuid, on_delete: :delete_all), null: false
      add :created_by, references(:users, type: :uuid, on_delete: :restrict), null: false

      add :version, :integer, null: false
      add :changes, :jsonb, null: false, default: "{}"
      add :change_description, :text

      add :created_at, :utc_datetime_usec, null: false
    end

    # Unique constraint: version per IR case
    create unique_index(:workflow_versions, [:ir_case_id, :version])

    # Performance indexes
    create index(:workflow_versions, [:ir_case_id])
    create index(:workflow_versions, [:created_by])
    create index(:workflow_versions, [:created_at])
  end

  def down do
    drop table(:workflow_versions)
  end
end
