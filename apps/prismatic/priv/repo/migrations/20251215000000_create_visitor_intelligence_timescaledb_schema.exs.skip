defmodule Prismatic.Repo.Migrations.CreateVisitorIntelligenceTimescaledbSchema do
  use Ecto.Migration

  def up do
    # Check if TimescaleDB extension is available and enable it
    result = repo().query("SELECT 1 FROM pg_available_extensions WHERE name = 'timescaledb'")

    case result do
      {:ok, %{rows: []}} ->
        IO.puts("⚠️  TimescaleDB extension not available. Tables will work as regular PostgreSQL tables.")

      {:ok, _} ->
        IO.puts("✅ TimescaleDB extension available. Applying TimescaleDB optimizations.")
        # Enable TimescaleDB extension (if not already enabled)
        execute "CREATE EXTENSION IF NOT EXISTS timescaledb CASCADE"
    end

    # 1. Create visitor_sessions hypertable for session tracking
    # NOTE: Primary key includes first_seen_at for TimescaleDB hypertable compatibility
    create table(:visitor_sessions, primary_key: false) do
      add :session_id, :uuid, null: false
      add :fingerprint, :string, null: false
      add :visitor_id, :uuid
      add :company_profile_id, :uuid

      # Network data
      add :ip_address, :inet, null: false
      add :user_agent, :text

      # Geographic data
      add :country_code, :string
      add :region, :string
      add :city, :string
      add :timezone, :string
      add :latitude, :float
      add :longitude, :float

      # Device data
      add :device_type, :string  # desktop, mobile, tablet, bot
      add :os, :string
      add :browser, :string
      add :screen_resolution, :string

      # Session metrics
      add :page_views, :integer, default: 0
      add :total_duration_ms, :integer, default: 0
      add :bounce_rate, :float
      add :engagement_score, :float, default: 0.0
      add :intent_score, :float, default: 0.0
      add :intent_classification, :string  # hot, warm, cool, cold

      # Company identification (from RB2B-style enrichment)
      add :company_name, :string
      add :company_domain, :string
      add :company_industry, :string
      add :company_size, :string
      add :company_revenue_range, :string
      add :company_confidence, :float

      # UTM tracking
      add :utm_source, :string
      add :utm_medium, :string
      add :utm_campaign, :string
      add :utm_term, :string
      add :utm_content, :string

      # Traffic source
      add :referrer_url, :text
      add :referrer_domain, :string
      add :traffic_source, :string  # direct, organic, paid, social, referral

      # GDPR compliance
      add :consent_given, :boolean, default: false
      add :consent_timestamp, :utc_datetime
      add :data_retention_expires_at, :utc_datetime

      # Metadata
      add :metadata, :jsonb, default: "{}"
      add :tags, {:array, :string}, default: []

      # Session lifecycle - first_seen_at is partitioning key for TimescaleDB
      add :first_seen_at, :utc_datetime, null: false
      add :last_activity_at, :utc_datetime, null: false
      add :session_ended_at, :utc_datetime
      add :is_active, :boolean, default: true

      timestamps(type: :utc_datetime)
    end

    # Composite primary key required for TimescaleDB hypertable
    create unique_index(:visitor_sessions, [:session_id, :first_seen_at], primary: true)

    # Unique constraint on session_id alone (required for foreign key references)
    create unique_index(:visitor_sessions, [:session_id])

    # Create essential indexes for visitor_sessions
    create index(:visitor_sessions, [:fingerprint])
    create index(:visitor_sessions, [:visitor_id])
    create index(:visitor_sessions, [:company_profile_id])
    create index(:visitor_sessions, [:ip_address])
    create index(:visitor_sessions, [:first_seen_at])
    create index(:visitor_sessions, [:last_activity_at])
    create index(:visitor_sessions, [:is_active])
    create index(:visitor_sessions, [:intent_score])
    create index(:visitor_sessions, [:engagement_score])
    create index(:visitor_sessions, [:company_domain])
    create index(:visitor_sessions, [:traffic_source])
    create index(:visitor_sessions, [:metadata], using: :gin)
    create index(:visitor_sessions, [:tags], using: :gin)

    # Compound indexes for common queries
    create index(:visitor_sessions, [:is_active, :last_activity_at])
    create index(:visitor_sessions, [:company_profile_id, :first_seen_at])
    create index(:visitor_sessions, [:intent_classification, :engagement_score])

    # 2. Create session_events hypertable for behavioral tracking
    # NOTE: Primary key includes timestamp for TimescaleDB hypertable compatibility
    create table(:session_events, primary_key: false) do
      add :event_id, :uuid, null: false
      add :session_id, references(:visitor_sessions, column: :session_id, type: :uuid, on_delete: :delete_all), null: false
      add :visitor_id, :uuid

      # Event data
      add :event_type, :string, null: false  # pageview, click, scroll, form_submit, download, video_play
      add :event_category, :string  # navigation, engagement, conversion, interaction
      add :event_action, :string
      add :event_label, :string
      add :event_value, :float

      # Page data
      add :page_url, :text
      add :page_path, :string
      add :page_title, :text
      add :page_category, :string

      # Interaction data
      add :element_id, :string
      add :element_class, :string
      add :element_text, :text
      add :click_x, :integer
      add :click_y, :integer

      # Performance metrics
      add :time_on_page_ms, :integer
      add :scroll_depth_percentage, :integer
      add :page_load_time_ms, :integer
      add :dom_ready_time_ms, :integer

      # Form tracking
      add :form_id, :string
      add :form_name, :string
      add :form_fields_completed, :integer
      add :form_fields_total, :integer
      add :form_submission_success, :boolean

      # Content engagement
      add :content_id, :string
      add :content_type, :string  # blog, video, whitepaper, demo
      add :content_interaction_type, :string  # view, download, share, bookmark
      add :content_consumption_percentage, :integer

      # E-commerce/conversion
      add :conversion_type, :string  # signup, demo_request, contact, purchase
      add :conversion_value, :decimal
      add :conversion_currency, :string

      # A/B testing
      add :experiment_id, :string
      add :experiment_variant, :string

      # Device context
      add :viewport_width, :integer
      add :viewport_height, :integer
      add :screen_width, :integer
      add :screen_height, :integer

      # Network context
      add :connection_type, :string  # 4g, 3g, wifi, ethernet
      add :connection_speed, :string  # slow, medium, fast

      # Custom properties
      add :custom_properties, :jsonb, default: "{}"
      add :metadata, :jsonb, default: "{}"

      # Timestamp - critical for time-series and TimescaleDB partitioning key
      add :timestamp, :utc_datetime, null: false
      add :inserted_at, :utc_datetime, null: false
    end

    # Composite primary key required for TimescaleDB hypertable
    create unique_index(:session_events, [:event_id, :timestamp], primary: true)

    # Create essential indexes for session_events
    create index(:session_events, [:session_id])
    create index(:session_events, [:visitor_id])
    create index(:session_events, [:timestamp])
    create index(:session_events, [:event_type])
    create index(:session_events, [:event_category])
    create index(:session_events, [:page_path])
    create index(:session_events, [:conversion_type])
    create index(:session_events, [:custom_properties], using: :gin)
    create index(:session_events, [:metadata], using: :gin)

    # Compound indexes for analytics queries
    create index(:session_events, [:session_id, :timestamp])
    create index(:session_events, [:event_type, :timestamp])
    create index(:session_events, [:page_path, :event_type])
    create index(:session_events, [:conversion_type, :timestamp])

    # 3. Convert tables to hypertables if TimescaleDB is available
    case result do
      {:ok, %{rows: [[_]]}} ->
        # Convert visitor_sessions to hypertable
        execute """
        SELECT create_hypertable(
          'visitor_sessions',
          'first_seen_at',
          chunk_time_interval => INTERVAL '1 day',
          if_not_exists => TRUE
        )
        """

        # Convert session_events to hypertable
        execute """
        SELECT create_hypertable(
          'session_events',
          'timestamp',
          chunk_time_interval => INTERVAL '1 hour',
          if_not_exists => TRUE
        )
        """

        # 4. Configure compression for visitor_sessions
        execute """
        ALTER TABLE visitor_sessions SET (
          timescaledb.compress,
          timescaledb.compress_segmentby = 'company_domain,traffic_source',
          timescaledb.compress_orderby = 'first_seen_at DESC'
        )
        """

        # Add compression policy for visitor_sessions (compress after 7 days)
        execute """
        SELECT add_compression_policy(
          'visitor_sessions',
          INTERVAL '7 days'
        )
        """

        # 5. Configure compression for session_events
        execute """
        ALTER TABLE session_events SET (
          timescaledb.compress,
          timescaledb.compress_segmentby = 'event_type,session_id',
          timescaledb.compress_orderby = 'timestamp DESC'
        )
        """

        # Add compression policy for session_events (compress after 1 day)
        execute """
        SELECT add_compression_policy(
          'session_events',
          INTERVAL '1 day'
        )
        """

        # 6. Add retention policies (optional - adjust as needed)
        # Keep visitor sessions for 90 days
        execute """
        SELECT add_retention_policy(
          'visitor_sessions',
          INTERVAL '90 days'
        )
        """

        # Keep session events for 30 days
        execute """
        SELECT add_retention_policy(
          'session_events',
          INTERVAL '30 days'
        )
        """

        # 7. Create continuous aggregates for real-time analytics

        # Hourly visitor metrics
        execute """
        CREATE MATERIALIZED VIEW visitor_metrics_hourly
        WITH (timescaledb.continuous) AS
        SELECT
          time_bucket('1 hour', first_seen_at) AS hour,
          COUNT(DISTINCT session_id) AS unique_sessions,
          COUNT(DISTINCT fingerprint) AS unique_visitors,
          COUNT(DISTINCT company_domain) AS unique_companies,
          AVG(engagement_score)::float AS avg_engagement,
          AVG(intent_score)::float AS avg_intent,
          SUM(page_views) AS total_page_views,
          AVG(total_duration_ms)::float AS avg_session_duration_ms
        FROM visitor_sessions
        GROUP BY hour
        WITH NO DATA;
        """

        # Add refresh policy for hourly metrics
        execute """
        SELECT add_continuous_aggregate_policy('visitor_metrics_hourly',
          start_offset => INTERVAL '3 hours',
          end_offset => INTERVAL '1 hour',
          schedule_interval => INTERVAL '1 hour'
        );
        """

        # Page performance metrics
        execute """
        CREATE MATERIALIZED VIEW page_metrics_hourly
        WITH (timescaledb.continuous) AS
        SELECT
          time_bucket('1 hour', timestamp) AS hour,
          page_path,
          COUNT(*) AS view_count,
          COUNT(DISTINCT session_id) AS unique_viewers,
          AVG(time_on_page_ms)::float AS avg_time_on_page,
          AVG(scroll_depth_percentage)::float AS avg_scroll_depth,
          AVG(page_load_time_ms)::float AS avg_load_time
        FROM session_events
        WHERE event_type = 'pageview'
        GROUP BY hour, page_path
        WITH NO DATA;
        """

        # Add refresh policy for page metrics
        execute """
        SELECT add_continuous_aggregate_policy('page_metrics_hourly',
          start_offset => INTERVAL '3 hours',
          end_offset => INTERVAL '1 hour',
          schedule_interval => INTERVAL '1 hour'
        );
        """

        IO.puts("✅ TimescaleDB hypertables created with compression and continuous aggregates")

      _ ->
        IO.puts("⚠️  Tables created as regular PostgreSQL tables (TimescaleDB not available)")
    end
  end

  def down do
    # Drop continuous aggregates first if they exist
    execute "DROP MATERIALIZED VIEW IF EXISTS page_metrics_hourly CASCADE"
    execute "DROP MATERIALIZED VIEW IF EXISTS visitor_metrics_hourly CASCADE"

    # Drop tables
    drop table(:session_events)
    drop table(:visitor_sessions)
  end
end