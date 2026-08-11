defmodule Prismatic.Repo.Migrations.AddDecisionCoreExtensions do
  @moduledoc """
  Extends the decision engine with:
  - Reconciliation persistence (dd_reconciliation_records)
  - Expected outcome on recommendations
  - Simulation summary on recommendations
  """

  use Ecto.Migration

  def change do
    # Reconciliation Records - persisted analysis of predicted vs actual
    create table(:dd_reconciliation_records, primary_key: false) do
      add(:id, :binary_id, primary_key: true, default: fragment("gen_random_uuid()"))

      add(
        :decision_case_id,
        references(:dd_decision_cases, type: :binary_id, on_delete: :delete_all),
        null: false
      )

      add(
        :outcome_record_id,
        references(:dd_outcome_records, type: :binary_id, on_delete: :delete_all),
        null: false
      )

      add(:verdict_alignment, :string, null: false)
      add(:score_delta, :float)
      add(:confidence_calibration, :string)
      add(:confidence_error, :float)

      add(:evidence_analysis, :map, default: %{})
      add(:diagnostics, {:array, :map}, default: [])
      add(:improvement_signals, {:array, :map}, default: [])

      timestamps(type: :utc_datetime_usec)
    end

    create(index(:dd_reconciliation_records, [:decision_case_id]))
    create(unique_index(:dd_reconciliation_records, [:outcome_record_id]))
    create(index(:dd_reconciliation_records, [:verdict_alignment]))

    # Add expected outcome and simulation summary to recommendations
    alter table(:dd_recommendations) do
      add(:expected_outcome, :map, default: %{})
      add(:simulation_summary, :map, default: %{})
      add(:scoring_version, :string)
    end
  end
end
