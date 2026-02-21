defmodule AppAiDrift.Repo.Migrations.AddAiDriftWebhookDeliveriesAndDecisions do
  use Ecto.Migration

  def change do
    # Create webhook deliveries table
    create_if_not_exists table(:ai_drift_webhook_deliveries, primary_key: false) do
      add :id, :uuid, primary_key: true, default: fragment("gen_random_uuid()")
      add :webhook_url, :string, null: false
      add :payload, :map, null: false
      add :status, :string, null: false  # sent, failed, retrying
      add :response_code, :integer
      add :attempts, :integer, default: 0, null: false
      add :last_error, :text
      add :delivered_at, :utc_datetime_usec
      add :retry_after, :utc_datetime_usec

      timestamps(type: :utc_datetime_usec)
    end

    create_if_not_exists index(:ai_drift_webhook_deliveries, [:status])
    create_if_not_exists index(:ai_drift_webhook_deliveries, [:webhook_url])
    create_if_not_exists index(:ai_drift_webhook_deliveries, [:inserted_at])
    create_if_not_exists index(:ai_drift_webhook_deliveries, [:retry_after])

    # Add missing columns to existing ai_drift_decisions table
    # The table already exists from 20260131190000_create_governance_tables.exs
    # We need to add decision_id, system_id, tenant_id, and recorded_at columns
    alter table(:ai_drift_decisions) do
      add_if_not_exists :decision_id, :string
      add_if_not_exists :system_id, :string
      add_if_not_exists :tenant_id, :string
      add_if_not_exists :recorded_at, :utc_datetime_usec
    end

    # Create indexes for the new columns
    create_if_not_exists index(:ai_drift_decisions, [:decision_id])
    create_if_not_exists index(:ai_drift_decisions, [:system_id])
    create_if_not_exists index(:ai_drift_decisions, [:tenant_id])
    create_if_not_exists index(:ai_drift_decisions, [:recorded_at])

    # Add comments
    execute "COMMENT ON TABLE ai_drift_webhook_deliveries IS 'Tracks webhook delivery attempts with retry logic'", ""
    execute "COMMENT ON TABLE ai_drift_decisions IS 'Stores AI system decisions for governance tracking'", ""
  end

  def down do
    # Remove added columns
    alter table(:ai_drift_decisions) do
      remove_if_exists :decision_id, :string
      remove_if_exists :system_id, :string
      remove_if_exists :tenant_id, :string
      remove_if_exists :recorded_at, :utc_datetime_usec
    end

    drop_if_exists table(:ai_drift_webhook_deliveries)
  end
end
