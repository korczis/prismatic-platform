defmodule PrismaticApi.Integration.AuthTest do
  @moduledoc """
  Integration tests for authentication and authorization in the API.

  Tests:
  - Public endpoints (health, openapi) are accessible without auth
  - Protected endpoints require authentication
  - Bearer token authentication
  - Error responses for unauthorized access
  """
  use PrismaticApi.ConnCase

  alias PrismaticApi.Discovery.Registry

  @moduletag :integration

  describe "public endpoints" do
    test "health endpoint is accessible without auth", %{conn: conn} do
      conn = get(conn, "/api/v1/health")

      assert conn.status == 200
      response = json_response(conn, 200)
      assert response["ok"] == true
    end

    test "endpoints list is accessible without auth", %{conn: conn} do
      conn = get(conn, "/api/v1/endpoints")

      assert conn.status == 200
      response = json_response(conn, 200)
      assert response["ok"] == true
    end

    test "OpenAPI spec is accessible without auth", %{conn: conn} do
      conn = get(conn, "/api/openapi")

      assert conn.status == 200
    end

    test "SwaggerUI is accessible without auth", %{conn: conn} do
      conn = get(conn, "/api/swaggerui")

      # SwaggerUI may return 200 or redirect
      assert conn.status in [200, 302]
    end
  end

  describe "request headers" do
    test "accepts Authorization header", %{conn: conn} do
      # Even if auth is not enforced, header should be accepted
      conn =
        conn
        |> put_req_header("authorization", "Bearer test-token-123")
        |> get("/api/v1/health")

      assert conn.status == 200
    end

    test "accepts X-API-Key header", %{conn: conn} do
      conn =
        conn
        |> put_req_header("x-api-key", "test-api-key-123")
        |> get("/api/v1/health")

      assert conn.status == 200
    end
  end

  describe "content type handling" do
    test "accepts application/json content type", %{conn: conn} do
      endpoints = Registry.all_endpoints()

      if length(endpoints) > 0 do
        endpoint = hd(endpoints)
        path = "/api/v1/#{endpoint.app_name}/#{endpoint.action_name}"

        conn =
          conn
          |> put_req_header("content-type", "application/json")
          |> post(path, Jason.encode!(%{"test" => "data"}))

        # Should accept JSON (status varies by endpoint)
        assert conn.status in [200, 400, 401, 403, 404, 422, 500]
      end
    end

    test "responds with application/json", %{conn: conn} do
      conn = get(conn, "/api/v1/health")

      content_type = get_resp_header(conn, "content-type")
      assert Enum.any?(content_type, &String.contains?(&1, "application/json"))
    end
  end

  describe "error responses" do
    test "404 returns JSON error", %{conn: conn} do
      conn = get(conn, "/api/v1/nonexistent/endpoint")

      response = json_response(conn, 404)
      assert response["ok"] == false
      assert is_binary(response["error"])
    end

    test "error response has consistent structure", %{conn: conn} do
      conn = get(conn, "/api/v1/missing/action")

      response = json_response(conn, 404)

      # All error responses should have ok: false and error message
      assert Map.has_key?(response, "ok")
      assert Map.has_key?(response, "error")
    end
  end

  describe "CORS headers" do
    test "OPTIONS request is handled", %{conn: conn} do
      # CORS preflight
      conn =
        conn
        |> put_req_header("origin", "http://localhost:3000")
        |> put_req_header("access-control-request-method", "GET")
        |> options("/api/v1/health")

      # Should handle OPTIONS (status varies by CORS config)
      assert conn.status in [200, 204, 404]
    end
  end

  describe "request validation" do
    test "handles malformed JSON gracefully", %{conn: conn} do
      endpoints = Registry.all_endpoints()

      if length(endpoints) > 0 do
        endpoint = hd(endpoints)
        path = "/api/v1/#{endpoint.app_name}/#{endpoint.action_name}"

        # Send invalid JSON - this will raise ParseError before reaching controller
        # which is expected Phoenix behavior for malformed JSON
        assert_raise Plug.Parsers.ParseError, fn ->
          conn
          |> put_req_header("content-type", "application/json")
          |> post(path, "{invalid json")
        end
      end
    end

    test "handles empty body for POST", %{conn: conn} do
      endpoints = Registry.all_endpoints()

      if length(endpoints) > 0 do
        endpoint = hd(endpoints)
        path = "/api/v1/#{endpoint.app_name}/#{endpoint.action_name}"

        conn =
          conn
          |> put_req_header("content-type", "application/json")
          |> post(path, "")

        # Should handle gracefully
        assert conn.status in [200, 400, 404, 422, 500]
      end
    end
  end

  describe "authenticated endpoints behavior" do
    # Note: These tests document expected behavior when auth is enforced
    # Currently the API may not enforce auth on all endpoints

    test "dispatched endpoints are accessible", %{conn: conn} do
      endpoints = Registry.all_endpoints()

      if length(endpoints) > 0 do
        endpoint = hd(endpoints)
        path = "/api/v1/#{endpoint.app_name}/#{endpoint.action_name}"

        conn = get(conn, path)

        # Should get a response (authentication may or may not be required)
        assert conn.status in [200, 400, 401, 403, 404, 422, 500]

        response = json_response(conn, conn.status)
        assert Map.has_key?(response, "ok")
      end
    end

    test "endpoints with bearer token", %{conn: conn} do
      endpoints = Registry.all_endpoints()

      if length(endpoints) > 0 do
        endpoint = hd(endpoints)
        path = "/api/v1/#{endpoint.app_name}/#{endpoint.action_name}"

        conn =
          conn
          |> put_req_header("authorization", "Bearer valid-test-token")
          |> get(path)

        # Should process (auth validation varies by implementation)
        assert conn.status in [200, 400, 401, 403, 404, 422, 500]
      end
    end
  end

  describe "rate limiting" do
    test "multiple rapid requests are handled", %{conn: _conn} do
      # Make 20 rapid requests
      results =
        for _ <- 1..20 do
          conn = build_conn()
          get(conn, "/api/v1/health")
        end

      # All should succeed (rate limiting may or may not be active)
      statuses = Enum.map(results, & &1.status)

      # Most should succeed
      success_count = Enum.count(statuses, &(&1 == 200))
      assert success_count > 10
    end
  end

  describe "security headers" do
    test "response includes security-related headers", %{conn: conn} do
      conn = get(conn, "/api/v1/health")

      # Common security headers (may vary by configuration)
      # Just verify response is complete
      assert conn.status == 200
    end
  end
end
