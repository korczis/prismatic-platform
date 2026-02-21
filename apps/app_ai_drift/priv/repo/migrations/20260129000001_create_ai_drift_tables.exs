defmodule AppAiDrift.Repo.Migrations.CreateAiDriftTables do
  use Ecto.Migration

  def change do
    # Create events table with partitioning support
    create table(:ai_drift_events, primary_key: false) do
      add :id, :uuid, primary_key: true, default: fragment("gen_random_uuid()")
      add :event_type, :string, null: false
      add :system_id, :string, null: false
      add :tenant_id, :string, null: false
      add :timestamp, :utc_datetime_usec, null: false
      add :payload, :map, null: false
      add :features, :map
      add :metadata, :map, default: %{}
      add :confidence, :float
      add :outcome, :string
      add :baseline_version, :string

      timestamps(updated_at: false, type: :utc_datetime_usec)
    end

    # Indexes for events table
    create index(:ai_drift_events, [:tenant_id, :system_id])
    create index(:ai_drift_events, [:event_type])
    create index(:ai_drift_events, [:timestamp])
    create index(:ai_drift_events, [:tenant_id, :timestamp])

    # Create baselines table
    create table(:ai_drift_baselines, primary_key: false) do
      add :id, :uuid, primary_key: true, default: fragment("gen_random_uuid()")
      add :system_id, :string, null: false
      add :tenant_id, :string, null: false
      add :version, :string, null: false
      add :computed_at, :utc_datetime_usec, null: false
      add :statistics, :map, null: false
      add :distribution, :map
      add :sample_size, :integer, null: false
      add :active, :boolean, default: true
      add :metadata, :map, default: %{}

      timestamps(type: :utc_datetime_usec)
    end

    create unique_index(:ai_drift_baselines, [:tenant_id, :system_id, :version])
    create index(:ai_drift_baselines, [:tenant_id, :system_id, :active])

    # Create drift detections table
    create table(:ai_drift_detections, primary_key: false) do
      add :id, :uuid, primary_key: true, default: fragment("gen_random_uuid()")
      add :system_id, :string, null: false
      add :tenant_id, :string, null: false
      add :drift_type, :string, null: false
      add :confidence, :float, null: false
      add :severity, :string, null: false
      add :detected_at, :utc_datetime_usec, null: false
      add :baseline_version, :string
      add :metrics, :map, null: false
      add :features, :map
      add :acknowledged, :boolean, default: false
      add :acknowledged_by, :string
      add :acknowledged_at, :utc_datetime_usec
      add :metadata, :map, default: %{}

      timestamps(type: :utc_datetime_usec)
    end

    create index(:ai_drift_detections, [:tenant_id, :system_id])
    create index(:ai_drift_detections, [:detected_at])
    create index(:ai_drift_detections, [:severity])
    create index(:ai_drift_detections, [:acknowledged])

    # Create risk scores table
    create table(:ai_drift_risk_scores, primary_key: false) do
      add :id, :uuid, primary_key: true, default: fragment("gen_random_uuid()")
      add :detection_id, references(:ai_drift_detections, type: :uuid)
      add :system_id, :string, null: false
      add :tenant_id, :string, null: false
      add :score, :float, null: false
      add :severity, :string, null: false
      add :components, :map, null: false
      add :recommendations, {:array, :string}, default: []
      add :calculated_at, :utc_datetime_usec, null: false
      add :metadata, :map, default: %{}

      timestamps(type: :utc_datetime_usec)
    end

    create index(:ai_drift_risk_scores, [:tenant_id, :system_id])
    create index(:ai_drift_risk_scores, [:calculated_at])
    create index(:ai_drift_risk_scores, [:score])

    # Create alerts table
    create table(:ai_drift_alerts, primary_key: false) do
      add :id, :uuid, primary_key: true, default: fragment("gen_random_uuid()")
      add :detection_id, references(:ai_drift_detections, type: :uuid)
      add :risk_score_id, references(:ai_drift_risk_scores, type: :uuid)
      add :system_id, :string, null: false
      add :tenant_id, :string, null: false
      add :alert_type, :string, null: false
      add :severity, :string, null: false
      add :title, :string, null: false
      add :message, :text, null: false
      add :status, :string, default: "open"
      add :assigned_to, :string
      add :resolved_by, :string
      add :resolved_at, :utc_datetime_usec
      add :metadata, :map, default: %{}

      timestamps(type: :utc_datetime_usec)
    end

    create index(:ai_drift_alerts, [:tenant_id, :system_id])
    create index(:ai_drift_alerts, [:status])
    create index(:ai_drift_alerts, [:severity])
    create index(:ai_drift_alerts, [:inserted_at])

    # Create audit trail table
    create table(:ai_drift_audit_trail, primary_key: false) do
      add :id, :uuid, primary_key: true, default: fragment("gen_random_uuid()")
      add :tenant_id, :string, null: false
      add :action, :string, null: false
      add :actor, :string, null: false
      add :resource_type, :string, null: false
      add :resource_id, :string, null: false
      add :changes, :map
      add :metadata, :map, default: %{}
      add :timestamp, :utc_datetime_usec, null: false

      # No timestamps macro, using custom timestamp field
    end

    create index(:ai_drift_audit_trail, [:tenant_id])
    create index(:ai_drift_audit_trail, [:timestamp])
    create index(:ai_drift_audit_trail, [:actor])
    create index(:ai_drift_audit_trail, [:resource_type, :resource_id])

    # Create governance table for lineage tracking
    create table(:ai_drift_lineage, primary_key: false) do
      add :id, :uuid, primary_key: true, default: fragment("gen_random_uuid()")
      add :system_id, :string, null: false
      add :tenant_id, :string, null: false
      add :parent_system_id, :string
      add :version, :string, null: false
      add :change_type, :string, null: false
      add :change_description, :text
      add :approved_by, :string
      add :approved_at, :utc_datetime_usec
      add :effective_from, :utc_datetime_usec, null: false
      add :effective_until, :utc_datetime_usec
      add :metadata, :map, default: %{}

      timestamps(type: :utc_datetime_usec)
    end

    create index(:ai_drift_lineage, [:tenant_id, :system_id])
    create index(:ai_drift_lineage, [:parent_system_id])
    create index(:ai_drift_lineage, [:effective_from])

    # Create function for automatic TTL enforcement
    execute """
    CREATE OR REPLACE FUNCTION enforce_ttl()
    RETURNS trigger AS $$
    BEGIN
      DELETE FROM ai_drift_events
      WHERE inserted_at < NOW() - INTERVAL '30 days';
      RETURN NEW;
    END;
    $$ LANGUAGE plpgsql;
    """, "DROP FUNCTION IF EXISTS enforce_ttl();"

    # Create trigger for TTL enforcement (runs daily)
    execute """
    CREATE TRIGGER enforce_ttl_trigger
    AFTER INSERT ON ai_drift_events
    FOR EACH STATEMENT
    EXECUTE FUNCTION enforce_ttl();
    """, "DROP TRIGGER IF EXISTS enforce_ttl_trigger ON ai_drift_events;"

    # Partitioning note: pg_partman extension requires separate installation
    # In production, install pg_partman for automatic partitioning
    # CREATE EXTENSION IF NOT EXISTS pg_partman;

    # Add comment documentation (each must be separate statement)
    execute "COMMENT ON TABLE ai_drift_events IS 'Main event storage for all AI system events with TTL policy'", ""
    execute "COMMENT ON TABLE ai_drift_baselines IS 'Computed baselines for drift detection'", ""
    execute "COMMENT ON TABLE ai_drift_detections IS 'Detected drift events with severity and metrics'", ""
    execute "COMMENT ON TABLE ai_drift_risk_scores IS 'Calculated risk scores for drift events'", ""
    execute "COMMENT ON TABLE ai_drift_alerts IS 'Generated alerts from drift detection'", ""
    execute "COMMENT ON TABLE ai_drift_audit_trail IS 'Complete audit trail for compliance'", ""
    execute "COMMENT ON TABLE ai_drift_lineage IS 'System lineage and change tracking for governance'", ""
  end

  def down do
    drop table(:ai_drift_lineage)
    drop table(:ai_drift_audit_trail)
    drop table(:ai_drift_alerts)
    drop table(:ai_drift_risk_scores)
    drop table(:ai_drift_detections)
    drop table(:ai_drift_baselines)

    execute "DROP TRIGGER IF EXISTS enforce_ttl_trigger ON ai_drift_events;"
    execute "DROP FUNCTION IF EXISTS enforce_ttl();"

    drop table(:ai_drift_events)
  end
end
