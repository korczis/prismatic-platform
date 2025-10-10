defmodule Prismatic.Repo.Migrations.CreateTraitsAndModalities do
  use Ecto.Migration

  def up do
    # =============================================================================
    # TRAITS TABLE - 270 personality dimensions with full-text search
    # =============================================================================
    create table(:traits, primary_key: false) do
      add :id, :uuid, primary_key: true
      add :code_id, :string, null: false # Stable ID from registry (e.g., "attention_span")
      add :version, :integer, null: false, default: 1

      # Core trait data (JSONB for flexibility)
      add :name, :string, null: false
      add :category, :string, null: false # cognitive, emotional, social, etc.
      add :description, :text, null: false

      # Trait specification (JSONB)
      add :specification, :map, null: false, default: %{} # range, scale, impact_score, etc.

      # Relationships (JSONB arrays)
      add :interactions, {:array, :string}, default: [] # Related trait code_ids
      add :use_cases, {:array, :string}, default: []

      # Full metadata (JSONB)
      add :metadata, :map, default: %{} # Extensible metadata

      # Audit trail
      add :changed_by, :string # User/system who made last change
      add :change_reason, :text # Why the change was made

      # Full-text search
      add :search_vector, :tsvector

      timestamps(type: :utc_datetime)
    end

    # Indexes for traits
    create unique_index(:traits, [:code_id, :version], name: :traits_code_id_version_unique)
    create index(:traits, [:code_id], name: :traits_code_id_index)
    create index(:traits, [:category], name: :traits_category_index)
    create index(:traits, [:version], name: :traits_version_index)
    create index(:traits, [:inserted_at], name: :traits_inserted_at_index)

    # GIN index for JSONB columns (fast search in specification and metadata)
    create index(:traits, [:specification], using: :gin, name: :traits_specification_gin_index)
    create index(:traits, [:metadata], using: :gin, name: :traits_metadata_gin_index)

    # GIN index for full-text search
    create index(:traits, [:search_vector], using: :gin, name: :traits_search_vector_gin_index)

    # Trigger to automatically update search_vector
    execute """
    CREATE FUNCTION traits_search_vector_update() RETURNS trigger AS $$
    BEGIN
      NEW.search_vector :=
        setweight(to_tsvector('english', coalesce(NEW.name, '')), 'A') ||
        setweight(to_tsvector('english', coalesce(NEW.description, '')), 'B') ||
        setweight(to_tsvector('english', coalesce(array_to_string(NEW.use_cases, ' '), '')), 'C');
      RETURN NEW;
    END
    $$ LANGUAGE plpgsql;
    """

    execute """
    CREATE TRIGGER traits_search_vector_update_trigger
    BEFORE INSERT OR UPDATE ON traits
    FOR EACH ROW EXECUTE FUNCTION traits_search_vector_update();
    """

    # =============================================================================
    # MODALITIES TABLE - 200 operational modalities with full-text search
    # =============================================================================
    create table(:modalities, primary_key: false) do
      add :id, :uuid, primary_key: true
      add :code_id, :string, null: false # Stable ID from registry (e.g., "deconstruct")
      add :version, :integer, null: false, default: 1

      # Core modality data
      add :name, :string, null: false
      add :dimension, :string, null: false # epistemic, communicative, relational, etc.
      add :sub_dimension, :string # Optional sub-categorization
      add :description, :text, null: false

      # Relationships (JSONB arrays)
      add :related_modalities, {:array, :string}, default: [] # Related modality code_ids
      add :use_cases, {:array, :string}, default: []

      # Full metadata (JSONB)
      add :metadata, :map, default: %{} # Extensible metadata

      # Audit trail
      add :changed_by, :string
      add :change_reason, :text

      # Full-text search
      add :search_vector, :tsvector

      timestamps(type: :utc_datetime)
    end

    # Indexes for modalities
    create unique_index(:modalities, [:code_id, :version],
             name: :modalities_code_id_version_unique
           )

    create index(:modalities, [:code_id], name: :modalities_code_id_index)
    create index(:modalities, [:dimension], name: :modalities_dimension_index)
    create index(:modalities, [:sub_dimension], name: :modalities_sub_dimension_index)
    create index(:modalities, [:version], name: :modalities_version_index)
    create index(:modalities, [:inserted_at], name: :modalities_inserted_at_index)

    # GIN index for JSONB metadata (fast search)
    create index(:modalities, [:metadata], using: :gin, name: :modalities_metadata_gin_index)

    # GIN index for full-text search
    create index(:modalities, [:search_vector],
             using: :gin,
             name: :modalities_search_vector_gin_index
           )

    # Trigger to automatically update search_vector
    execute """
    CREATE FUNCTION modalities_search_vector_update() RETURNS trigger AS $$
    BEGIN
      NEW.search_vector :=
        setweight(to_tsvector('english', coalesce(NEW.name, '')), 'A') ||
        setweight(to_tsvector('english', coalesce(NEW.description, '')), 'B') ||
        setweight(to_tsvector('english', coalesce(array_to_string(NEW.use_cases, ' '), '')), 'C');
      RETURN NEW;
    END
    $$ LANGUAGE plpgsql;
    """

    execute """
    CREATE TRIGGER modalities_search_vector_update_trigger
    BEFORE INSERT OR UPDATE ON modalities
    FOR EACH ROW EXECUTE FUNCTION modalities_search_vector_update();
    """

    # =============================================================================
    # PERFORMANCE NOTES
    # =============================================================================
    # - JSONB allows flexible schema evolution without migrations
    # - GIN indexes provide O(log n) search on JSONB fields
    # - Full-text search with tsvector is optimized for natural language queries
    # - Unique constraint on (code_id, version) prevents conflicts
    # - Timestamps enable temporal queries and audit trails
    # - Array fields (interactions, related_modalities) support many-to-many without joins
    #
    # Expected performance:
    # - Insert: <1ms per row (indexed)
    # - Search by code_id: <1ms (B-tree index)
    # - Full-text search: <50ms on cold cache, <5ms warm (GIN index)
    # - JSONB queries: <10ms (GIN index)
    # =============================================================================
  end

  def down do
    # Drop triggers first
    execute "DROP TRIGGER IF EXISTS modalities_search_vector_update_trigger ON modalities;"
    execute "DROP FUNCTION IF EXISTS modalities_search_vector_update();"

    execute "DROP TRIGGER IF EXISTS traits_search_vector_update_trigger ON traits;"
    execute "DROP FUNCTION IF EXISTS traits_search_vector_update();"

    # Drop tables (indexes drop automatically)
    drop table(:modalities)
    drop table(:traits)
  end
end
