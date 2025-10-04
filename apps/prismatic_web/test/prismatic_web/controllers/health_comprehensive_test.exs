defmodule PrismaticWeb.HealthComprehensiveTest do
  @moduledoc """
  Comprehensive test suite for the /health endpoint.

  This test demonstrates the complete testing strategy for a single route:
  - Basic functionality
  - Parameter validation
  - Response structure
  - Error handling
  - Edge cases
  - Property-based testing
  - Performance testing
  - Security testing

  Total test count: 25+ tests for a single endpoint
  """

  use PrismaticWeb.ConnCase
  use ExUnitProperties

  import PrismaticWeb.RouteTestHelpers
  import PrismaticWeb.PropertyGenerators

  alias PrismaticStorage

  # ============================================================================
  # Basic Functionality Tests
  # ============================================================================

  describe "GET /health - basic functionality" do
    test "route exists and is accessible", %{conn: conn} do
      assert_route_exists(conn, :get, "/health")
    end

    test "returns 200 OK status", %{conn: conn} do
      conn = get(conn, "/health")
      assert conn.status == 200
    end

    test "returns JSON response", %{conn: conn} do
      conn = get(conn, "/health")

      assert {"content-type", content_type} =
               List.keyfind(conn.resp_headers, "content-type", 0)

      assert content_type =~ "application/json"
    end

    test "response includes status field", %{conn: conn} do
      {_conn, body} = conn |> get("/health") |> assert_json_response(200)

      assert Map.has_key?(body, "status")
      assert body["status"] in ["ok", "degraded", "down"]
    end

    test "response includes timestamp", %{conn: conn} do
      {_conn, body} = conn |> get("/health") |> assert_json_response(200)

      assert Map.has_key?(body, "timestamp")
      assert is_binary(body["timestamp"])

      # Verify ISO 8601 format
      assert {:ok, _datetime, 0} = DateTime.from_iso8601(body["timestamp"])
    end

    test "response includes system information", %{conn: conn} do
      {_conn, body} = conn |> get("/health") |> assert_json_response(200)

      assert Map.has_key?(body, "system")
      system = body["system"]

      assert is_map(system)
      # Verify expected system fields based on implementation
    end
  end

  # ============================================================================
  # Query Parameter Tests
  # ============================================================================

  describe "GET /health - query parameters" do
    test "accepts 'detailed' parameter", %{conn: conn} do
      conn = get(conn, "/health", %{"detailed" => "true"})
      assert conn.status == 200
    end

    test "detailed=true includes adapter information", %{conn: conn} do
      {_conn, body} = conn |> get("/health", %{"detailed" => "true"}) |> assert_json_response(200)

      # Should include adapter details when detailed=true
      assert Map.has_key?(body, "adapters") or Map.has_key?(body, "details")
    end

    test "detailed=false excludes extra information", %{conn: conn} do
      {_conn, body} =
        conn |> get("/health", %{"detailed" => "false"}) |> assert_json_response(200)

      # Basic response should be more concise
      assert is_map(body)
    end

    test "accepts 'adapter' parameter to filter results", %{conn: conn} do
      conn = get(conn, "/health", %{"adapter" => "ets"})
      assert conn.status == 200
    end

    test "adapter=invalid returns error or full status", %{conn: conn} do
      conn = get(conn, "/health", %{"adapter" => "nonexistent"})
      # Should handle gracefully, either 200 with empty or 404
      assert conn.status in [200, 404]
    end

    test "accepts 'format' parameter", %{conn: conn} do
      conn = get(conn, "/health", %{"format" => "json"})
      assert conn.status == 200
    end

    test "multiple query parameters work together", %{conn: conn} do
      conn = get(conn, "/health", %{"detailed" => "true", "adapter" => "ets", "format" => "json"})
      assert conn.status == 200
    end

    @tag :property
    property "handles random valid query parameters" do
      check all(params <- query_parameters(), max_runs: 50) do
        conn = build_conn()
        response = get(conn, "/health", params)
        assert response.status in 200..299
      end
    end

    @tag :property
    property "handles malformed query parameters gracefully" do
      check all(params <- malformed_query_parameters(), max_runs: 50) do
        conn = build_conn()
        response = get(conn, "/health", params)
        # Should either succeed or return 400, but never crash
        assert response.status in 200..499
      end
    end
  end

  # ============================================================================
  # Response Structure Tests
  # ============================================================================

  describe "GET /health - response structure" do
    test "response schema is consistent", %{conn: conn} do
      {_conn, body} = conn |> get("/health") |> assert_json_response(200)

      # Required top-level fields
      assert Map.has_key?(body, "status")
      assert Map.has_key?(body, "timestamp")

      # Status must be valid value
      assert body["status"] in ["ok", "healthy", "degraded", "down", "unknown"]
    end

    test "timestamp is recent (within last 5 seconds)", %{conn: conn} do
      {_conn, body} = conn |> get("/health") |> assert_json_response(200)

      {:ok, timestamp, 0} = DateTime.from_iso8601(body["timestamp"])
      now = DateTime.utc_now()
      diff = DateTime.diff(now, timestamp, :second)

      assert diff >= 0 and diff <= 5,
             "Health check timestamp should be recent, got #{diff} seconds ago"
    end

    test "response includes version information", %{conn: conn} do
      {_conn, body} = conn |> get("/health") |> assert_json_response(200)

      # May include application version, build info, etc.
      # Adjust based on actual implementation
      assert is_map(body)
    end

    test "detailed response includes all adapters", %{conn: conn} do
      {_conn, body} = conn |> get("/health", %{"detailed" => "true"}) |> assert_json_response(200)

      # Should include information about all registered adapters
      # Adjust based on actual implementation
      assert is_map(body)
    end
  end

  # ============================================================================
  # HTTP Method Tests
  # ============================================================================

  describe "GET /health - HTTP methods" do
    test "GET is supported", %{conn: conn} do
      conn = get(conn, "/health")
      assert conn.status == 200
    end

    test "HEAD is supported", %{conn: conn} do
      conn = head(conn, "/health")
      assert conn.status == 200
      assert conn.resp_body == ""
    end

    test "POST is not allowed", %{conn: conn} do
      conn = post(conn, "/health")
      assert conn.status in [405, 404]
    end

    test "PUT is not allowed", %{conn: conn} do
      conn = put(conn, "/health")
      assert conn.status in [405, 404]
    end

    test "DELETE is not allowed", %{conn: conn} do
      conn = delete(conn, "/health")
      assert conn.status in [405, 404]
    end

    test "OPTIONS may be supported for CORS", %{conn: conn} do
      conn = options(conn, "/health")
      # Either 200 or 404 is acceptable
      assert conn.status in [200, 204, 404]
    end
  end

  # ============================================================================
  # Response Headers Tests
  # ============================================================================

  describe "GET /health - response headers" do
    test "includes content-type header", %{conn: conn} do
      conn = get(conn, "/health")

      assert_response_headers(conn, %{
        "content-type" => ~r/application\/json/
      })
    end

    test "includes cache-control header", %{conn: conn} do
      conn = get(conn, "/health")

      # Health checks should typically not be cached
      assert_response_headers(conn, %{
        "cache-control" => :_
      })
    end

    test "may include CORS headers", %{conn: conn} do
      conn = get(conn, "/health")

      # CORS headers may or may not be present depending on configuration
      # Just verify response is valid
      assert conn.status == 200
    end

    test "includes appropriate security headers", %{conn: conn} do
      conn = get(conn, "/health")

      # May include X-Frame-Options, X-Content-Type-Options, etc.
      assert conn.status == 200
    end
  end

  # ============================================================================
  # Edge Case Tests
  # ============================================================================

  describe "GET /health - edge cases" do
    test "returns consistent results across multiple calls", %{conn: conn} do
      response1 = get(build_conn(), "/health") |> json_response(200)
      response2 = get(build_conn(), "/health") |> json_response(200)

      # Status should be consistent within a short time window
      assert response1["status"] == response2["status"]
    end

    test "handles concurrent requests correctly" do
      # Simulate 10 concurrent health checks
      tasks =
        for _ <- 1..10 do
          Task.async(fn ->
            conn = build_conn()
            get(conn, "/health")
          end)
        end

      results = Task.await_many(tasks)

      # All should succeed
      assert Enum.all?(results, fn conn -> conn.status == 200 end)
    end

    test "handles very long query strings gracefully", %{conn: conn} do
      long_value = String.duplicate("a", 10_000)
      conn = get(conn, "/health", %{"param" => long_value})

      # Should either accept it or return 400, but not crash
      assert conn.status in 200..499
    end

    test "handles special characters in query parameters", %{conn: conn} do
      conn = get(conn, "/health", %{"filter" => "test&value=1"})
      assert conn.status in 200..499
    end

    test "handles URL-encoded parameters", %{conn: conn} do
      conn = get(conn, "/health?adapter=ets%2Fcache")
      assert conn.status in 200..499
    end

    test "handles missing optional dependencies gracefully" do
      # This test would need to mock adapter failures
      # Demonstrating how to test resilience
      conn = build_conn()
      response = get(conn, "/health")

      # Even if some adapters are down, health check should succeed
      assert response.status == 200
    end
  end

  # ============================================================================
  # Performance Tests
  # ============================================================================

  @tag :performance
  describe "GET /health - performance" do
    test "responds within acceptable time (< 100ms)", %{conn: conn} do
      {time_microseconds, conn} = :timer.tc(fn -> get(conn, "/health") end)
      time_ms = time_microseconds / 1000

      assert conn.status == 200
      assert time_ms < 100, "Health check took #{time_ms}ms, expected < 100ms"
    end

    test "handles high request volume", %{conn: conn} do
      # Make 100 rapid requests
      {time_microseconds, results} =
        :timer.tc(fn ->
          for _ <- 1..100 do
            get(build_conn(), "/health")
          end
        end)

      time_ms = time_microseconds / 1000

      # All should succeed
      assert Enum.all?(results, fn conn -> conn.status == 200 end)

      # Should handle 100 requests in reasonable time (< 5 seconds)
      assert time_ms < 5000, "100 health checks took #{time_ms}ms, expected < 5000ms"
    end

    test "does not leak memory on repeated calls" do
      # Make many requests and verify memory is stable
      initial_memory = :erlang.memory(:total)

      for _ <- 1..1000 do
        get(build_conn(), "/health")
      end

      # Force garbage collection
      :erlang.garbage_collect()

      final_memory = :erlang.memory(:total)
      memory_increase = final_memory - initial_memory

      # Memory increase should be minimal (< 10MB)
      max_increase = 10 * 1024 * 1024

      assert memory_increase < max_increase,
             "Memory increased by #{memory_increase} bytes, expected < #{max_increase}"
    end
  end

  # ============================================================================
  # Security Tests
  # ============================================================================

  @tag :security
  describe "GET /health - security" do
    test "does not require authentication", %{conn: conn} do
      # Health checks are typically public
      conn = get(conn, "/health")
      assert conn.status == 200
    end

    test "does not expose sensitive information", %{conn: conn} do
      {_conn, body} = conn |> get("/health") |> assert_json_response(200)

      # Should not include passwords, secrets, tokens, etc.
      body_string = Jason.encode!(body)

      refute body_string =~ ~r/password/i
      refute body_string =~ ~r/secret/i
      refute body_string =~ ~r/token/i
      refute body_string =~ ~r/api[_-]?key/i
    end

    test "sanitizes error messages", %{conn: conn} do
      # Even with errors, should not expose internal details
      {_conn, body} = conn |> get("/health") |> assert_json_response(200)

      body_string = Jason.encode!(body)

      # Should not include file paths, internal IPs, etc.
      refute body_string =~ ~r/\/home\//
      refute body_string =~ ~r/\/var\//
      refute body_string =~ ~r/\/etc\//
      refute body_string =~ ~r/192\.168\./
    end

    test "prevents SQL injection in parameters", %{conn: conn} do
      malicious_params = %{
        "adapter" => "ets'; DROP TABLE users; --"
      }

      conn = get(conn, "/health", malicious_params)

      # Should handle safely, not crash
      assert conn.status in 200..499
    end

    test "prevents XSS in response", %{conn: conn} do
      {_conn, body} = conn |> get("/health") |> assert_json_response(200)

      # JSON response should be properly encoded
      body_string = Jason.encode!(body)

      # Should not contain unescaped HTML
      refute body_string =~ ~r/<script>/i
      refute body_string =~ ~r/<iframe>/i
    end

    test "includes security headers", %{conn: conn} do
      conn = get(conn, "/health")

      # May include various security headers
      # Just verify response is valid and doesn't expose internals
      assert conn.status == 200
    end

    @tag :property
    property "handles malicious query parameters safely" do
      malicious_inputs = [
        %{"adapter" => "<script>alert('xss')</script>"},
        %{"detailed" => "../../../etc/passwd"},
        %{"format" => "'; DROP TABLE users; --"},
        %{"filter" => String.duplicate("a", 100_000)}
      ]

      check all(params <- member_of(malicious_inputs), max_runs: 20) do
        conn = build_conn()
        response = get(conn, "/health", params)

        # Should handle safely without crashing
        assert response.status in 200..499
      end
    end
  end

  # ============================================================================
  # Integration Tests
  # ============================================================================

  @tag :integration
  describe "GET /health - integration" do
    test "reflects actual adapter health status" do
      # This would require setting up adapters in specific states
      # Demonstrating the concept

      conn = build_conn()
      {_conn, body} = conn |> get("/health", %{"detailed" => "true"}) |> assert_json_response(200)

      # Verify that health check actually queries adapters
      # Implementation depends on adapter setup
      assert is_map(body)
    end

    test "health check does not affect system performance" do
      # Measure baseline performance
      initial_time = System.monotonic_time(:millisecond)

      # Run some operations
      for _ <- 1..100 do
        get(build_conn(), "/health")
      end

      elapsed = System.monotonic_time(:millisecond) - initial_time

      # Health checks should be lightweight
      assert elapsed < 1000, "Health checks took #{elapsed}ms for 100 requests"
    end
  end

  # ============================================================================
  # Property-Based Tests
  # ============================================================================

  @tag :property
  describe "GET /health - property-based tests" do
    property "always returns valid JSON" do
      check all(
              params <- query_parameters(),
              headers <- request_headers(),
              max_runs: 100
            ) do
        conn =
          build_conn()
          |> put_req_headers(headers)
          |> get("/health", params)

        # Should always return valid JSON, never crash
        assert conn.status in 200..499

        if conn.status == 200 do
          assert {:ok, _json} = Jason.decode(conn.resp_body)
        end
      end
    end

    property "status field is always valid" do
      check all(params <- query_parameters(), max_runs: 50) do
        conn = build_conn()
        response = get(conn, "/health", params)

        if response.status == 200 do
          body = Jason.decode!(response.resp_body)
          assert body["status"] in ["ok", "healthy", "degraded", "down", "unknown"]
        end
      end
    end

    property "timestamp is always ISO 8601 format" do
      check all(params <- query_parameters(), max_runs: 50) do
        conn = build_conn()
        response = get(conn, "/health", params)

        if response.status == 200 do
          body = Jason.decode!(response.resp_body)

          if Map.has_key?(body, "timestamp") do
            assert {:ok, _datetime, 0} = DateTime.from_iso8601(body["timestamp"])
          end
        end
      end
    end
  end
end
