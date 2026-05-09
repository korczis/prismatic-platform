defmodule Prismatic.Repo.Migrations.EnsureInvestigationsSchema do
  @moduledoc """
  Backfill the `investigations` table with the columns required by
  `PrismaticWeb.Schemas.Investigation`. The original `create_investigations`
  migration lives under `apps/prismatic_web/priv/repo/migrations/` but
  `PrismaticWeb.Repo` is a stub that delegates to `Prismatic.Repo`, so that
  migration tree is never executed. This duplicate runs against the canonical
  `Prismatic.Repo` migration path and is fully idempotent
  (`ADD COLUMN IF NOT EXISTS` / `CREATE INDEX IF NOT EXISTS`).

  Without this fix `Investigations.list_investigations/1` raises
  `ERROR 42703 (undefined_column) column i0.investigation_id does not exist`
  on every call, polluting logs and breaking `/hub/cases`,
  `/osint/analyze`, and the compliance IR context.
  """
  use Ecto.Migration

  @disable_ddl_transaction true
  @disable_migration_lock true

  def up do
    columns = [
      {"investigation_id", "VARCHAR NOT NULL DEFAULT gen_random_uuid()::text"},
      {"target", "VARCHAR NOT NULL DEFAULT ''"},
      {"type", "VARCHAR NOT NULL DEFAULT 'general'"},
      {"subject", "JSONB"},
      {"description", "TEXT"},
      {"verification_status", "VARCHAR NOT NULL DEFAULT 'pending'"},
      {"progress", "INTEGER NOT NULL DEFAULT 0"},
      {"operation_profile", "VARCHAR"},
      {"selected_modules", "VARCHAR[]"},
      {"providers_used", "VARCHAR[]"},
      {"results", "JSONB"},
      {"summary", "JSONB"},
      {"recommendations", "JSONB"},
      {"risk_assessment", "JSONB"},
      {"confidence_score", "DOUBLE PRECISION"},
      {"quality_score", "INTEGER"},
      {"company_data", "JSONB"},
      {"financial_analysis", "JSONB"},
      {"market_analysis", "JSONB"},
      {"strategic_recommendation", "JSONB"},
      {"social_profiles", "JSONB"},
      {"breach_records", "JSONB"},
      {"domain_info", "JSONB"},
      {"corporate_links", "JSONB"},
      {"geolocation", "JSONB"},
      {"reputation_score", "JSONB"},
      {"investigation_metadata", "JSONB"},
      {"sources", "JSONB"},
      {"raw_data", "JSONB"},
      {"notes", "TEXT"},
      {"tags", "VARCHAR[]"},
      {"started_at", "TIMESTAMP WITH TIME ZONE"},
      {"duration_seconds", "INTEGER"},
      {"deadline", "TIMESTAMP WITH TIME ZONE"},
      {"version", "INTEGER NOT NULL DEFAULT 1"},
      {"created_by", "VARCHAR"},
      {"modified_by", "VARCHAR"},
      {"archived_at", "TIMESTAMP WITH TIME ZONE"},
      {"analysis_id", "VARCHAR"}
    ]

    for {col, type} <- columns do
      execute("ALTER TABLE investigations ADD COLUMN IF NOT EXISTS #{col} #{type}")
    end

    execute(
      "CREATE UNIQUE INDEX IF NOT EXISTS investigations_investigation_id_index ON investigations (investigation_id)"
    )

    execute(
      "CREATE UNIQUE INDEX IF NOT EXISTS investigations_analysis_id_index ON investigations (analysis_id) WHERE analysis_id IS NOT NULL"
    )

    execute("CREATE INDEX IF NOT EXISTS investigations_target_index ON investigations (target)")
    execute("CREATE INDEX IF NOT EXISTS investigations_type_index ON investigations (type)")
  end

  def down do
    # No-op: schema reconciliation only, columns may hold data.
    :ok
  end
end
