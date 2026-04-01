defmodule PrismaticWeb.SwaggerUIControllerTest do
  @moduledoc """
  Integration tests for SwaggerUI and OpenAPI spec endpoints.

  Validates:
  - GET /swaggerui renders the Swagger UI page
  - GET /api/openapi returns valid OpenAPI 3.0 JSON spec
  - Spec URL computation is correct
  - OpenAPI spec contains expected tags and paths
  """

  use PrismaticWeb.ConnCase, async: true

  describe "GET /swaggerui" do
    test "renders Swagger UI page with correct spec URL", %{conn: conn} do
      conn = get(conn, "/swaggerui")
      assert html_response(conn, 200) =~ "swagger-ui"
      assert html_response(conn, 200) =~ "/api/openapi"
      assert html_response(conn, 200) =~ "Prismatic Platform"
      assert html_response(conn, 200) =~ "API Documentation"
    end

    test "includes Swagger UI JavaScript bundle", %{conn: conn} do
      conn = get(conn, "/swaggerui")
      body = html_response(conn, 200)
      assert body =~ "swagger-ui-bundle"
      assert body =~ "SwaggerUIBundle"
    end

    test "includes Flowbite design system", %{conn: conn} do
      conn = get(conn, "/swaggerui")
      body = html_response(conn, 200)
      assert body =~ "flowbite"
    end
  end

  describe "GET /api/openapi" do
    test "returns valid JSON OpenAPI spec", %{conn: conn} do
      conn =
        conn
        |> put_req_header("accept", "application/json")
        |> get("/api/openapi")

      assert json_response(conn, 200)
    end

    test "spec contains required OpenAPI fields", %{conn: conn} do
      conn =
        conn
        |> put_req_header("accept", "application/json")
        |> get("/api/openapi")

      spec = json_response(conn, 200)
      assert Map.has_key?(spec, "openapi")
      assert Map.has_key?(spec, "info")
      assert Map.has_key?(spec, "paths")

      assert spec["info"]["title"] == "Prismatic Platform API"
    end

    test "spec contains expected API tags", %{conn: conn} do
      conn =
        conn
        |> put_req_header("accept", "application/json")
        |> get("/api/openapi")

      spec = json_response(conn, 200)
      tag_names = Enum.map(spec["tags"] || [], & &1["name"])

      assert "MCP" in tag_names
      assert "OSINT" in tag_names
      assert "System" in tag_names
      assert "Agents" in tag_names
    end

    test "spec contains server definitions", %{conn: conn} do
      conn =
        conn
        |> put_req_header("accept", "application/json")
        |> get("/api/openapi")

      spec = json_response(conn, 200)
      assert is_list(spec["servers"])
      refute Enum.empty?(spec["servers"])
    end

    test "spec contains security scheme definitions", %{conn: conn} do
      conn =
        conn
        |> put_req_header("accept", "application/json")
        |> get("/api/openapi")

      spec = json_response(conn, 200)
      security_schemes = get_in(spec, ["components", "securitySchemes"])
      assert is_map(security_schemes)
      assert Map.has_key?(security_schemes, "ApiToken")
    end

    test "spec is accessible without authentication", %{conn: conn} do
      # Ensure the OpenAPI spec is publicly accessible (no auth required)
      conn =
        conn
        |> put_req_header("accept", "application/json")
        |> get("/api/openapi")

      # Should return 200, not 401/403
      assert conn.status == 200
    end
  end
end
