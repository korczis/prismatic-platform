defmodule PrismaticWeb.Repo.Migrations.AddTenantIdToUsers do
  @moduledoc """
  Adds tenant_id foreign key to users table for multi-tenancy support.

  PLAT-2090: Multi-tenancy implementation - Users belong to tenants
  """

  use Ecto.Migration

  def change do
    alter table(:users) do
      add(:tenant_id, references(:tenants, on_delete: :restrict, type: :binary_id),
        null: true,
        comment: "Optional tenant association for multi-tenancy"
      )
    end

    create_if_not_exists(index(:users, [:tenant_id], comment: "Index for tenant user lookups"))
  end
end
