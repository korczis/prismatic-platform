defmodule PrismaticIrPvm.Repo.Migrations.CreateExecutions do
  use Ecto.Migration

  def up do
    # Create executions table for execution history and audit trails
    create table(:executions, primary_key: false) do
      add :id, :uuid, primary_key: true
      add :tenant_id, references(:tenants, type: :uuid, on_delete: :restrict), null: false
      add :program_id, references(:pvm_programs, type: :uuid, on_delete: :restrict), null: false
      add :started_by, references(:users, type: :uuid, on_delete: :restrict), null: false

      add :execution_id, :string, null: false
      add :status, :string, null: false, default: "pending"

      add :runtime_state, :jsonb, null: false, default: "{}"
      add :audit_trail, :jsonb, null: false, default: "[]"
      add :inputs, :jsonb, null: false, default: "{}"
      add :outputs, :jsonb, null: false, default: "{}"

      add :error, :text

      add :started_at, :utc_datetime_usec
      add :completed_at, :utc_datetime_usec
      add :duration_ms, :integer

      timestamps(type: :utc_datetime_usec)
    end

    # Unique constraint: execution_id per tenant
    create unique_index(:executions, [:tenant_id, :execution_id])

    # Performance indexes
    create index(:executions, [:tenant_id])
    create index(:executions, [:program_id])
    create index(:executions, [:status])
    create index(:executions, [:started_at])
    create index(:executions, [:started_by])

    # Add check constraint for status enum
    execute """
    ALTER TABLE executions
    ADD CONSTRAINT executions_status_check
    CHECK (status IN ('pending', 'running', 'completed', 'failed', 'timeout'))
    """
  end

  def down do
    drop table(:executions)
  end
end
