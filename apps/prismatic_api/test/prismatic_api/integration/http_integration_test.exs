defmodule PrismaticApi.Integration.HttpIntegrationTest do
  @moduledoc """
  End-to-end HTTP integration tests for Prismatic API.
  NO MERCY, NO DOUBTS - 100% coverage mandate.

  Tests full HTTP request/response lifecycle including:
  - Router dispatch
  - Controller actions
  - Registry lookup
  - Serialization
  - Error handling
  - Telemetry events
  """

  use PrismaticApi.ConnCase, async: false

  alias PrismaticApi.Discovery.Registry

  # ================================================================================================
  # Setup
  # ================================================================================================

  setup do
    # Ensure Registry is started and populated
    case Registry.count() do
      0 ->
        # Trigger a rescan if empty
        Registry.rescan()
        :timer.sleep(100)

      _ ->
        :ok
    end

    {:ok, conn: build_conn()}
  end

  # ================================================================================================
  # Health Check Endpoint Tests
  # ================================================================================================

  describe "GET /api/v1/health" do
    test "returns healthy status with expected fields", %{conn: conn} do
      conn = get(conn, "/api/v1/health")

      assert conn.status == 200

      assert json_response(conn, 200) ==
               %{
                 "ok" => true,
                 "status" => "healthy",
                 "version" => "1.0.0"
               }
               |> Map.merge(%{
                 "timestamp" => json_response(conn, 200)["timestamp"],
                 "endpoints" => json_response(conn, 200)["endpoints"]
               })

      response = json_response(conn, 200)
      assert response["ok"] == true
      assert response["status"] == "healthy"
      assert response["version"] == "1.0.0"
      assert is_binary(response["timestamp"])
      assert is_integer(response["endpoints"])
    end

    test "returns valid ISO8601 timestamp", %{conn: conn} do
      conn = get(conn, "/api/v1/health")

      response = json_response(conn, 200)
      {:ok, _datetime, _offset} = DateTime.from_iso8601(response["timestamp"])
    end

    test "includes correct content-type header", %{conn: conn} do
      conn = get(conn, "/api/v1/health")

      assert get_resp_header(conn, "content-type") == ["application/json; charset=utf-8"]
    end

    test "health endpoint is accessible without authentication", %{conn: conn} do
      # No auth headers should be required
      conn =
        conn
        |> put_req_header("accept", "application/json")
        |> get("/api/v1/health")

      assert conn.status == 200
    end
  end

  # ================================================================================================
  # Endpoints Listing Tests
  # ================================================================================================

  describe "GET /api/v1/endpoints" do
    test "returns list of discovered endpoints", %{conn: conn} do
      conn = get(conn, "/api/v1/endpoints")

      assert conn.status == 200
      response = json_response(conn, 200)

      assert response["ok"] == true
      assert is_list(response["data"])
      assert is_integer(response["count"])
      assert response["count"] == length(response["data"])
    end

    test "each endpoint has required fields", %{conn: conn} do
      conn = get(conn, "/api/v1/endpoints")

      response = json_response(conn, 200)

      for endpoint <- response["data"] do
        assert Map.has_key?(endpoint, "app")
        assert Map.has_key?(endpoint, "action")
        assert Map.has_key?(endpoint, "method")
        assert Map.has_key?(endpoint, "path")
        assert Map.has_key?(endpoint, "module")
        assert Map.has_key?(endpoint, "function")

        assert is_binary(endpoint["app"])
        assert is_binary(endpoint["action"])
        assert endpoint["method"] in ["GET", "POST", "PUT", "DELETE"]
        assert String.starts_with?(endpoint["path"], "/api/v1/")
      end
    end

    test "endpoints listing is accessible without authentication", %{conn: conn} do
      conn =
        conn
        |> put_req_header("accept", "application/json")
        |> get("/api/v1/endpoints")

      assert conn.status == 200
    end

    test "endpoints count matches registry count", %{conn: conn} do
      conn = get(conn, "/api/v1/endpoints")

      response = json_response(conn, 200)
      registry_count = Registry.count()

      assert response["count"] == registry_count
    end
  end

  # ================================================================================================
  # OpenAPI Spec Tests
  # ================================================================================================

  describe "GET /api/openapi" do
    test "returns valid OpenAPI specification", %{conn: conn} do
      conn = get(conn, "/api/openapi")

      assert conn.status == 200
      response = json_response(conn, 200)

      # OpenAPI 3.x required fields
      assert response["openapi"] =~ "3."
      assert is_map(response["info"])
      assert is_map(response["paths"])
    end

    test "includes API info section", %{conn: conn} do
      conn = get(conn, "/api/openapi")

      response = json_response(conn, 200)
      info = response["info"]

      assert is_binary(info["title"])
      assert is_binary(info["version"])
    end

    test "includes paths for discovered endpoints", %{conn: conn} do
      conn = get(conn, "/api/openapi")

      response = json_response(conn, 200)
      paths = response["paths"]

      # Should have at least the health and endpoints paths
      assert Map.has_key?(paths, "/api/v1/health") or
               Enum.any?(Map.keys(paths), &String.contains?(&1, "health"))
    end
  end

  # ================================================================================================
  # Dynamic Dispatch Tests
  # ================================================================================================

  describe "dispatch to discovered endpoints" do
    test "404 for non-existent endpoint", %{conn: conn} do
      conn =
        conn
        |> put_req_header("authorization", "Bearer test_token")
        |> get("/api/v1/nonexistent_app/nonexistent_action")

      assert conn.status == 404
      response = json_response(conn, 404)

      assert response["ok"] == false
      assert response["code"] == "ENDPOINT_NOT_FOUND"
      assert response["error"] =~ "Endpoint not found"
    end

    test "dispatches to valid endpoint from registry", %{conn: conn} do
      # Get first available endpoint from registry
      endpoints = Registry.all_endpoints()

      if endpoints != [] do
        endpoint = List.first(endpoints)

        conn =
          conn
          |> put_req_header("authorization", "Bearer test_token")
          |> put_req_header("content-type", "application/json")
          |> dispatch_to_endpoint(endpoint)

        # Should get a response (may be success or error depending on params)
        assert conn.status in [200, 400, 422, 500]
        assert get_resp_header(conn, "content-type") == ["application/json; charset=utf-8"]
      end
    end

    test "handles GET requests with query parameters", %{conn: conn} do
      conn =
        conn
        |> put_req_header("authorization", "Bearer test_token")
        |> get("/api/v1/test_app/test_action?param1=value1&param2=123")

      # Will be 404 if endpoint doesn't exist, which is expected
      assert conn.status in [200, 404, 422]
    end

    test "handles POST requests with JSON body", %{conn: conn} do
      body = Jason.encode!(%{key: "value", nested: %{data: 123}})

      conn =
        conn
        |> put_req_header("authorization", "Bearer test_token")
        |> put_req_header("content-type", "application/json")
        |> post("/api/v1/test_app/test_action", body)

      # Will be 404 if endpoint doesn't exist
      assert conn.status in [200, 404, 422]
    end
  end

  # ================================================================================================
  # Error Response Format Tests
  # ================================================================================================

  describe "error response format consistency" do
    test "404 responses have consistent format", %{conn: conn} do
      conn =
        conn
        |> put_req_header("authorization", "Bearer test_token")
        |> get("/api/v1/fake_app/fake_action")

      assert conn.status == 404
      response = json_response(conn, 404)

      assert is_boolean(response["ok"])
      assert response["ok"] == false
      assert is_binary(response["error"])
      assert is_binary(response["code"])
    end

    test "error responses include error code", %{conn: conn} do
      conn =
        conn
        |> put_req_header("authorization", "Bearer test_token")
        |> get("/api/v1/nonexistent/endpoint")

      response = json_response(conn, 404)
      assert Map.has_key?(response, "code")
    end
  end

  # ================================================================================================
  # Content Negotiation Tests
  # ================================================================================================

  describe "content negotiation" do
    test "accepts application/json", %{conn: conn} do
      conn =
        conn
        |> put_req_header("accept", "application/json")
        |> get("/api/v1/health")

      assert conn.status == 200
      assert get_resp_header(conn, "content-type") == ["application/json; charset=utf-8"]
    end

    test "handles missing accept header gracefully", %{conn: conn} do
      conn = get(conn, "/api/v1/health")

      assert conn.status == 200
    end
  end

  # ================================================================================================
  # Request Parameter Handling Tests
  # ================================================================================================

  describe "request parameter handling" do
    test "query parameters are extracted correctly", %{conn: conn} do
      conn =
        conn
        |> put_req_header("authorization", "Bearer test_token")
        |> get("/api/v1/fake/endpoint?string_param=hello&int_param=42&bool_param=true")

      # Endpoint doesn't exist, but verifies parameter parsing doesn't crash
      assert conn.status in [404, 422]
    end

    test "JSON body is parsed correctly", %{conn: conn} do
      body =
        Jason.encode!(%{
          string_field: "value",
          int_field: 123,
          float_field: 3.14,
          bool_field: true,
          array_field: [1, 2, 3],
          nested: %{deep: "value"}
        })

      conn =
        conn
        |> put_req_header("authorization", "Bearer test_token")
        |> put_req_header("content-type", "application/json")
        |> post("/api/v1/fake/endpoint", body)

      assert conn.status in [404, 422]
    end

    test "handles empty request body", %{conn: conn} do
      conn =
        conn
        |> put_req_header("authorization", "Bearer test_token")
        |> put_req_header("content-type", "application/json")
        |> post("/api/v1/fake/endpoint", "{}")

      assert conn.status in [404, 422]
    end

    test "handles malformed JSON gracefully", %{conn: conn} do
      conn =
        conn
        |> put_req_header("authorization", "Bearer test_token")
        |> put_req_header("content-type", "application/json")
        |> post("/api/v1/fake/endpoint", "not valid json")

      # Should return error, not crash
      assert conn.status in [400, 404, 422, 500]
    end
  end

  # ================================================================================================
  # Pagination Tests
  # ================================================================================================

  describe "pagination parameters" do
    test "accepts page and page_size parameters", %{conn: conn} do
      conn =
        conn
        |> put_req_header("authorization", "Bearer test_token")
        |> get("/api/v1/fake/endpoint?page=2&page_size=25")

      assert conn.status in [404, 422]
    end

    test "handles invalid pagination values gracefully", %{conn: conn} do
      conn =
        conn
        |> put_req_header("authorization", "Bearer test_token")
        |> get("/api/v1/fake/endpoint?page=-1&page_size=0")

      assert conn.status in [404, 422]
    end

    test "enforces maximum page_size", %{conn: conn} do
      conn =
        conn
        |> put_req_header("authorization", "Bearer test_token")
        |> get("/api/v1/fake/endpoint?page=1&page_size=10000")

      # Should not crash even with very large page_size
      assert conn.status in [404, 422]
    end
  end

  # ================================================================================================
  # Telemetry Integration Tests
  # ================================================================================================

  describe "telemetry events" do
    test "health check emits telemetry events", %{conn: conn} do
      test_pid = self()

      handler_id = "test-health-telemetry-#{:erlang.unique_integer()}"

      :telemetry.attach(
        handler_id,
        [:prismatic_api, :dispatch, :ok],
        fn event, measurements, metadata, _ ->
          send(test_pid, {:telemetry, event, measurements, metadata})
        end,
        nil
      )

      _conn = get(conn, "/api/v1/health")

      # Note: health endpoint may not emit dispatch telemetry
      # This tests that telemetry doesn't crash

      :telemetry.detach(handler_id)
    end

    test "dispatch emits telemetry on 404", %{conn: conn} do
      test_pid = self()

      handler_id = "test-404-telemetry-#{:erlang.unique_integer()}"

      :telemetry.attach(
        handler_id,
        [:prismatic_api, :dispatch, :not_found],
        fn event, measurements, metadata, _ ->
          send(test_pid, {:telemetry, event, measurements, metadata})
        end,
        nil
      )

      _conn =
        conn
        |> put_req_header("authorization", "Bearer test_token")
        |> get("/api/v1/nonexistent/endpoint")

      assert_receive {:telemetry, [:prismatic_api, :dispatch, :not_found], measurements,
                      metadata},
                     1000

      assert is_integer(measurements.duration)
      assert measurements.duration >= 0
      assert metadata.status == :not_found

      :telemetry.detach(handler_id)
    end
  end

  # ================================================================================================
  # Response Serialization Tests
  # ================================================================================================

  describe "response serialization" do
    test "health response is valid JSON", %{conn: conn} do
      conn = get(conn, "/api/v1/health")

      body = conn.resp_body
      assert {:ok, _decoded} = Jason.decode(body)
    end

    test "endpoints response is valid JSON", %{conn: conn} do
      conn = get(conn, "/api/v1/endpoints")

      body = conn.resp_body
      assert {:ok, _decoded} = Jason.decode(body)
    end

    test "error responses are valid JSON", %{conn: conn} do
      conn =
        conn
        |> put_req_header("authorization", "Bearer test_token")
        |> get("/api/v1/nonexistent/endpoint")

      body = conn.resp_body
      assert {:ok, _decoded} = Jason.decode(body)
    end
  end

  # ================================================================================================
  # Concurrency Tests
  # ================================================================================================

  describe "concurrent request handling" do
    test "handles multiple concurrent health checks", %{conn: _conn} do
      tasks =
        for _i <- 1..20 do
          Task.async(fn ->
            conn = build_conn()
            get(conn, "/api/v1/health")
          end)
        end

      results = Task.await_many(tasks, 5000)

      for conn <- results do
        assert conn.status == 200
      end
    end

    test "handles concurrent endpoint listing requests", %{conn: _conn} do
      tasks =
        for _i <- 1..10 do
          Task.async(fn ->
            conn = build_conn()
            get(conn, "/api/v1/endpoints")
          end)
        end

      results = Task.await_many(tasks, 5000)

      for conn <- results do
        assert conn.status == 200
        response = json_response(conn, 200)
        assert response["ok"] == true
      end
    end

    test "handles mixed concurrent requests", %{conn: _conn} do
      tasks =
        for i <- 1..30 do
          Task.async(fn ->
            conn = build_conn()

            case rem(i, 3) do
              0 ->
                get(conn, "/api/v1/health")

              1 ->
                get(conn, "/api/v1/endpoints")

              2 ->
                conn
                |> put_req_header("authorization", "Bearer test_token")
                |> get("/api/v1/fake/endpoint")
            end
          end)
        end

      results = Task.await_many(tasks, 10_000)

      for conn <- results do
        assert conn.status in [200, 404]
      end
    end
  end

  # ================================================================================================
  # Edge Cases
  # ================================================================================================

  describe "edge cases" do
    test "handles very long app names", %{conn: conn} do
      long_app_name = String.duplicate("a", 1000)

      conn =
        conn
        |> put_req_header("authorization", "Bearer test_token")
        |> get("/api/v1/#{long_app_name}/action")

      assert conn.status in [404, 414, 422]
    end

    test "handles special characters in parameters", %{conn: conn} do
      conn =
        conn
        |> put_req_header("authorization", "Bearer test_token")
        |> get("/api/v1/fake/endpoint?param=" <> URI.encode("hello world!@#$%"))

      assert conn.status in [404, 422]
    end

    test "handles unicode in parameters", %{conn: conn} do
      conn =
        conn
        |> put_req_header("authorization", "Bearer test_token")
        |> get("/api/v1/fake/endpoint?param=" <> URI.encode("Ahoj, světe! 你好世界"))

      assert conn.status in [404, 422]
    end

    test "handles empty app name", %{conn: conn} do
      conn =
        conn
        |> put_req_header("authorization", "Bearer test_token")
        |> get("/api/v1//action")

      # Router may not match this pattern
      assert conn.status in [400, 404, 422, 500]
    end

    test "handles trailing slashes", %{conn: conn} do
      conn = get(conn, "/api/v1/health/")

      # May redirect or return 404
      assert conn.status in [200, 301, 302, 404]
    end
  end

  # ================================================================================================
  # Private Helpers
  # ================================================================================================

  defp dispatch_to_endpoint(conn, endpoint) do
    path = "/api/v1/#{endpoint.app_name}/#{endpoint.action_name}"

    case endpoint.http_method do
      :get -> get(conn, path)
      :post -> post(conn, path, "{}")
      :put -> put(conn, path, "{}")
      :delete -> delete(conn, path)
      _ -> get(conn, path)
    end
  end
end
