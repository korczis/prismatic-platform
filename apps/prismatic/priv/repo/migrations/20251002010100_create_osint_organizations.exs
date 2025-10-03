defmodule Prismatic.Repo.Migrations.CreateOsintOrganizations do
  use Ecto.Migration

  def up do
    create table(:osint_organizations, primary_key: false) do
      add :id, :uuid, primary_key: true, default: fragment("uuid_generate_v4()")
      add :investigation_id, references(:osint_investigations, type: :uuid, on_delete: :delete_all)

      # Organization Type
      add :organization_type, :string, null: false, size: 50
      add :organization_subtype, :string, size: 50

      # Basic Information
      add :name, :string, null: false, size: 500
      add :name_normalized, :string, size: 500
      add :legal_name, :string, size: 500
      add :trade_name, :string, size: 500
      add :alternative_names, {:array, :string}, default: []
      add :acronym, :string, size: 50
      add :former_names, {:array, :map}, default: []

      # Czech Business Registration
      add :ico, :string, size: 20  # Identifikační číslo osoby
      add :dic, :string, size: 20  # Daňové identifikační číslo
      add :registration_number, :string, size: 100
      add :court_registration, :string, size: 200
      add :registration_date, :date
      add :dissolution_date, :date

      # Legal Structure
      add :legal_form, :string, size: 100
      add :legal_status, :string, size: 50
      add :business_sector, :string, size: 100
      add :nace_code, :string, size: 20  # EU industry classification
      add :business_activities, {:array, :string}, default: []

      # Political Party Specifics
      add :party_ideology, {:array, :string}, default: []
      add :party_position, :string, size: 50  # left/right/center
      add :founding_date, :date
      add :party_leader, :string, size: 200
      add :party_members_count, :integer
      add :parliamentary_seats, :integer
      add :regional_seats, :integer
      add :election_results, {:array, :map}, default: []

      # Company Specifics
      add :share_capital, :decimal, precision: 15, scale: 2
      add :share_capital_currency, :string, size: 3, default: "CZK"
      add :employee_count, :integer
      add :annual_revenue, :decimal, precision: 15, scale: 2
      add :annual_profit, :decimal, precision: 15, scale: 2
      add :assets_total, :decimal, precision: 15, scale: 2

      # Contact Information
      add :headquarters_address, :map, default: %{}
      add :mailing_address, :map, default: %{}
      add :registered_address, :map, default: %{}
      add :branch_offices, {:array, :map}, default: []
      add :primary_email, :string, size: 255
      add :emails, {:array, :string}, default: []
      add :primary_phone, :string, size: 50
      add :phones, {:array, :string}, default: []
      add :website, :string, size: 500
      add :websites, {:array, :string}, default: []

      # Leadership & Management
      add :ceo, :string, size: 200
      add :board_members, {:array, :map}, default: []
      add :supervisory_board, {:array, :map}, default: []
      add :statutory_representatives, {:array, :map}, default: []
      add :beneficial_owners, {:array, :map}, default: []
      add :shareholders, {:array, :map}, default: []

      # Corporate Structure
      add :parent_organization_id, references(:osint_organizations, type: :uuid)
      add :subsidiaries, {:array, :uuid}, default: []
      add :affiliated_organizations, {:array, :uuid}, default: []
      add :group_structure, :map, default: %{}

      # Business Relationships
      add :partners, {:array, :map}, default: []
      add :suppliers, {:array, :map}, default: []
      add :customers, {:array, :map}, default: []
      add :competitors, {:array, :string}, default: []

      # Financial Information
      add :bank_accounts, {:array, :map}, default: []
      add :financial_statements, {:array, :map}, default: []
      add :tax_records, {:array, :map}, default: []
      add :credit_rating, :string, size: 20
      add :financial_health_score, :decimal, precision: 3, scale: 2

      # Legal Issues
      add :court_cases_count, :integer, default: 0
      add :bankruptcy_proceedings, {:array, :map}, default: []
      add :enforcement_proceedings_count, :integer, default: 0
      add :isir_proceedings, {:array, :map}, default: []
      add :tax_violations, {:array, :map}, default: []
      add :regulatory_violations, {:array, :map}, default: []

      # Property & Assets
      add :real_estate_count, :integer, default: 0
      add :real_estate_value, :decimal, precision: 15, scale: 2
      add :owned_properties, {:array, :map}, default: []
      add :leased_properties, {:array, :map}, default: []
      add :intellectual_property, {:array, :map}, default: []
      add :vehicles, {:array, :map}, default: []

      # Public Contracts & Grants
      add :public_contracts, {:array, :map}, default: []
      add :public_contracts_total, :decimal, precision: 15, scale: 2
      add :eu_subsidies, {:array, :map}, default: []
      add :government_grants, {:array, :map}, default: []
      add :public_procurement_violations, {:array, :map}, default: []

      # Media & Public Presence
      add :social_media_profiles, :map, default: %{}
      add :media_mentions_count, :integer, default: 0
      add :press_releases, {:array, :map}, default: []
      add :controversies, {:array, :map}, default: []
      add :public_image_score, :decimal, precision: 3, scale: 2

      # Certifications & Compliance
      add :certifications, {:array, :map}, default: []
      add :licenses, {:array, :map}, default: []
      add :compliance_status, :string, size: 50
      add :audit_reports, {:array, :map}, default: []

      # Risk Assessment
      add :risk_level, :string, size: 20, default: "unknown"
      add :risk_factors, {:array, :string}, default: []
      add :sanctions, {:array, :map}, default: []
      add :red_flags, {:array, :map}, default: []
      add :aml_risk_score, :decimal, precision: 3, scale: 2
      add :corruption_risk_score, :decimal, precision: 3, scale: 2

      # Data Quality & Provenance
      add :confidence_score, :decimal, precision: 3, scale: 2
      add :verification_status, :string, size: 20, default: "unverified"
      add :data_sources, :map, default: %{}
      add :data_quality_score, :decimal, precision: 3, scale: 2
      add :last_verified_at, :utc_datetime_usec
      add :verified_by, :string, size: 100

      # Investigation Tracking
      add :investigation_status, :string, size: 50
      add :investigation_priority, :string, size: 20
      add :tags, {:array, :string}, default: []
      add :notes, :text
      add :internal_notes, :text

      # Activity Timeline
      add :first_seen_date, :date
      add :last_activity_date, :date
      add :profile_completeness, :integer, default: 0

      # Statistics
      add :employee_count_history, {:array, :map}, default: []
      add :revenue_history, {:array, :map}, default: []
      add :relationship_count, :integer, default: 0
      add :document_count, :integer, default: 0

      # Media & Documents
      add :logo_url, :string, size: 500
      add :photos, {:array, :string}, default: []
      add :documents, {:array, :map}, default: []

      # Raw Data Storage
      add :raw_data, :map, default: %{}
      add :metadata, :map, default: %{}
      add :attributes, :map, default: %{}

      timestamps(type: :utc_datetime_usec)
    end

    # Indexes
    create index(:osint_organizations, [:investigation_id])
    create index(:osint_organizations, [:organization_type])
    create index(:osint_organizations, [:ico], where: "ico IS NOT NULL", unique: true)
    create index(:osint_organizations, [:dic], where: "dic IS NOT NULL")
    create index(:osint_organizations, [:name_normalized])
    create index(:osint_organizations, [:legal_status])
    create index(:osint_organizations, [:verification_status])
    create index(:osint_organizations, [:risk_level])
    create index(:osint_organizations, [:parent_organization_id], where: "parent_organization_id IS NOT NULL")
    create index(:osint_organizations, [:registration_date])
    create index(:osint_organizations, [:founding_date])

    # Full-text search
    execute """
    CREATE INDEX idx_osint_organizations_fulltext ON osint_organizations
    USING GIN(to_tsvector('simple',
      coalesce(name, '') || ' ' ||
      coalesce(legal_name, '') || ' ' ||
      coalesce(ico, '') || ' ' ||
      coalesce(dic, '') || ' ' ||
      coalesce(business_sector, '')
    ))
    """

    # Trigram for fuzzy matching
    execute """
    CREATE INDEX idx_osint_organizations_name_trigram ON osint_organizations
    USING GIN(name gin_trgm_ops)
    """

    # GIN indexes for JSONB
    create index(:osint_organizations, [:social_media_profiles], using: :gin)
    create index(:osint_organizations, [:business_activities], using: :gin)
    create index(:osint_organizations, [:data_sources], using: :gin)
    create index(:osint_organizations, [:tags], using: :gin)

    # Constraints
    create constraint(:osint_organizations, :valid_organization_type,
             check: "organization_type IN ('political_party', 'company', 'ngo', 'government', 'association', 'foundation', 'cooperative', 'other')"
           )

    create constraint(:osint_organizations, :valid_legal_status,
             check: "legal_status IN ('active', 'inactive', 'liquidation', 'bankruptcy', 'dissolved', 'suspended')"
           )

    create constraint(:osint_organizations, :valid_risk_level,
             check: "risk_level IN ('low', 'medium', 'high', 'critical', 'unknown')"
           )

    create constraint(:osint_organizations, :valid_verification_status,
             check: "verification_status IN ('verified', 'unverified', 'disputed', 'pending')"
           )

    # Update trigger
    execute """
    CREATE TRIGGER update_osint_organizations_updated_at
    BEFORE UPDATE ON osint_organizations
    FOR EACH ROW
    EXECUTE FUNCTION update_updated_at_column();
    """
  end

  def down do
    execute "DROP TRIGGER IF EXISTS update_osint_organizations_updated_at ON osint_organizations"
    execute "DROP INDEX IF EXISTS idx_osint_organizations_fulltext"
    execute "DROP INDEX IF EXISTS idx_osint_organizations_name_trigram"

    drop constraint(:osint_organizations, :valid_verification_status)
    drop constraint(:osint_organizations, :valid_risk_level)
    drop constraint(:osint_organizations, :valid_legal_status)
    drop constraint(:osint_organizations, :valid_organization_type)

    drop table(:osint_organizations)
  end
end
