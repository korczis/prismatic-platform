defmodule PrismaticWeb.Repo.Migrations.CreateCzechLegalCachedEntities do
  @moduledoc false
  use Ecto.Migration

  def up do
    # Create cached entities table
    create_if_not_exists table(:czech_legal_cached_entities, primary_key: false) do
      add(:id, :binary_id, primary_key: true)
      add(:cache_key, :string, null: false)
      add(:entity_id, :string)
      add(:entity_type, :string)

      # JSONB for flexible data storage (150 sources)
      add(:data, :map, null: false)
      add(:consolidated_profile, :map)

      # Cache management
      add(:priority, :string, default: "cold")
      add(:access_count, :integer, default: 0)
      add(:last_accessed, :utc_datetime)

      # Data quality metrics
      add(:data_completeness, :float)
      add(:source_count, :integer)
      add(:verification_score, :float)

      # Relations (optional - osint_investigations table may not exist yet)
      add(:investigation_id, :binary_id)

      # Expiration
      add(:expires_at, :utc_datetime)

      timestamps()
    end

    # Primary lookup index
    create_if_not_exists(unique_index(:czech_legal_cached_entities, [:cache_key]))

    # Entity lookup indexes
    create_if_not_exists(index(:czech_legal_cached_entities, [:entity_id]))
    create_if_not_exists(index(:czech_legal_cached_entities, [:entity_type]))
    create_if_not_exists(index(:czech_legal_cached_entities, [:entity_id, :entity_type]))

    # Cache management indexes
    create_if_not_exists(index(:czech_legal_cached_entities, [:priority]))
    create_if_not_exists(index(:czech_legal_cached_entities, [:last_accessed]))
    create_if_not_exists(index(:czech_legal_cached_entities, [:expires_at]))
    create_if_not_exists(index(:czech_legal_cached_entities, [:access_count]))

    # Quality filtering indexes
    create_if_not_exists(index(:czech_legal_cached_entities, [:data_completeness]))
    create_if_not_exists(index(:czech_legal_cached_entities, [:source_count]))

    # Full-text search using PostgreSQL tsvector
    execute("""
    ALTER TABLE czech_legal_cached_entities
    ADD COLUMN search_vector tsvector
    GENERATED ALWAYS AS (
      to_tsvector('simple',
        COALESCE(data->>'company_name', '') || ' ' ||
        COALESCE(data->>'ico', '') || ' ' ||
        COALESCE(data->>'first_name', '') || ' ' ||
        COALESCE(data->>'last_name', '') || ' ' ||
        COALESCE(entity_id, '')
      )
    ) STORED
    """)

    # GIN index for full-text search
    create_if_not_exists(index(:czech_legal_cached_entities, [:search_vector], using: "GIN"))

    # Composite index for common queries
    create_if_not_exists(index(:czech_legal_cached_entities, [:entity_type, :priority, :last_accessed]))

    # Partial index for hot cache entries
    create(
      index(:czech_legal_cached_entities, [:entity_id],
        where: "priority = 'hot'",
        name: :czech_legal_hot_entities_idx
      )
    )

    # JSONB indexes for common queries
    execute(
      "CREATE INDEX czech_legal_data_ico_idx ON czech_legal_cached_entities USING GIN ((data->'ares_data'->'ico'))"
    )

    execute(
      "CREATE INDEX czech_legal_data_name_idx ON czech_legal_cached_entities USING GIN ((data->'ares_data'->'company_name'))"
    )
  end

  def down do
    drop(table(:czech_legal_cached_entities))
  end
end
