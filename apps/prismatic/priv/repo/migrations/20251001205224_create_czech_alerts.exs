defmodule Prismatic.Repo.Migrations.CreateCzechAlerts do
  use Ecto.Migration

  def up do
    create table(:czech_alerts, primary_key: false) do
      add :id, :uuid, primary_key: true, default: fragment("uuid_generate_v4()")

      add :investigation_id,
          references(:osint_investigations, type: :uuid, on_delete: :delete_all),
          null: false

      # Alert configuration
      add :alert_type, :string, null: false, size: 50
      add :alert_name, :string, null: false, size: 255
      add :description, :text

      # Alert conditions
      add :conditions, :map, null: false
      add :priority, :string, default: "normal", size: 20

      # Alert targets
      add :case_id, references(:czech_court_cases, type: :uuid, on_delete: :delete_all)
      add :entity_id, references(:czech_court_entities, type: :uuid, on_delete: :delete_all)
      add :court_id, references(:czech_courts, type: :uuid, on_delete: :delete_all)

      # Alert state
      add :is_active, :boolean, default: true
      add :is_fired, :boolean, default: false
      add :fired_at, :utc_datetime_usec
      add :fired_count, :integer, default: 0
      add :last_fired_at, :utc_datetime_usec

      # Alert result
      add :matched_data, :map
      add :result_message, :text

      # Notification settings
      add :notification_channels, :map, default: %{}
      add :notification_recipients, :map, default: %{}
      add :notified_at, :utc_datetime_usec

      # Scheduling
      add :check_frequency_minutes, :integer, default: 60
      add :last_checked_at, :utc_datetime_usec
      add :next_check_at, :utc_datetime_usec

      add :metadata, :map, default: %{}

      timestamps(type: :utc_datetime_usec)
    end

    # Create indexes
    create index(:czech_alerts, [:investigation_id])
    create index(:czech_alerts, [:alert_type])
    create index(:czech_alerts, [:is_active, :next_check_at], where: "is_active = true")
    create index(:czech_alerts, [:priority], where: "priority IN ('high', 'critical')")
    create index(:czech_alerts, [:case_id], where: "case_id IS NOT NULL")
    create index(:czech_alerts, [:entity_id], where: "entity_id IS NOT NULL")

    # Create constraints
    create constraint(:czech_alerts, :valid_alert_type,
             check:
               "alert_type IN ('new_case', 'case_update', 'document_filed', 'entity_mentioned', 'deadline', 'custom')"
           )

    create constraint(:czech_alerts, :valid_priority,
             check: "priority IN ('low', 'normal', 'high', 'critical')"
           )

    # Create update trigger
    execute """
    CREATE TRIGGER update_czech_alerts_updated_at
    BEFORE UPDATE ON czech_alerts
    FOR EACH ROW
    EXECUTE FUNCTION update_updated_at_column();
    """
  end

  def down do
    execute "DROP TRIGGER IF EXISTS update_czech_alerts_updated_at ON czech_alerts"

    drop constraint(:czech_alerts, :valid_priority)
    drop constraint(:czech_alerts, :valid_alert_type)

    drop table(:czech_alerts)
  end
end
