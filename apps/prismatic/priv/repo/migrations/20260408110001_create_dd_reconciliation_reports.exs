defmodule Prismatic.Repo.Migrations.CreateDdReconciliationReports do
  @moduledoc """
  Creates dd_reconciliation_reports table for persisting reconciliation analysis
  comparing decision envelopes against actual outcomes, enabling calibration
  tracking and continuous improvement.
  """

  use Ecto.Migration

  def change do
    create table(:dd_reconciliation_reports, primary_key: false) do
      add(:id, :binary_id, primary_key: true)

      add(:case_id, references(:dd_decision_cases, type: :binary_id, on_delete: :restrict),
        null: false
      )

      add(:outcome_id, references(:dd_outcome_records, type: :binary_id, on_delete: :restrict))
      add(:verdict_alignment, :string, null: false)
      add(:score_delta, :float, null: false)
      add(:confidence_calibration, :string, null: false)
      add(:confidence_error, :float, null: false)
      add(:evidence_analysis, :jsonb, default: "{}")
      add(:diagnostics, :jsonb, default: "[]")
      add(:improvement_signals, :jsonb, default: "[]")

      timestamps(type: :utc_datetime_usec)
    end

    create(index(:dd_reconciliation_reports, [:case_id]))
    create(index(:dd_reconciliation_reports, [:verdict_alignment]))
    create(index(:dd_reconciliation_reports, [:confidence_calibration]))
    create(index(:dd_reconciliation_reports, [:inserted_at]))
  end
end
