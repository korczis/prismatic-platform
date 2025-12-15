defmodule PrismaticAudit.Repo.Migrations.CreateAuditVersions do
  @moduledoc """
  Creates the audit_versions table for storing change history.

  Absorbed from paper_trail schema patterns.
  """
  use Ecto.Migration

  def change do
    create table(:audit_versions, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :event, :string, null: false
      add :item_type, :string, null: false
      add :item_id, :binary_id, null: false
      add :item_changes, :map, default: %{}
      add :originator_id, :binary_id
      add :origin, :string
      add :meta, :map, default: %{}

      timestamps(type: :utc_datetime, updated_at: false)
    end

    # Index for looking up versions by item
    create index(:audit_versions, [:item_type, :item_id])

    # Index for time-based queries
    create index(:audit_versions, [:inserted_at])

    # Index for originator lookups (audit trail)
    create index(:audit_versions, [:originator_id])

    # Index for event filtering
    create index(:audit_versions, [:event])

    # GIN index for JSONB queries on item_changes
    execute(
      "CREATE INDEX IF NOT EXISTS audit_versions_item_changes_idx ON audit_versions USING GIN (item_changes)",
      "DROP INDEX IF EXISTS audit_versions_item_changes_idx"
    )

    # GIN index for JSONB queries on meta
    execute(
      "CREATE INDEX IF NOT EXISTS audit_versions_meta_idx ON audit_versions USING GIN (meta)",
      "DROP INDEX IF EXISTS audit_versions_meta_idx"
    )
  end
end
