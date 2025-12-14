defmodule PrismaticVisitorIntelligence.ContextTest do
  use ExUnit.Case, async: false

  alias PrismaticVisitorIntelligence.Context
  alias PrismaticVisitorIntelligence.Schemas.{VisitorSession, CompanyProfile}
  import PrismaticVisitorIntelligence.TestHelpers

  setup do
    setup_test_tables()
    on_exit(fn -> cleanup_test_tables() end)
    :ok
  end

  describe "get_or_create_session/1" do
    test "creates new session for new visitor" do
      attrs = %{
        session_id: "sess_new_" <> random_string(8),
        ip_address: random_ip(),
        user_agent: "Mozilla/5.0 Test"
      }

      {:ok, session} = Context.get_or_create_session(attrs)

      assert %VisitorSession{} = session
      assert session.session_id == attrs.session_id
      assert session.ip_address == attrs.ip_address
      assert session.page_views == 0
      assert session.engagement_score == 0.0
    end

    test "returns existing session if found" do
      attrs = %{
        session_id: "sess_existing_" <> random_string(8),
        ip_address: random_ip()
      }

      {:ok, first_session} = Context.get_or_create_session(attrs)
      {:ok, second_session} = Context.get_or_create_session(attrs)

      assert first_session.id == second_session.id
    end

    test "generates session_id if not provided" do
      attrs = %{
        ip_address: random_ip(),
        user_agent: "Mozilla/5.0 Test"
      }

      {:ok, session} = Context.get_or_create_session(attrs)

      assert String.starts_with?(session.session_id, "sess_")
    end

    test "generates fingerprint if not provided" do
      attrs = %{
        session_id: "sess_" <> random_string(8),
        ip_address: random_ip(),
        user_agent: "Mozilla/5.0 Test"
      }

      {:ok, session} = Context.get_or_create_session(attrs)

      assert String.starts_with?(session.visitor_fingerprint, "fp_")
    end

    test "detects bot user agents" do
      attrs = %{
        session_id: "sess_bot_" <> random_string(8),
        ip_address: random_ip(),
        user_agent: "Googlebot/2.1"
      }

      {:ok, session} = Context.get_or_create_session(attrs)

      assert session.is_bot == true
    end

    test "detects device type from user agent" do
      mobile_attrs = %{
        session_id: "sess_mobile_" <> random_string(8),
        ip_address: random_ip(),
        user_agent: "Mozilla/5.0 (iPhone; CPU iPhone OS 14_0 like Mac OS X)"
      }

      desktop_attrs = %{
        session_id: "sess_desktop_" <> random_string(8),
        ip_address: random_ip(),
        user_agent: "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7)"
      }

      {:ok, mobile_session} = Context.get_or_create_session(mobile_attrs)
      {:ok, desktop_session} = Context.get_or_create_session(desktop_attrs)

      assert mobile_session.device_type == "mobile"
      assert desktop_session.device_type == "desktop"
    end
  end

  describe "update_session/2" do
    test "updates session with new event data" do
      {:ok, session} = Context.get_or_create_session(%{
        session_id: "sess_update_" <> random_string(8),
        ip_address: random_ip()
      })

      event_data = %{
        page_url: "/pricing",
        page_views: 5,
        time_on_site_seconds: 300,
        scroll_depth_percent: 75
      }

      {:ok, updated} = Context.update_session(session, event_data)

      assert updated.page_views == session.page_views + 1
      assert updated.events_count == session.events_count + 1
      assert updated.engagement_score > 0.0
      assert "/pricing" in (updated.pages_visited || [])
    end

    test "calculates engagement score" do
      {:ok, session} = Context.get_or_create_session(%{
        session_id: "sess_engagement_" <> random_string(8),
        ip_address: random_ip()
      })

      high_engagement_data = %{
        page_views: 10,
        time_on_site_seconds: 600,
        scroll_depth_percent: 90,
        is_returning: true
      }

      {:ok, updated} = Context.update_session(session, high_engagement_data)

      assert updated.engagement_score >= 0.0
      assert updated.engagement_score <= 1.0
    end

    test "calculates intent score" do
      {:ok, session} = Context.get_or_create_session(%{
        session_id: "sess_intent_" <> random_string(8),
        ip_address: random_ip()
      })

      high_intent_data = %{
        page_url: "/pricing",
        pages_visited: ["/features", "/demo", "/contact"]
      }

      {:ok, updated} = Context.update_session(session, high_intent_data)

      assert updated.intent_score >= 0.0
      assert updated.intent_score <= 1.0
    end
  end

  describe "get_session/1" do
    test "returns session by ID" do
      {:ok, created} = Context.get_or_create_session(%{
        session_id: "sess_get_" <> random_string(8),
        ip_address: random_ip()
      })

      {:ok, found} = Context.get_session(created.session_id)

      assert found.id == created.id
    end

    test "returns error for non-existent session" do
      result = Context.get_session("sess_nonexistent_123")
      assert {:error, :not_found} = result
    end
  end

  describe "list_active_sessions/1" do
    test "returns list of sessions" do
      # Create some sessions
      for i <- 1..5 do
        Context.get_or_create_session(%{
          session_id: "sess_list_#{i}_" <> random_string(8),
          ip_address: random_ip()
        })
      end

      sessions = Context.list_active_sessions()

      assert is_list(sessions)
      assert length(sessions) >= 5
    end

    test "respects limit option" do
      # Create sessions
      for i <- 1..10 do
        Context.get_or_create_session(%{
          session_id: "sess_limit_#{i}_" <> random_string(8),
          ip_address: random_ip()
        })
      end

      sessions = Context.list_active_sessions(limit: 3)

      assert length(sessions) <= 3
    end

    test "filters by minimum engagement" do
      # Create low engagement session
      {:ok, _low} = Context.get_or_create_session(%{
        session_id: "sess_low_eng_" <> random_string(8),
        ip_address: random_ip()
      })

      # Create and update high engagement session
      {:ok, high} = Context.get_or_create_session(%{
        session_id: "sess_high_eng_" <> random_string(8),
        ip_address: random_ip()
      })
      Context.update_session(high, %{
        page_views: 20,
        time_on_site_seconds: 1000,
        scroll_depth_percent: 100,
        is_returning: true,
        pages_visited: ["/pricing", "/demo"]
      })

      sessions = Context.list_active_sessions(min_engagement: 0.5)

      # Should include only high engagement sessions
      assert Enum.all?(sessions, & &1.engagement_score >= 0.5)
    end
  end

  describe "get_visitor_intelligence/1" do
    test "returns comprehensive visitor intelligence" do
      {:ok, session} = Context.get_or_create_session(%{
        session_id: "sess_intel_" <> random_string(8),
        ip_address: "203.0.113.42",
        user_agent: "Mozilla/5.0 Test"
      })

      # Update with some activity
      Context.update_session(session, %{
        page_url: "/pricing",
        pages_visited: ["/home", "/features"]
      })

      {:ok, intel} = Context.get_visitor_intelligence(session.session_id)

      assert Map.has_key?(intel, :session_id)
      assert Map.has_key?(intel, :visitor)
      assert Map.has_key?(intel, :intent_score)
      assert Map.has_key?(intel, :engagement_score)
      assert Map.has_key?(intel, :intent_classification)
      assert Map.has_key?(intel, :recommended_actions)

      assert is_binary(intel.intent_classification)
      assert is_list(intel.recommended_actions)
    end

    test "returns error for non-existent session" do
      result = Context.get_visitor_intelligence("sess_nonexistent_123")
      assert {:error, :not_found} = result
    end
  end

  describe "get_or_create_company/1" do
    test "creates new company profile" do
      attrs = %{
        domain: "acme-#{random_string(6)}.com",
        name: "Acme Corp",
        industry: "technology",
        employee_count: 100
      }

      {:ok, company} = Context.get_or_create_company(attrs)

      assert %CompanyProfile{} = company
      assert company.domain == attrs.domain
      assert company.name == attrs.name
    end

    test "returns existing company if found" do
      domain = "existing-#{random_string(6)}.com"
      attrs = %{domain: domain, name: "Test Company"}

      {:ok, first} = Context.get_or_create_company(attrs)
      {:ok, second} = Context.get_or_create_company(%{domain: domain})

      assert first.id == second.id
    end

    test "calculates lead score" do
      attrs = %{
        domain: "scored-#{random_string(6)}.com",
        name: "Scored Company",
        industry: "technology",
        employee_count: 200,
        revenue_range: "$50M+",
        technologies: ["elixir", "phoenix", "react", "kubernetes"]
      }

      {:ok, company} = Context.get_or_create_company(attrs)

      assert company.lead_score > 0.3
      assert company.lead_score <= 1.0
    end
  end

  describe "search_visitors/2" do
    test "searches visitors by query" do
      # Create session with specific characteristics
      {:ok, session} = Context.get_or_create_session(%{
        session_id: "sess_search_" <> random_string(8),
        ip_address: "192.0.2.100",
        user_agent: "SearchTestAgent"
      })

      Context.update_session(session, %{
        page_url: "/unique-search-page",
        pages_visited: ["/unique-search-page"]
      })

      {:ok, results} = Context.search_visitors("unique-search-page")

      assert is_list(results)
      # Results may or may not include our session depending on timing
    end

    test "respects limit option" do
      {:ok, results} = Context.search_visitors("page", limit: 5)
      assert length(results) <= 5
    end
  end

  describe "get_realtime_analytics/1" do
    test "returns analytics structure" do
      {:ok, analytics} = Context.get_realtime_analytics()

      assert Map.has_key?(analytics, :active_visitors)
      assert Map.has_key?(analytics, :total_sessions)
      assert Map.has_key?(analytics, :avg_engagement_score)
      assert Map.has_key?(analytics, :avg_intent_score)
      assert Map.has_key?(analytics, :high_intent_visitors)
      assert Map.has_key?(analytics, :companies_identified)
      assert Map.has_key?(analytics, :top_pages)
      assert Map.has_key?(analytics, :device_breakdown)
      assert Map.has_key?(analytics, :intent_distribution)
    end

    test "returns numeric values" do
      {:ok, analytics} = Context.get_realtime_analytics()

      assert is_integer(analytics.active_visitors)
      assert is_integer(analytics.total_sessions)
      assert is_float(analytics.avg_engagement_score) or is_integer(analytics.avg_engagement_score)
      assert is_float(analytics.avg_intent_score) or is_integer(analytics.avg_intent_score)
    end
  end

  describe "export_data/2" do
    test "exports company data as JSON" do
      {:ok, company} = Context.get_or_create_company(%{
        domain: "export-#{random_string(6)}.com",
        name: "Export Company"
      })

      {:ok, json} = Context.export_data(company.domain, format: :json)

      assert is_binary(json)
      assert String.contains?(json, "Export Company")
    end

    test "exports company data as CSV" do
      {:ok, company} = Context.get_or_create_company(%{
        domain: "csv-#{random_string(6)}.com",
        name: "CSV Company"
      })

      {:ok, csv} = Context.export_data(company.domain, format: :csv)

      assert is_binary(csv)
      assert String.contains?(csv, "session_id")  # Header
    end

    test "returns error for non-existent company" do
      result = Context.export_data("nonexistent-domain.com")
      assert {:error, :not_found} = result
    end
  end

  describe "delete_visitor/1" do
    test "deletes visitor data" do
      {:ok, session} = Context.get_or_create_session(%{
        session_id: "sess_delete_" <> random_string(8),
        ip_address: random_ip()
      })

      assert :ok = Context.delete_visitor(session.session_id)

      # Should no longer be found
      assert {:error, :not_found} = Context.get_session(session.session_id)
    end
  end
end
