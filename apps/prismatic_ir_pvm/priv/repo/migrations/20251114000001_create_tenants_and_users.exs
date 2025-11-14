defmodule PrismaticIrPvm.Repo.Migrations.CreateTenantsAndUsers do
  use Ecto.Migration

  def up do
    # Create tenants table for multi-tenancy support
    create table(:tenants, primary_key: false) do
      add :id, :uuid, primary_key: true
      add :name, :string, null: false
      add :settings, :jsonb, null: false, default: "{}"

      timestamps(type: :utc_datetime_usec)
    end

    create unique_index(:tenants, [:name])

    # Create users table for user management
    create table(:users, primary_key: false) do
      add :id, :uuid, primary_key: true
      add :tenant_id, references(:tenants, type: :uuid, on_delete: :restrict), null: false
      add :email, :string, null: false
      add :role, :string, null: false, default: "viewer"

      timestamps(type: :utc_datetime_usec)
    end

    create unique_index(:users, [:email])
    create index(:users, [:tenant_id])

    # Add check constraint for role enum
    execute """
    ALTER TABLE users
    ADD CONSTRAINT users_role_check
    CHECK (role IN ('admin', 'editor', 'viewer'))
    """
  end

  def down do
    drop table(:users)
    drop table(:tenants)
  end
end
