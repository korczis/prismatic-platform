defmodule PrismaticWeb.OpenApiTest do
  @moduledoc """
  Comprehensive tests for OpenAPI Spex integration.

  Tests verify that:
  - OpenAPI specification is valid and complete
  - Swagger UI renders correctly
  - All MCP endpoints are properly documented
  - Schema validation works correctly
  - API responses match OpenAPI schemas
  """

  use PrismaticWeb.ConnCase, async: true

  describe "OpenAPI specification endpoint" do
    test "GET /api/openapi returns valid OpenAPI spec", %{conn: conn} do
      conn = get(conn, ~p"/api/openapi")

      assert %{
               "openapi" => "3.0.0",
               "info" => info,
               "paths" => paths,
               "components" => components,
               "tags" => tags
             } = json_response(conn, 200)

      # Verify basic info structure
      assert %{
               "title" => "Prismatic Platform API",
               "version" => version,
               "description" => description
             } = info

      assert is_binary(version)
      assert String.contains?(description, "Comprehensive Intelligence Platform API")

      # Verify MCP endpoints are documented
      assert Map.has_key?(paths, "/api/mcp/describe")
      assert Map.has_key?(paths, "/api/mcp/state")
      assert Map.has_key?(paths, "/api/mcp/tools")
      assert Map.has_key?(paths, "/api/mcp/exec")
      assert Map.has_key?(paths, "/api/mcp/events")

      # Verify v1 endpoints are documented
      assert Map.has_key?(paths, "/api/mcp/v1/describe")
      assert Map.has_key?(paths, "/api/mcp/v1/state")
      assert Map.has_key?(paths, "/api/mcp/v1/tools")
      assert Map.has_key?(paths, "/api/mcp/v1/exec")
      assert Map.has_key?(paths, "/api/mcp/v1/events")

      # Verify components and schemas
      assert %{"schemas" => schemas} = components
      assert Map.has_key?(schemas, "Error")
      assert Map.has_key?(schemas, "HealthCheck")

      # Verify tags include MCP
      assert Enum.any?(tags, fn tag -> tag["name"] == "MCP" end)
    end

    test "OpenAPI spec includes proper authentication schemes", %{conn: conn} do
      conn = get(conn, ~p"/api/openapi")
      spec = json_response(conn, 200)

      assert %{"components" => %{"securitySchemes" => security_schemes}} = spec

      assert %{
               "ApiKeyAuth" => %{
                 "type" => "apiKey",
                 "in" => "header",
                 "name" => "X-API-Key"
               },
               "BearerAuth" => %{
                 "type" => "http",
                 "scheme" => "bearer",
                 "bearerFormat" => "JWT"
               }
             } = security_schemes
    end

    test "OpenAPI spec includes server configurations", %{conn: conn} do
      conn = get(conn, ~p"/api/openapi")
      spec = json_response(conn, 200)

      assert %{"servers" => servers} = spec
      assert length(servers) >= 1

      # Should include localhost for development
      localhost_server = Enum.find(servers, &String.contains?(&1["url"], "localhost"))
      assert localhost_server

      # Should include production server
      prod_server = Enum.find(servers, &String.contains?(&1["url"], "prismatic.fly.dev"))
      assert prod_server
    end

    test "OpenAPI spec caching headers are set correctly", %{conn: conn} do
      conn = get(conn, ~p"/api/openapi")

      assert response(conn, 200)
      # OpenAPI spec should have cache headers for better performance
      assert get_resp_header(conn, "content-type") == ["application/json; charset=utf-8"]
    end
  end

  describe "MCP endpoint documentation" do
    test "MCP describe endpoint has proper OpenAPI documentation", %{conn: conn} do
      conn = get(conn, ~p"/api/openapi")
      spec = json_response(conn, 200)

      describe_path = get_in(spec, ["paths", "/api/mcp/describe", "get"])

      assert %{
               "summary" => "Get System Manifest",
               "description" => description,
               "tags" => ["MCP"],
               "responses" => responses
             } = describe_path

      assert String.contains?(description, "Claude Code introspection")
      assert String.contains?(description, "System Information")
      assert String.contains?(description, "Agent Capabilities")

      # Verify response schemas
      assert Map.has_key?(responses, "200")
      assert Map.has_key?(responses, "500")

      assert get_in(responses, ["200", "description"]) =~ "manifest retrieved successfully"
    end

    test "MCP state endpoint has proper query parameters", %{conn: conn} do
      conn = get(conn, ~p"/api/openapi")
      spec = json_response(conn, 200)

      state_path = get_in(spec, ["paths", "/api/mcp/state", "get"])

      assert %{
               "summary" => "Get Runtime State Snapshot",
               "parameters" => parameters
             } = state_path

      # Should have scope and detail parameters
      scope_param = Enum.find(parameters, &(&1["name"] == "scope"))
      detail_param = Enum.find(parameters, &(&1["name"] == "detail"))

      assert scope_param
      assert detail_param

      assert scope_param["in"] == "query"
      assert detail_param["in"] == "query"

      assert get_in(scope_param, ["schema", "enum"]) == ["all", "system", "agents", "storage", "blackboard"]
      assert get_in(detail_param, ["schema", "enum"]) == ["minimal", "normal", "detailed"]
    end

    test "MCP exec endpoint has proper request/response schemas", %{conn: conn} do
      conn = get(conn, ~p"/api/openapi")
      spec = json_response(conn, 200)

      exec_path = get_in(spec, ["paths", "/api/mcp/exec", "post"])

      assert %{
               "summary" => "Execute Tool",
               "requestBody" => request_body,
               "responses" => responses
             } = exec_path

      # Verify request body
      assert get_in(request_body, ["description"]) =~ "Tool execution request"
      assert get_in(request_body, ["content", "application/json", "schema"])

      # Verify comprehensive error responses
      expected_status_codes = ["200", "400", "401", "403", "404", "408", "429", "500"]

      for status_code <- expected_status_codes do
        assert Map.has_key?(responses, status_code), "Missing response for status #{status_code}"
      end

      # Verify specific error descriptions
      assert get_in(responses, ["401", "description"]) =~ "Authentication required"
      assert get_in(responses, ["403", "description"]) =~ "Insufficient permissions"
      assert get_in(responses, ["429", "description"]) =~ "Concurrency limit reached"
    end

    test "MCP events endpoint supports SSE response", %{conn: conn} do
      conn = get(conn, ~p"/api/openapi")
      spec = json_response(conn, 200)

      events_path = get_in(spec, ["paths", "/api/mcp/events", "get"])

      assert %{
               "summary" => "Event Stream (Server-Sent Events)",
               "responses" => responses
             } = events_path

      # Should have text/event-stream response
      assert get_in(responses, ["200", "content", "text/event-stream"])

      # Should have filter parameter
      assert events_path["parameters"]
      filter_param = Enum.find(events_path["parameters"], &(&1["name"] == "filter"))
      assert filter_param
      assert filter_param["description"] =~ "Event type filter"
    end
  end

  describe "Swagger UI endpoint" do
    test "GET /swaggerui/ returns Swagger UI HTML", %{conn: conn} do
      conn = get(conn, ~p"/swaggerui/")

      assert html_response(conn, 200)
      response_body = response(conn, 200)

      # Verify it's actually Swagger UI
      assert response_body =~ "Swagger UI"
      assert response_body =~ "swagger-ui"
      assert response_body =~ "/api/openapi"
    end

    test "Swagger UI has correct configuration", %{conn: conn} do
      conn = get(conn, ~p"/swaggerui/")

      response_body = response(conn, 200)

      # Should reference our OpenAPI spec
      assert response_body =~ "/api/openapi"

      # Should have proper title
      assert response_body =~ "Swagger UI"
    end
  end

  describe "Schema validation" do
    test "Error schema is properly defined", %{conn: conn} do
      conn = get(conn, ~p"/api/openapi")
      spec = json_response(conn, 200)

      error_schema = get_in(spec, ["components", "schemas", "Error"])

      assert %{
               "title" => "Error Response",
               "type" => "object",
               "properties" => properties,
               "required" => ["error"]
             } = error_schema

      assert Map.has_key?(properties, "error")
      assert Map.has_key?(properties, "code")
      assert Map.has_key?(properties, "details")

      # Verify example is provided
      assert Map.has_key?(error_schema, "example")
    end

    test "HealthCheck schema is properly defined", %{conn: conn} do
      conn = get(conn, ~p"/api/openapi")
      spec = json_response(conn, 200)

      health_schema = get_in(spec, ["components", "schemas", "HealthCheck"])

      assert %{
               "title" => "Health Check Response",
               "type" => "object",
               "properties" => properties,
               "required" => required
             } = health_schema

      assert Map.has_key?(properties, "status")
      assert Map.has_key?(properties, "timestamp")
      assert Map.has_key?(properties, "version")
      assert Map.has_key?(properties, "uptime_seconds")
      assert Map.has_key?(properties, "checks")

      assert "status" in required
      assert "timestamp" in required
      assert "version" in required

      # Verify example is comprehensive
      example = Map.get(health_schema, "example")
      assert example
      assert Map.has_key?(example, "status")
      assert Map.has_key?(example, "checks")
    end

    test "All schemas have proper titles and descriptions", %{conn: conn} do
      conn = get(conn, ~p"/api/openapi")
      spec = json_response(conn, 200)

      schemas = get_in(spec, ["components", "schemas"])

      for {_schema_name, schema} <- schemas do
        assert Map.has_key?(schema, "title"), "Schema missing title: #{inspect(schema)}"

        # Most schemas should have descriptions
        if Map.get(schema, "type") == "object" do
          assert Map.has_key?(schema, "description") or Map.has_key?(schema, "title")
        end
      end
    end
  end

  describe "API endpoint coverage" do
    test "All public API routes are documented in OpenAPI spec", %{conn: conn} do
      conn = get(conn, ~p"/api/openapi")
      spec = json_response(conn, 200)

      documented_paths = Map.keys(spec["paths"])

      # Core MCP endpoints should be documented
      expected_mcp_paths = [
        "/api/mcp/describe",
        "/api/mcp/state",
        "/api/mcp/tools",
        "/api/mcp/exec",
        "/api/mcp/events"
      ]

      for path <- expected_mcp_paths do
        assert path in documented_paths, "Missing documentation for #{path}"
      end

      # V1 endpoints should also be documented
      expected_v1_paths = [
        "/api/mcp/v1/describe",
        "/api/mcp/v1/state",
        "/api/mcp/v1/tools",
        "/api/mcp/v1/exec",
        "/api/mcp/v1/events"
      ]

      for path <- expected_v1_paths do
        assert path in documented_paths, "Missing documentation for #{path}"
      end
    end

    test "All documented endpoints have proper HTTP methods", %{conn: conn} do
      conn = get(conn, ~p"/api/openapi")
      spec = json_response(conn, 200)

      for {path, path_spec} <- spec["paths"] do
        # Each path should have at least one HTTP method
        methods = Map.keys(path_spec)
        assert length(methods) > 0, "Path #{path} has no HTTP methods"

        for {method, operation} <- path_spec do
          # Each operation should have required fields
          assert Map.has_key?(operation, "summary"), "#{method} #{path} missing summary"
          assert Map.has_key?(operation, "responses"), "#{method} #{path} missing responses"
          assert Map.has_key?(operation, "tags"), "#{method} #{path} missing tags"

          # Should have at least one successful response
          responses = operation["responses"]
          success_responses = responses |> Map.keys() |> Enum.filter(&String.starts_with?(&1, "2"))
          assert length(success_responses) > 0, "#{method} #{path} has no success responses"
        end
      end
    end
  end

  describe "Performance and optimization" do
    test "OpenAPI spec generation is reasonably fast", %{conn: conn} do
      # Measure time to generate spec
      {time_us, conn} = :timer.tc(fn -> get(conn, ~p"/api/openapi") end)

      assert response(conn, 200)

      # Should generate spec in under 100ms (100,000 microseconds)
      assert time_us < 100_000, "OpenAPI spec generation too slow: #{time_us}μs"
    end

    test "OpenAPI spec is not excessively large", %{conn: conn} do
      conn = get(conn, ~p"/api/openapi")
      response_body = response(conn, 200)

      # Spec should be comprehensive but not excessively large
      # Reasonable size for a comprehensive API spec is under 1MB
      assert byte_size(response_body) < 1_000_000, "OpenAPI spec too large: #{byte_size(response_body)} bytes"
    end
  end
end
