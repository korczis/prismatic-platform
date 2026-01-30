defmodule Sparkline.Repo.Migrations.CreateRiskMetrics do
  use Ecto.Migration

  def change do
    create table(:risk_metrics, primary_key: false) do
      add :id, :binary_id, primary_key: true

      add :workspace_id, references(:workspaces, type: :binary_id, on_delete: :delete_all),
        null: false

      add :domain, :string, null: false
      add :metric_type, :string, null: false
      add :timestamp, :utc_datetime_usec, null: false
      add :value, :float, null: false
      add :metadata, :map, default: %{}

      timestamps(type: :utc_datetime_usec)
    end

    # Indexes for fast time-series queries
    create index(:risk_metrics, [:workspace_id])
    create index(:risk_metrics, [:domain])
    create index(:risk_metrics, [:metric_type])
    create index(:risk_metrics, [:timestamp])
    create index(:risk_metrics, [:workspace_id, :domain])
    create index(:risk_metrics, [:workspace_id, :domain, :metric_type])
    create index(:risk_metrics, [:workspace_id, :domain, :metric_type, :timestamp])

    # Unique constraint to prevent duplicate metrics at the same timestamp
    create unique_index(:risk_metrics, [:workspace_id, :domain, :metric_type, :timestamp],
             name: :risk_metrics_unique_index
           )

    # Check constraints
    create constraint(:risk_metrics, :value_positive, check: "value >= 0.0")

    create constraint(:risk_metrics, :valid_metric_type,
             check: """
             metric_type IN (
               'overall_score',
               'network_security',
               'application_security',
               'patching_cadence',
               'dns_email_security',
               'threat_intelligence',
               'compliance',
               'cloud_security',
               'vulnerability_count',
               'open_ports',
               'exposed_services',
               'patch_age',
               'ioc_matches',
               'compliance_gaps'
             )
             """
           )
  end
end
