defmodule PrismaticIrPvm.Repo.Migrations.CreateIrCases do
  use Ecto.Migration

  def up do
    # Create IR cases table for workflow definitions
    create table(:ir_cases, primary_key: false) do
      add :id, :uuid, primary_key: true
      add :tenant_id, references(:tenants, type: :uuid, on_delete: :restrict), null: false
      add :created_by, references(:users, type: :uuid, on_delete: :restrict), null: false

      add :case_id, :string, null: false
      add :description, :text
      add :nodes, :jsonb, null: false
      add :edges, :jsonb, null: false
      add :outputs, :jsonb, null: false
      add :constraints, :jsonb, null: false, default: "{}"
      add :metadata, :jsonb, null: false, default: "{}"

      add :version, :integer, null: false, default: 1
      add :status, :string, null: false, default: "draft"

      timestamps(type: :utc_datetime_usec)
    end

    # Unique constraint: case_id per tenant
    create unique_index(:ir_cases, [:tenant_id, :case_id])

    # Performance indexes
    create index(:ir_cases, [:tenant_id])
    create index(:ir_cases, [:status])
    create index(:ir_cases, [:created_by])

    # GIN index for JSONB metadata queries
    execute "CREATE INDEX ir_cases_metadata_gin_idx ON ir_cases USING GIN (metadata)"

    # Add check constraint for status enum
    execute """
    ALTER TABLE ir_cases
    ADD CONSTRAINT ir_cases_status_check
    CHECK (status IN ('draft', 'active', 'deprecated', 'archived'))
    """
  end

  def down do
    drop table(:ir_cases)
  end
end
