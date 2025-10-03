defmodule Prismatic.Repo.Migrations.CreateCzechEnforcementProceedings do
  use Ecto.Migration

  def change do
    create table(:czech_enforcement_proceedings, primary_key: false) do
      add :id, :uuid, primary_key: true, default: fragment("gen_random_uuid()")

      add :investigation_id,
          references(:osint_investigations, type: :uuid, on_delete: :delete_all),
          null: false

      # Proceeding identification
      add :proceeding_number, :string, null: false
      add :executor_name, :string, null: false
      add :executor_office, :string
      add :executor_contact, :text

      # Parties
      add :creditor_name, :string, null: false
      add :creditor_ico, :string
      add :debtor_name, :string, null: false
      add :debtor_ico, :string
      add :debtor_address, :text

      # Financial details
      add :principal_amount, :decimal
      add :interest_amount, :decimal
      add :costs_amount, :decimal
      add :total_amount, :decimal
      add :currency, :string, default: "CZK"

      # Proceeding details
      # wage_garnishment, asset_seizure, real_estate_sale, bank_account_freeze
      add :enforcement_type, :string
      # initiated, active, suspended, concluded, dismissed
      add :status, :string, null: false
      add :date_started, :date
      add :date_concluded, :date

      # Enforcement measures
      add :measures_taken, {:array, :map}, default: []
      add :seized_assets, {:array, :map}, default: []
      # % of income being garnished
      add :garnishment_rate, :decimal

      # Based on
      # court judgment, payment order, etc.
      add :enforcement_title, :string
      # reference to court case
      add :title_reference, :string
      add :title_date, :date

      # Recovery
      add :amount_recovered, :decimal
      add :recovery_percentage, :decimal
      add :distribution_to_creditor, :decimal

      # Outcomes
      # fully_recovered, partially_recovered, unsuccessful, suspended
      add :outcome, :string
      add :outcome_reason, :text

      # Related proceedings
      add :related_proceedings, {:array, :string}, default: []

      # Raw data
      add :raw_data, :map, default: %{}
      add :source_url, :string
      add :fetched_at, :utc_datetime_usec

      timestamps(type: :utc_datetime_usec)
    end

    create index(:czech_enforcement_proceedings, [:investigation_id])
    create index(:czech_enforcement_proceedings, [:proceeding_number])
    create index(:czech_enforcement_proceedings, [:executor_name])
    create index(:czech_enforcement_proceedings, [:creditor_name])
    create index(:czech_enforcement_proceedings, [:debtor_name])
    create index(:czech_enforcement_proceedings, [:debtor_ico])
    create index(:czech_enforcement_proceedings, [:status])
    create index(:czech_enforcement_proceedings, [:date_started])
  end
end
