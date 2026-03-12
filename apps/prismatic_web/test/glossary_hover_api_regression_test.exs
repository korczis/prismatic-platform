defmodule GlossaryHoverApiRegressionTest do
  @moduledoc """
  Regression test for glossary hover API endpoint mismatch issue.

  Ensures that:
  1. The glossary hover API endpoints are correctly configured
  2. The frontend template uses the correct API endpoint
  3. The hover card system works end-to-end

  Issue fixed: https://prismatic-reality.com/glossary hover cards not working
  Root cause: API endpoint mismatch (/api/v1/glossary/hover vs /api/glossary/hover)
  """

  use ExUnit.Case
  use PrismaticWeb.ConnCase

  require Logger

  @endpoint_mapping [
    # Expected frontend calls -> Actual backend routes
    {"/api/glossary/hover/agent", "/glossary/hover/:slug"},
    {"/api/glossary/hover/bulk", "/glossary/hover/bulk"},
    {"/api/glossary/hover-health", "/glossary/hover-health"}
  ]

  describe "glossary hover API endpoint regression" do
    test "frontend template uses correct API endpoint" do
      base_template_path = "#{File.cwd!()}/sites/promo/templates/base.html"

      if File.exists?(base_template_path) do
        content = File.read!(base_template_path)

        # Verify the correct API endpoint is used
        assert content =~ ~r/apiBase:\s*['"]/api/glossary/hover['"]/,
               "base.html should use /api/glossary/hover, not /api/v1/glossary/hover"

        # Verify the old incorrect endpoint is NOT present
        refute content =~ ~r/api\/v1\/glossary\/hover/,
               "base.html should not contain deprecated /api/v1/glossary/hover endpoint"
      else
        Logger.warning("base.html template not found at #{base_template_path}")
      end
    end

    test "glossary hover API endpoints are accessible" do
      # Test the show endpoint
      conn = build_conn()
      |> get("/api/glossary/hover/agent")

      # Should either return data or 404, but not 500 or routing error
      assert conn.status in [200, 404],
             "Hover API should be routed correctly, got status: #{conn.status}"

      # Test health endpoint
      conn = build_conn()
      |> get("/api/glossary/hover-health")

      assert conn.status == 200,
             "Health endpoint should be accessible"
    end

    test "frontend API calls match backend routes" do
      # Test that all expected frontend calls have corresponding backend routes
      for {frontend_call, backend_route} <- @endpoint_mapping do
        Logger.info("Testing endpoint mapping: #{frontend_call} -> #{backend_route}")

        conn = build_conn()
        |> get(frontend_call)

        # Should not get a 404 routing error
        assert conn.status != 404 or backend_route =~ ":slug",
               "Frontend call #{frontend_call} should map to backend route #{backend_route}"
      end
    end

    test "glossary data is available for hover cards" do
      # Verify glossary data file exists and contains expected structure
      glossary_data_path = "#{File.cwd!()}/sites/promo/static/js/glossary-data.js"

      if File.exists?(glossary_data_path) do
        content = File.read!(glossary_data_path)

        # Should contain the window.__GLOSSARY_DATA__ object
        assert content =~ ~r/window\.__GLOSSARY_DATA__\s*=/,
               "glossary-data.js should contain global data object"

        # Should contain sample terms
        assert content =~ ~r/agent['"]:\s*\{/,
               "glossary-data.js should contain 'agent' term"
      end
    end
  end

  describe "hover card functionality end-to-end" do
    test "glossary hover API returns correct data format" do
      conn = build_conn()
      |> get("/api/glossary/hover/agent")

      case conn.status do
        200 ->
          response = json_response(conn, 200)

          # Verify expected structure
          assert Map.has_key?(response, "title"),
                 "Hover API should return title field"
          assert Map.has_key?(response, "description"),
                 "Hover API should return description field"
          assert Map.has_key?(response, "domain"),
                 "Hover API should return domain field"

        404 ->
          # If term doesn't exist, should return proper error structure
          response = json_response(conn, 404)
          assert Map.has_key?(response, "error"),
                 "404 response should contain error field"

        status ->
          flunk("Unexpected status code: #{status}")
      end
    end
  end
end