defmodule PrismaticWeb.EuOsintProviderApiControllerTest do
  @moduledoc """
  Tests for EU OSINT Provider API controller.

  Tests all API endpoints including:
  - Provider listing with filtering
  - Individual provider retrieval
  - Provider testing
  - Metrics retrieval
  - Health checks
  - Rate limiting and security
  """

  use PrismaticWeb.ConnCase

  # import PrismaticWeb.TestHelpers  # module not available

  alias PrismaticWeb.Contexts.EuOsintProviders

  setup do
    # Initialize test data
    EuOsintProviders.init()

    # Get sample provider for tests
    {:ok, result} = EuOsintProviders.list_providers(%{}, page: 1, per_page: 1)
    provider = List.first(result.providers)

    %{provider: provider}
  end

  describe "GET /api/osint/eu/providers" do
    test "returns provider list", %{conn: conn} do
      conn =
        conn
        |> put_req_header("user-agent", "test-client")
        |> get(~p"/api/osint/eu/providers")

      response = json_response(conn, 200)

      assert %{
               "providers" => providers,
               "total_count" => total_count,
               "page" => 1,
               "per_page" => 50,
               "total_pages" => _,
               "metadata" => metadata
             } = response

      assert is_list(providers)
      assert is_integer(total_count)
      assert total_count > 0
      assert %{"api_version" => "v1"} = metadata
    end

    test "includes pagination headers", %{conn: conn} do
      conn =
        conn
        |> put_req_header("user-agent", "test-client")
        |> get(~p"/api/osint/eu/providers")

      assert get_resp_header(conn, "x-total-count") != []
      assert get_resp_header(conn, "x-page") != []
      assert get_resp_header(conn, "x-per-page") != []
    end

    test "filters by country", %{conn: conn} do
      conn =
        conn
        |> put_req_header("user-agent", "test-client")
        |> get(~p"/api/osint/eu/providers?country=DE")

      response = json_response(conn, 200)

      # All providers should be from Germany
      Enum.each(response["providers"], fn provider ->
        assert provider["country_code"] == "DE"
      end)
    end

    test "filters by tier", %{conn: conn} do
      conn =
        conn
        |> put_req_header("user-agent", "test-client")
        |> get(~p"/api/osint/eu/providers?tier=tier_1")

      response = json_response(conn, 200)

      # All providers should be Tier 1
      Enum.each(response["providers"], fn provider ->
        assert provider["tier"] == "tier_1"
      end)
    end

    test "filters by category", %{conn: conn} do
      conn =
        conn
        |> put_req_header("user-agent", "test-client")
        |> get(~p"/api/osint/eu/providers?category=business_registry")

      response = json_response(conn, 200)

      # All providers should have business_registry category
      Enum.each(response["providers"], fn provider ->
        assert "business_registry" in provider["categories"]
      end)
    end

    test "filters by health status", %{conn: conn} do
      conn =
        conn
        |> put_req_header("user-agent", "test-client")
        |> get(~p"/api/osint/eu/providers?health_status=healthy")

      response = json_response(conn, 200)

      # All providers should be healthy
      Enum.each(response["providers"], fn provider ->
        assert provider["health_status"] == "healthy"
      end)
    end

    test "searches by text", %{conn: conn} do
      conn =
        conn
        |> put_req_header("user-agent", "test-client")
        |> get(~p"/api/osint/eu/providers?search=Germany")

      response = json_response(conn, 200)

      # Results should contain "Germany" in name or description
      Enum.each(response["providers"], fn provider ->
        name_match = String.contains?(String.downcase(provider["name"]), "germany")
        desc_match = String.contains?(String.downcase(provider["description"]), "germany")
        assert name_match || desc_match
      end)
    end

    test "combines multiple filters", %{conn: conn} do
      conn =
        conn
        |> put_req_header("user-agent", "test-client")
        |> get(~p"/api/osint/eu/providers?country=DE&tier=tier_1&health_status=healthy")

      response = json_response(conn, 200)

      # All providers should match all criteria
      Enum.each(response["providers"], fn provider ->
        assert provider["country_code"] == "DE"
        assert provider["tier"] == "tier_1"
        assert provider["health_status"] == "healthy"
      end)
    end

    test "handles pagination", %{conn: conn} do
      # Get first page
      conn1 =
        conn
        |> put_req_header("user-agent", "test-client")
        |> get(~p"/api/osint/eu/providers?page=1&per_page=10")

      response1 = json_response(conn1, 200)

      # Get second page
      conn2 =
        conn
        |> put_req_header("user-agent", "test-client")
        |> get(~p"/api/osint/eu/providers?page=2&per_page=10")

      response2 = json_response(conn2, 200)

      # Should have different providers
      page1_ids = Enum.map(response1["providers"], & &1["id"])
      page2_ids = Enum.map(response2["providers"], & &1["id"])

      assert length(page1_ids) <= 10
      assert length(page2_ids) <= 10
      # No overlap
      assert Enum.empty?(page1_ids -- (page1_ids -- page2_ids))
    end

    test "limits per_page to maximum", %{conn: conn} do
      conn =
        conn
        |> put_req_header("user-agent", "test-client")
        |> get(~p"/api/osint/eu/providers?per_page=2000")

      response = json_response(conn, 200)

      # Should be limited to 1000
      assert response["per_page"] == 1000
      assert length(response["providers"]) <= 1000
    end

    test "requires user-agent header", %{conn: conn} do
      conn = get(conn, ~p"/api/osint/eu/providers")

      assert json_response(conn, 400) == %{
               "error" => "User-Agent header required"
             }
    end

    test "handles invalid parameters gracefully", %{conn: conn} do
      conn =
        conn
        |> put_req_header("user-agent", "test-client")
        |> get(~p"/api/osint/eu/providers?page=invalid&per_page=abc")

      # Should default to page 1, per_page 50
      response = json_response(conn, 200)
      assert response["page"] == 1
      assert response["per_page"] == 50
    end
  end

  describe "GET /api/osint/eu/providers/:id" do
    test "returns specific provider", %{conn: conn, provider: provider} do
      conn =
        conn
        |> put_req_header("user-agent", "test-client")
        |> get(~p"/api/osint/eu/providers/#{provider.id}")

      response = json_response(conn, 200)

      assert %{
               "provider" => returned_provider,
               "metadata" => metadata
             } = response

      assert returned_provider["id"] == provider.id
      assert returned_provider["name"] == provider.name
      assert returned_provider["country_code"] == provider.country_code
      assert %{"api_version" => "v1"} = metadata
    end

    test "returns 404 for non-existent provider", %{conn: conn} do
      conn =
        conn
        |> put_req_header("user-agent", "test-client")
        |> get(~p"/api/osint/eu/providers/nonexistent_id")

      assert json_response(conn, 404) == %{
               "error" => "Provider not found",
               "provider_id" => "nonexistent_id"
             }
    end

    test "includes all provider fields", %{conn: conn, provider: provider} do
      conn =
        conn
        |> put_req_header("user-agent", "test-client")
        |> get(~p"/api/osint/eu/providers/#{provider.id}")

      response = json_response(conn, 200)
      returned_provider = response["provider"]

      # Check essential fields
      assert returned_provider["id"]
      assert returned_provider["name"]
      assert returned_provider["description"]
      assert returned_provider["country_code"]
      assert returned_provider["tier"]
      assert returned_provider["categories"]
      assert returned_provider["capabilities"]
      assert returned_provider["health_status"]
      assert returned_provider["metadata"]
    end
  end

  describe "POST /api/osint/eu/providers/:id/test" do
    test "starts provider test", %{conn: conn, provider: provider} do
      conn =
        conn
        |> put_req_header("user-agent", "test-client")
        |> post(~p"/api/osint/eu/providers/#{provider.id}/test")

      response = json_response(conn, 202)

      assert %{
               "test_id" => test_id,
               "status" => "started",
               "provider_id" => returned_provider_id,
               "started_at" => _
             } = response

      assert returned_provider_id == provider.id
      assert is_binary(test_id)
    end

    test "returns 404 for non-existent provider", %{conn: conn} do
      conn =
        conn
        |> put_req_header("user-agent", "test-client")
        |> post(~p"/api/osint/eu/providers/nonexistent_id/test")

      assert json_response(conn, 404) == %{
               "error" => "Provider not found",
               "provider_id" => "nonexistent_id"
             }
    end

    test "handles test errors", %{conn: conn} do
      # This would require mocking error conditions
      # For now, ensure the endpoint exists and handles properly
      conn =
        conn
        |> put_req_header("user-agent", "test-client")
        |> post(~p"/api/osint/eu/providers/invalid_id/test")

      assert conn.status in [404, 500]
    end
  end

  describe "GET /api/osint/eu/providers/:id/metrics" do
    test "returns provider metrics", %{conn: conn, provider: provider} do
      conn =
        conn
        |> put_req_header("user-agent", "test-client")
        |> get(~p"/api/osint/eu/providers/#{provider.id}/metrics")

      response = json_response(conn, 200)

      assert %{
               "metrics" => metrics,
               "period" => "last_24h",
               "provider_id" => returned_provider_id,
               "generated_at" => _
             } = response

      assert returned_provider_id == provider.id

      assert %{
               "requests" => _,
               "response_times" => _,
               "success_rates" => _,
               "error_counts" => _
             } = metrics
    end

    test "accepts different time periods", %{conn: conn, provider: provider} do
      periods = ["last_hour", "last_24h", "last_7d", "last_30d"]

      Enum.each(periods, fn period ->
        conn =
          conn
          |> put_req_header("user-agent", "test-client")
          |> get(~p"/api/osint/eu/providers/#{provider.id}/metrics?period=#{period}")

        response = json_response(conn, 200)
        assert response["period"] == period
      end)
    end

    test "defaults to last_24h period", %{conn: conn, provider: provider} do
      conn =
        conn
        |> put_req_header("user-agent", "test-client")
        |> get(~p"/api/osint/eu/providers/#{provider.id}/metrics")

      response = json_response(conn, 200)
      assert response["period"] == "last_24h"
    end

    test "returns 404 for non-existent provider", %{conn: conn} do
      conn =
        conn
        |> put_req_header("user-agent", "test-client")
        |> get(~p"/api/osint/eu/providers/nonexistent_id/metrics")

      assert json_response(conn, 404) == %{
               "error" => "Provider not found",
               "provider_id" => "nonexistent_id"
             }
    end
  end

  describe "GET /api/osint/eu/providers/:id/health" do
    test "returns provider health status", %{conn: conn, provider: provider} do
      conn =
        conn
        |> put_req_header("user-agent", "test-client")
        |> get(~p"/api/osint/eu/providers/#{provider.id}/health")

      response = json_response(conn, 200)

      assert %{
               "provider_id" => returned_provider_id,
               "health_status" => health_status,
               "last_seen" => _,
               "response_time" => response_time,
               "uptime_percentage" => uptime,
               "checked_at" => _
             } = response

      assert returned_provider_id == provider.id
      assert health_status in ["healthy", "degraded", "unhealthy", "maintenance", "unknown"]
      assert is_integer(response_time)
      assert is_float(uptime)
    end

    test "returns 404 for non-existent provider", %{conn: conn} do
      conn =
        conn
        |> put_req_header("user-agent", "test-client")
        |> get(~p"/api/osint/eu/providers/nonexistent_id/health")

      assert json_response(conn, 404) == %{
               "error" => "Provider not found",
               "provider_id" => "nonexistent_id"
             }
    end

    test "includes current timestamp", %{conn: conn, provider: provider} do
      before_request = DateTime.utc_now()

      conn =
        conn
        |> put_req_header("user-agent", "test-client")
        |> get(~p"/api/osint/eu/providers/#{provider.id}/health")

      after_request = DateTime.utc_now()
      response = json_response(conn, 200)

      {:ok, checked_at, _} = DateTime.from_iso8601(response["checked_at"])

      assert DateTime.compare(checked_at, before_request) != :lt
      assert DateTime.compare(checked_at, after_request) != :gt
    end
  end

  describe "security and rate limiting" do
    test "requires user-agent header for all endpoints", %{conn: conn, provider: provider} do
      endpoints = [
        {&get/2, ~p"/api/osint/eu/providers"},
        {&get/2, ~p"/api/osint/eu/providers/#{provider.id}"},
        {&post/2, ~p"/api/osint/eu/providers/#{provider.id}/test"},
        {&get/2, ~p"/api/osint/eu/providers/#{provider.id}/metrics"},
        {&get/2, ~p"/api/osint/eu/providers/#{provider.id}/health"}
      ]

      Enum.each(endpoints, fn {method, path} ->
        conn = method.(conn, path)
        assert json_response(conn, 400)["error"] == "User-Agent header required"
      end)
    end

    test "validates content type for POST requests", %{conn: conn, provider: provider} do
      conn =
        conn
        |> put_req_header("user-agent", "test-client")
        |> put_req_header("content-type", "application/json")
        |> post(~p"/api/osint/eu/providers/#{provider.id}/test")

      # Should accept proper content type
      # Not 400
      assert conn.status in [202, 404, 500]
    end

    test "handles CORS preflight requests", %{conn: conn} do
      # This would be handled by CORS plug if configured
      conn =
        conn
        |> put_req_header("access-control-request-method", "GET")
        |> put_req_header("origin", "https://example.com")
        |> options(~p"/api/osint/eu/providers")

      # Should handle OPTIONS request (implementation dependent)
      assert conn.status in [200, 204, 404]
    end
  end

  describe "error handling" do
    test "handles malformed JSON in request body", %{conn: conn, provider: provider} do
      conn =
        conn
        |> put_req_header("user-agent", "test-client")
        |> put_req_header("content-type", "application/json")
        |> Map.put(:body_params, "invalid json")
        |> post(~p"/api/osint/eu/providers/#{provider.id}/test")

      # Should handle malformed JSON gracefully
      # Either reject or ignore body
      assert conn.status in [400, 202]
    end

    test "handles very long query parameters", %{conn: conn} do
      long_search = String.duplicate("a", 10_000)

      conn =
        conn
        |> put_req_header("user-agent", "test-client")
        |> get(~p"/api/osint/eu/providers?search=#{long_search}")

      # Should handle long parameters
      assert conn.status in [200, 400, 414]
    end

    test "handles special characters in search", %{conn: conn} do
      special_search = URI.encode_www_form("search with spaces & symbols!")

      conn =
        conn
        |> put_req_header("user-agent", "test-client")
        |> get(~p"/api/osint/eu/providers?search=#{special_search}")

      # Should handle special characters
      assert json_response(conn, 200)
    end
  end

  describe "telemetry" do
    test "emits telemetry events for successful requests", %{conn: conn, provider: provider} do
      # Set up telemetry handler
      events = []
      handler_id = {__MODULE__, make_ref()}

      :telemetry.attach_many(
        handler_id,
        [
          [:prismatic_web, :eu_osint_providers_api, :list_success],
          [:prismatic_web, :eu_osint_providers_api, :get_success]
        ],
        fn event, measurements, metadata, acc ->
          send(self(), {:telemetry_event, event, measurements, metadata})
        end,
        events
      )

      # Make requests
      conn
      |> put_req_header("user-agent", "test-client")
      |> get(~p"/api/osint/eu/providers")

      conn
      |> put_req_header("user-agent", "test-client")
      |> get(~p"/api/osint/eu/providers/#{provider.id}")

      # Clean up
      :telemetry.detach(handler_id)

      # Check telemetry events were emitted
      assert_received {:telemetry_event, [:prismatic_web, :eu_osint_providers_api, :list_success], _, _}

      assert_received {:telemetry_event, [:prismatic_web, :eu_osint_providers_api, :get_success], _, _}
    end
  end

  describe "performance" do
    test "list endpoint responds within reasonable time", %{conn: conn} do
      start_time = System.monotonic_time(:millisecond)

      conn
      |> put_req_header("user-agent", "test-client")
      |> get(~p"/api/osint/eu/providers")

      end_time = System.monotonic_time(:millisecond)
      response_time = end_time - start_time

      # Should respond within 2 seconds
      assert response_time < 2000, "Response too slow: #{response_time}ms"
    end

    test "handles concurrent requests", %{conn: conn, provider: provider} do
      # Make multiple concurrent requests
      tasks =
        for _i <- 1..5 do
          Task.async(fn ->
            conn
            |> put_req_header("user-agent", "test-client")
            |> get(~p"/api/osint/eu/providers/#{provider.id}")
            |> json_response(200)
          end)
        end

      responses = Task.await_many(tasks, 5000)

      # All requests should succeed
      Enum.each(responses, fn response ->
        assert response["provider"]["id"] == provider.id
      end)
    end
  end
end
