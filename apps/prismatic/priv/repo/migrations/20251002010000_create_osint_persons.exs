defmodule Prismatic.Repo.Migrations.CreateOsintPersons do
  use Ecto.Migration

  def up do
    create table(:osint_persons, primary_key: false) do
      add :id, :uuid, primary_key: true, default: fragment("uuid_generate_v4()")
      # Temporarily commented out - will be fixed by comprehensive migration
      # add :investigation_id, references(:osint_investigations, type: :uuid, on_delete: :delete_all)

      # Basic Demographics
      add :first_name, :string, null: false, size: 100
      add :middle_name, :string, size: 100
      add :last_name, :string, null: false, size: 100
      add :full_name, :string, null: false, size: 300
      add :full_name_normalized, :string, size: 300
      add :nicknames, {:array, :string}, default: []
      add :aliases, {:array, :string}, default: []
      add :maiden_name, :string, size: 100

      # Birth Information
      add :birth_date, :date
      add :birth_place, :string, size: 200
      add :birth_country, :string, size: 2, default: "CZ"
      add :birth_number, :string, size: 20  # Rodné číslo
      add :age, :integer

      # Personal Identifiers
      add :passport_number, :string, size: 20
      add :id_card_number, :string, size: 20
      add :drivers_license, :string, size: 20
      add :social_security_number, :string, size: 20

      # Demographics
      add :gender, :string, size: 20
      add :nationality, :string, size: 50, default: "Czech"
      add :citizenships, {:array, :string}, default: []
      add :marital_status, :string, size: 20
      add :education_level, :string, size: 50

      # Contact Information
      add :primary_email, :string, size: 255
      add :emails, {:array, :string}, default: []
      add :primary_phone, :string, size: 50
      add :phones, {:array, :string}, default: []
      add :primary_address, :map, default: %{}
      add :addresses, {:array, :map}, default: []

      # Political Information
      add :political_party, :string, size: 100
      add :political_parties_history, {:array, :map}, default: []
      add :political_positions, {:array, :map}, default: []
      add :political_affiliations, :map, default: %{}
      add :political_ideology, {:array, :string}, default: []

      # Professional Information
      add :occupation, :string, size: 200
      add :employer, :string, size: 200
      add :job_title, :string, size: 200
      add :employment_history, {:array, :map}, default: []
      add :professional_licenses, {:array, :map}, default: []
      add :professional_memberships, {:array, :map}, default: []

      # Business Connections
      add :ico_numbers, {:array, :string}, default: []  # Company IDs where person is involved
      add :company_positions, {:array, :map}, default: []  # Director, shareholder, etc.
      add :business_interests, :map, default: %{}

      # Social Media Profiles
      add :facebook_profile, :string, size: 500
      add :twitter_handle, :string, size: 100
      add :linkedin_profile, :string, size: 500
      add :instagram_handle, :string, size: 100
      add :youtube_channel, :string, size: 500
      add :social_media_profiles, :map, default: %{}

      # Media Presence
      add :wikipedia_url, :string, size: 500
      add :personal_website, :string, size: 500
      add :blog_url, :string, size: 500
      add :media_mentions_count, :integer, default: 0
      add :public_statements_count, :integer, default: 0

      # Legal & Court Information
      add :court_cases_count, :integer, default: 0
      add :criminal_record, :boolean, default: false
      add :bankruptcy_proceedings, {:array, :map}, default: []
      add :enforcement_proceedings_count, :integer, default: 0
      add :legal_status, :string, size: 50

      # Property & Assets
      add :property_count, :integer, default: 0
      add :estimated_wealth, :decimal, precision: 15, scale: 2
      add :wealth_sources, {:array, :string}, default: []
      add :luxury_assets, {:array, :map}, default: []

      # Relationships
      add :family_members, {:array, :map}, default: []
      add :known_associates, {:array, :uuid}, default: []
      add :relationship_count, :integer, default: 0

      # Risk Assessment
      add :risk_level, :string, size: 20, default: "unknown"
      add :risk_factors, {:array, :string}, default: []
      add :red_flags, {:array, :map}, default: []
      add :compliance_status, :string, size: 50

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

      # Timeline
      add :first_seen_date, :date
      add :last_activity_date, :date
      add :profile_completeness, :integer, default: 0

      # Photo & Media
      add :photo_url, :string, size: 500
      add :photo_urls, {:array, :string}, default: []
      add :video_urls, {:array, :string}, default: []

      # Raw Data Storage
      add :raw_data, :map, default: %{}
      add :metadata, :map, default: %{}
      add :attributes, :map, default: %{}

      timestamps(type: :utc_datetime_usec)
    end

    # Indexes for performance
    # Temporarily commented out - will be fixed by comprehensive migration
    # create index(:osint_persons, [:investigation_id])
    create index(:osint_persons, [:full_name_normalized])
    create index(:osint_persons, [:birth_number], where: "birth_number IS NOT NULL", unique: true)
    create index(:osint_persons, [:political_party])
    create index(:osint_persons, [:verification_status])
    create index(:osint_persons, [:risk_level])
    create index(:osint_persons, [:investigation_status])
    create index(:osint_persons, [:birth_date])

    # Full-text search on names and identifiers
    execute """
    CREATE INDEX idx_osint_persons_fulltext ON osint_persons
    USING GIN(to_tsvector('simple',
      coalesce(full_name, '') || ' ' ||
      coalesce(first_name, '') || ' ' ||
      coalesce(last_name, '') || ' ' ||
      coalesce(birth_number, '') || ' ' ||
      coalesce(political_party, '') || ' ' ||
      coalesce(occupation, '')
    ))
    """

    # Trigram index for fuzzy name matching
    execute """
    CREATE INDEX idx_osint_persons_name_trigram ON osint_persons
    USING GIN(full_name gin_trgm_ops)
    """

    # GIN indexes for array and JSONB fields
    create index(:osint_persons, [:tags], using: :gin)
    create index(:osint_persons, [:political_affiliations], using: :gin)
    create index(:osint_persons, [:business_interests], using: :gin)
    create index(:osint_persons, [:social_media_profiles], using: :gin)
    create index(:osint_persons, [:data_sources], using: :gin)
    create index(:osint_persons, [:ico_numbers], using: :gin)

    # Constraints
    create constraint(:osint_persons, :valid_gender,
             check: "gender IN ('male', 'female', 'other', 'unknown')"
           )

    create constraint(:osint_persons, :valid_marital_status,
             check: "marital_status IN ('single', 'married', 'divorced', 'widowed', 'unknown')"
           )

    create constraint(:osint_persons, :valid_risk_level,
             check: "risk_level IN ('low', 'medium', 'high', 'critical', 'unknown')"
           )

    create constraint(:osint_persons, :valid_verification_status,
             check: "verification_status IN ('verified', 'unverified', 'disputed', 'pending')"
           )

    create constraint(:osint_persons, :valid_investigation_priority,
             check: "investigation_priority IN ('low', 'medium', 'high', 'urgent')"
           )

    # Update trigger
    execute """
    CREATE TRIGGER update_osint_persons_updated_at
    BEFORE UPDATE ON osint_persons
    FOR EACH ROW
    EXECUTE FUNCTION update_updated_at_column();
    """
  end

  def down do
    execute "DROP TRIGGER IF EXISTS update_osint_persons_updated_at ON osint_persons"
    execute "DROP INDEX IF EXISTS idx_osint_persons_fulltext"
    execute "DROP INDEX IF EXISTS idx_osint_persons_name_trigram"

    drop constraint(:osint_persons, :valid_investigation_priority)
    drop constraint(:osint_persons, :valid_verification_status)
    drop constraint(:osint_persons, :valid_risk_level)
    drop constraint(:osint_persons, :valid_marital_status)
    drop constraint(:osint_persons, :valid_gender)

    drop table(:osint_persons)
  end
end
