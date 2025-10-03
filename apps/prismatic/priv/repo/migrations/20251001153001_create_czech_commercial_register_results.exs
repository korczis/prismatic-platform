defmodule Prismatic.Repo.Migrations.CreateCzechCommercialRegisterResults do
  use Ecto.Migration

  def change do
    create table(:czech_commercial_register_results, primary_key: false) do
      add :id, :uuid, primary_key: true, default: fragment("gen_random_uuid()")

      add :investigation_id,
          references(:osint_investigations, type: :uuid, on_delete: :delete_all),
          null: false

      # Company identification
      add :company_name, :string, null: false
      # Czech company ID (IČO)
      add :ico, :string
      # Tax ID (DIČ)
      add :dic, :string
      add :legal_form, :string
      add :registration_date, :date
      add :registration_number, :string
      add :registration_court, :string

      # Company details
      add :registered_office, :text
      add :business_activities, :text
      add :share_capital, :decimal
      add :share_capital_paid, :decimal

      # Statutory body (executives, board members)
      add :statutory_body, :map, default: %{}

      # Shareholders/founders
      add :shareholders, :map, default: %{}

      # Document collection reference
      add :sbirka_listin_url, :string

      # Status
      # active, in_liquidation, dissolved, etc.
      add :status, :string
      add :liquidator, :map

      # Raw data from source
      add :raw_data, :map, default: %{}
      add :source_url, :string
      add :fetched_at, :utc_datetime_usec

      timestamps(type: :utc_datetime_usec)
    end

    create index(:czech_commercial_register_results, [:investigation_id])
    create index(:czech_commercial_register_results, [:ico])
    create index(:czech_commercial_register_results, [:company_name])
    create index(:czech_commercial_register_results, [:registration_date])
  end
end
