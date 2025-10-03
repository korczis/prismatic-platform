defmodule Prismatic.Repo.Migrations.CreateCzechEntityRelationships do
  use Ecto.Migration

  def up do
    create table(:czech_entity_relationships, primary_key: false) do
      add :id, :uuid, primary_key: true, default: fragment("uuid_generate_v4()")

      add :investigation_id,
          references(:osint_investigations, type: :uuid, on_delete: :delete_all)

      add :from_entity_id, references(:czech_court_entities, type: :uuid, on_delete: :delete_all),
        null: false

      add :to_entity_id, references(:czech_court_entities, type: :uuid, on_delete: :delete_all),
        null: false

      # Relationship type and attributes
      add :relationship_type, :string, null: false, size: 100
      add :relationship_subtype, :string, size: 100
      add :is_bidirectional, :boolean, default: false

      # Strength and confidence
      add :strength, :string, default: "medium", size: 20
      add :confidence_score, :decimal, precision: 3, scale: 2

      # Temporal aspects
      add :relationship_start_date, :date
      add :relationship_end_date, :date
      add :is_current, :boolean, default: true

      # Context
      add :context, :text
      add :source_case_ids, {:array, :uuid}
      add :source_document_ids, {:array, :uuid}
      add :evidence_count, :integer, default: 0

      # Verification
      add :verified, :boolean, default: false
      add :verified_by, :string, size: 100
      add :verified_at, :utc_datetime_usec

      # Properties
      add :properties, :map, default: %{}
      add :metadata, :map, default: %{}

      timestamps(type: :utc_datetime_usec)
    end

    # Create indexes for graph traversal
    create index(:czech_entity_relationships, [:from_entity_id])
    create index(:czech_entity_relationships, [:to_entity_id])
    create index(:czech_entity_relationships, [:relationship_type])
    create index(:czech_entity_relationships, [:investigation_id])

    create index(:czech_entity_relationships, [:from_entity_id, :to_entity_id],
             where: "is_bidirectional = true"
           )

    create index(:czech_entity_relationships, [:from_entity_id, :is_current],
             where: "is_current = true"
           )

    # Composite index for graph traversal queries
    create index(:czech_entity_relationships, [
             :from_entity_id,
             :to_entity_id,
             :relationship_type,
             :is_current
           ])

    # Create constraints
    create constraint(:czech_entity_relationships, :no_self_relationship,
             check: "from_entity_id != to_entity_id"
           )

    create constraint(:czech_entity_relationships, :valid_strength,
             check: "strength IN ('weak', 'medium', 'strong')"
           )

    # Create update trigger
    execute """
    CREATE TRIGGER update_czech_entity_relationships_updated_at
    BEFORE UPDATE ON czech_entity_relationships
    FOR EACH ROW
    EXECUTE FUNCTION update_updated_at_column();
    """
  end

  def down do
    execute "DROP TRIGGER IF EXISTS update_czech_entity_relationships_updated_at ON czech_entity_relationships"

    drop constraint(:czech_entity_relationships, :valid_strength)
    drop constraint(:czech_entity_relationships, :no_self_relationship)

    drop table(:czech_entity_relationships)
  end
end
