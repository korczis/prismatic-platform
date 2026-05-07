defmodule PrismaticWeb.Repo.Migrations.AddDeletedAtToInvestigations do
  @moduledoc """
  Adds deleted_at column to investigations table for soft delete support.

  NMND Protocol: Permanent solution for database schema consistency.
  Fixes: column i0.deleted_at does not exist error on OSINT investigations page.
  """
  use Ecto.Migration

  def change do
    alter table(:investigations) do
      add :deleted_at, :utc_datetime, null: true
    end

    # Index for soft delete queries (WHERE deleted_at IS NULL)
    create index(:investigations, [:deleted_at])

    # Composite index for common filtered queries excluding deleted records
    create index(:investigations, [:status, :deleted_at])
    create index(:investigations, [:type, :deleted_at])
    create index(:investigations, [:verification_status, :deleted_at])
  end
end
