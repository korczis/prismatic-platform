defmodule Prismatic.Repo.Migrations.AddCerResultsTables do
  use Ecto.Migration

  def change do
    # CER Vetting Results - Supplier vetting persistence
    create table(:cer_vetting_results, primary_key: false) do
      add(:id, :string, primary_key: true)
      add(:ico, :string, null: false)
      add(:company_name, :string)
      add(:risk_score, :float, null: false)
      add(:risk_level, :string, null: false)
      add(:compliant, :boolean, null: false, default: true)
      add(:depth, :string, default: "standard")
      add(:beneficial_owners_count, :integer, default: 0)
      add(:legal_issues_count, :integer, default: 0)
      add(:findings, {:array, :map}, default: [])
      add(:sources_checked, {:array, :string}, default: [])
      add(:metadata, :map, default: %{})
      add(:vetted_at, :utc_datetime, null: false)

      timestamps()
    end

    create(index(:cer_vetting_results, [:ico]))
    create(index(:cer_vetting_results, [:vetted_at]))
    create(index(:cer_vetting_results, [:risk_level]))

    # CER Screening Results - Employee screening persistence
    create table(:cer_screening_results, primary_key: false) do
      add(:id, :string, primary_key: true)
      add(:name, :string, null: false)
      add(:birth_date, :date)
      add(:position, :string)
      add(:access_level, :string, default: "standard")
      add(:risk_score, :float, null: false)
      add(:risk_level, :string, null: false)
      add(:compliant, :boolean, null: false, default: true)
      add(:findings_count, :integer, default: 0)
      add(:findings, {:array, :map}, default: [])
      add(:sources_checked, {:array, :string}, default: [])
      add(:epistemic_score, :integer)
      add(:confidence_level, :float)
      add(:metadata, :map, default: %{})
      add(:screened_at, :utc_datetime, null: false)

      timestamps()
    end

    create(index(:cer_screening_results, [:name]))
    create(index(:cer_screening_results, [:screened_at]))
    create(index(:cer_screening_results, [:risk_level]))
  end
end
