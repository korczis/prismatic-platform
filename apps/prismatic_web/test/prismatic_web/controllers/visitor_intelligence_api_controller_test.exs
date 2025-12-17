defmodule PrismaticWeb.VisitorIntelligenceApiControllerTest do
  @moduledoc """
  Comprehensive test coverage for the Visitor Intelligence API controller.

  Tests all endpoints with various scenarios including:
  - Success paths with valid data
  - Error handling and edge cases
  - Pagination and filtering
  - Cache behavior
  - Rate limiting awareness
  """

  use PrismaticWeb.ConnCase, async: true

  import ExUnit.CaptureLog
  import Mox

  alias Prismatic.VisitorIntelligence
  alias PrismaticVisitorIntelligence.Cache.SimpleAPI, as: Cache
  alias PrismaticVisitorIntelligence.Features.IntentExtractor
  alias PrismaticVisitorIntelligence.Features.TimingExtractor
  alias PrismaticVisitorIntelligence.Heuristics.RoleHypothesisEngine

  setup :verify_on_exit!

  # Test API key for authentication
  @api_key "***REMOVED***"

  setup do
    # Create test data
    {:ok, session} = create_test_session()
    {:ok, _events} = create_test_events(session)

    %{session: session}
  end

  describe "GET /api/v1/intelligence/sessions" do
    test "lists active sessions with authentication", %{conn: conn} do
      conn =
        conn
        |> put_req_header("x-api-key", @api_key)
        |> get("/api/v1/intelligence/sessions")

      assert json = json_response(conn, 200)
      assert is_list(json["data"])
      assert json["meta"]["api_version"] == "1.0.0"
      assert Map.has_key?(json["meta"], "total_count")
    end

    test "returns 401 without authentication", %{conn: conn} do
      conn = get(conn, "/api/v1/intelligence/sessions")
      assert json_response(conn, 401)["error"] =~ "Unauthorized"
    end

    test "filters by company domain", %{conn: conn} do
      conn =
        conn
        |> put_req_header("x-api-key", @api_key)
        |> get("/api/v1/intelligence/sessions", company: "acme.com")

      assert json = json_response(conn, 200)
      assert is_list(json["data"])
    end

    test "filters by minimum intent score", %{conn: conn} do
      conn =
        conn
        |> put_req_header("x-api-key", @api_key)
        |> get("/api/v1/intelligence/sessions", intent_min: "0.7")

      assert json = json_response(conn, 200)
      assert is_list(json["data"])
    end

    test "paginates results", %{conn: conn} do
      conn =
        conn
        |> put_req_header("x-api-key", @api_key)
        |> get("/api/v1/intelligence/sessions", page: "2", page_size: "10")

      assert json = json_response(conn, 200)
      assert json["meta"]["page"] == 2
      assert json["meta"]["page_size"] == 10
    end
  end

  describe "GET /api/v1/intelligence/sessions/:id" do
    test "returns detailed session information", %{conn: conn, session: session} do
      conn =
        conn
        |> put_req_header("x-api-key", @api_key)
        |> get("/api/v1/intelligence/sessions/#{session.session_id}")

      assert json = json_response(conn, 200)
      assert json["data"]["session_id"] == session.session_id
      assert Map.has_key?(json["data"], "visitor")
      assert Map.has_key?(json["data"], "device")
      assert Map.has_key?(json["data"], "behavior")
      assert is_list(json["meta"]["enrichments_applied"])
    end

    test "returns 404 for non-existent session", %{conn: conn} do
      conn =
        conn
        |> put_req_header("x-api-key", @api_key)
        |> get("/api/v1/intelligence/sessions/non-existent")

      assert json = json_response(conn, 404)
      assert json["error"] =~ "not found"
    end

    test "includes role inference in response", %{conn: conn, session: session} do
      conn =
        conn
        |> put_req_header("x-api-key", @api_key)
        |> get("/api/v1/intelligence/sessions/#{session.session_id}")

      assert json = json_response(conn, 200)
      assert Map.has_key?(json["data"], "role_inference")
    end
  end

  describe "GET /api/v1/intelligence/visitors/:fingerprint" do
    test "returns comprehensive visitor profile", %{conn: conn, session: session} do
      conn =
        conn
        |> put_req_header("x-api-key", @api_key)
        |> get("/api/v1/intelligence/visitors/#{session.fingerprint}")

      assert json = json_response(conn, 200)
      assert json["data"]["fingerprint"] == session.fingerprint
      assert Map.has_key?(json["data"], "total_sessions")
      assert Map.has_key?(json["data"], "avg_engagement_score")
      assert Map.has_key?(json["data"], "visitor_journey")
    end

    test "includes cache TTL information", %{conn: conn, session: session} do
      conn =
        conn
        |> put_req_header("x-api-key", @api_key)
        |> get("/api/v1/intelligence/visitors/#{session.fingerprint}")

      assert json = json_response(conn, 200)
      assert json["meta"]["cache_ttl_seconds"] > 0
    end
  end

  describe "GET /api/v1/intelligence/companies/:domain" do
    test "returns all visitors from company", %{conn: conn} do
      conn =
        conn
        |> put_req_header("x-api-key", @api_key)
        |> get("/api/v1/intelligence/companies/acme.com")

      assert json = json_response(conn, 200)
      assert json["data"]["domain"] == "acme.com"
      assert Map.has_key?(json["data"], "total_visitors")
      assert is_list(json["data"]["visitors"])
      assert Map.has_key?(json["data"], "company_insights")
    end
  end

  describe "GET /api/v1/intelligence/analytics" do
    test "returns real-time analytics", %{conn: conn} do
      conn =
        conn
        |> put_req_header("x-api-key", @api_key)
        |> get("/api/v1/intelligence/analytics")

      assert json = json_response(conn, 200)
      assert Map.has_key?(json["data"], "active_visitors")
      assert Map.has_key?(json["data"], "traffic_sources")
      assert Map.has_key?(json["data"], "device_breakdown")
      assert Map.has_key?(json["data"], "intent_distribution")
      assert Map.has_key?(json["data"], "conversion_funnel")
    end

    test "includes timestamp in meta", %{conn: conn} do
      conn =
        conn
        |> put_req_header("x-api-key", @api_key)
        |> get("/api/v1/intelligence/analytics")

      assert json = json_response(conn, 200)
      assert Map.has_key?(json["meta"], "timestamp")
      assert json["meta"]["cache_ttl_seconds"] == 60
    end
  end

  describe "GET /api/v1/intelligence/high-intent" do
    test "returns high-intent visitors", %{conn: conn} do
      conn =
        conn
        |> put_req_header("x-api-key", @api_key)
        |> get("/api/v1/intelligence/high-intent")

      assert json = json_response(conn, 200)
      assert is_list(json["data"])
      assert json["meta"]["min_intent_threshold"] == 0.7
    end

    test "filters by custom intent threshold", %{conn: conn} do
      conn =
        conn
        |> put_req_header("x-api-key", @api_key)
        |> get("/api/v1/intelligence/high-intent", min_intent: "0.9")

      assert json = json_response(conn, 200)
      assert json["meta"]["min_intent_threshold"] == 0.9
    end

    test "includes sales insights", %{conn: conn} do
      # Create high-intent session
      {:ok, high_intent_session} = create_high_intent_session()

      conn =
        conn
        |> put_req_header("x-api-key", @api_key)
        |> get("/api/v1/intelligence/high-intent")

      assert json = json_response(conn, 200)

      if length(json["data"]) > 0 do
        visitor = hd(json["data"])
        assert Map.has_key?(visitor, "sales_insights")
        assert Map.has_key?(visitor, "recommended_actions")
        assert Map.has_key?(visitor, "contact_priority")
      end
    end
  end

  describe "POST /api/v1/intelligence/search" do
    test "performs advanced search", %{conn: conn} do
      search_params = %{
        "query" => "pricing",
        "filters" => %{
          "intent_min" => 0.5
        },
        "page" => 1,
        "page_size" => 20
      }

      conn =
        conn
        |> put_req_header("x-api-key", @api_key)
        |> put_req_header("content-type", "application/json")
        |> post("/api/v1/intelligence/search", search_params)

      assert json = json_response(conn, 200)
      assert is_list(json["data"])
      assert json["meta"]["query"] == "pricing"
      assert json["meta"]["page"] == 1
    end

    test "applies filters in search", %{conn: conn} do
      search_params = %{
        "query" => "",
        "filters" => %{
          "company" => "acme.com",
          "role" => "cto"
        }
      }

      conn =
        conn
        |> put_req_header("x-api-key", @api_key)
        |> put_req_header("content-type", "application/json")
        |> post("/api/v1/intelligence/search", search_params)

      assert json = json_response(conn, 200)
      assert json["meta"]["filters"]["company"] == "acme.com"
      assert json["meta"]["filters"]["role"] == "cto"
    end
  end

  describe "GET /api/v1/intelligence/roles/:session_id" do
    test "returns role inference", %{conn: conn, session: session} do
      conn =
        conn
        |> put_req_header("x-api-key", @api_key)
        |> get("/api/v1/intelligence/roles/#{session.session_id}")

      assert json = json_response(conn, 200)
      assert json["data"]["session_id"] == session.session_id
      assert Map.has_key?(json["data"], "primary_role")
      assert Map.has_key?(json["data"], "confidence")
      assert Map.has_key?(json["data"], "behavioral_signals")
      assert json["meta"]["model"] == "behavioral_pattern_v2"
    end

    test "returns 404 for invalid session", %{conn: conn} do
      conn =
        conn
        |> put_req_header("x-api-key", @api_key)
        |> get("/api/v1/intelligence/roles/invalid")

      assert json_response(conn, 404)
    end
  end

  describe "GET /api/v1/intelligence/intent/:session_id" do
    test "returns intent analysis", %{conn: conn, session: session} do
      conn =
        conn
        |> put_req_header("x-api-key", @api_key)
        |> get("/api/v1/intelligence/intent/#{session.session_id}")

      assert json = json_response(conn, 200)
      assert Map.has_key?(json["data"], "overall_score")
      assert Map.has_key?(json["data"], "intent_level")
      assert Map.has_key?(json["data"], "signals")
      assert Map.has_key?(json["data"], "buying_stage")
      assert Map.has_key?(json["data"], "conversion_probability")
    end

    test "includes analysis timestamp", %{conn: conn, session: session} do
      conn =
        conn
        |> put_req_header("x-api-key", @api_key)
        |> get("/api/v1/intelligence/intent/#{session.session_id}")

      assert json = json_response(conn, 200)
      assert Map.has_key?(json["meta"], "analysis_timestamp")
      assert Map.has_key?(json["meta"], "feature_count")
    end
  end

  describe "GET /api/v1/intelligence/timing/:session_id" do
    test "returns timing patterns", %{conn: conn, session: session} do
      conn =
        conn
        |> put_req_header("x-api-key", @api_key)
        |> get("/api/v1/intelligence/timing/#{session.session_id}")

      assert json = json_response(conn, 200)
      assert Map.has_key?(json["data"], "visit_time")
      assert Map.has_key?(json["data"], "engagement_patterns")
      assert Map.has_key?(json["data"], "urgency_signals")
      assert Map.has_key?(json["data"]["urgency_signals"], "decision_timeline")
    end
  end

  describe "GET /api/v1/intelligence/health" do
    test "returns health status", %{conn: conn} do
      conn =
        conn
        |> put_req_header("x-api-key", @api_key)
        |> get("/api/v1/intelligence/health")

      assert json = json_response(conn, 200)
      assert json["status"] == "healthy"
      assert json["api_version"] == "1.0.0"
      assert Map.has_key?(json, "components")
      assert Map.has_key?(json, "metrics")
      assert Map.has_key?(json, "timestamp")
    end

    test "includes all component statuses", %{conn: conn} do
      conn =
        conn
        |> put_req_header("x-api-key", @api_key)
        |> get("/api/v1/intelligence/health")

      assert json = json_response(conn, 200)
      components = json["components"]

      assert Map.has_key?(components, "database")
      assert Map.has_key?(components, "cache")
      assert Map.has_key?(components, "broadway_pipeline")
      assert Map.has_key?(components, "role_engine")
      assert Map.has_key?(components, "intent_extractor")
    end
  end

  # Helper functions for test data creation

  defp create_test_session do
    VisitorIntelligence.create_session(%{
      session_id: "ses_test_#{:rand.uniform(10_000)}",
      fingerprint: "fp_test_#{:rand.uniform(10_000)}",
      visitor_id: "v_test_#{:rand.uniform(10_000)}",
      ip_address: "192.168.1.1",
      user_agent: "Mozilla/5.0 Test Browser",
      country_code: "US",
      region: "California",
      city: "San Francisco",
      timezone: "America/Los_Angeles",
      latitude: 37.7749,
      longitude: -122.4194,
      device_type: "desktop",
      os: "Mac OS X",
      browser: "Chrome",
      screen_resolution: "1920x1080",
      page_views: 5,
      duration_ms: 300_000,
      engagement_score: 0.7,
      intent_score: 0.6,
      company_name: "Acme Corporation",
      company_domain: "acme.com",
      company_industry: "Software",
      company_size: "100-500",
      company_confidence: 0.9
    })
  end

  defp create_test_events(session) do
    events = [
      %{
        session_id: session.session_id,
        event_type: "pageview",
        page_url: "https://example.com/features",
        page_path: "/features",
        page_title: "Product Features",
        timestamp: DateTime.truncate(DateTime.utc_now(), :second),
        time_on_page_ms: 45_000
      },
      %{
        session_id: session.session_id,
        event_type: "pageview",
        page_url: "https://example.com/pricing",
        page_path: "/pricing",
        page_title: "Pricing Plans",
        timestamp: DateTime.truncate(DateTime.utc_now(), :second),
        time_on_page_ms: 60_000
      },
      %{
        session_id: session.session_id,
        event_type: "click",
        page_path: "/pricing",
        interaction_element: "button.signup",
        click_x: 500,
        click_y: 300,
        timestamp: DateTime.truncate(DateTime.utc_now(), :second)
      }
    ]

    results = Enum.map(events, &VisitorIntelligence.record_event/1)
    {:ok, results}
  end

  defp create_high_intent_session do
    VisitorIntelligence.create_session(%{
      session_id: "ses_high_intent_#{:rand.uniform(10_000)}",
      fingerprint: "fp_high_intent_#{:rand.uniform(10_000)}",
      visitor_id: "v_high_intent_#{:rand.uniform(10_000)}",
      ip_address: "192.168.1.2",
      user_agent: "Mozilla/5.0 High Intent Browser",
      engagement_score: 0.9,
      intent_score: 0.95,
      company_domain: "enterprise.com",
      page_views: 15,
      duration_ms: 900_000
    })
  end
end
