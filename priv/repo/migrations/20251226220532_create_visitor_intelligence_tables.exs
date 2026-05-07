defmodule Prismatic.Repo.Migrations.CreateVisitorIntelligenceTables do
  @moduledoc """
  Creates tables for visitor intelligence system.

  Tables created:
  - visitor_sessions: Core visitor session data with engagement metrics
  - visitor_enrichments: IP/domain/company enrichment results
  """

  use Ecto.Migration

  def up do
    # Create visitor_sessions table
    create table(:visitor_sessions, primary_key: false) do
      add(:session_id, :binary_id, primary_key: true, null: false)
      add(:fingerprint, :string)
      add(:visitor_id, :binary_id)
      add(:company_profile_id, :binary_id)
      add(:ip_address, :string)
      add(:user_agent, :text)
      add(:country_code, :string, size: 2)
      add(:region, :string)
      add(:city, :string)
      add(:timezone, :string)
      add(:latitude, :float)
      add(:longitude, :float)
      add(:device_type, :string)
      add(:os, :string)
      add(:browser, :string)
      add(:screen_resolution, :string)

      # Engagement metrics
      add(:page_views, :integer, default: 0, null: false)
      add(:total_duration_ms, :integer, default: 0, null: false)
      add(:bounce_rate, :float)
      add(:engagement_score, :float, default: 0.0, null: false)
      add(:intent_score, :float, default: 0.0, null: false)
      add(:intent_classification, :string)

      # Company identification
      add(:company_name, :string)
      add(:company_domain, :string)
      add(:company_industry, :string)
      add(:company_size, :string)
      add(:company_revenue_range, :string)
      add(:company_confidence, :float)

      # UTM parameters
      add(:utm_source, :string)
      add(:utm_medium, :string)
      add(:utm_campaign, :string)
      add(:utm_term, :string)
      add(:utm_content, :string)

      # Referrer information
      add(:referrer_url, :text)
      add(:referrer_domain, :string)
      add(:traffic_source, :string)

      # Privacy and compliance
      add(:consent_given, :boolean, default: false, null: false)
      add(:consent_timestamp, :utc_datetime)
      add(:data_retention_expires_at, :utc_datetime)

      # Processing status
      add(:enrichment_status, :string, default: "pending")
      add(:abstention_state, :string)

      # Flexible data and classification
      add(:metadata, :map, default: %{}, null: false)
      add(:tags, {:array, :string}, default: [], null: false)

      # Timestamps
      add(:first_seen_at, :utc_datetime)
      add(:last_activity_at, :utc_datetime)
      add(:session_ended_at, :utc_datetime)

      # Status flags
      add(:is_active, :boolean, default: true, null: false)
      add(:person_verified, :boolean, default: false, null: false)

      timestamps(type: :utc_datetime)
    end

    # Create visitor_enrichments table
    create table(:visitor_enrichments, primary_key: false) do
      add(:id, :binary_id, primary_key: true)
      add(:session_id, :string, null: false)

      # Enrichment data (JSON fields)
      add(:ip_data, :map, default: %{}, null: false)
      add(:company_data, :map, default: %{}, null: false)
      add(:domain_data, :map, default: %{}, null: false)
      add(:reverse_dns_data, :map, default: %{}, null: false)
      add(:browser_data, :map, default: %{}, null: false)
      add(:device_data, :map, default: %{}, null: false)

      # Processing status and metadata
      add(:enrichment_status, :string, default: "pending", null: false)
      add(:providers_used, {:array, :string}, default: [], null: false)
      add(:confidence_score, :float, default: 0.0, null: false)
      add(:enrichment_errors, {:array, :map}, default: [], null: false)

      # Timing information
      add(:started_at, :utc_datetime)
      add(:completed_at, :utc_datetime)
      add(:duration_ms, :integer)

      # Flexible metadata
      add(:metadata, :map, default: %{}, null: false)

      timestamps(type: :utc_datetime)
    end

    # Create indexes for visitor_sessions
    create(index(:visitor_sessions, [:fingerprint]))
    create(index(:visitor_sessions, [:visitor_id]))
    create(index(:visitor_sessions, [:company_profile_id]))
    create(index(:visitor_sessions, [:ip_address]))
    create(index(:visitor_sessions, [:company_domain]))
    create(index(:visitor_sessions, [:company_name]))
    create(index(:visitor_sessions, [:engagement_score]))
    create(index(:visitor_sessions, [:intent_score]))
    create(index(:visitor_sessions, [:is_active]))
    create(index(:visitor_sessions, [:person_verified]))
    create(index(:visitor_sessions, [:enrichment_status]))
    create(index(:visitor_sessions, [:consent_given]))
    create(index(:visitor_sessions, [:first_seen_at]))
    create(index(:visitor_sessions, [:last_activity_at]))
    create(index(:visitor_sessions, [:inserted_at]))
    create(index(:visitor_sessions, [:updated_at]))

    # Composite indexes for common queries
    create(index(:visitor_sessions, [:company_domain, :is_active]))
    create(index(:visitor_sessions, [:engagement_score, :intent_score]))
    create(index(:visitor_sessions, [:first_seen_at, :last_activity_at]))
    create(index(:visitor_sessions, [:consent_given, :data_retention_expires_at]))

    # Create indexes for visitor_enrichments
    create(unique_index(:visitor_enrichments, [:session_id], name: :visitor_enrichments_session_id_index))
    create(index(:visitor_enrichments, [:enrichment_status]))
    create(index(:visitor_enrichments, [:confidence_score]))
    create(index(:visitor_enrichments, [:started_at]))
    create(index(:visitor_enrichments, [:completed_at]))
    create(index(:visitor_enrichments, [:duration_ms]))
    create(index(:visitor_enrichments, [:inserted_at]))
    create(index(:visitor_enrichments, [:updated_at]))

    # Composite indexes for enrichment queries
    create(index(:visitor_enrichments, [:enrichment_status, :confidence_score]))
    create(index(:visitor_enrichments, [:started_at, :completed_at]))

    # GIN indexes for JSON fields (PostgreSQL specific)
    if adapter() == Ecto.Adapters.Postgres do
      execute("CREATE INDEX IF NOT EXISTS visitor_sessions_metadata_gin ON visitor_sessions USING GIN (metadata)")
      execute("CREATE INDEX IF NOT EXISTS visitor_sessions_tags_gin ON visitor_sessions USING GIN (tags)")
      execute("CREATE INDEX IF NOT EXISTS visitor_enrichments_metadata_gin ON visitor_enrichments USING GIN (metadata)")
      execute("CREATE INDEX IF NOT EXISTS visitor_enrichments_ip_data_gin ON visitor_enrichments USING GIN (ip_data)")

      execute(
        "CREATE INDEX IF NOT EXISTS visitor_enrichments_company_data_gin ON visitor_enrichments USING GIN (company_data)"
      )

      execute(
        "CREATE INDEX IF NOT EXISTS visitor_enrichments_domain_data_gin ON visitor_enrichments USING GIN (domain_data)"
      )
    end

    # Add check constraints
    create(
      constraint(:visitor_sessions, :engagement_score_range,
        check: "engagement_score >= 0.0 AND engagement_score <= 1.0"
      )
    )

    create(constraint(:visitor_sessions, :intent_score_range, check: "intent_score >= 0.0 AND intent_score <= 1.0"))

    create(constraint(:visitor_sessions, :page_views_non_negative, check: "page_views >= 0"))

    create(constraint(:visitor_sessions, :total_duration_non_negative, check: "total_duration_ms >= 0"))

    create(
      constraint(:visitor_enrichments, :confidence_score_range,
        check: "confidence_score >= 0.0 AND confidence_score <= 1.0"
      )
    )

    create(constraint(:visitor_enrichments, :duration_non_negative, check: "duration_ms >= 0"))

    # Add enumeration constraint for enrichment_status
    create(
      constraint(:visitor_enrichments, :enrichment_status_values,
        check: "enrichment_status IN ('pending', 'in_progress', 'completed', 'partial', 'failed')"
      )
    )
  end

  def down do
    # Drop GIN indexes first (if they exist)
    if adapter() == Ecto.Adapters.Postgres do
      execute("DROP INDEX IF EXISTS visitor_enrichments_domain_data_gin")
      execute("DROP INDEX IF EXISTS visitor_enrichments_company_data_gin")
      execute("DROP INDEX IF EXISTS visitor_enrichments_ip_data_gin")
      execute("DROP INDEX IF EXISTS visitor_enrichments_metadata_gin")
      execute("DROP INDEX IF EXISTS visitor_sessions_tags_gin")
      execute("DROP INDEX IF EXISTS visitor_sessions_metadata_gin")
    end

    # Drop tables (indexes and constraints will be dropped automatically)
    drop(table(:visitor_enrichments))
    drop(table(:visitor_sessions))
  end

  # Helper function to detect adapter
  defp adapter do
    Application.get_env(:prismatic, Prismatic.Repo)[:adapter] ||
      Ecto.Adapters.Postgres
  end
end
