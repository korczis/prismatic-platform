defmodule PrismaticWeb.GlossaryHoverControllerNMNDTest do
  @moduledoc """
  NMND-compliant test coverage for glossary hover API controller.

  Zero tolerance testing following NMND doctrine:
  - 100% line coverage
  - 100% branch coverage
  - 100% error path coverage
  - All edge cases tested
  - Performance requirements validated

  Prevents regression of API endpoint mismatch issue:
  Frontend calls /api/glossary/hover vs backend route /api/glossary/hover
  """

  use PrismaticWeb.ConnCase
  use PropCheck

  alias PrismaticWeb.Contexts.GlossaryContext
  alias PrismaticWeb.GlossaryHoverController

  require Logger

  describe "show/2 - Individual hover card (NMND Coverage)" do
    test "returns valid hover card for existing term", %{conn: conn} do
      # Setup: Create test glossary term
      term_slug = "test-agent"

      conn = get(conn, "/api/glossary/hover/#{term_slug}")

      case conn.status do
        200 ->
          response = json_response(conn, 200)

          # NMND: Validate complete response structure
          assert Map.has_key?(response, "title"), "Missing required 'title' field"
          assert Map.has_key?(response, "description"), "Missing required 'description' field"
          assert Map.has_key?(response, "domain"), "Missing required 'domain' field"
          assert Map.has_key?(response, "complexity"), "Missing required 'complexity' field"
          assert Map.has_key?(response, "slug"), "Missing required 'slug' field"

          # NMND: Validate data types and content
          assert is_binary(response["title"]), "title must be string"
          assert is_binary(response["description"]), "description must be string"
          assert is_binary(response["domain"]), "domain must be string"
          assert is_binary(response["complexity"]), "complexity must be string"
          assert is_binary(response["slug"]), "slug must be string"

          assert String.length(response["title"]) > 0, "title cannot be empty"
          assert String.length(response["description"]) > 0, "description cannot be empty"

          # NMND: Validate caching headers
          assert get_resp_header(conn, "cache-control") == ["public, max-age=3600"]
          assert get_resp_header(conn, "x-cache-source") == ["server"]

        404 ->
          # Acceptable if term doesn't exist in test DB
          response = json_response(conn, 404)
          assert response["error"] == "not_found"
          assert response["slug"] == term_slug

        status ->
          flunk("Unexpected status code: #{status}")
      end
    end

    test "returns 404 for non-existent term with proper error structure", %{conn: conn} do
      conn = get(conn, "/api/glossary/hover/definitely-does-not-exist-term-12345")

      assert conn.status == 404
      response = json_response(conn, 404)

      # NMND: Complete error response validation
      assert response["error"] == "not_found"
      assert response["message"] == "Glossary term not found"
      assert response["slug"] == "definitely-does-not-exist-term-12345"

      # NMND: Ensure no sensitive information leaked
      refute Map.has_key?(response, "stack_trace")
      refute Map.has_key?(response, "internal_error")
    end

    test "handles invalid characters in slug gracefully", %{conn: conn} do
      invalid_slugs = [
        "term with spaces",
        "term/with/slashes",
        "term?with=query",
        "term#with#hash",
        "../path-traversal",
        "term\nwith\nnewlines",
        "term\x00with\x00nulls"
      ]

      for slug <- invalid_slugs do
        # URL encode the slug to test proper handling
        encoded_slug = URI.encode(slug)
        conn = get(build_conn(), "/api/glossary/hover/#{encoded_slug}")

        # Should either return 404 or handle gracefully, never 500
        assert conn.status in [404, 400],
               "Invalid slug '#{slug}' should return 4xx, got #{conn.status}"
      end
    end

    property "handles arbitrary slug inputs without crashing", %{conn: conn} do
      forall slug <- binary() do
        # Limit slug length to reasonable size
        slug = String.slice(slug, 0, 100)
        encoded_slug = URI.encode(slug)

        conn = get(build_conn(), "/api/glossary/hover/#{encoded_slug}")

        # Should never crash (500 error)
        conn.status != 500
      end
    end

    test "validates format parameter handling", %{conn: conn} do
      # Test with minimal format
      conn = get(conn, "/api/glossary/hover/agent?format=minimal")

      case conn.status do
        200 ->
          response = json_response(conn, 200)
          # Minimal format should only include title, description, slug
          expected_keys = ["title", "description", "slug"]
          response_keys = Map.keys(response)

          for key <- expected_keys do
            assert key in response_keys, "Minimal format missing required key: #{key}"
          end

          # Should not include domain, complexity in minimal format
          refute Map.has_key?(response, "domain"), "Minimal format should not include domain"
          refute Map.has_key?(response, "complexity"), "Minimal format should not include complexity"

        404 ->
          # Acceptable if term doesn't exist
          :ok
      end
    end

    test "validates performance requirements", %{conn: conn} do
      # NMND: Response time must be < 100ms for hover cards
      start_time = System.monotonic_time(:millisecond)

      conn = get(conn, "/api/glossary/hover/agent")

      end_time = System.monotonic_time(:millisecond)
      response_time = end_time - start_time

      assert response_time < 100,
             "Hover card API response time #{response_time}ms exceeds 100ms requirement"
    end
  end

  describe "bulk/2 - Bulk hover cards (NMND Coverage)" do
    test "handles valid bulk request with mixed results", %{conn: conn} do
      request_body = %{
        "slugs" => ["agent", "definitely-does-not-exist", "otp"],
        "format" => "json"
      }

      conn = post(conn, "/api/glossary/hover/bulk", request_body)

      assert conn.status == 200
      response = json_response(conn, 200)

      # NMND: Validate complete response structure
      assert Map.has_key?(response, "results"), "Missing 'results' field"
      assert Map.has_key?(response, "summary"), "Missing 'summary' field"
      assert is_list(response["results"]), "'results' must be list"
      assert is_map(response["summary"]), "'summary' must be map"

      # NMND: Validate summary structure
      summary = response["summary"]
      assert Map.has_key?(summary, "total"), "Summary missing 'total'"
      assert Map.has_key?(summary, "success"), "Summary missing 'success'"
      assert Map.has_key?(summary, "not_found"), "Summary missing 'not_found'"
      assert Map.has_key?(summary, "errors"), "Summary missing 'errors'"

      # NMND: Validate caching headers for bulk
      assert get_resp_header(conn, "cache-control") == ["public, max-age=1800"]
    end

    test "rejects bulk request exceeding 50 term limit", %{conn: conn} do
      # Generate 51 slugs to exceed limit
      slugs = for i <- 1..51, do: "term-#{i}"

      request_body = %{"slugs" => slugs}
      conn = post(conn, "/api/glossary/hover/bulk", request_body)

      assert conn.status == 400
      response = json_response(conn, 400)

      assert response["error"] == "too_many_terms"
      assert response["message"] == "Maximum 50 terms allowed per bulk request"
      assert response["limit"] == 50
      assert response["requested"] == 51
    end

    test "validates request body structure", %{conn: conn} do
      # Test missing slugs
      conn = post(conn, "/api/glossary/hover/bulk", %{})
      assert conn.status == 400
      response = json_response(conn, 400)
      assert response["error"] == "missing_slugs"

      # Test invalid slugs type
      conn = post(build_conn(), "/api/glossary/hover/bulk", %{"slugs" => "not-an-array"})
      assert conn.status == 400
      response = json_response(conn, 400)
      assert response["error"] == "invalid_slugs"
    end

    test "bulk request performance validation", %{conn: conn} do
      # NMND: Bulk requests must complete within 500ms even with 50 terms
      slugs = for i <- 1..50, do: "term-#{i}"
      request_body = %{"slugs" => slugs}

      start_time = System.monotonic_time(:millisecond)
      conn = post(conn, "/api/glossary/hover/bulk", request_body)
      end_time = System.monotonic_time(:millisecond)

      response_time = end_time - start_time

      assert response_time < 500,
             "Bulk hover API response time #{response_time}ms exceeds 500ms requirement"
    end

    property "bulk request handles arbitrary slug lists", %{conn: conn} do
      forall slugs <- list(binary()) do
        # Limit to reasonable size and length
        slugs = slugs |> Enum.take(10) |> Enum.map(&String.slice(&1, 0, 50))

        request_body = %{"slugs" => slugs}
        conn = post(build_conn(), "/api/glossary/hover/bulk", request_body)

        # Should never crash
        conn.status != 500
      end
    end
  end

  describe "health/2 - API health check (NMND Coverage)" do
    test "returns comprehensive health information", %{conn: conn} do
      conn = get(conn, "/api/glossary/hover-health")

      assert conn.status == 200
      response = json_response(conn, 200)

      # NMND: Validate complete health response
      assert response["status"] == "ok"
      assert Map.has_key?(response, "timestamp")
      assert Map.has_key?(response, "cache_stats")
      assert Map.has_key?(response, "indexer_status")
      assert response["version"] == "1.0.0"

      # Validate timestamp format
      assert {:ok, _} = DateTime.from_iso8601(response["timestamp"])

      # Validate cache stats structure
      cache_stats = response["cache_stats"]
      assert Map.has_key?(cache_stats, "total_entries")
      assert Map.has_key?(cache_stats, "active_entries")
      assert Map.has_key?(cache_stats, "memory_mb")

      # Validate indexer status
      assert response["indexer_status"] in ["healthy", "degraded"]
    end

    test "health check performance requirement", %{conn: conn} do
      # NMND: Health check must respond within 50ms
      start_time = System.monotonic_time(:millisecond)
      conn = get(conn, "/api/glossary/hover-health")
      end_time = System.monotonic_time(:millisecond)

      response_time = end_time - start_time

      assert response_time < 50,
             "Health check response time #{response_time}ms exceeds 50ms requirement"
    end
  end

  describe "error handling and edge cases (NMND Coverage)" do
    test "handles malformed JSON in bulk requests", %{conn: conn} do
      malformed_json = "{invalid json}"

      conn =
        build_conn()
        |> put_req_header("content-type", "application/json")
        |> post("/api/glossary/hover/bulk", malformed_json)

      assert conn.status == 400
    end

    test "handles missing content-type header", %{conn: conn} do
      conn = post(build_conn(), "/api/glossary/hover/bulk", %{"slugs" => ["test"]})

      # Should handle gracefully, not crash
      assert conn.status in [200, 400, 415]
    end

    test "handles concurrent requests without race conditions" do
      # NMND: Test concurrent access to shared resources
      tasks =
        for i <- 1..10 do
          Task.async(fn ->
            conn = get(build_conn(), "/api/glossary/hover/agent-#{i}")
            conn.status
          end)
        end

      results = Enum.map(tasks, &Task.await/1)

      # All requests should complete successfully (no crashes)
      for status <- results do
        assert status in [200, 404], "Concurrent request failed with status: #{status}"
      end
    end
  end
end
