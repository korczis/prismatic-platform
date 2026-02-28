defmodule PrismaticWeb.Repo.Migrations.EnsureInvestigationsSchema do
  @moduledoc """
  Ensures the investigations table has all required columns.

  Uses IF NOT EXISTS to safely add columns that may be missing
  when the table was created by an earlier migration.
  """
  use Ecto.Migration

  def up do
    # Add all columns that may be missing from the investigations table
    # Using raw SQL with IF NOT EXISTS for idempotency
    columns = [
      {"investigation_id", "VARCHAR NOT NULL DEFAULT gen_random_uuid()::text"},
      {"target", "VARCHAR NOT NULL DEFAULT ''"},
      {"type", "VARCHAR NOT NULL DEFAULT 'general'"},
      {"subject", "JSONB"},
      {"description", "TEXT"},
      {"status", "VARCHAR NOT NULL DEFAULT 'active'"},
      {"verification_status", "VARCHAR NOT NULL DEFAULT 'pending'"},
      {"progress", "INTEGER NOT NULL DEFAULT 0"},
      {"priority", "VARCHAR NOT NULL DEFAULT 'normal'"},
      {"operation_profile", "VARCHAR"},
      {"selected_modules", "VARCHAR[]"},
      {"providers_used", "VARCHAR[]"},
      {"results", "JSONB"},
      {"findings", "JSONB"},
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
      {"metadata", "JSONB"},
      {"investigation_metadata", "JSONB"},
      {"sources", "JSONB"},
      {"raw_data", "JSONB"},
      {"notes", "TEXT"},
      {"tags", "VARCHAR[]"},
      {"started_at", "TIMESTAMP WITH TIME ZONE"},
      {"completed_at", "TIMESTAMP WITH TIME ZONE"},
      {"duration_seconds", "INTEGER"},
      {"deadline", "TIMESTAMP WITH TIME ZONE"},
      {"version", "INTEGER NOT NULL DEFAULT 1"},
      {"created_by", "VARCHAR"},
      {"modified_by", "VARCHAR"},
      {"deleted_at", "TIMESTAMP WITH TIME ZONE"},
      {"archived_at", "TIMESTAMP WITH TIME ZONE"},
      {"analysis_id", "VARCHAR"}
    ]

    for {col, type} <- columns do
      execute("ALTER TABLE investigations ADD COLUMN IF NOT EXISTS #{col} #{type}")
    end

    # Ensure indexes exist
    execute(
      "CREATE UNIQUE INDEX IF NOT EXISTS investigations_investigation_id_index ON investigations (investigation_id)"
    )

    execute(
      "CREATE UNIQUE INDEX IF NOT EXISTS investigations_analysis_id_index ON investigations (analysis_id) WHERE analysis_id IS NOT NULL"
    )

    execute("CREATE INDEX IF NOT EXISTS investigations_target_index ON investigations (target)")
    execute("CREATE INDEX IF NOT EXISTS investigations_type_index ON investigations (type)")
    execute("CREATE INDEX IF NOT EXISTS investigations_status_index ON investigations (status)")
  end

  def down do
    # No-op: we don't remove columns as they may contain data
    :ok
  end
end
