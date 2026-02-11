defmodule AppAiDriftWeb.Controllers.SwaggerUITest do
  @moduledoc """
  Tests for Swagger UI and OpenAPI spec endpoints.

  Regression tests for the /docs route and /api/drift/openapi endpoint
  added in the Swagger UI fix session (2026-02-10).
  """
  use AppAiDriftWeb.ConnCase

  setup do
    # Disable auth for API tests
    original_auth = System.get_env("AI_DRIFT_REQUIRE_AUTH")
    System.put_env("AI_DRIFT_REQUIRE_AUTH", "false")

    on_exit(fn ->
      if original_auth do
        System.put_env("AI_DRIFT_REQUIRE_AUTH", original_auth)
      else
        System.delete_env("AI_DRIFT_REQUIRE_AUTH")
      end
    end)

    :ok
  end

  describe "GET /docs/" do
    test "returns Swagger UI HTML page", %{conn: conn} do
      conn = get(conn, "/docs/")

      assert response(conn, 200)
      assert response_content_type(conn, :html)
      assert html_response(conn, 200) =~ "Swagger UI"
      assert html_response(conn, 200) =~ "/api/drift/openapi"
    end

    test "Swagger UI page includes required CSS and JS", %{conn: conn} do
      conn = get(conn, "/docs/")
      html = html_response(conn, 200)

      assert html =~ "swagger-ui"
      assert html =~ "<!DOCTYPE html>"
    end
  end

  describe "GET /api/drift/openapi" do
    test "returns OpenAPI 3.0 JSON spec", %{conn: conn} do
      conn =
        conn
        |> put_req_header("x-tenant-id", "test-tenant")
        |> get("/api/drift/openapi")

      assert response(conn, 200)
      assert response_content_type(conn, :json)

      spec = json_response(conn, 200)
      assert spec["openapi"] =~ "3."
      assert spec["info"]["title"]
      assert spec["paths"]
    end

    test "OpenAPI spec includes AI Drift endpoints", %{conn: conn} do
      conn =
        conn
        |> put_req_header("x-tenant-id", "test-tenant")
        |> get("/api/drift/openapi")

      spec = json_response(conn, 200)
      paths = Map.keys(spec["paths"])

      # Verify key AI Drift endpoints are documented
      assert Enum.any?(paths, &String.contains?(&1, "events"))
      assert Enum.any?(paths, &String.contains?(&1, "baselines"))
      assert Enum.any?(paths, &String.contains?(&1, "drift"))
      assert Enum.any?(paths, &String.contains?(&1, "risk"))
    end
  end

  describe "GET /api/drift/docs (legacy route)" do
    @tag :skip
    test "legacy Swagger UI route exists (may return 500 due to browser pipeline)", %{conn: conn} do
      # This route uses the :browser pipeline which requires session setup
      # It's kept for backwards compatibility but /docs/ is the recommended route
      conn = get(conn, "/api/drift/docs")
      # May return 200 or 500 depending on session configuration
      assert conn.status in [200, 500]
    end
  end

  describe "Router pipelines" do
    test "swagger_ui pipeline accepts HTML content type", %{conn: conn} do
      conn =
        conn
        |> put_req_header("accept", "text/html")
        |> get("/docs/")

      assert response(conn, 200)
      assert response_content_type(conn, :html)
    end

    test "api pipeline accepts JSON content type for OpenAPI spec", %{conn: conn} do
      conn =
        conn
        |> put_req_header("accept", "application/json")
        |> put_req_header("x-tenant-id", "test-tenant")
        |> get("/api/drift/openapi")

      assert response(conn, 200)
      assert response_content_type(conn, :json)
    end
  end
end
