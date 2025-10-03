defmodule Prismatic.Repo.Migrations.CreateCzechCourts do
  use Ecto.Migration

  def up do
    # Enable required extensions
    execute "CREATE EXTENSION IF NOT EXISTS \"uuid-ossp\""
    execute "CREATE EXTENSION IF NOT EXISTS \"pg_trgm\""
    execute "CREATE EXTENSION IF NOT EXISTS \"btree_gin\""
    execute "CREATE EXTENSION IF NOT EXISTS \"pg_stat_statements\""

    # Create czech_courts table
    create table(:czech_courts, primary_key: false) do
      add :id, :uuid, primary_key: true, default: fragment("uuid_generate_v4()")

      add :investigation_id,
          references(:osint_investigations, type: :uuid, on_delete: :delete_all)

      # Official identification
      add :subjkod, :string, null: false, size: 10
      add :name, :string, null: false, size: 255
      add :name_normalized, :string, null: false, size: 255
      add :short_name, :string, size: 50

      # Court classification
      add :court_type, :string, null: false, size: 50
      add :jurisdiction, :string, null: false, size: 50
      add :level, :integer, null: false

      # Location
      add :city, :string, null: false, size: 100
      add :region, :string, null: false, size: 100
      add :district, :string, size: 100
      add :address, :map, default: %{}

      # Contact information
      add :phone, :string, size: 50
      add :email, :string, size: 100
      add :website, :string, size: 255
      add :data_box_id, :string, size: 20

      # Operational metadata
      add :status, :string, null: false, default: "active", size: 20
      add :opened_date, :date
      add :closed_date, :date
      add :parent_court_id, references(:czech_courts, type: :uuid)

      # Data collection metadata
      add :is_crawlable, :boolean, default: true
      add :last_crawled_at, :utc_datetime_usec
      add :crawl_frequency_hours, :integer, default: 24
      add :case_count, :integer, default: 0
      add :document_count, :integer, default: 0

      # Raw data and metadata
      add :metadata, :map, default: %{}
      add :source_url, :string, size: 500
      add :api_endpoints, :map, default: %{}

      timestamps(type: :utc_datetime_usec)
    end

    # Create indexes
    create unique_index(:czech_courts, [:subjkod])
    create index(:czech_courts, [:investigation_id])
    create index(:czech_courts, [:court_type, :status], where: "status = 'active'")
    create index(:czech_courts, [:jurisdiction])
    create index(:czech_courts, [:region])
    create index(:czech_courts, [:level])
    create index(:czech_courts, [:last_crawled_at], where: "is_crawlable = true")

    # Create full-text search index (will be populated by trigger)
    execute """
    CREATE INDEX idx_czech_courts_search ON czech_courts
    USING GIN(to_tsvector('simple', coalesce(name, '') || ' ' || coalesce(city, '') || ' ' || coalesce(region, '')))
    """

    # Create constraints
    create constraint(:czech_courts, :valid_court_type,
             check: "court_type IN ('district', 'regional', 'high', 'supreme', 'constitutional')"
           )

    create constraint(:czech_courts, :valid_status,
             check: "status IN ('active', 'inactive', 'merged', 'closed')"
           )

    create constraint(:czech_courts, :valid_level, check: "level BETWEEN 1 AND 5")

    # Create update trigger for updated_at
    execute """
    CREATE OR REPLACE FUNCTION update_updated_at_column()
    RETURNS TRIGGER AS $$
    BEGIN
        NEW.updated_at = NOW();
        RETURN NEW;
    END;
    $$ LANGUAGE plpgsql;
    """

    execute """
    CREATE TRIGGER update_czech_courts_updated_at
    BEFORE UPDATE ON czech_courts
    FOR EACH ROW
    EXECUTE FUNCTION update_updated_at_column();
    """
  end

  def down do
    drop constraint(:czech_courts, :valid_level)
    drop constraint(:czech_courts, :valid_status)
    drop constraint(:czech_courts, :valid_court_type)

    execute "DROP TRIGGER IF EXISTS update_czech_courts_updated_at ON czech_courts"
    execute "DROP FUNCTION IF EXISTS update_updated_at_column()"

    drop table(:czech_courts)
  end
end
