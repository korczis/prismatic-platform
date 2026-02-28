defmodule Prismatic.Repo.Migrations.CreateHrDecisionAuditRecords do
  use Ecto.Migration

  def change do
    create table(:hr_decision_audit_records, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :decision_id, :string, null: false
      add :decision_type, :string, null: false
      add :analysis_data, :map, null: false
      add :decision_data, :map, null: false
      add :compliance_status, :string, null: false
      add :bias_score, :float, null: false
      add :fairness_score, :float, null: false
      add :violations, {:array, :map}, default: []
      add :recommendations, {:array, :string}, default: []
      add :record_hash, :string, null: false
      add :signature, :string, null: false
      add :created_at, :utc_datetime_usec, null: false
      add :retention_date, :date, null: false

      timestamps(type: :utc_datetime_usec)
    end

    create unique_index(:hr_decision_audit_records, [:decision_id])
    create index(:hr_decision_audit_records, [:decision_type])
    create index(:hr_decision_audit_records, [:created_at])
    create index(:hr_decision_audit_records, [:compliance_status])
    create index(:hr_decision_audit_records, [:bias_score])
    create index(:hr_decision_audit_records, [:fairness_score])
    create index(:hr_decision_audit_records, [:retention_date])

    # Index for searching violations
    create index(:hr_decision_audit_records, [:violations], using: :gin)

    # Composite indexes for common queries
    create index(:hr_decision_audit_records, [:decision_type, :created_at])
    create index(:hr_decision_audit_records, [:compliance_status, :created_at])
  end
end