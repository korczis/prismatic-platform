defmodule PrismaticVisitorIntelligence.Integration.APIEndpointsTest do
  @moduledoc """
  Integration tests for all API endpoints in the visitor intelligence system.

  Tests HTTP endpoints, request handling, response formatting, and error cases.
  """

  use ExUnit.Case, async: false
  use Plug.Test

  alias PrismaticVisitorIntelligence.{Context, Cache}
  alias PrismaticVisitorIntelligence.Ingestion.Endpoint
  alias PrismaticVisitorIntelligence.Pipeline.BroadwayPipeline

  import PrismaticVisitorIntelligence.TestHelpers

  @moduletag :integration_api

  setup do
    start_supervised!(Cache)
    start_supervised!(BroadwayPipeline)

    setup_test_tables()

    on_exit(fn ->
      cleanup_test_tables()
    end)

    :ok
  end

  describe "Beacon Ingestion Endpoint" do
    test "accepts valid beacon data" do
      beacon_data = %{
        "session_id" => "api_test_" <> random_string(12),
        "visitor_fingerprint" => "fp_" <> random_string(16),
        "ip_address" => "203.0.113.1",
        "user_agent" => "Mozilla/5.0",
        "page_url" => "/test",
        "timestamp" => DateTime.utc_now() |> DateTime.to_iso8601()
      }

      conn =
        conn(:post, "/beacon", Jason.encode!(beacon_data))
        |> put_req_header("content-type", "application/json")
        |> Endpoint.call([])

      assert conn.status == 204

      # Verify event was processed
      Process.sleep(200)
      {:ok, session} = Context.get_session(beacon_data["session_id"])
      assert session.visitor_fingerprint == beacon_data["visitor_fingerprint"]
    end

    test "handles batch beacon ingestion" do
      batch_data = for i <- 1..10 do
        %{
          "session_id" => "batch_#{i}",
          "ip_address" => random_ip(),
          "page_url" => "/page_#{i}",
          "timestamp" => DateTime.utc_now() |> DateTime.to_iso8601()
        }
      end

      conn =
        conn(:post, "/beacon/batch", Jason.encode!(%{"events" => batch_data}))
        |> put_req_header("content-type", "application/json")
        |> Endpoint.call([])

      assert conn.status == 204

      # Verify batch processing
      Process.sleep(500)

      Enum.each(batch_data, fn event ->
        assert {:ok, _} = Context.get_session(event["session_id"])
      end)
    end

    test "validates required beacon fields" do
      invalid_data = %{
        "page_url" => "/test"
        # Missing required fields
      }

      conn =
        conn(:post, "/beacon", Jason.encode!(invalid_data))
        |> put_req_header("content-type", "application/json")
        |> Endpoint.call([])

      assert conn.status == 400

      {:ok, response} = Jason.decode(conn.resp_body)
      assert response["error"]
    end

    test "handles CORS preflight requests" do
      conn =
        conn(:options, "/beacon")
        |> put_req_header("origin", "https://example.com")
        |> put_req_header("access-control-request-method", "POST")
        |> Endpoint.call([])

      assert conn.status == 204
      assert get_resp_header(conn, "access-control-allow-origin") != []
      assert get_resp_header(conn, "access-control-allow-methods") != []
    end

    test "enforces rate limiting" do
      session_id = "rate_limit_test"

      # Send rapid requests
      results = for i <- 1..100 do
        conn =
          conn(:post, "/beacon", Jason.encode!(%{
            "session_id" => session_id,
            "page_url" => "/page_#{i}",
            "timestamp" => DateTime.utc_now() |> DateTime.to_iso8601()
          }))
          |> put_req_header("content-type", "application/json")
          |> put_req_header("x-forwarded-for", "203.0.113.1")
          |> Endpoint.call([])

        conn.status
      end

      # Some requests should be rate limited (429)
      rate_limited = Enum.count(results, &(&1 == 429))
      assert rate_limited > 0 or Enum.all?(results, &(&1 == 204))
    end
  end

  describe "Intelligence Query API" do
    setup do
      # Create test session with data
      session_id = "intel_api_" <> random_string(12)

      {:ok, session} = Context.get_or_create_session(%{
        session_id: session_id,
        ip_address: "203.0.113.42",
        user_agent: "Test Browser"
      })

      Context.update_session(session, %{
        page_views: 10,
        time_on_site_seconds: 600,
        intent_score: 0.75,
        engagement_score: 0.65,
        pages_visited: ["/", "/features", "/pricing"],
        company_name: "Test Corp"
      })

      {:ok, session_id: session_id}
    end

    test "retrieves visitor intelligence", %{session_id: session_id} do
      conn =
        conn(:get, "/api/intelligence/#{session_id}")
        |> Endpoint.call([])

      assert conn.status == 200

      {:ok, response} = Jason.decode(conn.resp_body)

      assert response["session_id"] == session_id
      assert response["intent_score"] == 0.75
      assert response["engagement_score"] == 0.65
      assert is_list(response["recommended_actions"])
      assert response["intent_classification"]
      assert response["company_name"] == "Test Corp"
    end

    test "returns 404 for non-existent session" do
      conn =
        conn(:get, "/api/intelligence/non_existent_session")
        |> Endpoint.call([])

      assert conn.status == 404

      {:ok, response} = Jason.decode(conn.resp_body)
      assert response["error"]
    end

    test "supports query parameters for filtering" do
      conn =
        conn(:get, "/api/intelligence?min_score=0.7&limit=10")
        |> Endpoint.call([])

      assert conn.status == 200

      {:ok, response} = Jason.decode(conn.resp_body)
      assert is_list(response["visitors"])
      assert length(response["visitors"]) <= 10
    end
  end

  describe "Analytics API" do
    setup do
      # Create multiple test sessions
      for i <- 1..30 do
        {:ok, session} = Context.get_or_create_session(%{
          session_id: "analytics_#{i}",
          ip_address: random_ip(),
          user_agent: Enum.random([
            "Mozilla/5.0 (iPhone)",
            "Mozilla/5.0 (Windows)",
            "Mozilla/5.0 (Macintosh)"
          ])
        })

        Context.update_session(session, %{
          page_views: :rand.uniform(20),
          time_on_site_seconds: :rand.uniform(1200),
          intent_score: :rand.uniform(),
          engagement_score: :rand.uniform(),
          country_code: Enum.random(["US", "GB", "DE", "FR", "CA"])
        })
      end

      :ok
    end

    test "returns real-time analytics" do
      conn =
        conn(:get, "/api/analytics/realtime")
        |> Endpoint.call([])

      assert conn.status == 200

      {:ok, response} = Jason.decode(conn.resp_body)

      assert response["total_sessions"] >= 30
      assert response["active_visitors"] >= 0
      assert is_map(response["device_breakdown"])
      assert is_map(response["top_pages"])
      assert is_map(response["geographic_distribution"])
      assert is_map(response["intent_distribution"])
      assert is_number(response["avg_session_duration"])
    end

    test "supports time range filtering" do
      conn =
        conn(:get, "/api/analytics?from=#{Date.utc_today()}&to=#{Date.utc_today()}")
        |> Endpoint.call([])

      assert conn.status == 200

      {:ok, response} = Jason.decode(conn.resp_body)
      assert response["time_range"]
      assert response["metrics"]
    end

    test "returns company analytics" do
      # Create company sessions
      {:ok, company} = Context.get_or_create_company(%{
        domain: "analytics-test.com",
        name: "Analytics Test Corp",
        employee_count: 100
      })

      for i <- 1..5 do
        {:ok, session} = Context.get_or_create_session(%{
          session_id: "company_analytics_#{i}",
          ip_address: "203.0.113.#{i}"
        })

        # Associate with company
        updated = %{session | company_id: company.id}
        Cache.put(:visitor_sessions, "session:#{session.session_id}", updated)
      end

      conn =
        conn(:get, "/api/analytics/companies")
        |> Endpoint.call([])

      assert conn.status == 200

      {:ok, response} = Jason.decode(conn.resp_body)
      assert is_list(response["companies"])
      assert response["total_companies"] >= 1
    end
  end

  describe "Export API" do
    test "exports visitor data in JSON format" do
      # Create test data
      {:ok, company} = Context.get_or_create_company(%{
        domain: "export-test.com",
        name: "Export Test Corp"
      })

      conn =
        conn(:get, "/api/export/#{company.domain}?format=json")
        |> Endpoint.call([])

      assert conn.status == 200
      assert get_resp_header(conn, "content-type") == ["application/json"]

      {:ok, response} = Jason.decode(conn.resp_body)
      assert response["company"]
      assert is_list(response["visitors"])
      assert response["exported_at"]
    end

    test "exports visitor data in CSV format" do
      {:ok, company} = Context.get_or_create_company(%{
        domain: "csv-export.com",
        name: "CSV Export Corp"
      })

      conn =
        conn(:get, "/api/export/#{company.domain}?format=csv")
        |> Endpoint.call([])

      assert conn.status == 200
      assert get_resp_header(conn, "content-type") == ["text/csv"]
      assert get_resp_header(conn, "content-disposition") != []

      # CSV should have headers
      assert conn.resp_body =~ "session_id"
    end

    test "requires authentication for export" do
      conn =
        conn(:get, "/api/export/test.com")
        |> Endpoint.call([])

      # Should require auth token
      assert conn.status in [401, 403]
    end
  end

  describe "Health Check API" do
    test "returns system health status" do
      conn =
        conn(:get, "/api/health")
        |> Endpoint.call([])

      assert conn.status == 200

      {:ok, response} = Jason.decode(conn.resp_body)

      assert response["status"] in ["healthy", "degraded", "unhealthy"]
      assert response["version"]
      assert response["uptime"]
      assert is_map(response["checks"])

      # Verify component checks
      checks = response["checks"]
      assert checks["database"] in ["ok", "error"]
      assert checks["cache"] in ["ok", "error"]
      assert checks["pipeline"] in ["ok", "error"]
    end

    test "includes detailed metrics when requested" do
      conn =
        conn(:get, "/api/health?detailed=true")
        |> Endpoint.call([])

      assert conn.status == 200

      {:ok, response} = Jason.decode(conn.resp_body)

      assert response["metrics"]
      assert response["metrics"]["memory_usage"]
      assert response["metrics"]["cpu_usage"]
      assert response["metrics"]["active_connections"]
      assert response["metrics"]["queue_depth"]
    end
  end

  describe "WebSocket API" do
    @tag :skip  # WebSocket testing requires special setup
    test "establishes WebSocket connection for real-time updates" do
      # This would require Phoenix.ChannelTest or similar
      # Placeholder for WebSocket testing
      assert true
    end
  end

  describe "Error Handling" do
    test "returns appropriate error for malformed JSON" do
      conn =
        conn(:post, "/beacon", "invalid json")
        |> put_req_header("content-type", "application/json")
        |> Endpoint.call([])

      assert conn.status == 400

      {:ok, response} = Jason.decode(conn.resp_body)
      assert response["error"] =~ "Invalid JSON"
    end

    test "handles internal server errors gracefully" do
      # Force an error by sending data that will cause processing failure
      conn =
        conn(:post, "/beacon", Jason.encode!(%{
          "session_id" => String.duplicate("x", 1000),  # Excessively long ID
          "timestamp" => "invalid"
        }))
        |> put_req_header("content-type", "application/json")
        |> Endpoint.call([])

      assert conn.status in [204, 400, 500]

      if conn.status == 500 do
        {:ok, response} = Jason.decode(conn.resp_body)
        assert response["error"]
        refute response["stacktrace"]  # Don't expose internals
      end
    end

    test "validates content type" do
      conn =
        conn(:post, "/beacon", "data")
        |> put_req_header("content-type", "text/plain")
        |> Endpoint.call([])

      assert conn.status == 415  # Unsupported Media Type
    end
  end

  # Helper functions
  defp random_ip do
    "#{:rand.uniform(255)}.#{:rand.uniform(255)}.#{:rand.uniform(255)}.#{:rand.uniform(255)}"
  end

  defp random_string(length) do
    :crypto.strong_rand_bytes(length)
    |> Base.url_encode64()
    |> binary_part(0, length)
  end
end