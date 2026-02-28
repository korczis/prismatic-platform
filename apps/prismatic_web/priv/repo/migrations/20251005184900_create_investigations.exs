defmodule PrismaticWeb.Repo.Migrations.CreateInvestigations do
  @moduledoc """
  Creates investigations table.

  NOTE: This migration is designed to be idempotent and safe to run
  against a database that may already have the investigations table
  with a different schema.
  """
  use Ecto.Migration

  def change do
    create_if_not_exists table(:investigations, primary_key: false) do
      add(:id, :binary_id, primary_key: true)

      # Core investigation fields
      add(:investigation_id, :string, null: false)
      add(:target, :string, null: false)
      add(:type, :string, null: false)
      add(:subject, :map)
      add(:description, :text)

      # Status and progress tracking
      add(:status, :string, null: false, default: "active")
      add(:verification_status, :string, null: false, default: "pending")
      add(:progress, :integer, null: false, default: 0)
      add(:priority, :string, null: false, default: "normal")

      # Investigation configuration
      add(:operation_profile, :string)
      add(:selected_modules, {:array, :string})
      add(:providers_used, {:array, :string})

      # Results and findings
      add(:results, :map)
      add(:findings, :map)
      add(:summary, :map)
      add(:recommendations, :map)
      add(:risk_assessment, :map)
      add(:confidence_score, :float)
      add(:quality_score, :integer)

      # Specific investigation type results
      add(:company_data, :map)
      add(:financial_analysis, :map)
      add(:market_analysis, :map)
      add(:strategic_recommendation, :map)

      # Email investigation specific fields
      add(:social_profiles, :map)
      add(:breach_records, :map)
      add(:domain_info, :map)
      add(:corporate_links, :map)
      add(:geolocation, :map)
      add(:reputation_score, :map)

      # Metadata and tracking
      add(:metadata, :map)
      add(:investigation_metadata, :map)
      add(:sources, :map)
      add(:raw_data, :map)
      add(:notes, :text)
      add(:tags, {:array, :string})

      # Timing and execution
      add(:started_at, :utc_datetime)
      add(:completed_at, :utc_datetime)
      add(:duration_seconds, :integer)
      add(:deadline, :utc_datetime)

      # Audit and versioning
      add(:version, :integer, null: false, default: 1)
      add(:created_by, :string)
      add(:modified_by, :string)
      add(:deleted_at, :utc_datetime)
      add(:archived_at, :utc_datetime)

      # Analysis session tracking (for compatibility with existing code)
      add(:analysis_id, :string)

      timestamps(type: :utc_datetime)
    end

    # Safe index creation with exception handling for missing columns
    execute(
      "DO $$ BEGIN CREATE UNIQUE INDEX IF NOT EXISTS investigations_investigation_id_index ON investigations (investigation_id); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN CREATE UNIQUE INDEX IF NOT EXISTS investigations_analysis_id_index ON investigations (analysis_id) WHERE analysis_id IS NOT NULL; EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS investigations_target_index ON investigations (target); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS investigations_type_index ON investigations (type); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS investigations_status_index ON investigations (status); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS investigations_verification_status_index ON investigations (verification_status); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS investigations_priority_index ON investigations (priority); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS investigations_created_by_index ON investigations (created_by); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS investigations_started_at_index ON investigations (started_at); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS investigations_completed_at_index ON investigations (completed_at); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS investigations_deleted_at_index ON investigations (deleted_at); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS investigations_archived_at_index ON investigations (archived_at); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

    # Composite indexes for common queries
    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS investigations_status_type_index ON investigations (status, type); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS investigations_status_priority_index ON investigations (status, priority); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS investigations_type_target_index ON investigations (type, target); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS investigations_created_by_status_index ON investigations (created_by, status); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

    # Index for soft delete queries (exclude deleted records)
    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS investigations_status_soft_delete_index ON investigations (status) WHERE deleted_at IS NULL; EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )

    # Index for active investigations
    execute(
      "DO $$ BEGIN CREATE INDEX IF NOT EXISTS investigations_status_started_at_index ON investigations (status, started_at) WHERE status IN ('active', 'running'); EXCEPTION WHEN undefined_column THEN NULL; END $$;",
      "SELECT 1"
    )
  end
end
