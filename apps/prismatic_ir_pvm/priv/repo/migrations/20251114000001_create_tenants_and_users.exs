defmodule PrismaticIrPvm.Repo.Migrations.CreateTenantsAndUsers do
  use Ecto.Migration

  def up do
    # Create tenants table for multi-tenancy support
    create_if_not_exists table(:tenants, primary_key: false) do
      add :id, :uuid, primary_key: true
      add :name, :string, null: false
      add :settings, :jsonb, null: false, default: "{}"

      timestamps(type: :utc_datetime_usec)
    end

    create_if_not_exists unique_index(:tenants, [:name])

    # Create users table for user management
    create_if_not_exists table(:users, primary_key: false) do
      add :id, :uuid, primary_key: true
      add :tenant_id, references(:tenants, type: :uuid, on_delete: :restrict), null: false
      add :email, :string, null: false
      add :role, :string, null: false, default: "viewer"

      timestamps(type: :utc_datetime_usec)
    end

    create_if_not_exists unique_index(:users, [:email])
    create_if_not_exists index(:users, [:tenant_id])

    # Add check constraint for role enum
    execute """
    DO $$
    BEGIN
      IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'users_role_check') THEN
        ALTER TABLE users ADD CONSTRAINT users_role_check CHECK (role IN ('admin', 'editor', 'viewer'));
      END IF;
    END $$;
    """
  end

  def down do
    drop table(:users)
    drop table(:tenants)
  end
end
