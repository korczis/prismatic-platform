defmodule PrismaticIrPvm.Repo.Migrations.CreatePvmPrograms do
  use Ecto.Migration

  def up do
    # Create PVM programs table for compiled bytecode
    create table(:pvm_programs, primary_key: false) do
      add :id, :uuid, primary_key: true
      add :tenant_id, references(:tenants, type: :uuid, on_delete: :restrict), null: false
      add :ir_case_id, references(:ir_cases, type: :uuid, on_delete: :restrict), null: false

      add :program_id, :string, null: false
      add :instructions, :jsonb, null: false
      add :metadata, :jsonb, null: false, default: "{}"
      add :compiler_version, :string, null: false

      add :compiled_at, :utc_datetime_usec, null: false

      timestamps(type: :utc_datetime_usec)
    end

    # Unique constraint: program_id per tenant
    create unique_index(:pvm_programs, [:tenant_id, :program_id])

    # Performance indexes
    create index(:pvm_programs, [:tenant_id])
    create index(:pvm_programs, [:ir_case_id])
    create index(:pvm_programs, [:compiled_at])
  end

  def down do
    drop table(:pvm_programs)
  end
end
