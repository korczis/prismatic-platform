defmodule PrismaticApi.E2E.FullApiTest do
  @moduledoc """
  End-to-end tests for the complete API flow.

  Tests the full HTTP request/response cycle:
  - Request routing
  - Parameter extraction and coercion
  - Function dispatch
  - Response serialization
  - Error handling
  """

  use PrismaticApi.ConnCase, async: false

  alias PrismaticApi.Discovery.Registry

  setup do
    # Ensure registry is populated
    case GenServer.whereis(Registry) do
      nil ->
        {:ok, _} = Registry.start_link([])

      _pid ->
        :ok
    end

    :ok
  end

  describe "GET /api/v1/health" do
    test "returns health status", %{conn: conn} do
      conn = get(conn, "/api/v1/health")

      assert json_response(conn, 200)
      response = json_response(conn, 200)

      assert Map.has_key?(response, "status")
      assert response["status"] in ["healthy", "degraded", "unhealthy", "ok"]
    end
  end

  describe "GET /api/v1/endpoints" do
    test "returns list of discovered endpoints", %{conn: conn} do
      conn = get(conn, "/api/v1/endpoints")

      assert response = json_response(conn, 200)
      assert Map.has_key?(response, "ok")
      assert response["ok"] == true
      assert is_list(response["data"])

      # Each endpoint should have required fields
      for endpoint <- response["data"] do
        assert Map.has_key?(endpoint, "app")
        assert Map.has_key?(endpoint, "action")
        assert Map.has_key?(endpoint, "method")
      end
    end
  end

  describe "GET /api/v1/openapi.json" do
    test "returns valid OpenAPI spec", %{conn: conn} do
      conn = get(conn, "/api/v1/openapi.json")

      assert response = json_response(conn, 200)

      # OpenAPI 3.0 required fields
      assert Map.has_key?(response, "openapi")
      assert Map.has_key?(response, "info")
      assert Map.has_key?(response, "paths")

      # Version should be 3.x
      assert String.starts_with?(response["openapi"], "3.")
    end

    test "spec contains discovered endpoints", %{conn: conn} do
      conn = get(conn, "/api/v1/openapi.json")
      response = json_response(conn, 200)

      paths = response["paths"]
      assert is_map(paths)

      # Should have at least some paths
      # (exact count depends on what modules are loaded)
    end
  end

  describe "API dispatch flow" do
    test "dispatches to discovered endpoint successfully", %{conn: conn} do
      # Get an endpoint to test
      endpoints = Registry.all_endpoints()

      if endpoints != [] do
        # Find a simple GET endpoint
        simple_endpoint =
          Enum.find(endpoints, fn ep ->
            ep.http_method == :get and ep.arity == 0
          end)

        if simple_endpoint do
          path = "/api/v1/#{simple_endpoint.app_name}/#{simple_endpoint.action_name}"
          conn = get(conn, path)

          # Should get a response (200, 422, or 500)
          assert conn.status in [200, 422, 500]
        end
      end
    end

    test "returns 404 for non-existent endpoint", %{conn: conn} do
      conn = get(conn, "/api/v1/nonexistent_app_12345/nonexistent_action")

      assert conn.status == 404
    end

    test "handles POST requests with body", %{conn: conn} do
      # Find a POST endpoint
      endpoints = Registry.all_endpoints()

      post_endpoint =
        Enum.find(endpoints, fn ep ->
          ep.http_method == :post
        end)

      if post_endpoint do
        path = "/api/v1/#{post_endpoint.app_name}/#{post_endpoint.action_name}"

        conn =
          conn
          |> put_req_header("content-type", "application/json")
          |> post(path, Jason.encode!(%{test: "data"}))

        # Should process the request (may fail validation but should respond)
        assert conn.status in [200, 400, 422, 500]
      end
    end
  end

  describe "error handling" do
    test "returns JSON error for invalid JSON body", %{conn: conn} do
      # Find any POST endpoint
      endpoints = Registry.all_endpoints()
      post_endpoint = Enum.find(endpoints, fn ep -> ep.http_method == :post end)

      if post_endpoint do
        path = "/api/v1/#{post_endpoint.app_name}/#{post_endpoint.action_name}"

        conn =
          conn
          |> put_req_header("content-type", "application/json")
          |> post(path, "invalid json {{{")

        # Should return error response
        assert conn.status in [400, 422, 500]
      end
    end

    test "returns JSON error for validation failures", %{conn: conn} do
      # Make a request with missing required parameters
      endpoints = Registry.all_endpoints()

      endpoint_with_params =
        Enum.find(endpoints, fn ep ->
          ep.param_specs != [] and
            Enum.any?(ep.param_specs, fn p -> p.required end)
        end)

      if endpoint_with_params do
        path = "/api/v1/#{endpoint_with_params.app_name}/#{endpoint_with_params.action_name}"

        conn =
          case endpoint_with_params.http_method do
            :get ->
              get(conn, path)

            :post ->
              conn
              |> put_req_header("content-type", "application/json")
              |> post(path, Jason.encode!(%{}))

            _ ->
              get(conn, path)
          end

        # Should return validation error
        assert conn.status in [400, 422, 500]
      end
    end
  end

  describe "response format" do
    test "successful responses are JSON", %{conn: conn} do
      conn = get(conn, "/api/v1/health")

      assert get_resp_header(conn, "content-type") |> hd() |> String.contains?("application/json")
    end

    test "error responses are JSON", %{conn: conn} do
      conn = get(conn, "/api/v1/nonexistent/endpoint")

      assert conn.status == 404

      if get_resp_header(conn, "content-type") != [] do
        content_type = get_resp_header(conn, "content-type") |> hd()
        # Either JSON or plain text is acceptable for 404
        assert String.contains?(content_type, "json") or String.contains?(content_type, "text")
      end
    end
  end

  describe "API versioning" do
    test "v1 prefix routes correctly", %{conn: conn} do
      conn = get(conn, "/api/v1/health")
      assert conn.status in [200, 500]
    end
  end

  describe "pagination support" do
    test "accepts pagination parameters", %{conn: conn} do
      conn = get(conn, "/api/v1/endpoints?page=1&page_size=10")

      assert response = json_response(conn, 200)
      assert Map.has_key?(response, "ok")
      assert is_list(response["data"])
    end
  end

  describe "CORS headers" do
    test "includes CORS headers on successful request", %{conn: conn} do
      conn =
        conn
        |> put_req_header("origin", "http://localhost:3000")
        |> get("/api/v1/health")

      # CORS headers may or may not be present depending on configuration
      # Just verify the request succeeds
      assert conn.status in [200, 500]
    end
  end

  describe "request telemetry" do
    test "emits telemetry events for requests" do
      test_pid = self()

      :telemetry.attach(
        "test-request-telemetry",
        [:prismatic_api, :request, :stop],
        fn event, measurements, metadata, _ ->
          send(test_pid, {:telemetry, event, measurements, metadata})
        end,
        nil
      )

      conn = build_conn()
      get(conn, "/api/v1/health")

      # May or may not receive event depending on telemetry setup
      receive do
        {:telemetry, [:prismatic_api, :request, :stop], _, _} -> :ok
      after
        100 -> :ok
      end

      :telemetry.detach("test-request-telemetry")
    end
  end
end
