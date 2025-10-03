defmodule Prismatic.Repo.Migrations.CreateCzechCourtCases do
  use Ecto.Migration

  def change do
    create table(:czech_court_cases, primary_key: false) do
      add :id, :uuid, primary_key: true, default: fragment("gen_random_uuid()")

      add :investigation_id,
          references(:osint_investigations, type: :uuid, on_delete: :delete_all),
          null: false

      # Case identification
      add :case_number, :string, null: false
      add :court_name, :string, null: false
      add :file_reference, :string
      # senát
      add :senate, :string

      # Case type and classification
      # civil, commercial, administrative, criminal
      add :case_type, :string, null: false
      # náhrada škody, obchodní spor, pracovněprávní, etc.
      add :proceeding_type, :string
      # občanské právo, obchodní právo, pracovní právo, etc.
      add :legal_area, :string

      # Dates
      add :filing_date, :date
      add :first_hearing_date, :date
      add :last_hearing_date, :date
      add :decision_date, :date

      # Parties
      add :plaintiff, :string
      add :defendant, :string
      # all parties with roles
      add :parties, {:array, :map}, default: []

      # Subject matter
      add :subject, :text
      add :claim_amount, :decimal
      add :currency, :string, default: "CZK"

      # Status and outcome
      # pending, decided, appealed, concluded
      add :status, :string
      # granted, partially_granted, dismissed, withdrawn
      add :outcome, :string
      add :decision_summary, :text

      # Appeals
      add :appeal_filed, :boolean, default: false
      add :appeal_court, :string
      add :appeal_outcome, :string

      # Judgments and rulings
      add :judgments, {:array, :map}, default: []

      # Related cases
      add :related_cases, {:array, :string}, default: []

      # Raw data
      add :raw_data, :map, default: %{}
      add :source_url, :string
      add :fetched_at, :utc_datetime_usec

      timestamps(type: :utc_datetime_usec)
    end

    create index(:czech_court_cases, [:investigation_id])
    create index(:czech_court_cases, [:case_number])
    create index(:czech_court_cases, [:court_name])
    create index(:czech_court_cases, [:case_type])
    create index(:czech_court_cases, [:filing_date])
    create index(:czech_court_cases, [:plaintiff])
    create index(:czech_court_cases, [:defendant])
    create index(:czech_court_cases, [:status])
  end
end
