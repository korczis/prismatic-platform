defmodule Prismatic.Repo.Migrations.DropAiDriftSchema do
  @moduledoc """
  Drops the eight `ai_drift_*` tables left behind by the retired `apps/ai_drift`
  application.

  These tables were created against `Prismatic.Repo` by
  `20260224000001_create_ai_drift_schema.exs`, even though `AiDrift.Repo` was
  configured to point at a *separate* `ai_drift_dev` database whose only migration
  was empty — a split-brain that meant the ai_drift dashboards could never read
  the data they were written against.

  ## Safety

  Every table is checked for rows **before** anything is dropped, and the
  migration raises rather than destroy data it did not expect. All eight held
  zero rows in development when this was written:

      ai_drift_audit_logs 0 · ai_drift_calibrations 0 · ai_drift_decisions 0
      ai_drift_deployments 0 · ai_drift_golden_cases 0 · ai_drift_monitoring 0
      ai_drift_policies 0 · ai_drift_policy_versions 0

  That measurement only ever described one developer database, though. This
  migration also runs against staging and production, where the same tables may
  well hold rows, and dropping them is irreversible — the schema no longer exists
  in the source tree to recreate them from. So the emptiness is re-verified at run
  time in whatever database is actually being migrated, and a non-empty table
  aborts the whole migration with the row count and an explicit instruction. A
  loud failure is recoverable; a silent drop is not.

  `drop_if_exists` is used so this is a no-op on a database created after the
  original migration was removed from the source tree.

  ## Order

  Measured foreign-key graph at retirement time:

      ai_drift_policy_versions -> ai_drift_policies (and a self-reference)
      ai_drift_deployments     -> ai_drift_policies
      ai_drift_audit_logs      -> ai_drift_policies, ai_drift_policy_versions
      ai_drift_decisions       -> ai_drift_policies
      ai_drift_calibrations    -> ai_drift_policies
      ai_drift_monitoring      -> ai_drift_policies
      ai_drift_golden_cases    -> (none)

  So `ai_drift_audit_logs` must go first (it is the only table depending on
  `ai_drift_policy_versions`), then the other policy dependents, then
  `ai_drift_policy_versions`, and `ai_drift_policies` last.
  """
  use Ecto.Migration

  # Drop order: dependents before the tables they reference. See @moduledoc.
  @tables [
    :ai_drift_audit_logs,
    :ai_drift_decisions,
    :ai_drift_calibrations,
    :ai_drift_monitoring,
    :ai_drift_deployments,
    :ai_drift_golden_cases,
    :ai_drift_policy_versions,
    :ai_drift_policies
  ]

  def up do
    Enum.each(@tables, &Prismatic.Repo.TableGuard.refuse_if_populated!(repo(), &1))

    Enum.each(@tables, fn name ->
      drop_if_exists(table(name))
    end)
  end

  def down do
    raise Ecto.MigrationError,
      message: """
      Irreversible: the ai_drift application and its schema definition were removed
      from the source tree, so these tables cannot be recreated from this codebase.
      Recover the schema from git history (apps/prismatic/priv/repo/migrations/
      20260224000001_create_ai_drift_schema.exs) if it is ever needed again.
      """
  end
end
