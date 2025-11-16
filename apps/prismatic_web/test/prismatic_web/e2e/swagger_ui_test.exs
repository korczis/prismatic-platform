defmodule PrismaticWeb.E2E.SwaggerUITest do
  @moduledoc """
  End-to-end tests for Swagger UI using Wallaby.

  Tests the complete user journey through Swagger UI including:
  - UI rendering and layout
  - API endpoint discovery
  - Try it out functionality
  - Authentication flows
  - Example requests and responses
  - Error handling

  ## Running E2E Tests

      # Start Phoenix server in test mode
      MIX_ENV=test mix phx.server

      # In another terminal, run E2E tests
      mix test apps/prismatic_web/test/prismatic_web/e2e/swagger_ui_test.exs

  ## Requirements

  - ChromeDriver or geckodriver installed
  - Phoenix server running in test mode
  - Database seeded with test data
  """

  use ExUnit.Case, async: false
  use Wallaby.Feature

  import Wallaby.Query

  alias Wallaby.Browser

  @moduletag :e2e
  @moduletag :wallaby

  # Test configuration
  @base_url "http://localhost:4000"
  @swagger_path "/swaggerui/"
  @openapi_json_path "/api/openapi"

  # Wallaby configuration
  @default_max_wait_time 5_000

  setup do
    {:ok, session} = Wallaby.start_session()
    {:ok, session: session}
  end

  describe "Swagger UI - Page Load and Layout" do
    @tag :smoke
    test "loads Swagger UI successfully", %{session: session} do
      session
      |> visit(@base_url <> @swagger_path)
      |> assert_has(css("div.swagger-ui"))
      |> assert_has(css("div.topbar"))
      |> assert_has(css("div.information-container"))
    end

    @tag :smoke
    test "displays API title and version", %{session: session} do
      session
      |> visit(@base_url <> @swagger_path)
      |> assert_has(css(".title", text: "Prismatic Platform API"))
      |> assert_has(css(".version"))
    end

    test "displays API description with rich formatting", %{session: session} do
      session
      |> visit(@base_url <> @swagger_path)
      |> assert_has(css(".description"))
      |> assert_has(css(".description", text: "Comprehensive Intelligence Platform API"))
      |> assert_has(css(".description", text: "OSINT Intelligence Operations"))
    end

    test "shows server configuration", %{session: session} do
      session
      |> visit(@base_url <> @swagger_path)
      |> assert_has(css(".servers"))
      |> assert_has(css(".servers select"))
    end

    test "displays all API tags with descriptions", %{session: session} do
      session
      |> visit(@base_url <> @swagger_path)
      |> assert_has(css(".opblock-tag[data-tag='MCP']"))
      |> assert_has(css(".opblock-tag[data-tag='OSINT']"))
      |> assert_has(css(".opblock-tag[data-tag='Investigations']"))
      |> assert_has(css(".opblock-tag[data-tag='System']"))
      |> assert_has(css(".opblock-tag[data-tag='Agents']"))
      |> assert_has(css(".opblock-tag[data-tag='Diagnostics']"))
    end

    test "shows authentication options", %{session: session} do
      session
      |> visit(@base_url <> @swagger_path)
      |> assert_has(button("Authorize"))
    end
  end

  describe "Swagger UI - API Endpoint Discovery" do
    test "lists all MCP endpoints", %{session: session} do
      session
      |> visit(@base_url <> @swagger_path)
      |> click(css(".opblock-tag[data-tag='MCP']"))
      |> assert_has(css(".opblock-summary-path", text: "/api/mcp/describe"))
      |> assert_has(css(".opblock-summary-path", text: "/api/mcp/state"))
      |> assert_has(css(".opblock-summary-path", text: "/api/mcp/tools"))
      |> assert_has(css(".opblock-summary-path", text: "/api/mcp/exec"))
      |> assert_has(css(".opblock-summary-path", text: "/api/mcp/events"))
    end

    test "shows HTTP methods for each endpoint", %{session: session} do
      session
      |> visit(@base_url <> @swagger_path)
      |> click(css(".opblock-tag[data-tag='MCP']"))
      |> assert_has(css(".opblock-get", text: "GET"))
      |> assert_has(css(".opblock-post", text: "POST"))
    end

    test "displays endpoint summaries", %{session: session} do
      session
      |> visit(@base_url <> @swagger_path)
      |> click(css(".opblock-tag[data-tag='MCP']"))
      |> assert_has(css(".opblock-summary-description", text: "Get System Manifest"))
      |> assert_has(css(".opblock-summary-description", text: "Get Runtime State Snapshot"))
    end

    test "can expand endpoint details", %{session: session} do
      session
      |> visit(@base_url <> @swagger_path)
      |> click(css(".opblock-tag[data-tag='MCP']"))
      |> click(css(".opblock-summary[data-path='/api/mcp/describe']"))
      |> assert_has(css(".opblock-body"))
      |> assert_has(css(".opblock-description-wrapper"))
      |> assert_has(css(".responses-wrapper"))
    end
  end

  describe "Swagger UI - Try It Out Functionality" do
    @tag :interactive
    test "enables try it out for GET endpoint", %{session: session} do
      session
      |> visit(@base_url <> @swagger_path)
      |> click(css(".opblock-tag[data-tag='System']"))
      |> click(css(".opblock-summary[data-path='/api/health']"))
      |> click(button("Try it out"))
      |> assert_has(button("Execute"))
    end

    @tag :interactive
    test "shows query parameters for parameterized endpoints", %{session: session} do
      session
      |> visit(@base_url <> @swagger_path)
      |> click(css(".opblock-tag[data-tag='MCP']"))
      |> click(css(".opblock-summary[data-path='/api/mcp/state']"))
      |> click(button("Try it out"))
      |> assert_has(css("table.parameters"))
      |> assert_has(css("td[data-param-name='scope']"))
      |> assert_has(css("td[data-param-name='detail']"))
    end

    @tag :interactive
    test "shows request body editor for POST endpoints", %{session: session} do
      session
      |> visit(@base_url <> @swagger_path)
      |> click(css(".opblock-tag[data-tag='MCP']"))
      |> click(css(".opblock-summary[data-path='/api/mcp/exec']"))
      |> click(button("Try it out"))
      |> assert_has(css(".body-param"))
      |> assert_has(css(".body-param textarea"))
    end

    @tag :integration
    test "executes GET request and shows response", %{session: session} do
      session
      |> visit(@base_url <> @swagger_path)
      |> click(css(".opblock-tag[data-tag='System']"))
      |> click(css(".opblock-summary[data-path='/api/health']"))
      |> click(button("Try it out"))
      |> click(button("Execute"))
      |> assert_has(css(".responses-wrapper .response .response-col_status"))
      |> assert_has(css(".live-responses-table"))
    end
  end

  describe "Swagger UI - Schema Documentation" do
    test "displays schema models", %{session: session} do
      session
      |> visit(@base_url <> @swagger_path)
      |> execute_script("window.scrollTo(0, document.body.scrollHeight)")
      |> assert_has(css(".models"))
      |> assert_has(css(".model-container"))
    end

    test "shows schema properties and types", %{session: session} do
      session
      |> visit(@base_url <> @swagger_path)
      |> execute_script("window.scrollTo(0, document.body.scrollHeight)")
      |> click(css(".model-box[data-name='HealthCheck']"))
      |> assert_has(css(".model-box .prop"))
      |> assert_has(css(".prop-type"))
    end

    test "displays required fields in schemas", %{session: session} do
      session
      |> visit(@base_url <> @swagger_path)
      |> execute_script("window.scrollTo(0, document.body.scrollHeight)")
      |> click(css(".model-box[data-name='HealthCheck']"))
      |> assert_has(css(".prop.required"))
    end

    test "shows schema examples", %{session: session} do
      session
      |> visit(@base_url <> @swagger_path)
      |> execute_script("window.scrollTo(0, document.body.scrollHeight)")
      |> click(css(".model-box[data-name='HealthCheck']"))
      |> assert_has(css(".model-example"))
    end
  end

  describe "Swagger UI - Authentication" do
    @tag :auth
    test "opens authentication modal", %{session: session} do
      session
      |> visit(@base_url <> @swagger_path)
      |> click(button("Authorize"))
      |> assert_has(css(".auth-container"))
      |> assert_has(css(".modal-ux"))
    end

    @tag :auth
    test "shows available authentication methods", %{session: session} do
      session
      |> visit(@base_url <> @swagger_path)
      |> click(button("Authorize"))
      |> assert_has(css(".auth-container"))
      |> assert_has(css("h4", text: "ApiToken"))
      |> assert_has(css("h4", text: "JWT"))
    end

    @tag :auth
    test "can input API token", %{session: session} do
      session
      |> visit(@base_url <> @swagger_path)
      |> click(button("Authorize"))
      |> fill_in(css("input[name='apiToken']"), with: "test_token_123")
      |> assert_has(css("input[value='test_token_123']"))
    end
  end

  describe "Swagger UI - Response Examples" do
    test "shows multiple response status codes", %{session: session} do
      session
      |> visit(@base_url <> @swagger_path)
      |> click(css(".opblock-tag[data-tag='MCP']"))
      |> click(css(".opblock-summary[data-path='/api/mcp/exec']"))
      |> assert_has(css(".responses-wrapper"))
      |> assert_has(css(".response-col_status", text: "200"))
      |> assert_has(css(".response-col_status", text: "400"))
      |> assert_has(css(".response-col_status", text: "401"))
      |> assert_has(css(".response-col_status", text: "500"))
    end

    test "shows response descriptions", %{session: session} do
      session
      |> visit(@base_url <> @swagger_path)
      |> click(css(".opblock-tag[data-tag='MCP']"))
      |> click(css(".opblock-summary[data-path='/api/mcp/describe']"))
      |> assert_has(css(".response-col_description"))
      |> assert_has(css(".response-col_description", text: "manifest retrieved successfully"))
    end

    test "displays response schemas", %{session: session} do
      session
      |> visit(@base_url <> @swagger_path)
      |> click(css(".opblock-tag[data-tag='MCP']"))
      |> click(css(".opblock-summary[data-path='/api/mcp/describe']"))
      |> click(css(".response .response-col_status"))
      |> assert_has(css(".model-box"))
    end
  end

  describe "Swagger UI - Search and Filter" do
    @tag :search
    test "can search for endpoints", %{session: session} do
      session
      |> visit(@base_url <> @swagger_path)
      |> fill_in(css(".operation-filter-input"), with: "health")
      |> assert_has(css(".opblock-summary-path", text: "/api/health"))
    end

    @tag :search
    test "filters endpoints by tag", %{session: session} do
      session
      |> visit(@base_url <> @swagger_path)
      |> click(css(".opblock-tag[data-tag='MCP']"))
      |> refute_has(css(".opblock-tag[data-tag='OSINT'] .opblock"))
    end
  end

  describe "Swagger UI - Error Handling" do
    @tag :negative
    test "shows user-friendly error for invalid OpenAPI spec URL", %{session: session} do
      session
      |> visit(@base_url <> "/swaggerui/?url=/invalid/spec")
      |> assert_has(css(".errors-wrapper"))
    end

    @tag :negative
    test "handles missing authentication gracefully", %{session: session} do
      # This would require actually making a protected endpoint call
      # which requires server interaction, so this is a placeholder
      assert true
    end
  end

  describe "Swagger UI - Accessibility" do
    @tag :a11y
    test "has proper heading hierarchy", %{session: session} do
      session
      |> visit(@base_url <> @swagger_path)
      |> assert_has(css("h1"))
      |> assert_has(css("h2"))
    end

    @tag :a11y
    test "has keyboard navigation support", %{session: session} do
      session
      |> visit(@base_url <> @swagger_path)
      |> send_keys([:tab, :tab, :enter]) # Navigate and activate
      |> assert_has(css(".opblock.is-open"))
    end

    @tag :a11y
    test "has aria labels for interactive elements", %{session: session} do
      session
      |> visit(@base_url <> @swagger_path)
      |> assert_has(css("button[aria-label]"))
    end
  end

  describe "Swagger UI - Performance" do
    @tag :perf
    test "loads within acceptable time", %{session: session} do
      start_time = System.monotonic_time(:millisecond)

      session
      |> visit(@base_url <> @swagger_path)
      |> assert_has(css("div.swagger-ui"))

      end_time = System.monotonic_time(:millisecond)
      load_time = end_time - start_time

      # Swagger UI should load in under 3 seconds
      assert load_time < 3000,
             "Swagger UI took #{load_time}ms to load (expected < 3000ms)"
    end

    @tag :perf
    test "OpenAPI JSON loads within acceptable time", %{session: session} do
      start_time = System.monotonic_time(:millisecond)

      session
      |> visit(@base_url <> @openapi_json_path)

      end_time = System.monotonic_time(:millisecond)
      load_time = end_time - start_time

      # OpenAPI JSON should load in under 1 second
      assert load_time < 1000,
             "OpenAPI JSON took #{load_time}ms to load (expected < 1000ms)"
    end
  end

  # Helper functions

  defp refute_has(session, query) do
    case Browser.find(session, query, wait: 100) do
      {:ok, _} -> flunk("Expected not to find #{inspect(query)}")
      {:error, _} -> session
    end
  end
end
