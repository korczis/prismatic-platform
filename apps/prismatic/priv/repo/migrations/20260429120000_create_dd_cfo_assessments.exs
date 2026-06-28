defmodule Prismatic.Repo.Migrations.CreateDdCfoAssessments do
  use Ecto.Migration

  def change do
    create table(:dd_cfo_assessments, primary_key: false) do
      add(:id, :uuid, primary_key: true)
      add(:case_id, :uuid, null: true)
      add(:company_name, :string, null: false)
      add(:domain, :string)
      add(:notes, :text)
      add(:status, :string, null: false, default: "pending")
      add(:envelope_snapshot, :map, default: %{})
      add(:executive_summary, :text)
      add(:cfo_recommendation, :text)
      add(:cfo_severity_level, :string)
      add(:overall_score, :float)
      add(:confidence, :float)
      add(:error, :text)
      add(:started_at, :utc_datetime_usec)
      add(:completed_at, :utc_datetime_usec)

      timestamps(type: :utc_datetime_usec)
    end

    create(index(:dd_cfo_assessments, [:case_id]))
    create(index(:dd_cfo_assessments, [:status]))
    create(index(:dd_cfo_assessments, [:inserted_at]))
  end
end
