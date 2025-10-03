defmodule Prismatic.Repo.Migrations.CreateOsintRelationships do
  use Ecto.Migration

  def up do
    create table(:osint_relationships, primary_key: false) do
      add :id, :uuid, primary_key: true, default: fragment("uuid_generate_v4()")
      add :investigation_id, references(:osint_investigations, type: :uuid, on_delete: :delete_all)

      # Source and Target Entities (polymorphic)
      add :source_type, :string, null: false, size: 50  # person, organization
      add :source_id, :uuid, null: false
      add :target_type, :string, null: false, size: 50  # person, organization
      add :target_id, :uuid, null: false

      # Relationship Type and Details
      add :relationship_type, :string, null: false, size: 100
      add :relationship_subtype, :string, size: 100
      add :relationship_category, :string, size: 50
      add :relationship_nature, :string, size: 50  # formal, informal, suspected

      # Specific Relationship Types
      # Family relationships
      add :family_relation, :string, size: 50  # parent, child, sibling, spouse, etc.

      # Business relationships
      add :business_role, :string, size: 100  # director, shareholder, employee, partner
      add :ownership_percentage, :decimal, precision: 5, scale: 2
      add :position_title, :string, size: 200
      add :employment_type, :string, size: 50  # full-time, part-time, consultant, board

      # Political relationships
      add :political_role, :string, size: 100  # member, supporter, donor, advisor
      add :political_influence_level, :string, size: 50

      # Legal relationships
      add :legal_relation, :string, size: 100  # plaintiff, defendant, witness, attorney

      # Temporal Aspects
      add :start_date, :date
      add :end_date, :date
      add :is_current, :boolean, default: true
      add :duration_days, :integer
      add :relationship_timeline, {:array, :map}, default: []

      # Strength and Quality
      add :relationship_strength, :string, size: 20  # weak, moderate, strong
      add :interaction_frequency, :string, size: 50  # daily, weekly, monthly, rare
      add :confidence_level, :decimal, precision: 3, scale: 2
      add :verification_status, :string, size: 20, default: "unverified"

      # Financial Aspects
      add :financial_value, :decimal, precision: 15, scale: 2
      add :financial_currency, :string, size: 3, default: "CZK"
      add :financial_transactions, {:array, :map}, default: []
      add :financial_benefits, :map, default: %{}

      # Context and Description
      add :description, :text
      add :context, :text
      add :relationship_details, :map, default: %{}
      add :key_events, {:array, :map}, default: []

      # Evidence and Documentation
      add :evidence_type, {:array, :string}, default: []
      add :evidence_quality, :string, size: 20
      add :source_documents, {:array, :uuid}, default: []
      add :supporting_evidence, :map, default: %{}
      add :evidence_score, :decimal, precision: 3, scale: 2

      # Risk and Compliance
      add :risk_flags, {:array, :string}, default: []
      add :conflict_of_interest, :boolean, default: false
      add :compliance_issues, {:array, :map}, default: []
      add :regulatory_concerns, {:array, :string}, default: []

      # Network Analysis
      add :network_centrality, :decimal, precision: 5, scale: 4
      add :betweenness_score, :decimal, precision: 5, scale: 4
      add :clustering_coefficient, :decimal, precision: 5, scale: 4
      add :network_metrics, :map, default: %{}

      # Public Visibility
      add :is_public, :boolean, default: false
      add :media_coverage, :integer, default: 0
      add :public_perception, :string, size: 50
      add :controversy_level, :string, size: 20

      # Investigation Metadata
      add :investigation_status, :string, size: 50
      add :investigation_priority, :string, size: 20
      add :tags, {:array, :string}, default: []
      add :notes, :text
      add :internal_notes, :text

      # Data Provenance
      add :data_sources, :map, default: %{}
      add :discovered_date, :date
      add :last_verified_at, :utc_datetime_usec
      add :verified_by, :string, size: 100
      add :data_quality_score, :decimal, precision: 3, scale: 2

      # Bidirectional relationship tracking
      add :is_reciprocal, :boolean, default: false
      add :reciprocal_relationship_id, references(:osint_relationships, type: :uuid)

      # Change tracking
      add :changes_history, {:array, :map}, default: []
      add :status_changes, {:array, :map}, default: []

      # Raw data
      add :raw_data, :map, default: %{}
      add :metadata, :map, default: %{}
      add :attributes, :map, default: %{}

      timestamps(type: :utc_datetime_usec)
    end

    # Indexes for performance
    create index(:osint_relationships, [:investigation_id])
    create index(:osint_relationships, [:source_type, :source_id])
    create index(:osint_relationships, [:target_type, :target_id])
    create index(:osint_relationships, [:relationship_type])
    create index(:osint_relationships, [:relationship_category])
    create index(:osint_relationships, [:is_current])
    create index(:osint_relationships, [:verification_status])
    create index(:osint_relationships, [:relationship_strength])
    create index(:osint_relationships, [:start_date])
    create index(:osint_relationships, [:end_date])
    create index(:osint_relationships, [:reciprocal_relationship_id], where: "reciprocal_relationship_id IS NOT NULL")

    # Composite indexes for common queries
    create index(:osint_relationships, [:source_id, :target_id, :relationship_type])
    create index(:osint_relationships, [:relationship_type, :is_current])
    create index(:osint_relationships, [:investigation_id, :relationship_type])

    # Full-text search
    execute """
    CREATE INDEX idx_osint_relationships_fulltext ON osint_relationships
    USING GIN(to_tsvector('simple',
      coalesce(relationship_type, '') || ' ' ||
      coalesce(description, '') || ' ' ||
      coalesce(context, '') || ' ' ||
      coalesce(business_role, '') || ' ' ||
      coalesce(political_role, '')
    ))
    """

    # GIN indexes for JSONB
    create index(:osint_relationships, [:relationship_details], using: :gin)
    create index(:osint_relationships, [:network_metrics], using: :gin)
    create index(:osint_relationships, [:data_sources], using: :gin)
    create index(:osint_relationships, [:tags], using: :gin)
    create index(:osint_relationships, [:risk_flags], using: :gin)

    # Constraints
    create constraint(:osint_relationships, :valid_source_type,
             check: "source_type IN ('person', 'organization')"
           )

    create constraint(:osint_relationships, :valid_target_type,
             check: "target_type IN ('person', 'organization')"
           )

    create constraint(:osint_relationships, :valid_relationship_category,
             check: "relationship_category IN ('family', 'business', 'political', 'legal', 'social', 'financial', 'other')"
           )

    create constraint(:osint_relationships, :valid_relationship_nature,
             check: "relationship_nature IN ('formal', 'informal', 'suspected', 'alleged', 'confirmed')"
           )

    create constraint(:osint_relationships, :valid_relationship_strength,
             check: "relationship_strength IN ('weak', 'moderate', 'strong', 'very_strong')"
           )

    create constraint(:osint_relationships, :valid_verification_status,
             check: "verification_status IN ('verified', 'unverified', 'disputed', 'pending')"
           )

    create constraint(:osint_relationships, :valid_evidence_quality,
             check: "evidence_quality IN ('high', 'medium', 'low', 'circumstantial')"
           )

    create constraint(:osint_relationships, :valid_date_range,
             check: "end_date IS NULL OR end_date >= start_date"
           )

    # Prevent self-relationships
    create constraint(:osint_relationships, :no_self_relationship,
             check: "NOT (source_type = target_type AND source_id = target_id)"
           )

    # Update trigger
    execute """
    CREATE TRIGGER update_osint_relationships_updated_at
    BEFORE UPDATE ON osint_relationships
    FOR EACH ROW
    EXECUTE FUNCTION update_updated_at_column();
    """

    # Trigger to maintain duration_days
    execute """
    CREATE OR REPLACE FUNCTION update_relationship_duration()
    RETURNS TRIGGER AS $$
    BEGIN
      IF NEW.start_date IS NOT NULL AND NEW.end_date IS NOT NULL THEN
        NEW.duration_days := NEW.end_date - NEW.start_date;
      END IF;
      RETURN NEW;
    END;
    $$ LANGUAGE plpgsql;
    """

    execute """
    CREATE TRIGGER calculate_relationship_duration
    BEFORE INSERT OR UPDATE ON osint_relationships
    FOR EACH ROW
    EXECUTE FUNCTION update_relationship_duration();
    """
  end

  def down do
    execute "DROP TRIGGER IF EXISTS calculate_relationship_duration ON osint_relationships"
    execute "DROP FUNCTION IF EXISTS update_relationship_duration()"
    execute "DROP TRIGGER IF EXISTS update_osint_relationships_updated_at ON osint_relationships"
    execute "DROP INDEX IF EXISTS idx_osint_relationships_fulltext"

    drop constraint(:osint_relationships, :no_self_relationship)
    drop constraint(:osint_relationships, :valid_date_range)
    drop constraint(:osint_relationships, :valid_evidence_quality)
    drop constraint(:osint_relationships, :valid_verification_status)
    drop constraint(:osint_relationships, :valid_relationship_strength)
    drop constraint(:osint_relationships, :valid_relationship_nature)
    drop constraint(:osint_relationships, :valid_relationship_category)
    drop constraint(:osint_relationships, :valid_target_type)
    drop constraint(:osint_relationships, :valid_source_type)

    drop table(:osint_relationships)
  end
end
