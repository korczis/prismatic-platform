defmodule Prismatic.Repo.Migrations.CreateCzechCourtEntities do
  use Ecto.Migration

  def up do
    create table(:czech_court_entities, primary_key: false) do
      add :id, :uuid, primary_key: true, default: fragment("uuid_generate_v4()")

      add :investigation_id,
          references(:osint_investigations, type: :uuid, on_delete: :delete_all)

      # Entity identification
      add :entity_type, :string, null: false, size: 50
      add :entity_subtype, :string, size: 50

      # Names
      add :primary_name, :string, null: false, size: 500
      add :alternative_names, :map, default: %{}
      add :name_normalized, :string, size: 500

      # Person-specific fields
      add :first_name, :string, size: 100
      add :middle_name, :string, size: 100
      add :last_name, :string, size: 100
      add :birth_date, :date
      add :birth_number, :string, size: 20
      add :nationality, :string, size: 50

      # Company-specific fields
      add :ico, :string, size: 20
      add :dic, :string, size: 20
      add :company_registration, :string, size: 100
      add :legal_form, :string, size: 100

      # Contact and location
      add :address, :map, default: %{}
      add :city, :string, size: 100
      add :postal_code, :string, size: 20
      add :country, :string, default: "CZ", size: 50
      add :email, :string, size: 255
      add :phone, :string, size: 50

      # Roles and attributes
      add :roles, :map, default: %{}
      add :attributes, :map, default: %{}

      # Verification and confidence
      add :verification_status, :string, default: "unverified", size: 20
      add :confidence_score, :decimal, precision: 3, scale: 2
      add :data_sources, :map, default: %{}

      # Statistics
      add :case_count, :integer, default: 0
      add :document_count, :integer, default: 0
      add :relationship_count, :integer, default: 0
      add :first_seen_date, :date
      add :last_seen_date, :date

      # Entity consolidation
      add :is_consolidated, :boolean, default: false
      add :consolidated_from, {:array, :uuid}
      add :master_entity_id, references(:czech_court_entities, type: :uuid)

      # Raw data
      add :raw_data, :map, default: %{}
      add :metadata, :map, default: %{}

      timestamps(type: :utc_datetime_usec)
    end

    # Create indexes
    create index(:czech_court_entities, [:investigation_id])
    create index(:czech_court_entities, [:entity_type])
    create index(:czech_court_entities, [:ico], where: "ico IS NOT NULL")
    create index(:czech_court_entities, [:birth_number], where: "birth_number IS NOT NULL")
    create index(:czech_court_entities, [:name_normalized])

    create index(:czech_court_entities, [:master_entity_id],
             where: "master_entity_id IS NOT NULL"
           )

    create index(:czech_court_entities, [:city])

    # Trigram index for fuzzy name search
    execute """
    CREATE INDEX idx_czech_court_entities_name_trigram ON czech_court_entities
    USING GIN(primary_name gin_trgm_ops)
    """

    # Full-text search index
    execute """
    CREATE INDEX idx_czech_court_entities_search ON czech_court_entities
    USING GIN(to_tsvector('simple',
      coalesce(primary_name, '') || ' ' ||
      coalesce(ico, '') || ' ' ||
      coalesce(city, '')
    ))
    """

    # GIN indexes for JSONB
    create index(:czech_court_entities, [:roles], using: :gin)
    create index(:czech_court_entities, [:attributes], using: :gin)

    # Create constraints
    create constraint(:czech_court_entities, :valid_entity_type,
             check: "entity_type IN ('person', 'company', 'organization', 'government', 'other')"
           )

    create constraint(:czech_court_entities, :valid_verification_status,
             check: "verification_status IN ('verified', 'unverified', 'disputed', 'merged')"
           )

    # Create update trigger
    execute """
    CREATE TRIGGER update_czech_court_entities_updated_at
    BEFORE UPDATE ON czech_court_entities
    FOR EACH ROW
    EXECUTE FUNCTION update_updated_at_column();
    """
  end

  def down do
    execute "DROP TRIGGER IF EXISTS update_czech_court_entities_updated_at ON czech_court_entities"
    execute "DROP INDEX IF EXISTS idx_czech_court_entities_search"
    execute "DROP INDEX IF EXISTS idx_czech_court_entities_name_trigram"

    drop constraint(:czech_court_entities, :valid_verification_status)
    drop constraint(:czech_court_entities, :valid_entity_type)

    drop table(:czech_court_entities)
  end
end
