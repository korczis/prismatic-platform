defmodule PrismaticHawkeye.Repo.Migrations.CreateTenants do
  @moduledoc """
  Creates the tenants table for multi-tenant architecture.
  """
  use Ecto.Migration

  def change do
    create table(:tenants, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :name, :string, null: false
      add :slug, :string, null: false
      add :status, :string, null: false, default: "active"
      add :plan, :string, null: false, default: "professional"
      add :settings, :map, default: %{}
      add :metadata, :map, default: %{}
      add :schema_name, :string
      add :resource_quotas, :map, default: %{}
      add :suspended_at, :utc_datetime
      add :archived_at, :utc_datetime

      timestamps(type: :utc_datetime)
    end

    create unique_index(:tenants, [:slug])
    create unique_index(:tenants, [:schema_name])
    create index(:tenants, [:status])
    create index(:tenants, [:plan])
  end
end
