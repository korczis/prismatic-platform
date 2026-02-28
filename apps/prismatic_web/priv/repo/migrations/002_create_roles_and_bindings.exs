defmodule PrismaticWeb.Repo.Migrations.CreateRolesAndBindings do
  @moduledoc false
  use Ecto.Migration

  def change do
    create_if_not_exists table(:roles, primary_key: false) do
      add(:id, :binary_id, primary_key: true)
      add(:name, :string, null: false)
      add(:description, :string)

      timestamps(type: :utc_datetime)
    end

    create_if_not_exists(unique_index(:roles, [:name]))

    create_if_not_exists table(:role_bindings, primary_key: false) do
      add(:id, :binary_id, primary_key: true)
      add(:user_id, references(:users, on_delete: :delete_all, type: :binary_id), null: false)
      add(:role_id, references(:roles, on_delete: :delete_all, type: :binary_id), null: false)

      timestamps(type: :utc_datetime)
    end

    create_if_not_exists(unique_index(:role_bindings, [:user_id, :role_id]))

    # Seed roles
    execute(
      "INSERT INTO roles (id, name, description, inserted_at, updated_at) VALUES (gen_random_uuid(), 'admin', 'Full system access', NOW(), NOW())"
    )

    execute(
      "INSERT INTO roles (id, name, description, inserted_at, updated_at) VALUES (gen_random_uuid(), 'analyst', 'Read and write reports', NOW(), NOW())"
    )

    execute(
      "INSERT INTO roles (id, name, description, inserted_at, updated_at) VALUES (gen_random_uuid(), 'viewer', 'Read-only access', NOW(), NOW())"
    )

    execute(
      "INSERT INTO roles (id, name, description, inserted_at, updated_at) VALUES (gen_random_uuid(), 'agent', 'Agent management access', NOW(), NOW())"
    )
  end
end
