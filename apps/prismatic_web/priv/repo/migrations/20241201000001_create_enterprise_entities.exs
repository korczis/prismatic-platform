defmodule PrismaticWeb.Repo.Migrations.CreateEnterpriseEntities do
  @moduledoc false
  use Ecto.Migration

  def change do
    # Create custom enum types
    execute(
      "CREATE TYPE entity_type AS ENUM ('corporation', 'llc', 'partnership', 'sole_proprietorship', 'nonprofit', 'government')"
    )

    execute("CREATE TYPE entity_status AS ENUM ('active', 'inactive', 'suspended', 'dissolved')")
    execute("CREATE TYPE data_classification AS ENUM ('public', 'internal', 'confidential', 'restricted')")

    create_if_not_exists table(:enterprise_entities, primary_key: false) do
      add(:id, :binary_id, primary_key: true)
      add(:name, :string, null: false, size: 255)
      add(:legal_name, :string, size: 500)
      add(:entity_type, :entity_type, null: false)
      add(:industry_sector, :string, null: false)
      add(:business_description, :string)
      add(:registration_number, :string)
      add(:tax_id, :string)
      add(:website, :string)
      add(:email, :string)
      add(:phone, :string)
      add(:status, :entity_status, null: false, default: "active")

      # Location and jurisdiction
      add(:headquarters_address, :map)
      add(:jurisdiction, :string)
      add(:country_code, :string, size: 2)

      # Dates
      add(:founded_date, :date)
      add(:incorporated_date, :date)
      add(:fiscal_year_end, :string)

      # Size and scale indicators
      add(:employee_count, :integer)
      add(:annual_revenue, :decimal, precision: 15, scale: 2)
      add(:market_capitalization, :decimal, precision: 15, scale: 2)

      # Metadata
      add(:tags, {:array, :string}, default: [])
      add(:notes, :text)
      add(:risk_profile, :string)
      add(:compliance_status, :string)
      add(:data_classification, :data_classification, default: "internal")

      timestamps(type: :utc_datetime)
    end

    # Create indexes for performance
    create_if_not_exists(unique_index(:enterprise_entities, [:name]))
    create_if_not_exists(unique_index(:enterprise_entities, [:registration_number], where: "registration_number IS NOT NULL"))
    create_if_not_exists(unique_index(:enterprise_entities, [:tax_id], where: "tax_id IS NOT NULL"))
    create_if_not_exists(index(:enterprise_entities, [:entity_type]))
    create_if_not_exists(index(:enterprise_entities, [:industry_sector]))
    create_if_not_exists(index(:enterprise_entities, [:status]))
    create_if_not_exists(index(:enterprise_entities, [:country_code]))
    create_if_not_exists(index(:enterprise_entities, [:founded_date]))
    create_if_not_exists(index(:enterprise_entities, [:annual_revenue]))

    # GIN index for array and JSONB fields
    create_if_not_exists(index(:enterprise_entities, [:tags], using: :gin))
    create_if_not_exists(index(:enterprise_entities, [:headquarters_address], using: :gin))

    # Full-text search index
    execute(
      "CREATE INDEX enterprise_entities_search_idx ON enterprise_entities USING gin(to_tsvector('english', name || ' ' || coalesce(legal_name, '') || ' ' || coalesce(business_description, '')))"
    )
  end

  def down do
    drop(table(:enterprise_entities))
    execute("DROP TYPE IF EXISTS entity_type")
    execute("DROP TYPE IF EXISTS entity_status")
    execute("DROP TYPE IF EXISTS data_classification")
  end
end
