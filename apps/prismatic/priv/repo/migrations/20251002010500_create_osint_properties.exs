defmodule Prismatic.Repo.Migrations.CreateOsintProperties do
  use Ecto.Migration

  def up do
    create table(:osint_properties, primary_key: false) do
      add :id, :uuid, primary_key: true, default: fragment("uuid_generate_v4()")
      add :investigation_id, references(:osint_investigations, type: :uuid, on_delete: :delete_all)

      # Property Classification
      add :property_type, :string, null: false, size: 50
      add :property_category, :string, null: false, size: 50
      add :property_subcategory, :string, size: 50
      add :asset_class, :string, size: 50

      # Basic Information
      add :title, :string, null: false, size: 500
      add :description, :text
      add :property_name, :string, size: 500

      # Real Estate - Cadastral Information (Czech ČÚZK)
      add :cadastral_territory, :string, size: 200
      add :cadastral_number, :string, size: 100
      add :land_registry_number, :string, size: 100
      add :parcel_number, :string, size: 100
      add :building_number, :string, size: 50
      add :building_type_code, :string, size: 20
      add :lv_number, :string, size: 100  # List vlastnictví (ownership list)

      # Location
      add :address, :map, default: %{}
      add :street, :string, size: 200
      add :street_number, :string, size: 20
      add :city, :string, size: 100
      add :district, :string, size: 100
      add :region, :string, size: 100
      add :postal_code, :string, size: 20
      add :country, :string, size: 2, default: "CZ"
      add :coordinates, :geometry  # PostGIS point
      add :polygon, :geometry  # PostGIS polygon for land parcels
      add :location_details, :map, default: %{}

      # Real Estate Details
      add :land_area_sqm, :decimal, precision: 12, scale: 2
      add :built_area_sqm, :decimal, precision: 10, scale: 2
      add :usable_area_sqm, :decimal, precision: 10, scale: 2
      add :floor_area_sqm, :decimal, precision: 10, scale: 2
      add :land_type, :string, size: 100
      add :building_purpose, :string, size: 100
      add :construction_year, :integer
      add :reconstruction_year, :integer
      add :floors_count, :integer
      add :floor_number, :integer
      add :rooms_count, :integer
      add :bedrooms_count, :integer
      add :bathrooms_count, :integer

      # Property Features
      add :features, {:array, :string}, default: []
      add :amenities, {:array, :string}, default: []
      add :utilities, :map, default: %{}
      add :condition, :string, size: 50
      add :energy_rating, :string, size: 10
      add :heating_type, :string, size: 100

      # Ownership Information
      add :owner_type, :string, size: 50
      add :owner_id, :uuid  # References osint_persons or osint_organizations
      add :ownership_type, :string, size: 100
      add :ownership_share, :decimal, precision: 5, scale: 2
      add :co_owners, {:array, :map}, default: []
      add :ownership_start_date, :date
      add :ownership_end_date, :date
      add :ownership_history, {:array, :map}, default: []

      # Legal Status
      add :legal_status, :string, size: 50
      add :encumbrances, {:array, :map}, default: []
      add :mortgages, {:array, :map}, default: []
      add :liens, {:array, :map}, default: []
      add :easements, {:array, :map}, default: []
      add :restrictions, {:array, :map}, default: []

      # Valuation
      add :market_value, :decimal, precision: 15, scale: 2
      add :assessed_value, :decimal, precision: 15, scale: 2
      add :tax_value, :decimal, precision: 15, scale: 2
      add :purchase_price, :decimal, precision: 15, scale: 2
      add :currency, :string, size: 3, default: "CZK"
      add :valuation_date, :date
      add :valuation_method, :string, size: 100
      add :price_per_sqm, :decimal, precision: 10, scale: 2
      add :valuation_history, {:array, :map}, default: []

      # Movable Property Details (Vehicles, etc.)
      add :vehicle_type, :string, size: 50
      add :make, :string, size: 100
      add :model, :string, size: 100
      add :year, :integer
      add :vin, :string, size: 50
      add :registration_number, :string, size: 50
      add :color, :string, size: 50
      add :engine_type, :string, size: 50
      add :engine_capacity_cc, :integer
      add :mileage_km, :integer

      # Financial Instruments
      add :instrument_type, :string, size: 100
      add :issuer, :string, size: 200
      add :isin, :string, size: 20
      add :ticker_symbol, :string, size: 20
      add :quantity, :decimal, precision: 15, scale: 4
      add :unit_value, :decimal, precision: 15, scale: 4
      add :total_value, :decimal, precision: 15, scale: 2
      add :acquisition_date, :date
      add :maturity_date, :date

      # Intellectual Property
      add :ip_type, :string, size: 50
      add :registration_number_ip, :string, size: 100
      add :registration_authority, :string, size: 200
      add :registration_date, :date
      add :expiration_date, :date
      add :ip_status, :string, size: 50
      add :protected_territories, {:array, :string}, default: []

      # Business Assets
      add :asset_description, :text
      add :asset_identifier, :string, size: 200
      add :business_value, :decimal, precision: 15, scale: 2
      add :depreciation_rate, :decimal, precision: 5, scale: 2
      add :depreciated_value, :decimal, precision: 15, scale: 2

      # Transaction History
      add :acquisition_method, :string, size: 100
      add :acquisition_date_property, :date
      add :acquisition_price, :decimal, precision: 15, scale: 2
      add :transaction_type, :string, size: 50
      add :last_transaction_date, :date
      add :last_transaction_price, :decimal, precision: 15, scale: 2
      add :transaction_history, {:array, :map}, default: []

      # Usage and Income
      add :usage_type, :string, size: 100
      add :is_rented, :boolean, default: false
      add :rental_income_monthly, :decimal, precision: 12, scale: 2
      add :rental_agreements, {:array, :map}, default: []
      add :business_use, :boolean, default: false
      add :commercial_activities, {:array, :string}, default: []

      # Tax and Financial
      add :property_tax_annual, :decimal, precision: 12, scale: 2
      add :insurance_value, :decimal, precision: 15, scale: 2
      add :insurance_policy, :string, size: 200
      add :maintenance_costs_annual, :decimal, precision: 12, scale: 2
      add :operating_costs, :map, default: %{}

      # Risk Assessment
      add :risk_level, :string, size: 20
      add :risk_factors, {:array, :string}, default: []
      add :suspicious_indicators, {:array, :map}, default: []
      add :aml_risk_score, :decimal, precision: 3, scale: 2

      # Investigation Context
      add :acquisition_circumstances, :text
      add :ownership_structure_complexity, :integer
      add :related_persons, {:array, :uuid}, default: []
      add :related_organizations, {:array, :uuid}, default: []
      add :related_properties, {:array, :uuid}, default: []
      add :beneficial_owners, {:array, :map}, default: []

      # Legal Issues
      add :court_cases, {:array, :map}, default: []
      add :enforcement_proceedings, {:array, :map}, default: []
      add :bankruptcy_proceedings, {:array, :map}, default: []
      add :disputes, {:array, :map}, default: []

      # Data Sources
      add :source_type, :string, size: 50
      add :source_name, :string, size: 200
      add :source_url, :string, size: 1000
      add :data_sources, :map, default: %{}
      add :cuzk_data, :map, default: %{}  # Czech cadastral office data
      add :external_data, :map, default: %{}

      # Verification
      add :verification_status, :string, size: 20, default: "unverified"
      add :verified_date, :date
      add :verified_by, :string, size: 100
      add :confidence_score, :decimal, precision: 3, scale: 2
      add :data_quality_score, :decimal, precision: 3, scale: 2

      # Investigation Metadata
      add :investigation_status, :string, size: 50
      add :investigation_priority, :string, size: 20
      add :requires_followup, :boolean, default: false
      add :tags, {:array, :string}, default: []
      add :notes, :text
      add :internal_notes, :text

      # Media and Documents
      add :photos, {:array, :string}, default: []
      add :documents, {:array, :uuid}, default: []
      add :cadastral_maps, {:array, :string}, default: []
      add :floor_plans, {:array, :string}, default: []

      # Timeline
      add :first_seen_date, :date
      add :last_updated_date, :date

      # Raw Data
      add :raw_data, :map, default: %{}
      add :metadata, :map, default: %{}
      add :attributes, :map, default: %{}

      timestamps(type: :utc_datetime_usec)
    end

    # Indexes
    create index(:osint_properties, [:investigation_id])
    create index(:osint_properties, [:property_type])
    create index(:osint_properties, [:property_category])
    create index(:osint_properties, [:owner_id], where: "owner_id IS NOT NULL")
    create index(:osint_properties, [:cadastral_number], where: "cadastral_number IS NOT NULL")
    create index(:osint_properties, [:lv_number], where: "lv_number IS NOT NULL")
    create index(:osint_properties, [:vin], where: "vin IS NOT NULL", unique: true)
    create index(:osint_properties, [:registration_number], where: "registration_number IS NOT NULL")
    create index(:osint_properties, [:isin], where: "isin IS NOT NULL")
    create index(:osint_properties, [:verification_status])
    create index(:osint_properties, [:legal_status])
    create index(:osint_properties, [:city])
    create index(:osint_properties, [:cadastral_territory])

    # Composite indexes
    create index(:osint_properties, [:investigation_id, :property_type])
    create index(:osint_properties, [:property_category, :market_value])
    create index(:osint_properties, [:owner_id, :property_type])

    # Spatial indexes
    execute "CREATE INDEX idx_osint_properties_coordinates ON osint_properties USING GIST(coordinates) WHERE coordinates IS NOT NULL"
    execute "CREATE INDEX idx_osint_properties_polygon ON osint_properties USING GIST(polygon) WHERE polygon IS NOT NULL"

    # Array indexes
    create index(:osint_properties, [:related_persons], using: :gin)
    create index(:osint_properties, [:related_organizations], using: :gin)
    create index(:osint_properties, [:tags], using: :gin)
    create index(:osint_properties, [:features], using: :gin)

    # Full-text search
    execute """
    CREATE INDEX idx_osint_properties_fulltext ON osint_properties
    USING GIN(to_tsvector('simple',
      coalesce(title, '') || ' ' ||
      coalesce(description, '') || ' ' ||
      coalesce(cadastral_number, '') || ' ' ||
      coalesce(street, '') || ' ' ||
      coalesce(city, '') || ' ' ||
      coalesce(registration_number, '')
    ))
    """

    # GIN indexes for JSONB
    create index(:osint_properties, [:cuzk_data], using: :gin)
    create index(:osint_properties, [:data_sources], using: :gin)
    create index(:osint_properties, [:metadata], using: :gin)

    # Constraints
    create constraint(:osint_properties, :valid_property_type,
             check: "property_type IN ('real_estate', 'vehicle', 'financial_instrument', 'intellectual_property', 'business_asset', 'luxury_item', 'other')"
           )

    create constraint(:osint_properties, :valid_property_category,
             check: "property_category IN ('land', 'building', 'apartment', 'house', 'commercial', 'industrial', 'agricultural', 'car', 'motorcycle', 'boat', 'aircraft', 'stock', 'bond', 'fund', 'patent', 'trademark', 'copyright', 'other')"
           )

    create constraint(:osint_properties, :valid_legal_status,
             check: "legal_status IN ('clear', 'encumbered', 'disputed', 'foreclosure', 'seized', 'unknown')"
           )

    create constraint(:osint_properties, :valid_verification_status,
             check: "verification_status IN ('verified', 'unverified', 'disputed', 'pending')"
           )

    create constraint(:osint_properties, :valid_risk_level,
             check: "risk_level IN ('low', 'medium', 'high', 'critical', 'unknown')"
           )

    create constraint(:osint_properties, :valid_ownership_type,
             check: "ownership_type IN ('sole', 'joint', 'community', 'trust', 'corporate', 'cooperative', 'other')"
           )

    # Update trigger
    execute """
    CREATE TRIGGER update_osint_properties_updated_at
    BEFORE UPDATE ON osint_properties
    FOR EACH ROW
    EXECUTE FUNCTION update_updated_at_column();
    """
  end

  def down do
    execute "DROP TRIGGER IF EXISTS update_osint_properties_updated_at ON osint_properties"
    execute "DROP INDEX IF EXISTS idx_osint_properties_fulltext"
    execute "DROP INDEX IF EXISTS idx_osint_properties_coordinates"
    execute "DROP INDEX IF EXISTS idx_osint_properties_polygon"

    drop constraint(:osint_properties, :valid_ownership_type)
    drop constraint(:osint_properties, :valid_risk_level)
    drop constraint(:osint_properties, :valid_verification_status)
    drop constraint(:osint_properties, :valid_legal_status)
    drop constraint(:osint_properties, :valid_property_category)
    drop constraint(:osint_properties, :valid_property_type)

    drop table(:osint_properties)
  end
end
