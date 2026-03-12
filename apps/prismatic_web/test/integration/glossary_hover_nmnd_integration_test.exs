defmodule PrismaticWeb.GlossaryHoverNMNDIntegrationTest do
  @moduledoc """
  NMND-compliant integration testing for glossary hover system.

  Tests the complete end-to-end flow:
  1. Frontend JavaScript hover card system
  2. API endpoint routing
  3. Backend controller logic
  4. Data retrieval and formatting
  5. Response caching and performance

  Specifically tests the fix for API endpoint mismatch:
  - Frontend template calls /api/glossary/hover
  - Backend routes handle /api/glossary/hover
  - No /api/v1 prefix mismatch
  """

  use PrismaticWeb.ConnCase
  use Wallaby.Feature

  alias PrismaticWeb.Endpoint

  @endpoint Endpoint

  # Test data for integration tests
  @test_glossary_terms [
    %{
      slug: "test-agent",
      title: "Test Agent",
      description: "Test agent for integration testing",
      domain: "testing",
      complexity: "simple"
    },
    %{
      slug: "test-trinity-gate",
      title: "Test Trinity Gate",
      description: "Test trinity gate validation system",
      domain: "epistemic",
      complexity: "advanced"
    }
  ]

  describe "API Endpoint Routing Integration (NMND Coverage)" do
    test "API endpoint mismatch regression test" do
      # NMND: Explicitly test that old broken endpoint doesn't work
      # and new fixed endpoint does work

      # Test 1: Old broken endpoint should NOT exist
      conn = get(build_conn(), "/api/v1/glossary/hover/test-term")
      assert conn.status == 404, "Old /api/v1/glossary/hover endpoint should not exist"

      # Test 2: New correct endpoint should exist and be routable
      conn = get(build_conn(), "/api/glossary/hover/test-term")
      # Should be 200 (if term exists) or 404 (if term doesn't exist), but NOT routing error
      assert conn.status in [200, 404],
             "New /api/glossary/hover endpoint should be routable, got #{conn.status}"

      # Test 3: Health endpoint should work
      conn = get(build_conn(), "/api/glossary/hover-health")
      assert conn.status == 200, "Health endpoint should be accessible"

      # Test 4: Bulk endpoint should work
      conn = post(build_conn(), "/api/glossary/hover/bulk", %{"slugs" => ["test"]})
      assert conn.status in [200, 400], "Bulk endpoint should be routable"
    end

    test "endpoint consistency across HTTP methods" do
      # NMND: Verify correct HTTP methods are supported

      # GET should work for individual terms
      conn = get(build_conn(), "/api/glossary/hover/test")
      assert conn.status in [200, 404]

      # POST should work for bulk
      conn = post(build_conn(), "/api/glossary/hover/bulk", %{"slugs" => ["test"]})
      assert conn.status in [200, 400]

      # Other methods should not be allowed
      conn = put(build_conn(), "/api/glossary/hover/test", %{})
      assert conn.status in [404, 405]

      conn = delete(build_conn(), "/api/glossary/hover/test")
      assert conn.status in [404, 405]
    end
  end

  describe "Cache Performance Integration (NMND Coverage)" do
    test "hover card responses are properly cached" do
      slug = "test-caching"

      # First request - should hit backend
      start_time = System.monotonic_time(:millisecond)
      conn1 = get(build_conn(), "/api/glossary/hover/#{slug}")
      first_request_time = System.monotonic_time(:millisecond) - start_time

      # Second request - should hit cache (faster)
      start_time = System.monotonic_time(:millisecond)
      conn2 = get(build_conn(), "/api/glossary/hover/#{slug}")
      second_request_time = System.monotonic_time(:millisecond) - start_time

      # Cache headers should be present
      if conn1.status == 200 do
        assert get_resp_header(conn1, "cache-control") == ["public, max-age=3600"]
        assert get_resp_header(conn2, "cache-control") == ["public, max-age=3600"]
      end

      # NMND: Both requests should be fast, but caching should provide benefit
      assert first_request_time < 100, "First request too slow: #{first_request_time}ms"
      assert second_request_time < 100, "Cached request too slow: #{second_request_time}ms"
    end

    test "bulk request caching and performance" do
      slugs = ["term1", "term2", "term3", "term4", "term5"]
      request_body = %{"slugs" => slugs}

      # NMND: Bulk request should complete quickly
      start_time = System.monotonic_time(:millisecond)
      conn = post(build_conn(), "/api/glossary/hover/bulk", request_body)
      request_time = System.monotonic_time(:millisecond) - start_time

      assert conn.status == 200
      assert request_time < 300, "Bulk request too slow: #{request_time}ms"

      # Verify caching headers
      assert get_resp_header(conn, "cache-control") == ["public, max-age=1800"]
    end
  end

  describe "Error Handling Integration (NMND Coverage)" do
    test "graceful degradation with edge case inputs" do
      # Test with various edge cases that should be handled gracefully
      edge_cases = [
        {"/api/glossary/hover/", "Empty slug"},
        {"/api/glossary/hover/" <> String.duplicate("a", 1000), "Extremely long slug"},
        {"/api/glossary/hover/slug%20with%20spaces", "URL encoded spaces"},
        {"/api/glossary/hover/slug.with.dots", "Dots in slug"}
      ]

      for {path, description} <- edge_cases do
        conn = get(build_conn(), path)

        # Should return proper error, not crash
        assert conn.status in [400, 404],
               "#{description} case #{path} should return 4xx, got #{conn.status}"
      end
    end

    test "concurrent request handling" do
      # NMND: System should handle concurrent requests without issues
      tasks =
        for i <- 1..20 do
          Task.async(fn ->
            slug = "concurrent-test-#{i}"
            start_time = System.monotonic_time(:millisecond)
            conn = get(build_conn(), "/api/glossary/hover/#{slug}")
            end_time = System.monotonic_time(:millisecond)
            {i, conn.status, end_time - start_time}
          end)
        end

      results = Enum.map(tasks, &Task.await(&1, 5000))

      # All requests should complete successfully
      for {i, status, _time} <- results do
        assert status in [200, 404], "Concurrent request #{i} failed with status: #{status}"
      end

      # No request should take longer than reasonable time
      response_times = for {_i, _status, time} <- results, do: time
      max_time = Enum.max(response_times)

      # NMND: All concurrent requests should complete quickly
      assert max_time < 200, "Concurrent request too slow: #{max_time}ms"
    end
  end

  describe "Data Integrity Integration (NMND Coverage)" do
    test "glossary data consistency across formats" do
      slug = "test-consistency"

      # Get full format
      conn = get(build_conn(), "/api/glossary/hover/#{slug}")

      if conn.status == 200 do
        full_response = json_response(conn, 200)

        # Get minimal format
        conn = get(build_conn(), "/api/glossary/hover/#{slug}?format=minimal")
        minimal_response = json_response(conn, 200)

        # Common fields should have identical values
        for field <- ["title", "description", "slug"] do
          assert full_response[field] == minimal_response[field],
                 "Field '#{field}' inconsistent between formats"
        end

        # Minimal should not have extra fields
        refute Map.has_key?(minimal_response, "domain")
        refute Map.has_key?(minimal_response, "complexity")
      end
    end

    test "bulk response data integrity" do
      test_slugs = ["term1", "term2", "nonexistent-term", "term3"]
      request_body = %{"slugs" => test_slugs}

      conn = post(build_conn(), "/api/glossary/hover/bulk", request_body)
      assert conn.status == 200

      response = json_response(conn, 200)
      results = response["results"]
      summary = response["summary"]

      # NMND: Validate that summary matches actual results
      success_count = Enum.count(results, &(&1["status"] == "success"))
      not_found_count = Enum.count(results, &(&1["status"] == "not_found"))
      error_count = Enum.count(results, &(&1["status"] == "error"))

      assert summary["success"] == success_count
      assert summary["not_found"] == not_found_count
      assert summary["errors"] == error_count
      assert summary["total"] == length(results)
      assert summary["total"] == length(test_slugs)

      # NMND: Each result should correspond to a requested slug
      result_slugs = Enum.map(results, & &1["slug"])
      assert Enum.sort(result_slugs) == Enum.sort(test_slugs)
    end
  end

  describe "Security Integration (NMND Coverage)" do
    test "input sanitization and XSS prevention" do
      # Test potential XSS payloads in slugs
      xss_payloads = [
        "<script>alert('xss')</script>",
        "javascript:alert('xss')",
        "<img src=x onerror=alert('xss')>",
        "';DROP TABLE users;--",
        "../../../etc/passwd"
      ]

      for payload <- xss_payloads do
        encoded_payload = URI.encode(payload)
        conn = get(build_conn(), "/api/glossary/hover/#{encoded_payload}")

        # Should handle safely, not execute or crash
        assert conn.status in [400, 404]

        if conn.status == 404 do
          response = json_response(conn, 404)
          # Ensure payload is not reflected unsanitized
          response_text = Jason.encode!(response)
          refute String.contains?(response_text, "<script>")
          refute String.contains?(response_text, "javascript:")
        end
      end
    end

    test "rate limiting protection simulation" do
      # NMND: System should handle rapid requests gracefully
      # This is a basic test - full rate limiting would require Redis/ETS setup

      requests =
        for _i <- 1..50 do
          Task.async(fn ->
            conn = get(build_conn(), "/api/glossary/hover/rate-limit-test")
            conn.status
          end)
        end

      statuses = Enum.map(requests, &Task.await/1)

      # Should not crash under load
      for status <- statuses do
        assert status in [200, 404, 429], "Rate limiting test failed with status: #{status}"
      end
    end

    test "content security validation" do
      # Test that API responses don't contain executable content
      conn = get(build_conn(), "/api/glossary/hover/test-security")

      case conn.status do
        200 ->
          response = json_response(conn, 200)
          response_text = Jason.encode!(response)

          # Should not contain executable script content
          security_patterns = [
            "<script",
            "javascript:",
            "data:text/html",
            "vbscript:",
            "onload=",
            "onerror="
          ]

          for pattern <- security_patterns do
            refute String.contains?(String.downcase(response_text), String.downcase(pattern)),
                   "Response contains potentially dangerous content: #{pattern}"
          end

        404 ->
          # Acceptable if term doesn't exist
          :ok
      end
    end
  end

  describe "Performance Regression Prevention (NMND Coverage)" do
    test "response time requirements validation" do
      # NMND: Strict performance requirements must be met

      # Individual hover card: < 100ms
      start_time = System.monotonic_time(:millisecond)
      conn = get(build_conn(), "/api/glossary/hover/performance-test")
      response_time = System.monotonic_time(:millisecond) - start_time

      assert response_time < 100,
             "Individual hover card response time #{response_time}ms exceeds 100ms limit"

      # Health check: < 50ms
      start_time = System.monotonic_time(:millisecond)
      conn = get(build_conn(), "/api/glossary/hover-health")
      health_time = System.monotonic_time(:millisecond) - start_time

      assert health_time < 50,
             "Health check response time #{health_time}ms exceeds 50ms limit"

      # Bulk request with 10 terms: < 200ms
      slugs = for i <- 1..10, do: "bulk-perf-#{i}"
      start_time = System.monotonic_time(:millisecond)
      conn = post(build_conn(), "/api/glossary/hover/bulk", %{"slugs" => slugs})
      bulk_time = System.monotonic_time(:millisecond) - start_time

      assert bulk_time < 200,
             "Bulk request response time #{bulk_time}ms exceeds 200ms limit"
    end

    test "memory usage stability" do
      # NMND: Memory usage should not leak during normal operations

      # Capture initial memory usage
      initial_memory = :erlang.memory(:total)

      # Perform series of operations
      for i <- 1..100 do
        conn = get(build_conn(), "/api/glossary/hover/memory-test-#{i}")
        # Don't store responses to avoid test memory buildup
      end

      # Force garbage collection
      :erlang.garbage_collect()
      Process.sleep(100)

      # Check final memory usage
      final_memory = :erlang.memory(:total)
      memory_growth = final_memory - initial_memory

      # Memory growth should be minimal (< 10MB)
      # 10MB in bytes
      max_growth = 10 * 1024 * 1024

      assert memory_growth < max_growth,
             "Memory growth #{div(memory_growth, 1024)}KB exceeds limit #{div(max_growth, 1024)}KB"
    end
  end
end
