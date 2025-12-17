defmodule Prismatic.Repo.Migrations.AddVisitorIntelligenceTables do
  use Ecto.Migration

  def up do
    # Check if visitor_sessions table exists
    execute """
    DO $$
    BEGIN
      IF NOT EXISTS (SELECT 1 FROM pg_tables WHERE schemaname = 'public' AND tablename = 'visitor_sessions') THEN
        CREATE TABLE visitor_sessions (
          session_id UUID PRIMARY KEY,
          fingerprint VARCHAR(255) NOT NULL,
          visitor_id UUID,
          company_profile_id UUID,
          ip_address INET NOT NULL,
          user_agent TEXT,
          country_code VARCHAR(2),
          region VARCHAR(255),
          city VARCHAR(255),
          timezone VARCHAR(50),
          latitude DOUBLE PRECISION,
          longitude DOUBLE PRECISION,
          device_type VARCHAR(50),
          os VARCHAR(100),
          browser VARCHAR(100),
          screen_resolution VARCHAR(50),
          page_views INTEGER DEFAULT 0,
          total_duration_ms INTEGER DEFAULT 0,
          bounce_rate DOUBLE PRECISION,
          engagement_score DOUBLE PRECISION DEFAULT 0.0,
          intent_score DOUBLE PRECISION DEFAULT 0.0,
          intent_classification VARCHAR(50),
          company_name VARCHAR(255),
          company_domain VARCHAR(255),
          company_industry VARCHAR(255),
          company_size VARCHAR(50),
          company_revenue_range VARCHAR(50),
          company_confidence DOUBLE PRECISION,
          utm_source VARCHAR(255),
          utm_medium VARCHAR(255),
          utm_campaign VARCHAR(255),
          utm_term VARCHAR(255),
          utm_content VARCHAR(255),
          referrer_url TEXT,
          referrer_domain VARCHAR(255),
          traffic_source VARCHAR(50),
          consent_given BOOLEAN DEFAULT FALSE,
          consent_timestamp TIMESTAMP,
          data_retention_expires_at TIMESTAMP,
          enrichment_status VARCHAR(50) DEFAULT 'pending',
          abstention_state VARCHAR(50),
          metadata JSONB DEFAULT '{}',
          tags VARCHAR(255)[] DEFAULT '{}',
          first_seen_at TIMESTAMP NOT NULL,
          last_activity_at TIMESTAMP NOT NULL,
          session_ended_at TIMESTAMP,
          is_active BOOLEAN DEFAULT TRUE,
          inserted_at TIMESTAMP NOT NULL DEFAULT NOW(),
          updated_at TIMESTAMP NOT NULL DEFAULT NOW()
        );

        CREATE INDEX visitor_sessions_fingerprint_idx ON visitor_sessions(fingerprint);
        CREATE INDEX visitor_sessions_ip_address_idx ON visitor_sessions(ip_address);
        CREATE INDEX visitor_sessions_company_domain_idx ON visitor_sessions(company_domain);
        CREATE INDEX visitor_sessions_enrichment_status_idx ON visitor_sessions(enrichment_status);
        CREATE INDEX visitor_sessions_is_active_last_activity_idx ON visitor_sessions(is_active, last_activity_at);
      END IF;
    END
    $$;
    """

    # Check if visitor_events table exists
    execute """
    DO $$
    BEGIN
      IF NOT EXISTS (SELECT 1 FROM pg_tables WHERE schemaname = 'public' AND tablename = 'visitor_events') THEN
        CREATE TABLE visitor_events (
          id UUID PRIMARY KEY,
          session_id UUID REFERENCES visitor_sessions(session_id) ON DELETE CASCADE,
          event_id VARCHAR(255) NOT NULL,
          event_type VARCHAR(50) NOT NULL DEFAULT 'pageview',
          page_url TEXT NOT NULL,
          page_path VARCHAR(255),
          page_title TEXT,
          referrer TEXT,
          referrer_domain VARCHAR(255),
          timestamp TIMESTAMP NOT NULL,
          time_on_page_seconds INTEGER,
          scroll_depth_percent INTEGER,
          click_target VARCHAR(255),
          form_id VARCHAR(255),
          utm_source VARCHAR(255),
          utm_medium VARCHAR(255),
          utm_campaign VARCHAR(255),
          utm_term VARCHAR(255),
          utm_content VARCHAR(255),
          screen_width INTEGER,
          screen_height INTEGER,
          user_agent TEXT,
          metadata JSONB DEFAULT '{}',
          inserted_at TIMESTAMP NOT NULL DEFAULT NOW()
        );

        CREATE UNIQUE INDEX visitor_events_event_id_idx ON visitor_events(event_id);
        CREATE INDEX visitor_events_session_id_idx ON visitor_events(session_id);
        CREATE INDEX visitor_events_timestamp_idx ON visitor_events(timestamp);
        CREATE INDEX visitor_events_event_type_idx ON visitor_events(event_type);
      END IF;
    END
    $$;
    """

    # Create visitor_candidates table (always new)
    execute """
    DO $$
    BEGIN
      IF NOT EXISTS (SELECT 1 FROM pg_tables WHERE schemaname = 'public' AND tablename = 'visitor_candidates') THEN
        CREATE TABLE visitor_candidates (
          id UUID PRIMARY KEY,
          session_id UUID REFERENCES visitor_sessions(session_id) ON DELETE CASCADE,
          email VARCHAR(255) NOT NULL,
          name VARCHAR(255),
          title VARCHAR(255),
          confidence DOUBLE PRECISION NOT NULL,
          source_provider VARCHAR(100) NOT NULL,
          epistemic_state VARCHAR(50) DEFAULT 'candidate',
          reasoning JSONB DEFAULT '{}',
          metadata JSONB DEFAULT '{}',
          inserted_at TIMESTAMP NOT NULL DEFAULT NOW(),
          updated_at TIMESTAMP NOT NULL DEFAULT NOW()
        );

        CREATE INDEX visitor_candidates_session_id_idx ON visitor_candidates(session_id);
        CREATE INDEX visitor_candidates_email_idx ON visitor_candidates(email);
        CREATE INDEX visitor_candidates_confidence_idx ON visitor_candidates(confidence);
        CREATE INDEX visitor_candidates_epistemic_state_idx ON visitor_candidates(epistemic_state);
        CREATE UNIQUE INDEX visitor_candidates_session_email_idx ON visitor_candidates(session_id, email);
      END IF;
    END
    $$;
    """

    # Create visitor_inferences table (always new)
    execute """
    DO $$
    BEGIN
      IF NOT EXISTS (SELECT 1 FROM pg_tables WHERE schemaname = 'public' AND tablename = 'visitor_inferences') THEN
        CREATE TABLE visitor_inferences (
          id UUID PRIMARY KEY,
          session_id UUID REFERENCES visitor_sessions(session_id) ON DELETE CASCADE,
          primary_role VARCHAR(50),
          decision_authority VARCHAR(50),
          technical_depth VARCHAR(50),
          buying_stage VARCHAR(50),
          engagement_level VARCHAR(50),
          confidence DOUBLE PRECISION NOT NULL,
          abstention_reason VARCHAR(50),
          reasoning JSONB DEFAULT '{}',
          behavioral_signals JSONB DEFAULT '{}',
          content_preferences VARCHAR(255)[] DEFAULT '{}',
          interaction_patterns JSONB DEFAULT '{}',
          metadata JSONB DEFAULT '{}',
          model_version VARCHAR(20) DEFAULT '1.0.0',
          inference_timestamp TIMESTAMP,
          inserted_at TIMESTAMP NOT NULL DEFAULT NOW(),
          updated_at TIMESTAMP NOT NULL DEFAULT NOW()
        );

        CREATE INDEX visitor_inferences_session_id_idx ON visitor_inferences(session_id);
        CREATE INDEX visitor_inferences_confidence_idx ON visitor_inferences(confidence);
        CREATE INDEX visitor_inferences_primary_role_idx ON visitor_inferences(primary_role);
        CREATE INDEX visitor_inferences_decision_authority_idx ON visitor_inferences(decision_authority);
        CREATE INDEX visitor_inferences_abstention_reason_idx ON visitor_inferences(abstention_reason);
        CREATE INDEX visitor_inferences_session_timestamp_idx ON visitor_inferences(session_id, inference_timestamp);
      END IF;
    END
    $$;
    """

    # Add comments for documentation
    execute "COMMENT ON TABLE visitor_sessions IS 'Visitor session data with 30-day retention policy';"

    execute "COMMENT ON TABLE visitor_events IS 'Visitor event stream with 30-day retention policy';"

    execute "COMMENT ON TABLE visitor_candidates IS 'Identified visitor candidates with SafeCandidate epistemic confidence';"

    execute "COMMENT ON TABLE visitor_inferences IS 'Behavioral inferences with EpistemicGuard thresholds';"
  end

  def down do
    # Drop tables in reverse order (dependencies first)
    execute "DROP TABLE IF EXISTS visitor_inferences CASCADE;"
    execute "DROP TABLE IF EXISTS visitor_candidates CASCADE;"
    execute "DROP TABLE IF EXISTS visitor_events CASCADE;"
    execute "DROP TABLE IF EXISTS visitor_sessions CASCADE;"
  end
end
