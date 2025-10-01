defmodule Prismatic.Repo.Migrations.EnhanceCzechCourtCases do
  use Ecto.Migration

  def up do
    # Enable pgcrypto for digest functions
    execute "CREATE EXTENSION IF NOT EXISTS pgcrypto"

    # Add new columns to existing czech_court_cases table
    alter table(:czech_court_cases) do
      add_if_not_exists :court_id, references(:czech_courts, type: :uuid, on_delete: :nilify_all)
      add_if_not_exists :case_hash, :string, size: 64
      add_if_not_exists :ecli, :string, size: 100
      add_if_not_exists :is_public, :boolean, default: true
      add_if_not_exists :redaction_level, :string, default: "none", size: 20
      add_if_not_exists :hearing_count, :integer, default: 0
      add_if_not_exists :document_count, :integer, default: 0
      add_if_not_exists :entity_count, :integer, default: 0
      add_if_not_exists :tags, :map, default: %{}
      add_if_not_exists :priority, :integer, default: 0
      add_if_not_exists :notes, :text
    end

    # Create unique constraint on case_hash
    create unique_index(:czech_court_cases, [:case_hash])

    # Create additional indexes
    create index(:czech_court_cases, [:court_id])
    create index(:czech_court_cases, [:ecli])
    create index(:czech_court_cases, [:priority], where: "priority > 0")

    # Create GIN indexes for JSONB columns
    create index(:czech_court_cases, [:tags], using: :gin)
    create index(:czech_court_cases, [:parties], using: :gin)

    # Create full-text search index
    execute """
    CREATE INDEX idx_czech_court_cases_search ON czech_court_cases
    USING GIN(to_tsvector('simple',
      coalesce(case_number, '') || ' ' ||
      coalesce(plaintiff, '') || ' ' ||
      coalesce(defendant, '') || ' ' ||
      coalesce(subject, '')
    ))
    """

    # Create trigger to auto-generate case_hash
    execute """
    CREATE OR REPLACE FUNCTION generate_case_hash()
    RETURNS TRIGGER AS $$
    BEGIN
        NEW.case_hash = encode(digest(NEW.court_name || '::' || NEW.case_number, 'sha256'), 'hex');
        RETURN NEW;
    END;
    $$ LANGUAGE plpgsql;
    """

    execute """
    CREATE TRIGGER trigger_generate_case_hash
    BEFORE INSERT OR UPDATE ON czech_court_cases
    FOR EACH ROW
    EXECUTE FUNCTION generate_case_hash();
    """

    # Create update trigger
    execute """
    CREATE TRIGGER update_czech_court_cases_updated_at
    BEFORE UPDATE ON czech_court_cases
    FOR EACH ROW
    EXECUTE FUNCTION update_updated_at_column();
    """

    # Backfill case_hash for existing records
    execute """
    UPDATE czech_court_cases
    SET case_hash = encode(digest(court_name || '::' || case_number, 'sha256'), 'hex')
    WHERE case_hash IS NULL
    """
  end

  def down do
    execute "DROP TRIGGER IF EXISTS update_czech_court_cases_updated_at ON czech_court_cases"
    execute "DROP TRIGGER IF EXISTS trigger_generate_case_hash ON czech_court_cases"
    execute "DROP FUNCTION IF EXISTS generate_case_hash()"
    execute "DROP INDEX IF EXISTS idx_czech_court_cases_search"

    drop index(:czech_court_cases, [:tags])
    drop index(:czech_court_cases, [:parties])
    drop index(:czech_court_cases, [:priority])
    drop index(:czech_court_cases, [:ecli])
    drop index(:czech_court_cases, [:court_id])
    drop index(:czech_court_cases, [:case_hash])

    alter table(:czech_court_cases) do
      remove_if_exists :notes, :text
      remove_if_exists :priority, :integer
      remove_if_exists :tags, :map
      remove_if_exists :entity_count, :integer
      remove_if_exists :document_count, :integer
      remove_if_exists :hearing_count, :integer
      remove_if_exists :redaction_level, :string
      remove_if_exists :is_public, :boolean
      remove_if_exists :ecli, :string
      remove_if_exists :case_hash, :string
      remove_if_exists :court_id, references(:czech_courts, type: :uuid)
    end
  end
end
