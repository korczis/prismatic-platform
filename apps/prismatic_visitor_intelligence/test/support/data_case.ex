defmodule PrismaticVisitorIntelligence.DataCase do
  @moduledoc """
  This module defines the setup for tests requiring
  access to the application's data layer.

  You may define functions here to be used as helpers in
  your tests.
  """

  use ExUnit.CaseTemplate

  using do
    quote do
      import PrismaticVisitorIntelligence.DataCase
      import PrismaticVisitorIntelligence.TestHelpers

      alias PrismaticVisitorIntelligence.Context
      alias PrismaticVisitorIntelligence.Cache
    end
  end

  setup tags do
    # Set up Ecto sandbox - checkout connection for test isolation
    :ok = Ecto.Adapters.SQL.Sandbox.checkout(Prismatic.Repo)

    # Allow async tests to share the connection if needed
    unless Map.get(tags, :async) do
      Ecto.Adapters.SQL.Sandbox.mode(Prismatic.Repo, {:shared, self()})
    end

    # Create test database tables (simplified versions without TimescaleDB)
    setup_test_database_tables()

    # Start cache if not already started
    if Process.whereis(PrismaticVisitorIntelligence.Cache) == nil do
      {:ok, _} = PrismaticVisitorIntelligence.Cache.start_link([])
    end

    # Setup test tables (only if TestHelpers module is available)
    if Code.ensure_loaded?(PrismaticVisitorIntelligence.TestHelpers) do
      if function_exported?(PrismaticVisitorIntelligence.TestHelpers, :setup_test_tables, 0) do
        PrismaticVisitorIntelligence.TestHelpers.setup_test_tables()

        # Clean up after test
        on_exit(fn ->
          if function_exported?(PrismaticVisitorIntelligence.TestHelpers, :cleanup_test_tables, 0) do
            PrismaticVisitorIntelligence.TestHelpers.cleanup_test_tables()
          end
        end)
      end
    end

    :ok
  end

  defp setup_test_database_tables do
    # Create visitor_sessions table if it doesn't exist
    Ecto.Adapters.SQL.query!(Prismatic.Repo, """
    CREATE TABLE IF NOT EXISTS visitor_sessions (
      session_id UUID PRIMARY KEY,
      fingerprint TEXT NOT NULL,
      visitor_id UUID,
      company_profile_id UUID,
      ip_address INET NOT NULL,
      user_agent TEXT,
      country_code TEXT,
      region TEXT,
      city TEXT,
      timezone TEXT,
      latitude FLOAT,
      longitude FLOAT,
      device_type TEXT,
      os TEXT,
      browser TEXT,
      screen_resolution TEXT,
      page_views INTEGER DEFAULT 0,
      total_duration_ms INTEGER DEFAULT 0,
      bounce_rate FLOAT,
      engagement_score FLOAT DEFAULT 0.0,
      intent_score FLOAT DEFAULT 0.0,
      intent_classification TEXT,
      company_name TEXT,
      company_domain TEXT,
      company_industry TEXT,
      company_size TEXT,
      company_revenue_range TEXT,
      company_confidence FLOAT,
      utm_source TEXT,
      utm_medium TEXT,
      utm_campaign TEXT,
      utm_term TEXT,
      utm_content TEXT,
      referrer_url TEXT,
      referrer_domain TEXT,
      traffic_source TEXT,
      consent_given BOOLEAN DEFAULT FALSE,
      consent_timestamp TIMESTAMP,
      data_retention_expires_at TIMESTAMP,
      metadata JSONB DEFAULT '{}',
      tags TEXT[] DEFAULT '{}',
      first_seen_at TIMESTAMP NOT NULL,
      last_activity_at TIMESTAMP NOT NULL,
      session_ended_at TIMESTAMP,
      is_active BOOLEAN DEFAULT TRUE,
      inserted_at TIMESTAMP NOT NULL DEFAULT NOW(),
      updated_at TIMESTAMP NOT NULL DEFAULT NOW()
    )
    """)

    # Create visitor_events table if it doesn't exist
    Ecto.Adapters.SQL.query!(Prismatic.Repo, """
    CREATE TABLE IF NOT EXISTS visitor_events (
      id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
      event_id UUID NOT NULL,
      session_id UUID REFERENCES visitor_sessions(session_id) ON DELETE CASCADE,
      visitor_id UUID,
      event_type TEXT NOT NULL,
      event_category TEXT,
      event_action TEXT,
      event_label TEXT,
      event_value FLOAT,
      page_url TEXT,
      page_path TEXT,
      page_title TEXT,
      page_category TEXT,
      element_id TEXT,
      element_class TEXT,
      element_text TEXT,
      click_x INTEGER,
      click_y INTEGER,
      time_on_page_ms INTEGER,
      scroll_depth_percentage INTEGER,
      page_load_time_ms INTEGER,
      dom_ready_time_ms INTEGER,
      form_id TEXT,
      form_name TEXT,
      form_fields_completed INTEGER,
      form_fields_total INTEGER,
      form_submission_success BOOLEAN,
      content_id TEXT,
      content_type TEXT,
      content_interaction_type TEXT,
      content_consumption_percentage INTEGER,
      conversion_type TEXT,
      conversion_value DECIMAL,
      conversion_currency TEXT,
      experiment_id TEXT,
      experiment_variant TEXT,
      viewport_width INTEGER,
      viewport_height INTEGER,
      screen_width INTEGER,
      screen_height INTEGER,
      connection_type TEXT,
      connection_speed TEXT,
      custom_properties JSONB DEFAULT '{}',
      metadata JSONB DEFAULT '{}',
      referrer_domain TEXT,
      timestamp TIMESTAMP NOT NULL,
      inserted_at TIMESTAMP NOT NULL DEFAULT NOW()
    )
    """)

    :ok
  rescue
    # If tables already exist, that's fine
    _e in Postgrex.Error -> :ok
  end
end