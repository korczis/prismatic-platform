defmodule Prismatic.Repo.Migrations.AddSoftDeleteToCatchEvidence do
  @moduledoc """
  Backfill `deleted_at` and `status` columns on `catch_evidence`. The original
  migration lives at the umbrella root (`priv/repo/migrations/20251108000002_add_soft_delete_to_evidence.exs`)
  but `Prismatic.Repo`'s migration path is `apps/prismatic/priv/repo/migrations/`,
  so the umbrella-root tree never executes against this Repo. Without these
  columns `Prismatic.Catch.Evidence` (which declares `field :deleted_at`)
  raises `ERROR 42703 (undefined_column) column c0.deleted_at does not exist`
  on every Czech entities search and any evidence list.

  Idempotent: `ADD COLUMN IF NOT EXISTS` + `CREATE INDEX IF NOT EXISTS`,
  safe to re-run.
  """
  use Ecto.Migration

  @disable_ddl_transaction true
  @disable_migration_lock true

  def up do
    execute(
      "ALTER TABLE catch_evidence ADD COLUMN IF NOT EXISTS deleted_at TIMESTAMP WITH TIME ZONE"
    )

    execute(
      "ALTER TABLE catch_evidence ADD COLUMN IF NOT EXISTS status VARCHAR NOT NULL DEFAULT 'active'"
    )

    execute("CREATE INDEX IF NOT EXISTS catch_evidence_status_index ON catch_evidence (status)")

    execute(
      "CREATE INDEX IF NOT EXISTS catch_evidence_deleted_at_index ON catch_evidence (deleted_at)"
    )

    execute(
      "CREATE INDEX IF NOT EXISTS catch_evidence_case_id_status_index ON catch_evidence (case_id, status)"
    )
  end

  def down do
    # No-op: columns may hold soft-delete state; do not drop.
    :ok
  end
end
