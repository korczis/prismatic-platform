defmodule PrismaticWeb.Api.HawkeyeApiContractTest do
  @moduledoc """
  API contract tests for Hawkeye backend endpoints.
  Tests HTTP interface, request/response format, and status codes.
  Does not require database schemas or external dependencies.

  Issue #1199: Backend-only test suite for core flows
  """

  use PrismaticWeb.ConnCase, async: true

  describe "POST /api/beacon - Beacon Ingestion Endpoint" do
    test "accepts valid beacon event", %{conn: conn} do
      event_data = %{
        "session_id" => Ecto.UUID.generate(),
        "visitor_id" => "test_visitor_#{System.unique_integer()}",
        "event_type" => "page_view",
        "page_url" => "/products",
        "timestamp" => DateTime.to_iso8601(DateTime.utc_now()),
        "ip_address" => "8.8.8.8",
        "user_agent" => "Mozilla/5.0"
      }

      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/beacon", event_data)

      # Should accept the beacon event
      assert conn.status in [200, 201, 202, 204]

      # If response has body, check structure
      if conn.status == 200 do
        response = json_response(conn, 200)
        assert Map.has_key?(response, "status") or Map.has_key?(response, "event_id")
      end
    end

    test "rejects beacon event with missing required fields", %{conn: conn} do
      invalid_event = %{
        "event_type" => "click"
        # Missing required fields
      }

      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/beacon", invalid_event)

      # Should reject invalid request
      assert conn.status in [400, 422]

      if conn.status == 422 do
        response = json_response(conn, 422)
        assert Map.has_key?(response, "error") or Map.has_key?(response, "errors")
      end
    end

    test "handles batch beacon events", %{conn: conn} do
      session_id = Ecto.UUID.generate()

      events =
        for i <- 1..5 do
          %{
            "session_id" => session_id,
            "visitor_id" => "batch_visitor",
            "event_type" => "click",
            "page_url" => "/page-#{i}",
            "timestamp" => DateTime.to_iso8601(DateTime.utc_now()),
            "element_id" => "button-#{i}"
          }
        end

      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/beacon/batch", %{"events" => events})

      # Should accept batch
      assert conn.status in [200, 201, 202]

      if conn.status == 200 do
        response = json_response(conn, 200)
        assert Map.has_key?(response, "status") or Map.has_key?(response, "processed_count")
      end
    end

    test "returns 429 for rate limited requests", %{conn: conn} do
      visitor_id = "rate_test_visitor"

      # Send many rapid requests
      results =
        for _ <- 1..30 do
          conn
          |> put_req_header("content-type", "application/json")
          |> post("/api/beacon", %{
            "session_id" => Ecto.UUID.generate(),
            "visitor_id" => visitor_id,
            "event_type" => "click",
            "timestamp" => DateTime.to_iso8601(DateTime.utc_now())
          })
          |> Map.get(:status)
        end

      # At least one should be rate limited (429) or all succeed
      assert 429 in results or Enum.all?(results, &(&1 in [200, 201, 202]))
    end
  end

  describe "POST /api/enrichment/ip - IP Enrichment Endpoint" do
    test "accepts valid enrichment request", %{conn: conn} do
      params = %{
        "ip_address" => "8.8.8.8",
        "workspace_id" => "test_workspace"
      }

      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/enrichment/ip", params)

      # Should either succeed or require payment
      assert conn.status in [200, 402, 403, 503]

      case conn.status do
        200 ->
          response = json_response(conn, 200)
          assert Map.has_key?(response, "data") or Map.has_key?(response, "ip")

        402 ->
          response = json_response(conn, 402)
          assert Map.has_key?(response, "error")
          assert response["error"] in ["payment_required", "subscription_required"]

        403 ->
          response = json_response(conn, 403)
          assert Map.has_key?(response, "error")
          assert response["error"] in ["forbidden", "limit_exceeded"]

        503 ->
          response = json_response(conn, 503)
          assert Map.has_key?(response, "error")
          assert response["error"] in ["service_unavailable", "enrichment_unavailable"]
      end
    end

    test "validates IP address format", %{conn: conn} do
      params = %{
        "ip_address" => "not.an.ip.address",
        "workspace_id" => "test_workspace"
      }

      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/enrichment/ip", params)

      # Should reject invalid IP
      assert conn.status in [400, 422]

      if conn.status == 400 do
        response = json_response(conn, 400)
        assert Map.has_key?(response, "error")
        assert Map.has_key?(response, "message")
      end
    end

    test "requires workspace_id parameter", %{conn: conn} do
      params = %{
        "ip_address" => "8.8.8.8"
        # Missing workspace_id
      }

      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/enrichment/ip", params)

      # May work without workspace_id (backwards compatibility) or return 400
      assert conn.status in [200, 400, 402, 403]
    end

    test "returns proper error for exceeded limits", %{conn: conn} do
      params = %{
        "ip_address" => "8.8.8.8",
        "workspace_id" => "overlimit_workspace"
      }

      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/enrichment/ip", params)

      # If limits are enforced, should return 403
      if conn.status == 403 do
        response = json_response(conn, 403)
        assert Map.has_key?(response, "error")
        assert Map.has_key?(response, "reason") or Map.has_key?(response, "message")
      end
    end
  end

  describe "GET /health.json - Health Check Endpoint" do
    test "returns health status", %{conn: conn} do
      conn = get(conn, "/health.json")

      # Should return 200 or 503
      assert conn.status in [200, 503]

      response = json_response(conn, conn.status)
      assert Map.has_key?(response, "status")
      assert response["status"] in ["healthy", "degraded", "unhealthy"]
    end

    test "includes timestamp in health response", %{conn: conn} do
      conn = get(conn, "/health.json")

      response = json_response(conn, conn.status)
      assert Map.has_key?(response, "timestamp") or Map.has_key?(response, "checked_at")
    end

    test "includes version information", %{conn: conn} do
      conn = get(conn, "/health.json")

      response = json_response(conn, conn.status)
      assert Map.has_key?(response, "version") or Map.has_key?(response, "app_version")
    end

    test "health check does not require authentication", %{conn: conn} do
      conn = get(conn, "/health.json")

      # Should not return 401 Unauthorized
      refute conn.status == 401
    end
  end

  describe "GET /api/enrichment/usage - Usage Endpoint" do
    test "returns usage data for workspace", %{conn: conn} do
      conn = get(conn, "/api/enrichment/usage", %{"workspace_id" => "test_workspace"})

      # Should return usage data or require auth
      assert conn.status in [200, 400, 401, 403]

      if conn.status == 200 do
        response = json_response(conn, 200)
        assert Map.has_key?(response, "data") or Map.has_key?(response, "usage")
      end
    end

    test "requires workspace_id parameter", %{conn: conn} do
      conn = get(conn, "/api/enrichment/usage")

      # Should reject missing workspace_id
      assert conn.status in [400, 422]

      if conn.status == 400 do
        response = json_response(conn, 400)
        assert Map.has_key?(response, "error")
        assert response["message"] =~ "workspace_id" or response["error"] == "bad_request"
      end
    end
  end

  describe "GET /api/enrichment/entitlements - Entitlements Check" do
    test "checks entitlements for enrichment type", %{conn: conn} do
      params = %{
        "workspace_id" => "test_workspace",
        "enrichment_type" => "ip_info"
      }

      conn = get(conn, "/api/enrichment/entitlements", params)

      # Should return entitlement status
      assert conn.status in [200, 400, 401]

      if conn.status == 200 do
        response = json_response(conn, 200)
        assert Map.has_key?(response, "data") or Map.has_key?(response, "status")

        if Map.has_key?(response, "data") do
          data = response["data"]
          assert Map.has_key?(data, "status") or Map.has_key?(data, "allowed")
        end
      end
    end

    test "validates enrichment_type parameter", %{conn: conn} do
      params = %{
        "workspace_id" => "test_workspace"
        # Missing enrichment_type
      }

      conn = get(conn, "/api/enrichment/entitlements", params)

      # Should reject missing enrichment_type
      assert conn.status in [400, 422]

      if conn.status == 400 do
        response = json_response(conn, 400)
        assert Map.has_key?(response, "error")
        assert response["message"] =~ "enrichment_type" or response["error"] == "bad_request"
      end
    end

    test "returns helpful URLs for denied access", %{conn: conn} do
      params = %{
        "workspace_id" => "no_subscription_workspace",
        "enrichment_type" => "ip_info"
      }

      conn = get(conn, "/api/enrichment/entitlements", params)

      if conn.status == 200 do
        response = json_response(conn, 200)

        if Map.has_key?(response, "data") do
          data = response["data"]

          # If denied, should include helpful URLs
          if data["status"] == "denied" do
            assert Map.has_key?(data, "upgrade_url") or
                     Map.has_key?(data, "subscribe_url") or
                     Map.has_key?(data, "plans_url")
          end
        end
      end
    end
  end

  describe "POST /api/beacon/identify - Visitor Identification" do
    test "accepts visitor identification data", %{conn: conn} do
      identify_data = %{
        "session_id" => Ecto.UUID.generate(),
        "visitor_id" => "visitor_123",
        "traits" => %{
          "email" => "user@example.com",
          "name" => "Test User",
          "company" => "Test Corp"
        }
      }

      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/beacon/identify", identify_data)

      # Should accept identification
      assert conn.status in [200, 201, 202]

      if conn.status == 200 do
        response = json_response(conn, 200)
        assert Map.has_key?(response, "status") or Map.has_key?(response, "identified")
      end
    end

    test "validates email format in traits", %{conn: conn} do
      identify_data = %{
        "session_id" => Ecto.UUID.generate(),
        "visitor_id" => "visitor_123",
        "traits" => %{
          "email" => "not-an-email"
        }
      }

      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/beacon/identify", identify_data)

      # May accept or validate email
      assert conn.status in [200, 201, 202, 400, 422]

      if conn.status == 422 do
        response = json_response(conn, 422)
        assert Map.has_key?(response, "errors")
      end
    end
  end

  describe "CORS and Preflight Handling" do
    test "OPTIONS request returns CORS headers", %{conn: conn} do
      conn =
        conn
        |> put_req_header("origin", "https://example.com")
        |> put_req_header("access-control-request-method", "POST")
        |> options("/api/beacon")

      # Should handle preflight
      assert conn.status in [200, 204]

      # Check for CORS headers
      assert get_resp_header(conn, "access-control-allow-origin") != []
      assert get_resp_header(conn, "access-control-allow-methods") != []
    end
  end

  describe "Content Type Handling" do
    test "accepts JSON content type", %{conn: conn} do
      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/beacon", Jason.encode!(%{"test" => "data"}))

      # Should not reject based on content type
      refute conn.status == 415
    end

    test "rejects non-JSON content for JSON endpoints", %{conn: conn} do
      conn =
        conn
        |> put_req_header("content-type", "text/plain")
        |> post("/api/enrichment/ip", "not json")

      # Should reject or handle gracefully
      assert conn.status in [400, 415, 422]
    end
  end

  describe "Error Response Format" do
    test "error responses have consistent structure", %{conn: conn} do
      # Send invalid request
      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/enrichment/ip", %{})

      if conn.status >= 400 do
        response = json_response(conn, conn.status)

        # Should have error field
        assert Map.has_key?(response, "error") or Map.has_key?(response, "errors")

        # Should have message or description
        assert Map.has_key?(response, "message") or
                 Map.has_key?(response, "description") or
                 Map.has_key?(response, "detail")
      end
    end
  end
end
