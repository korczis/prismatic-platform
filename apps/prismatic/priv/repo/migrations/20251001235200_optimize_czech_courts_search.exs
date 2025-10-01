defmodule Prismatic.Repo.Migrations.OptimizeCzechCourtsSearch do
  use Ecto.Migration

  @moduledoc """
  Optimize Czech courts tables with strategic indexes.

  Performance improvements for:
  - Case number lookups by court
  - Full-text search across case content
  - Date range queries
  - Entity relationship queries

  All indexes created CONCURRENTLY to avoid table locking.
  """

  @disable_ddl_transaction true
  @disable_migration_lock true

  def up do
    # ========================================
    # Czech Court Cases Indexes
    # ========================================

    # Composite index for case lookups by court and case number
    # Use case: "Find case XYZ at Prague Municipal Court"
    execute """
    CREATE INDEX CONCURRENTLY IF NOT EXISTS idx_czech_court_cases_court_number
    ON czech_court_cases(court_id, case_number)
    WHERE deleted_at IS NULL
    """

    # Full-text search index for case content
    # Combines case number, plaintiffs, and defendants for comprehensive search
    # Use case: "Search for all cases involving company ABC"
    execute """
    CREATE INDEX CONCURRENTLY IF NOT EXISTS idx_czech_court_cases_fts
    ON czech_court_cases USING GIN (
      to_tsvector('simple',
        coalesce(case_number, '') || ' ' ||
        coalesce(plaintiffs::text, '') || ' ' ||
        coalesce(defendants::text, '') || ' ' ||
        coalesce(subject_matter, '')
      )
    )
    WHERE deleted_at IS NULL
    """

    # Date range index for filing date queries
    # Use case: "Find all cases filed in last 30 days"
    execute """
    CREATE INDEX CONCURRENTLY IF NOT EXISTS idx_czech_court_cases_filing_date
    ON czech_court_cases(filing_date DESC)
    WHERE deleted_at IS NULL
    """

    # Composite index for case status and hearing date
    # Use case: "Find upcoming hearings for pending cases"
    execute """
    CREATE INDEX CONCURRENTLY IF NOT EXISTS idx_czech_court_cases_status_hearing
    ON czech_court_cases(status, next_hearing_date)
    WHERE deleted_at IS NULL AND next_hearing_date IS NOT NULL
    """

    # ========================================
    # Czech Court Documents Indexes
    # ========================================

    # Foreign key index for case documents
    # Use case: "Load all documents for a case"
    execute """
    CREATE INDEX CONCURRENTLY IF NOT EXISTS idx_czech_court_documents_case_id
    ON czech_court_documents(case_id)
    WHERE deleted_at IS NULL
    """

    # Composite index for document type and date
    # Use case: "Find recent judgments"
    execute """
    CREATE INDEX CONCURRENTLY IF NOT EXISTS idx_czech_court_documents_type_date
    ON czech_court_documents(document_type, filed_date DESC)
    WHERE deleted_at IS NULL
    """

    # Full-text search on document content
    # Use case: "Search document text"
    execute """
    CREATE INDEX CONCURRENTLY IF NOT EXISTS idx_czech_court_documents_content_fts
    ON czech_court_documents USING GIN (
      to_tsvector('simple',
        coalesce(document_number, '') || ' ' ||
        coalesce(content, '')
      )
    )
    WHERE deleted_at IS NULL
    """

    # ========================================
    # Czech Court Entities Indexes
    # ========================================

    # Entity lookup by identification number (IČO)
    # Use case: "Find all cases for company IČO 12345678"
    execute """
    CREATE INDEX CONCURRENTLY IF NOT EXISTS idx_czech_court_entities_ico
    ON czech_court_entities(identification_number)
    WHERE deleted_at IS NULL AND identification_number IS NOT NULL
    """

    # Entity name search using trigrams
    # Use case: "Find entity with name similar to 'ABC Company'"
    execute """
    CREATE INDEX CONCURRENTLY IF NOT EXISTS idx_czech_court_entities_name_trgm
    ON czech_court_entities USING GIN (name gin_trgm_ops)
    WHERE deleted_at IS NULL
    """

    # Entity type and role index
    # Use case: "Find all individuals who are plaintiffs"
    execute """
    CREATE INDEX CONCURRENTLY IF NOT EXISTS idx_czech_court_entities_type_role
    ON czech_court_entities(entity_type, role)
    WHERE deleted_at IS NULL
    """

    # ========================================
    # Czech Courts Basic Indexes
    # ========================================

    # Court code index for lookups
    # Use case: "Find court by code"
    execute """
    CREATE INDEX CONCURRENTLY IF NOT EXISTS idx_czech_courts_code
    ON czech_courts(code)
    WHERE deleted_at IS NULL
    """

    # Court type and jurisdiction index
    # Use case: "Find all regional courts"
    execute """
    CREATE INDEX CONCURRENTLY IF NOT EXISTS idx_czech_courts_type
    ON czech_courts(court_type)
    WHERE deleted_at IS NULL
    """

    # ========================================
    # Czech Alerts Indexes
    # ========================================

    # Active alerts by alert type
    # Use case: "Find all active alerts for new cases"
    execute """
    CREATE INDEX CONCURRENTLY IF NOT EXISTS idx_czech_alerts_type_active
    ON czech_alerts(alert_type, active)
    WHERE deleted_at IS NULL AND active = true
    """

    # User alerts index
    # Use case: "Load all alerts for a user"
    execute """
    CREATE INDEX CONCURRENTLY IF NOT EXISTS idx_czech_alerts_user_id
    ON czech_alerts(user_id)
    WHERE deleted_at IS NULL
    """

    # Alert criteria index for matching
    # Use case: "Find alerts matching case criteria"
    execute """
    CREATE INDEX CONCURRENTLY IF NOT EXISTS idx_czech_alerts_criteria_gin
    ON czech_alerts USING GIN (criteria)
    WHERE deleted_at IS NULL AND active = true
    """
  end

  def down do
    # Drop indexes in reverse order
    execute "DROP INDEX CONCURRENTLY IF EXISTS idx_czech_alerts_criteria_gin"
    execute "DROP INDEX CONCURRENTLY IF EXISTS idx_czech_alerts_user_id"
    execute "DROP INDEX CONCURRENTLY IF EXISTS idx_czech_alerts_type_active"

    execute "DROP INDEX CONCURRENTLY IF EXISTS idx_czech_courts_type"
    execute "DROP INDEX CONCURRENTLY IF EXISTS idx_czech_courts_code"

    execute "DROP INDEX CONCURRENTLY IF EXISTS idx_czech_court_entities_type_role"
    execute "DROP INDEX CONCURRENTLY IF EXISTS idx_czech_court_entities_name_trgm"
    execute "DROP INDEX CONCURRENTLY IF EXISTS idx_czech_court_entities_ico"

    execute "DROP INDEX CONCURRENTLY IF EXISTS idx_czech_court_documents_content_fts"
    execute "DROP INDEX CONCURRENTLY IF EXISTS idx_czech_court_documents_type_date"
    execute "DROP INDEX CONCURRENTLY IF EXISTS idx_czech_court_documents_case_id"

    execute "DROP INDEX CONCURRENTLY IF EXISTS idx_czech_court_cases_status_hearing"
    execute "DROP INDEX CONCURRENTLY IF EXISTS idx_czech_court_cases_filing_date"
    execute "DROP INDEX CONCURRENTLY IF EXISTS idx_czech_court_cases_fts"
    execute "DROP INDEX CONCURRENTLY IF EXISTS idx_czech_court_cases_court_number"
  end
end
