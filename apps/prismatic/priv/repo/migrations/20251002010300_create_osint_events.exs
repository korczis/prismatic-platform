defmodule Prismatic.Repo.Migrations.CreateOsintEvents do
  use Ecto.Migration

  def up do
    create table(:osint_events, primary_key: false) do
      add :id, :uuid, primary_key: true, default: fragment("uuid_generate_v4()")
      add :investigation_id, references(:osint_investigations, type: :uuid, on_delete: :delete_all)

      # Event Classification
      add :event_type, :string, null: false, size: 100
      add :event_category, :string, null: false, size: 50
      add :event_subcategory, :string, size: 50
      add :event_severity, :string, size: 20

      # Basic Event Information
      add :title, :string, null: false, size: 500
      add :description, :text
      add :summary, :text
      add :full_text, :text

      # Temporal Information
      add :event_date, :date, null: false
      add :event_datetime, :utc_datetime_usec
      add :event_end_date, :date
      add :event_duration_days, :integer
      add :is_ongoing, :boolean, default: false
      add :is_recurring, :boolean, default: false
      add :recurrence_pattern, :string, size: 100

      # Location Information
      add :location, :string, size: 200
      add :city, :string, size: 100
      add :region, :string, size: 100
      add :country, :string, size: 2, default: "CZ"
      add :address, :map, default: %{}
      add :coordinates, :geometry  # PostGIS point
      add :location_details, :map, default: %{}

      # Associated Entities (polymorphic)
      add :primary_entity_type, :string, size: 50  # person, organization
      add :primary_entity_id, :uuid
      add :related_persons, {:array, :uuid}, default: []
      add :related_organizations, {:array, :uuid}, default: []
      add :related_events, {:array, :uuid}, default: []
      add :participants, {:array, :map}, default: []

      # Political Events
      add :political_significance, :string, size: 50
      add :election_type, :string, size: 100
      add :election_results, :map, default: %{}
      add :votes_received, :integer
      add :vote_percentage, :decimal, precision: 5, scale: 2
      add :political_outcome, :text
      add :legislative_impact, :text

      # Business Events
      add :business_impact, :string, size: 50
      add :financial_amount, :decimal, precision: 15, scale: 2
      add :financial_currency, :string, size: 3, default: "CZK"
      add :transaction_type, :string, size: 100
      add :business_outcome, :text
      add :market_impact, :text

      # Legal Events
      add :case_number, :string, size: 100
      add :court_name, :string, size: 200
      add :court_type, :string, size: 50
      add :legal_outcome, :string, size: 100
      add :judgment_summary, :text
      add :legal_consequences, :map, default: %{}
      add :appeal_status, :string, size: 50

      # Media Events
      add :media_type, :string, size: 50
      add :media_outlet, :string, size: 200
      add :journalist, :string, size: 200
      add :publication_url, :string, size: 1000
      add :media_reach, :integer
      add :social_media_engagement, :map, default: %{}
      add :public_reaction, :text

      # Source and Evidence
      add :source_type, :string, size: 50
      add :source_name, :string, size: 200
      add :source_url, :string, size: 1000
      add :source_urls, {:array, :string}, default: []
      add :source_reliability, :string, size: 20
      add :evidence_documents, {:array, :uuid}, default: []
      add :evidence_quality, :string, size: 20
      add :supporting_evidence, :map, default: %{}

      # Impact and Significance
      add :significance_score, :decimal, precision: 3, scale: 2
      add :impact_level, :string, size: 20
      add :public_interest_score, :decimal, precision: 3, scale: 2
      add :political_impact_score, :decimal, precision: 3, scale: 2
      add :economic_impact_score, :decimal, precision: 3, scale: 2
      add :social_impact_score, :decimal, precision: 3, scale: 2

      # Controversy and Risk
      add :is_controversial, :boolean, default: false
      add :controversy_level, :string, size: 20
      add :risk_flags, {:array, :string}, default: []
      add :red_flags, {:array, :map}, default: []
      add :allegations, {:array, :map}, default: []
      add :investigations, {:array, :map}, default: []

      # Media Coverage
      add :media_mentions_count, :integer, default: 0
      add :media_sentiment, :string, size: 20
      add :media_coverage, {:array, :map}, default: []
      add :social_media_mentions, :integer, default: 0
      add :hashtags, {:array, :string}, default: []

      # Timeline and Context
      add :timeline_position, :integer
      add :historical_context, :text
      add :related_context, :map, default: %{}
      add :precursor_events, {:array, :uuid}, default: []
      add :consequence_events, {:array, :uuid}, default: []

      # Verification and Credibility
      add :verification_status, :string, size: 20, default: "unverified"
      add :fact_check_status, :string, size: 20
      add :fact_check_sources, {:array, :map}, default: []
      add :credibility_score, :decimal, precision: 3, scale: 2
      add :confidence_level, :decimal, precision: 3, scale: 2
      add :disputed_claims, {:array, :map}, default: []

      # Data Provenance
      add :data_sources, :map, default: %{}
      add :discovered_date, :date
      add :last_verified_at, :utc_datetime_usec
      add :verified_by, :string, size: 100
      add :data_quality_score, :decimal, precision: 3, scale: 2

      # Investigation Metadata
      add :investigation_status, :string, size: 50
      add :investigation_priority, :string, size: 20
      add :requires_followup, :boolean, default: false
      add :followup_actions, {:array, :map}, default: []
      add :tags, {:array, :string}, default: []
      add :notes, :text
      add :internal_notes, :text

      # Attachments and Media
      add :photos, {:array, :string}, default: []
      add :videos, {:array, :string}, default: []
      add :audio_files, {:array, :string}, default: []
      add :documents, {:array, :map}, default: []
      add :attachments, :map, default: %{}

      # Raw Data
      add :raw_data, :map, default: %{}
      add :metadata, :map, default: %{}
      add :attributes, :map, default: %{}

      timestamps(type: :utc_datetime_usec)
    end

    # Indexes
    create index(:osint_events, [:investigation_id])
    create index(:osint_events, [:event_type])
    create index(:osint_events, [:event_category])
    create index(:osint_events, [:event_date])
    create index(:osint_events, [:event_datetime])
    create index(:osint_events, [:primary_entity_type, :primary_entity_id])
    create index(:osint_events, [:verification_status])
    create index(:osint_events, [:is_controversial])
    create index(:osint_events, [:case_number], where: "case_number IS NOT NULL")
    create index(:osint_events, [:city])
    create index(:osint_events, [:country])

    # Composite indexes
    create index(:osint_events, [:event_category, :event_date])
    create index(:osint_events, [:investigation_id, :event_date])
    create index(:osint_events, [:event_type, :significance_score])

    # Array indexes
    create index(:osint_events, [:related_persons], using: :gin)
    create index(:osint_events, [:related_organizations], using: :gin)
    create index(:osint_events, [:tags], using: :gin)
    create index(:osint_events, [:hashtags], using: :gin)

    # Full-text search
    execute """
    CREATE INDEX idx_osint_events_fulltext ON osint_events
    USING GIN(to_tsvector('simple',
      coalesce(title, '') || ' ' ||
      coalesce(description, '') || ' ' ||
      coalesce(summary, '') || ' ' ||
      coalesce(location, '') || ' ' ||
      coalesce(media_outlet, '')
    ))
    """

    # GIN indexes for JSONB
    create index(:osint_events, [:election_results], using: :gin)
    create index(:osint_events, [:social_media_engagement], using: :gin)
    create index(:osint_events, [:data_sources], using: :gin)
    create index(:osint_events, [:metadata], using: :gin)

    # Spatial index for coordinates
    execute "CREATE INDEX idx_osint_events_coordinates ON osint_events USING GIST(coordinates)"

    # Constraints
    create constraint(:osint_events, :valid_event_category,
             check: "event_category IN ('political', 'business', 'legal', 'media', 'social', 'financial', 'other')"
           )

    create constraint(:osint_events, :valid_event_severity,
             check: "event_severity IN ('critical', 'high', 'medium', 'low', 'informational')"
           )

    create constraint(:osint_events, :valid_impact_level,
             check: "impact_level IN ('national', 'regional', 'local', 'individual', 'international')"
           )

    create constraint(:osint_events, :valid_controversy_level,
             check: "controversy_level IN ('none', 'low', 'medium', 'high', 'extreme')"
           )

    create constraint(:osint_events, :valid_verification_status,
             check: "verification_status IN ('verified', 'unverified', 'disputed', 'pending', 'debunked')"
           )

    create constraint(:osint_events, :valid_fact_check_status,
             check: "fact_check_status IN ('true', 'mostly_true', 'mixed', 'mostly_false', 'false', 'unverified')"
           )

    create constraint(:osint_events, :valid_media_sentiment,
             check: "media_sentiment IN ('very_positive', 'positive', 'neutral', 'negative', 'very_negative', 'mixed')"
           )

    create constraint(:osint_events, :valid_source_reliability,
             check: "source_reliability IN ('high', 'medium', 'low', 'questionable', 'unverified')"
           )

    create constraint(:osint_events, :valid_date_range,
             check: "event_end_date IS NULL OR event_end_date >= event_date"
           )

    # Update trigger
    execute """
    CREATE TRIGGER update_osint_events_updated_at
    BEFORE UPDATE ON osint_events
    FOR EACH ROW
    EXECUTE FUNCTION update_updated_at_column();
    """

    # Trigger to calculate event duration
    execute """
    CREATE OR REPLACE FUNCTION update_event_duration()
    RETURNS TRIGGER AS $$
    BEGIN
      IF NEW.event_date IS NOT NULL AND NEW.event_end_date IS NOT NULL THEN
        NEW.event_duration_days := NEW.event_end_date - NEW.event_date;
      END IF;
      RETURN NEW;
    END;
    $$ LANGUAGE plpgsql;
    """

    execute """
    CREATE TRIGGER calculate_event_duration
    BEFORE INSERT OR UPDATE ON osint_events
    FOR EACH ROW
    EXECUTE FUNCTION update_event_duration();
    """
  end

  def down do
    execute "DROP TRIGGER IF EXISTS calculate_event_duration ON osint_events"
    execute "DROP FUNCTION IF EXISTS update_event_duration()"
    execute "DROP TRIGGER IF EXISTS update_osint_events_updated_at ON osint_events"
    execute "DROP INDEX IF EXISTS idx_osint_events_fulltext"
    execute "DROP INDEX IF EXISTS idx_osint_events_coordinates"

    drop constraint(:osint_events, :valid_date_range)
    drop constraint(:osint_events, :valid_source_reliability)
    drop constraint(:osint_events, :valid_media_sentiment)
    drop constraint(:osint_events, :valid_fact_check_status)
    drop constraint(:osint_events, :valid_verification_status)
    drop constraint(:osint_events, :valid_controversy_level)
    drop constraint(:osint_events, :valid_impact_level)
    drop constraint(:osint_events, :valid_event_severity)
    drop constraint(:osint_events, :valid_event_category)

    drop table(:osint_events)
  end
end
