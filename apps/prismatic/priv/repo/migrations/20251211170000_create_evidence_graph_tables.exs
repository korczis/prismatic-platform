defmodule Prismatic.Repo.Migrations.CreateEvidenceGraphTables do
  @moduledoc """
  Creates evidence graph tables for Phase 2.1 Evidence Graph Layer.

  This migration creates the append-only, multi-tenant evidence graph
  storage supporting OSINT/CER/registry intelligence normalization.

  ## Tables

  - `evidence_nodes` - Normalized entity storage
  - `evidence_relations` - Graph edges between nodes

  ## Indexes

  Comprehensive indexing strategy for:
  - Multi-tenant isolation (tenant_id)
  - Investigation scoping (investigation_id)
  - Type-based filtering (type, source, status)
  - JSONB attribute queries (GIN index)
  - Graph traversal (source/target node IDs)
  - Confidence filtering
  """

  use Ecto.Migration

  def up do
    # Create enum types
    execute("""
    DO $$
    BEGIN
      IF NOT EXISTS (SELECT 1 FROM pg_type WHERE typname = 'evidence_node_type') THEN
        CREATE TYPE evidence_node_type AS ENUM (
          'person', 'company', 'domain', 'email', 'address', 'phone', 'ip',
          'document', 'credential', 'social_profile', 'financial', 'vehicle', 'property'
        );
      END IF;
    END
    $$;
    """)

    execute("""
    DO $$
    BEGIN
      IF NOT EXISTS (SELECT 1 FROM pg_type WHERE typname = 'evidence_source_type') THEN
        CREATE TYPE evidence_source_type AS ENUM (
          'ares', 'or', 'whois', 'github', 'linkedin', 'breach_data', 'llm',
          'manual', 'osint_engine', 'czech_court', 'isir'
        );
      END IF;
    END
    $$;
    """)

    execute("""
    DO $$
    BEGIN
      IF NOT EXISTS (SELECT 1 FROM pg_type WHERE typname = 'evidence_node_status') THEN
        CREATE TYPE evidence_node_status AS ENUM ('active', 'inactive', 'superseded');
      END IF;
    END
    $$;
    """)

    execute("""
    DO $$
    BEGIN
      IF NOT EXISTS (SELECT 1 FROM pg_type WHERE typname = 'evidence_edge_type') THEN
        CREATE TYPE evidence_edge_type AS ENUM (
          'represents', 'owns', 'controls', 'linked_to', 'employed_by', 'member_of',
          'located_at', 'communicates_with', 'registered_to', 'associated_with',
          'derived_from', 'references', 'supersedes'
        );
      END IF;
    END
    $$;
    """)

    # Create evidence_nodes table
    create table(:evidence_nodes, primary_key: false) do
      add(:id, :binary_id, primary_key: true)
      add(:tenant_id, :string, null: false)
      add(:investigation_id, :string, null: false)
      add(:type, :evidence_node_type, null: false)
      add(:source, :evidence_source_type, null: false)
      add(:attributes, :jsonb, null: false, default: "{}")
      add(:confidence, :float, null: false)
      add(:status, :evidence_node_status, null: false, default: "active")
      add(:version, :integer, null: false, default: 1)
      add(:metadata, :jsonb, null: false, default: "{}")

      timestamps(type: :utc_datetime)
    end

    # Create indexes for evidence_nodes
    create(index(:evidence_nodes, [:tenant_id]))
    create(index(:evidence_nodes, [:investigation_id]))
    create(index(:evidence_nodes, [:tenant_id, :investigation_id]))
    create(index(:evidence_nodes, [:type]))
    create(index(:evidence_nodes, [:source]))
    create(index(:evidence_nodes, [:status]))
    create(index(:evidence_nodes, [:confidence]))

    # GIN index for JSONB attribute queries
    execute("CREATE INDEX idx_evidence_nodes_attributes ON evidence_nodes USING GIN (attributes)")
    execute("CREATE INDEX idx_evidence_nodes_metadata ON evidence_nodes USING GIN (metadata)")

    # Composite index for common query patterns
    create(index(:evidence_nodes, [:tenant_id, :investigation_id, :type]))
    create(index(:evidence_nodes, [:tenant_id, :investigation_id, :source]))
    create(index(:evidence_nodes, [:tenant_id, :investigation_id, :status]))

    # Check constraint for confidence bounds
    execute("""
    ALTER TABLE evidence_nodes
    ADD CONSTRAINT evidence_nodes_confidence_check
    CHECK (confidence >= 0.0 AND confidence <= 1.0)
    """)

    # Create evidence_relations table
    create table(:evidence_relations, primary_key: false) do
      add(:id, :binary_id, primary_key: true)

      add(:source_node_id, references(:evidence_nodes, type: :binary_id, on_delete: :restrict),
        null: false
      )

      add(:target_node_id, references(:evidence_nodes, type: :binary_id, on_delete: :restrict),
        null: false
      )

      add(:edge_type, :evidence_edge_type, null: false)
      add(:confidence, :float, null: false)
      add(:evidence_ref, :string)
      add(:metadata, :jsonb, null: false, default: "{}")

      timestamps(type: :utc_datetime)
    end

    # Create indexes for evidence_relations
    create(index(:evidence_relations, [:source_node_id]))
    create(index(:evidence_relations, [:target_node_id]))
    create(index(:evidence_relations, [:edge_type]))
    create(index(:evidence_relations, [:confidence]))

    # Composite indexes for graph traversal
    create(index(:evidence_relations, [:source_node_id, :edge_type]))
    create(index(:evidence_relations, [:target_node_id, :edge_type]))
    create(index(:evidence_relations, [:source_node_id, :target_node_id]))

    # GIN index for JSONB metadata queries
    execute(
      "CREATE INDEX idx_evidence_relations_metadata ON evidence_relations USING GIN (metadata)"
    )

    # Check constraint for confidence bounds
    execute("""
    ALTER TABLE evidence_relations
    ADD CONSTRAINT evidence_relations_confidence_check
    CHECK (confidence >= 0.0 AND confidence <= 1.0)
    """)

    # Prevent self-referential relations
    execute("""
    ALTER TABLE evidence_relations
    ADD CONSTRAINT evidence_relations_no_self_reference
    CHECK (source_node_id != target_node_id)
    """)

    # Add comment for documentation
    execute("""
    COMMENT ON TABLE evidence_nodes IS 'Evidence Graph Layer - Normalized OSINT/CER/registry entity storage (append-only, multi-tenant)'
    """)

    execute("""
    COMMENT ON TABLE evidence_relations IS 'Evidence Graph Layer - Graph edges between evidence nodes (append-only)'
    """)
  end

  def down do
    drop(table(:evidence_relations))
    drop(table(:evidence_nodes))

    execute("DROP TYPE IF EXISTS evidence_edge_type")
    execute("DROP TYPE IF EXISTS evidence_node_status")
    execute("DROP TYPE IF EXISTS evidence_source_type")
    execute("DROP TYPE IF EXISTS evidence_node_type")
  end
end
