defmodule Prismatic.Repo.Migrations.CreateComprehensiveInvestigationsSystem do
  use Ecto.Migration

  def up do
    # Create ENUM types for investigations
    execute """
    CREATE TYPE investigation_target_type AS ENUM (
      'email',
      'domain',
      'person',
      'company',
      'ip',
      'phone',
      'address',
      'social_profile',
      'cryptocurrency',
      'document',
      'other'
    )
    """

    execute """
    CREATE TYPE investigation_status AS ENUM (
      'created',
      'pending',
      'in_progress',
      'completed',
      'failed',
      'cancelled',
      'archived'
    )
    """

    execute """
    CREATE TYPE investigation_priority AS ENUM (
      'low',
      'normal',
      'high',
      'critical',
      'emergency'
    )
    """

    execute """
    CREATE TYPE investigation_classification AS ENUM (
      'public',
      'internal',
      'confidential',
      'secret',
      'top_secret'
    )
    """

    execute """
    CREATE TYPE investigation_profile AS ENUM (
      'quick',
      'standard',
      'comprehensive',
      'deep',
      'custom'
    )
    """

    # Drop existing osint_investigations if exists
    execute "DROP TABLE IF EXISTS osint_investigations CASCADE"

    # Create comprehensive investigations table
    create table(:investigations, primary_key: false) do
      add :id, :uuid, primary_key: true, default: fragment("gen_random_uuid()")
      add :case_number, :string, null: false

      # Target Information
      add :target_type, :investigation_target_type, null: false
      add :target_value, :text, null: false
      add :target_metadata, :jsonb, default: "{}"

      # Case Management
      add :status, :investigation_status, default: "created", null: false
      add :priority, :investigation_priority, default: "normal", null: false
      add :classification, :investigation_classification, default: "internal", null: false

      # Operation Parameters
      add :operation_profile, :investigation_profile, default: "standard", null: false
      add :operation_depth, :string
      add :modules, {:array, :string}, default: []

      # Results and Analysis
      add :results, :jsonb, default: "{}"
      add :metadata, :jsonb, default: "{}"

      # Analytics
      add :risk_score, :integer, default: 0
      add :confidence_score, :integer, default: 0

      # Search Enhancement
      add :search_keywords, {:array, :text}, default: []
      add :tags, {:array, :text}, default: []

      # Audit
      add :created_by, :uuid
      add :organization_id, :uuid

      # Timestamps
      add :started_at, :utc_datetime
      add :completed_at, :utc_datetime
      timestamps(type: :utc_datetime)
    end

    # Create indexes
    create unique_index(:investigations, [:case_number])
    create index(:investigations, [:target_type])
    create index(:investigations, [:target_value])
    create index(:investigations, [:status])
    create index(:investigations, [:priority])
    create index(:investigations, [:classification])
    create index(:investigations, [:created_by])
    create index(:investigations, [:organization_id])
    create index(:investigations, [:inserted_at])
    create index(:investigations, [:updated_at])

    # GIN indexes for JSONB and arrays
    execute "CREATE INDEX investigations_results_gin_idx ON investigations USING GIN (results)"
    execute "CREATE INDEX investigations_metadata_gin_idx ON investigations USING GIN (metadata)"

    execute "CREATE INDEX investigations_search_keywords_gin_idx ON investigations USING GIN (search_keywords)"

    execute "CREATE INDEX investigations_tags_gin_idx ON investigations USING GIN (tags)"

    # Full-text search index
    execute """
    CREATE INDEX investigations_target_value_trgm_idx ON investigations
    USING GIN (target_value gin_trgm_ops)
    """

    # Add constraints
    alter table(:investigations) do
      modify :risk_score, :integer,
             check: fragment("risk_score >= 0 AND risk_score <= 100")

      modify :confidence_score, :integer,
             check: fragment("confidence_score >= 0 AND confidence_score <= 100")
    end

    # Create investigation_events table for audit trail
    create table(:investigation_events, primary_key: false) do
      add :id, :uuid, primary_key: true, default: fragment("gen_random_uuid()")

      add :investigation_id, references(:investigations, type: :uuid, on_delete: :delete_all),
        null: false

      add :event_type, :string, null: false
      add :event_data, :jsonb, default: "{}"
      add :created_by, :uuid

      timestamps(type: :utc_datetime, updated_at: false)
    end

    create index(:investigation_events, [:investigation_id])
    create index(:investigation_events, [:event_type])
    create index(:investigation_events, [:inserted_at])

    # Create investigation_relations table for linking related cases
    create table(:investigation_relations, primary_key: false) do
      add :id, :uuid, primary_key: true, default: fragment("gen_random_uuid()")

      add :source_investigation_id, references(:investigations, type: :uuid, on_delete: :delete_all),
        null: false

      add :target_investigation_id, references(:investigations, type: :uuid, on_delete: :delete_all),
        null: false

      add :relation_type, :string, null: false
      add :relation_metadata, :jsonb, default: "{}"
      add :confidence, :integer, default: 100

      timestamps(type: :utc_datetime)
    end

    create index(:investigation_relations, [:source_investigation_id])
    create index(:investigation_relations, [:target_investigation_id])
    create index(:investigation_relations, [:relation_type])

    # Ensure we don't create duplicate relations
    create unique_index(:investigation_relations, [
             :source_investigation_id,
             :target_investigation_id,
             :relation_type
           ])

    # Create sequence for case numbers
    execute """
    CREATE SEQUENCE investigation_case_number_seq START 1
    """

    # Create function to generate case numbers
    execute """
    CREATE OR REPLACE FUNCTION generate_case_number()
    RETURNS TEXT AS $$
    DECLARE
      year TEXT;
      seq_num TEXT;
    BEGIN
      year := TO_CHAR(NOW(), 'YYYY');
      seq_num := LPAD(nextval('investigation_case_number_seq')::TEXT, 6, '0');
      RETURN 'CASE-' || year || '-' || seq_num;
    END;
    $$ LANGUAGE plpgsql;
    """

    # Create trigger function for auto-generating case numbers
    execute """
    CREATE OR REPLACE FUNCTION set_investigation_case_number()
    RETURNS TRIGGER AS $$
    BEGIN
      IF NEW.case_number IS NULL OR NEW.case_number = '' THEN
        NEW.case_number := generate_case_number();
      END IF;
      RETURN NEW;
    END;
    $$ LANGUAGE plpgsql;
    """

    # Attach trigger to investigations table
    execute """
    CREATE TRIGGER investigation_case_number_trigger
    BEFORE INSERT ON investigations
    FOR EACH ROW
    EXECUTE FUNCTION set_investigation_case_number();
    """

    # Create function to prepare investigation data for Meilisearch
    execute """
    CREATE OR REPLACE FUNCTION prepare_investigation_for_meilisearch(inv investigations)
    RETURNS JSONB AS $$
    BEGIN
      RETURN jsonb_build_object(
        'id', inv.id::TEXT,
        'case_number', inv.case_number,
        'target_type', inv.target_type,
        'target_value', inv.target_value,
        'status', inv.status,
        'priority', inv.priority,
        'classification', inv.classification,
        'operation_profile', inv.operation_profile,
        'risk_score', inv.risk_score,
        'confidence_score', inv.confidence_score,
        'search_keywords', inv.search_keywords,
        'tags', inv.tags,
        'created_by', COALESCE(inv.created_by::TEXT, ''),
        'organization_id', COALESCE(inv.organization_id::TEXT, ''),
        'started_at', EXTRACT(EPOCH FROM inv.started_at)::BIGINT,
        'completed_at', EXTRACT(EPOCH FROM inv.completed_at)::BIGINT,
        'inserted_at', EXTRACT(EPOCH FROM inv.inserted_at)::BIGINT,
        'updated_at', EXTRACT(EPOCH FROM inv.updated_at)::BIGINT
      );
    END;
    $$ LANGUAGE plpgsql;
    """

    # Create trigger function for Meilisearch sync
    execute """
    CREATE OR REPLACE FUNCTION notify_meilisearch_sync()
    RETURNS TRIGGER AS $$
    DECLARE
      payload JSONB;
    BEGIN
      IF TG_OP = 'DELETE' THEN
        payload := jsonb_build_object(
          'operation', TG_OP,
          'table', TG_TABLE_NAME,
          'id', OLD.id::TEXT
        );
      ELSE
        payload := jsonb_build_object(
          'operation', TG_OP,
          'table', TG_TABLE_NAME,
          'record', prepare_investigation_for_meilisearch(NEW)
        );
      END IF;

      PERFORM pg_notify('investigation_changes', payload::TEXT);

      RETURN COALESCE(NEW, OLD);
    END;
    $$ LANGUAGE plpgsql;
    """

    # Attach Meilisearch sync trigger
    execute """
    CREATE TRIGGER investigation_meilisearch_sync_trigger
    AFTER INSERT OR UPDATE OR DELETE ON investigations
    FOR EACH ROW
    EXECUTE FUNCTION notify_meilisearch_sync();
    """

    # Create updated_at trigger function
    execute """
    CREATE OR REPLACE FUNCTION update_investigation_updated_at()
    RETURNS TRIGGER AS $$
    BEGIN
      NEW.updated_at = NOW();
      RETURN NEW;
    END;
    $$ LANGUAGE plpgsql;
    """

    # Attach updated_at trigger
    execute """
    CREATE TRIGGER investigation_updated_at_trigger
    BEFORE UPDATE ON investigations
    FOR EACH ROW
    EXECUTE FUNCTION update_investigation_updated_at();
    """
  end

  def down do
    # Drop triggers
    execute "DROP TRIGGER IF EXISTS investigation_updated_at_trigger ON investigations"

    execute "DROP TRIGGER IF EXISTS investigation_meilisearch_sync_trigger ON investigations"

    execute "DROP TRIGGER IF EXISTS investigation_case_number_trigger ON investigations"

    # Drop trigger functions
    execute "DROP FUNCTION IF EXISTS update_investigation_updated_at()"
    execute "DROP FUNCTION IF EXISTS notify_meilisearch_sync()"
    execute "DROP FUNCTION IF EXISTS set_investigation_case_number()"
    execute "DROP FUNCTION IF EXISTS generate_case_number()"

    execute "DROP FUNCTION IF EXISTS prepare_investigation_for_meilisearch(investigations)"

    # Drop sequence
    execute "DROP SEQUENCE IF EXISTS investigation_case_number_seq"

    # Drop tables
    drop table(:investigation_relations)
    drop table(:investigation_events)
    drop table(:investigations)

    # Drop ENUM types
    execute "DROP TYPE IF EXISTS investigation_profile"
    execute "DROP TYPE IF EXISTS investigation_classification"
    execute "DROP TYPE IF EXISTS investigation_priority"
    execute "DROP TYPE IF EXISTS investigation_status"
    execute "DROP TYPE IF EXISTS investigation_target_type"
  end
end
