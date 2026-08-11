defmodule Prismatic.Repo.Migrations.CreateDdDecisionEnvelopes do
  @moduledoc """
  Creates dd_decision_envelopes table for persisting sealed decision envelopes
  with full audit trail, telemetry, and uncertainty metadata.
  """

  use Ecto.Migration

  def change do
    create table(:dd_decision_envelopes, primary_key: false) do
      add(:id, :binary_id, primary_key: true)

      add(:case_id, references(:dd_decision_cases, type: :binary_id, on_delete: :restrict),
        null: false
      )

      add(:trace_id, :string, null: false)
      add(:subject_id, :string, null: false)
      add(:subject_type, :string, null: false)
      add(:verdict, :string, null: false)
      add(:risk_score, :float, null: false)
      add(:confidence, :float, null: false)
      add(:risk_level, :string, null: false)
      add(:reasons, :jsonb, default: "[]")
      add(:counter_evidence, :jsonb, default: "[]")
      add(:evidence_refs, {:array, :binary_id}, default: [])
      add(:uncertainty, :jsonb, default: "{}")
      add(:hypotheses, :jsonb, default: "[]")
      add(:explanation, :jsonb)
      add(:policy_version, :string, null: false)
      add(:pipeline_telemetry, :jsonb, default: "{}")

      timestamps(type: :utc_datetime_usec)
    end

    create(index(:dd_decision_envelopes, [:case_id]))
    create(unique_index(:dd_decision_envelopes, [:trace_id]))
    create(index(:dd_decision_envelopes, [:verdict]))
    create(index(:dd_decision_envelopes, [:inserted_at]))
  end
end
