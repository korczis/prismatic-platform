defmodule Prismatic.Repo.Migrations.CreateCzechIsirProceedings do
  use Ecto.Migration

  def change do
    create table(:czech_isir_proceedings, primary_key: false) do
      add :id, :uuid, primary_key: true, default: fragment("gen_random_uuid()")

      add :investigation_id,
          references(:osint_investigations, type: :uuid, on_delete: :delete_all),
          null: false

      # Case identification
      add :case_number, :string, null: false
      add :court, :string, null: false
      add :file_reference, :string

      # Debtor information
      add :debtor_name, :string, null: false
      add :debtor_ico, :string
      add :debtor_address, :text
      # individual, legal_entity
      add :debtor_type, :string

      # Proceeding details
      # bankruptcy, restructuring, debt_relief, moratorium
      add :proceeding_type, :string, null: false
      add :filing_date, :date
      add :publication_date, :date
      # pending, active, concluded, dismissed
      add :status, :string
      # initial, administration, distribution, closing
      add :phase, :string

      # Administrator/trustee
      add :administrator_name, :string
      add :administrator_contact, :text

      # Financial details
      add :total_claims_amount, :decimal
      add :secured_claims_amount, :decimal
      add :unsecured_claims_amount, :decimal
      add :creditor_claims, {:array, :map}, default: []

      # Outcomes
      add :outcome, :string
      add :conclusion_date, :date
      add :distribution_percentage, :decimal

      # Documents and attachments
      add :documents, {:array, :map}, default: []

      # Raw data from ISIR
      add :raw_data, :map, default: %{}
      add :source_url, :string
      add :fetched_at, :utc_datetime_usec

      timestamps(type: :utc_datetime_usec)
    end

    create index(:czech_isir_proceedings, [:investigation_id])
    create index(:czech_isir_proceedings, [:case_number])
    create index(:czech_isir_proceedings, [:debtor_name])
    create index(:czech_isir_proceedings, [:debtor_ico])
    create index(:czech_isir_proceedings, [:proceeding_type])
    create index(:czech_isir_proceedings, [:status])
    create index(:czech_isir_proceedings, [:filing_date])
  end
end
