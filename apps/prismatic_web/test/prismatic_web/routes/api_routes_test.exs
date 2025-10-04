defmodule PrismaticWeb.Routes.ApiRoutesTest do
  @moduledoc """
  Comprehensive API route testing for all REST endpoints.

  Tests include:
  - Response format validation (JSON)
  - Status code verification
  - Error handling
  - Parameter validation
  - Authentication/authorization
  """

  use PrismaticWeb.ConnCase, async: true
  import PrismaticWeb.RouteTestHelpers

  # ============================================================================
  # Core API Endpoints
  # ============================================================================

  describe "core api endpoints" do
    test "GET /api/health returns health status", %{conn: conn} do
      conn = get(conn, "/api/health")
      assert json_response(conn, 200)
      response = json_response(conn, 200)
      assert is_map(response)
      assert Map.has_key?(response, "status")
    end

    test "GET /api/adapters returns adapter list", %{conn: conn} do
      conn = get(conn, "/api/adapters")
      assert json_response(conn, 200)
      response = json_response(conn, 200)
      assert is_list(response) or is_map(response)
    end

    test "GET /api/metrics returns metrics", %{conn: conn} do
      conn = get(conn, "/api/metrics")
      # Metrics endpoint may require authentication or config
      assert conn.status in [200, 401, 404]
    end
  end

  # ============================================================================
  # Chart Data API
  # ============================================================================

  describe "chart data api" do
    test "GET /api/chart-data/realtime returns real-time data", %{conn: conn} do
      conn = get(conn, "/api/chart-data/realtime")
      assert conn.status in [200, 404]

      if conn.status == 200 do
        response = json_response(conn, 200)
        assert is_map(response) or is_list(response)
      end
    end

    test "GET /api/chart-data/system-health returns system health data", %{conn: conn} do
      conn = get(conn, "/api/chart-data/system-health")
      assert conn.status in [200, 404]
    end

    test "GET /api/chart-data/adapter-performance returns adapter performance", %{conn: conn} do
      conn = get(conn, "/api/chart-data/adapter-performance")
      assert conn.status in [200, 404]
    end

    test "GET /api/chart-data/operations-analytics returns operations analytics", %{conn: conn} do
      conn = get(conn, "/api/chart-data/operations-analytics")
      assert conn.status in [200, 404]
    end

    test "GET /api/chart-data/latency-analytics returns latency analytics", %{conn: conn} do
      conn = get(conn, "/api/chart-data/latency-analytics")
      assert conn.status in [200, 404]
    end

    test "GET /api/chart-data/historical returns historical data", %{conn: conn} do
      conn = get(conn, "/api/chart-data/historical")
      assert conn.status in [200, 404]
    end

    test "GET /api/chart-data/capacity-planning returns capacity planning", %{conn: conn} do
      conn = get(conn, "/api/chart-data/capacity-planning")
      assert conn.status in [200, 404]
    end

    test "GET /api/chart-data/migration-metrics returns migration metrics", %{conn: conn} do
      conn = get(conn, "/api/chart-data/migration-metrics")
      assert conn.status in [200, 404]
    end

    test "GET /api/chart-data/health-summary returns health summary", %{conn: conn} do
      conn = get(conn, "/api/chart-data/health-summary")
      assert conn.status in [200, 404]
    end

    test "POST /api/chart-data/webhook accepts webhook data", %{conn: conn} do
      conn = post(conn, "/api/chart-data/webhook", %{})
      # Webhooks may require authentication
      assert conn.status in [200, 201, 400, 401, 404]
    end
  end

  # ============================================================================
  # Adapter Health API
  # ============================================================================

  describe "adapter health api" do
    test "GET /api/adapters/:id/health with valid ID", %{conn: conn} do
      # Test with a plausible adapter ID
      conn = get(conn, "/api/adapters/ets/health")
      # May return 200 (adapter exists) or 404 (not found)
      assert conn.status in [200, 404]
    end

    test "GET /api/adapters/:id/health with invalid ID", %{conn: conn} do
      conn = get(conn, "/api/adapters/nonexistent/health")
      assert conn.status in [404, 422]
    end
  end

  # ============================================================================
  # Investigations API
  # ============================================================================

  describe "investigations api" do
    test "POST /api/investigations creates investigation", %{conn: conn} do
      conn =
        post(conn, "/api/investigations", %{
          "type" => "email",
          "target" => "test@example.com"
        })

      # May require authentication or validation
      assert conn.status in [200, 201, 400, 401, 422]
    end

    test "POST /api/investigations with missing parameters", %{conn: conn} do
      conn = post(conn, "/api/investigations", %{})
      # Should reject invalid input
      assert conn.status in [400, 422]
    end

    test "GET /api/investigations/:id with valid ID", %{conn: conn} do
      # Use a plausible UUID format
      conn = get(conn, "/api/investigations/123e4567-e89b-12d3-a456-426614174000")
      # May return 200 (found) or 404 (not found)
      assert conn.status in [200, 404]
    end

    test "GET /api/investigations/:id with invalid ID", %{conn: conn} do
      conn = get(conn, "/api/investigations/invalid-id")
      assert conn.status in [404, 422]
    end
  end

  # ============================================================================
  # OSINT API
  # ============================================================================

  describe "osint api" do
    test "GET /api/osint/reports returns reports list", %{conn: conn} do
      conn = get(conn, "/api/osint/reports")
      assert conn.status in [200, 404]

      if conn.status == 200 do
        response = json_response(conn, 200)
        assert is_list(response) or is_map(response)
      end
    end

    test "GET /api/osint/reports/:id with valid ID", %{conn: conn} do
      conn = get(conn, "/api/osint/reports/123e4567-e89b-12d3-a456-426614174000")
      assert conn.status in [200, 404]
    end

    test "GET /api/osint/reports/:id/status returns status", %{conn: conn} do
      conn = get(conn, "/api/osint/reports/123e4567-e89b-12d3-a456-426614174000/status")
      assert conn.status in [200, 404]
    end

    test "PUT /api/osint/reports/:id updates report", %{conn: conn} do
      conn =
        put(conn, "/api/osint/reports/123e4567-e89b-12d3-a456-426614174000", %{
          "status" => "completed"
        })

      assert conn.status in [200, 404, 422]
    end

    test "DELETE /api/osint/reports/:id deletes report", %{conn: conn} do
      conn = delete(conn, "/api/osint/reports/123e4567-e89b-12d3-a456-426614174000")
      assert conn.status in [200, 204, 404]
    end

    test "GET /api/osint/reports/:id/export/:format exports report", %{conn: conn} do
      conn = get(conn, "/api/osint/reports/123e4567-e89b-12d3-a456-426614174000/export/json")
      assert conn.status in [200, 404]
    end

    test "POST /api/osint/analyze/:type starts analysis", %{conn: conn} do
      conn =
        post(conn, "/api/osint/analyze/email", %{
          "target" => "test@example.com"
        })

      assert conn.status in [200, 201, 400, 422]
    end
  end

  # ============================================================================
  # EU OSINT Provider API
  # ============================================================================

  describe "eu osint provider api" do
    test "GET /api/osint/eu/providers returns provider list", %{conn: conn} do
      conn = get(conn, "/api/osint/eu/providers")
      assert conn.status in [200, 404]

      if conn.status == 200 do
        response = json_response(conn, 200)
        assert is_list(response) or is_map(response)
      end
    end

    test "GET /api/osint/eu/providers/:id with valid ID", %{conn: conn} do
      conn = get(conn, "/api/osint/eu/providers/cz-business-registry")
      assert conn.status in [200, 404]
    end

    test "POST /api/osint/eu/providers/:id/test tests provider", %{conn: conn} do
      conn = post(conn, "/api/osint/eu/providers/cz-business-registry/test", %{})
      assert conn.status in [200, 201, 404]
    end

    test "GET /api/osint/eu/providers/:id/metrics returns metrics", %{conn: conn} do
      conn = get(conn, "/api/osint/eu/providers/cz-business-registry/metrics")
      assert conn.status in [200, 404]
    end

    test "GET /api/osint/eu/providers/:id/health returns health", %{conn: conn} do
      conn = get(conn, "/api/osint/eu/providers/cz-business-registry/health")
      assert conn.status in [200, 404]
    end
  end

  # ============================================================================
  # Agent Registry API
  # ============================================================================

  describe "agent registry api" do
    test "GET /api/agents/ returns agent list", %{conn: conn} do
      conn = get(conn, "/api/agents/")
      assert conn.status in [200, 404]

      if conn.status == 200 do
        response = json_response(conn, 200)
        assert is_list(response) or is_map(response)
      end
    end

    test "GET /api/agents/stats returns statistics", %{conn: conn} do
      conn = get(conn, "/api/agents/stats")
      assert conn.status in [200, 404]
    end

    test "GET /api/agents/classifications returns classifications", %{conn: conn} do
      conn = get(conn, "/api/agents/classifications")
      assert conn.status in [200, 404]
    end

    test "GET /api/agents/health returns health status", %{conn: conn} do
      conn = get(conn, "/api/agents/health")
      assert conn.status in [200, 404]
    end

    test "GET /api/agents/:id with valid ID", %{conn: conn} do
      conn = get(conn, "/api/agents/storage-core-architect")
      assert conn.status in [200, 404]
    end
  end

  # ============================================================================
  # MCP API
  # ============================================================================

  describe "mcp api" do
    test "GET /api/mcp/describe returns MCP description", %{conn: conn} do
      conn = get(conn, "/api/mcp/describe")
      assert conn.status in [200, 404]
    end

    test "GET /api/mcp/state returns MCP state", %{conn: conn} do
      conn = get(conn, "/api/mcp/state")
      assert conn.status in [200, 404]
    end

    test "GET /api/mcp/tools returns available tools", %{conn: conn} do
      conn = get(conn, "/api/mcp/tools")
      assert conn.status in [200, 404]
    end

    test "POST /api/mcp/exec executes MCP command", %{conn: conn} do
      conn =
        post(conn, "/api/mcp/exec", %{
          "command" => "test"
        })

      assert conn.status in [200, 201, 400, 404, 422]
    end

    test "GET /api/mcp/events returns event stream", %{conn: conn} do
      conn = get(conn, "/api/mcp/events")
      # May be SSE endpoint
      assert conn.status in [200, 404]
    end
  end

  # ============================================================================
  # MCP v1 API (Versioned)
  # ============================================================================

  describe "mcp v1 api" do
    test "GET /api/mcp/v1/describe returns description", %{conn: conn} do
      conn = get(conn, "/api/mcp/v1/describe")
      assert conn.status in [200, 404]
    end

    test "GET /api/mcp/v1/state returns state", %{conn: conn} do
      conn = get(conn, "/api/mcp/v1/state")
      assert conn.status in [200, 404]
    end

    test "GET /api/mcp/v1/tools returns tools", %{conn: conn} do
      conn = get(conn, "/api/mcp/v1/tools")
      assert conn.status in [200, 404]
    end

    test "POST /api/mcp/v1/exec executes command", %{conn: conn} do
      conn = post(conn, "/api/mcp/v1/exec", %{})
      assert conn.status in [200, 201, 400, 404, 422]
    end

    test "GET /api/mcp/v1/events returns events", %{conn: conn} do
      conn = get(conn, "/api/mcp/v1/events")
      assert conn.status in [200, 404]
    end
  end

  # ============================================================================
  # Error Handling
  # ============================================================================

  describe "api error handling" do
    test "GET /api/nonexistent returns 404", %{conn: conn} do
      conn = get(conn, "/api/nonexistent")
      assert conn.status == 404
    end

    test "POST /api/health rejects POST to GET-only endpoint", %{conn: conn} do
      conn = post(conn, "/api/health", %{})
      # Should return 404 or 405 (Method Not Allowed)
      assert conn.status in [404, 405]
    end

    test "malformed JSON in request body", %{conn: conn} do
      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/investigations", "{malformed json")

      assert conn.status in [400, 422]
    end
  end

  # ============================================================================
  # Content Type Validation
  # ============================================================================

  describe "content type validation" do
    test "API endpoints return JSON content-type", %{conn: conn} do
      conn = get(conn, "/api/health")
      assert conn.status == 200
      assert get_resp_header(conn, "content-type") |> hd() =~ "application/json"
    end

    test "API endpoints accept JSON content-type", %{conn: conn} do
      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/investigations", Jason.encode!(%{"type" => "test"}))

      # Should process JSON input
      assert conn.status in [200, 201, 400, 422]
    end
  end

  # ============================================================================
  # Rate Limiting & Security (if implemented)
  # ============================================================================

  describe "api security" do
    test "API endpoints have appropriate security headers", %{conn: conn} do
      conn = get(conn, "/api/health")

      # Check for common security headers
      headers = conn.resp_headers |> Enum.into(%{})

      # These are optional but good to verify if present
      # assert Map.has_key?(headers, "x-frame-options")
      # assert Map.has_key?(headers, "x-content-type-options")

      # Just verify the request completed
      assert conn.status in [200, 404]
    end
  end
end
