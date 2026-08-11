defmodule Prismatic.Repo.Migrations.CreateCompanyEntities do
  use Ecto.Migration

  def change do
    create table(:company_entities, primary_key: false) do
      add(:id, :binary_id, primary_key: true)

      add(:case_id, references(:investigation_cases, type: :binary_id, on_delete: :delete_all),
        null: false
      )

      add(:identifier, :string)
      add(:name, :string, null: false)
      add(:legal_form, :map)
      add(:address, :map)
      add(:establishment_date, :date)
      add(:termination_date, :date)
      add(:status, :string, null: false, default: "unknown")
      add(:dic, :string)
      add(:vat_payer, :boolean, default: false)
      add(:source, :string, null: false)
      add(:metadata, :map, default: "{}")

      timestamps(type: :utc_datetime)
    end

    # Performance indexes
    create(index(:company_entities, [:case_id]))
    create(index(:company_entities, [:identifier]))
    create(index(:company_entities, [:source]))
    create(index(:company_entities, [:status]))
    create(index(:company_entities, [:name]))

    # Unique constraint: same identifier from same source in same case
    create(
      unique_index(:company_entities, [:case_id, :identifier, :source],
        name: :company_entities_case_identifier_source_index
      )
    )

    # Composite indexes for common queries
    create(index(:company_entities, [:case_id, :status]))
    create(index(:company_entities, [:case_id, :source]))
  end
end
