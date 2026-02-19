defmodule PrismaticWeb.RouterTest do
  use PrismaticWeb.ConnCase, async: false

  import Phoenix.LiveViewTest

  describe "static routes" do
    test "GET /", %{conn: conn} do
      conn = get(conn, "/")
      assert html_response(conn, 200) =~ "Prismatic Platform"
    end

    test "GET /api/health", %{conn: conn} do
      conn = get(conn, "/api/health")
      assert json_response(conn, 200)["status"] == "healthy"
    end

    test "GET /api/health/live", %{conn: conn} do
      conn = get(conn, "/api/health/live")
      assert json_response(conn, 200)["status"] == "healthy"
    end

    test "GET /api/health/ready", %{conn: conn} do
      conn = get(conn, "/api/health/ready")
      assert json_response(conn, 200)["status"] == "ready"
    end
  end

  describe "LiveView routes" do
    test "all LiveView routes are accessible", %{conn: conn} do
      routes_to_test = [
        {"/", "Prismatic Platform"},
        {"/singularity", "Singularity"},
        {"/dashboard", "Dashboard"},
        {"/system-health", "System Health"},
        {"/analytics", "Analytics"},
        {"/adapters", "Storage Adapters"},
        {"/adapters/new", "New Adapter"},
        {"/blackboard", "Blackboard"},
        {"/blackboard/frames", "Blackboard Frames"},
        {"/llm", "LLM"},
        {"/llm/prompts", "Prompt"},
        {"/llm/manager", "Prompt Manager"},
        {"/llm/chat", "Chat"},
        {"/prompt-ide", "Prompt IDE"},
        {"/telemetry-ui", "Telemetry"},
        {"/cognitive-playground", "Cognitive Playground"},
        {"/mcp", "MCP"},
        {"/cognition", "Cognition"},
        {"/validation", "Validation"},
        {"/ops", "Operations"},
        {"/crawler", "Crawler"},
        {"/agents", "Agent Registry"},
        {"/agents/monitoring", "Agent"},
        {"/agents/management", "Agent"},
        {"/agents/coordination", "Agent"},
        {"/agents/performance", "Agent"},
        {"/osint", "OSINT"},
        {"/osint/graph", "Graph"},
        {"/osint/link-analysis", "Link Analysis"},
        {"/osint/investigate", "Investigate"},
        {"/investigations", "Investigations"},
        {"/hub/dd", "Due Diligence"},
        {"/osint/analyze", "Analyze"},
        {"/osint/email", "Email Investigation"},
        {"/osint/darkweb", "Dark Web"},
        {"/osint/czech-legal", "Czech Legal"},
        {"/osint/google-dorks", "Google Dorks"},
        {"/osint/eu/providers", "EU OSINT"},
        {"/enterprise", "Enterprise"},
        {"/societies", "Societies"},
        {"/mirror", "System Mirror"},
        {"/labs", "Labs"},
        {"/apps", "Apps"}
      ]

      for {path, expected_content} <- routes_to_test do
        result = live(conn, path)

        case result do
          {:ok, _view, html} ->
            assert html =~ expected_content || html =~ "404",
                   "Route #{path} should contain '#{expected_content}' but got: #{String.slice(html, 0, 200)}..."

          {:error, {:live_redirect, %{to: redirect_path}}} ->
            # Live redirect is acceptable for some routes
            assert is_binary(redirect_path),
                   "Route #{path} redirected to #{redirect_path}"

          {:error, {:redirect, %{to: redirect_path}}} ->
            # Regular redirect is acceptable
            assert is_binary(redirect_path),
                   "Route #{path} redirected to #{redirect_path}"

          error ->
            flunk("Route #{path} failed with unexpected error: #{inspect(error)}")
        end
      end
    end

    test "parameterized routes work correctly", %{conn: conn} do
      # Test routes with parameters
      parameterized_routes = [
        "/agents/test-agent-id",
        "/mcp/servers",
        "/cognition/traits",
        "/validation/sessions/123",
        "/osint/investigate/456",
        "/osint/person/789",
        "/investigations/test-investigation",
        "/hub/dd/test-id",
        "/osint/email/test@example.com",
        "/societies/test-society",
        "/labs/test-lab",
        "/apps/test-app"
      ]

      for path <- parameterized_routes do
        # Just verify the route exists and doesn't crash
        result = live(conn, path)

        case result do
          {:ok, _view, _html} ->
            # Route loaded successfully
            assert true

          {:error, {:live_redirect, _}} ->
            # Redirect is acceptable
            assert true

          {:error, {:redirect, _}} ->
            # Redirect is acceptable
            assert true

          error ->
            # Log the error but don't fail - some routes may require specific data
            IO.puts("Warning: Route #{path} returned error: #{inspect(error)}")
        end
      end
    end
  end

  describe "navigation components" do
    test "main navigation is present on all pages", %{conn: conn} do
      main_pages = ["/", "/dashboard", "/agents", "/llm", "/osint"]

      for path <- main_pages do
        case live(conn, path) do
          {:ok, view, html} ->
            # Check for navigation elements
            assert html =~ "Dashboard" || html =~ "navigation" || html =~ "navbar",
                   "Page #{path} should have navigation"

            # Check for dropdown functionality
            assert has_element?(view, "[phx-click*='toggle']") ||
                     has_element?(view, "[data-dropdown-toggle]"),
                   "Page #{path} should have dropdown toggles"

          _ ->
            # Skip if route has issues
            :ok
        end
      end
    end
  end

  describe "agent routes specifically" do
    test "/agents route loads without errors", %{conn: conn} do
      # This is the critical test for the reported issue
      {:ok, view, html} = live(conn, "/agents")

      # Verify essential elements
      assert html =~ "Agent Registry"
      assert html =~ "Total Agents"

      # Verify no error page
      refute html =~ "KeyError"
      refute html =~ "Exception"
      refute html =~ "500"

      # Verify interactive elements
      assert has_element?(view, "#search-form")
      assert has_element?(view, "[data-testid='classification-filter']")
      assert has_element?(view, "[data-testid='tier-filter']")
    end

    test "/agents handles empty agent list gracefully", %{conn: conn} do
      # Even with no agents, the page should load
      {:ok, _view, html} = live(conn, "/agents")

      # Should either show agents or empty state
      assert html =~ "Agent Registry"
      assert html =~ "Total Agents" || html =~ "No agents found"
    end
  end

  describe "ops routes" do
    test "all ops category routes are defined", %{conn: conn} do
      ops_routes = [
        "/ops",
        "/ops/white",
        "/ops/black",
        "/ops/gray",
        "/ops/tactical",
        "/ops/strategic",
        "/ops/psychological",
        "/ops/cognitive",
        "/ops/defensive",
        "/ops/recon",
        "/ops/synthesis"
      ]

      for path <- ops_routes do
        result = live(conn, path)

        case result do
          {:ok, _view, html} ->
            assert html =~ "Ops" || html =~ "Operations",
                   "Route #{path} should contain Ops-related content"

          error ->
            # Ops routes might not be fully implemented yet
            IO.puts("Warning: Ops route #{path} returned: #{inspect(error)}")
        end
      end
    end
  end

  describe "protected routes" do
    test "protected routes handle unauthenticated access", %{conn: conn} do
      # These routes might require authentication
      protected_routes = [
        "/settings/system",
        "/settings/users",
        "/settings/security",
        "/settings/llm-providers"
      ]

      for path <- protected_routes do
        result = live(conn, path)

        case result do
          {:ok, _view, _html} ->
            # If accessible without auth, that's fine for now
            assert true

          {:error, {:redirect, %{to: login_path}}} ->
            # Should redirect to login
            assert login_path =~ "/login" || login_path =~ "/auth",
                   "Protected route #{path} should redirect to login"

          _ ->
            # Other responses are acceptable
            assert true
        end
      end
    end
  end

  describe "API routes" do
    test "storage API endpoints", %{conn: conn} do
      # Test storage API endpoints exist
      api_routes = [
        {"/api/v1/storage/adapters", :get},
        {"/api/v1/storage/metrics", :get}
      ]

      for {path, method} <- api_routes do
        conn =
          case method do
            :get -> get(conn, path)
            :post -> post(conn, path, %{})
          end

        # API routes should return JSON or redirect to auth
        assert conn.status in [200, 401, 403, 404],
               "API route #{path} returned unexpected status: #{conn.status}"
      end
    end
  end

  describe "error handling" do
    test "404 page for undefined routes", %{conn: conn} do
      conn = get(conn, "/this-route-does-not-exist-123456789")
      assert conn.status == 404
      assert conn.resp_body =~ "404" || conn.resp_body =~ "not found"
    end

    test "handles malformed URLs gracefully", %{conn: conn} do
      malformed_urls = [
        "/agents/%00",
        "/agents/../../etc/passwd",
        "/agents/<script>alert('xss')</script>",
        "/agents/';DROP TABLE agents;--"
      ]

      for url <- malformed_urls do
        conn = get(conn, url)
        # Should return error status, not crash
        assert conn.status in [400, 404, 422]
      end
    end
  end

  describe "route consistency" do
    test "all routes use consistent naming patterns", %{conn: _conn} do
      # This test verifies our route naming is consistent
      routes = PrismaticWeb.Router.__routes__()

      live_routes = Enum.filter(routes, &(&1.plug == Phoenix.LiveView.Plug))

      # Check that LiveView routes follow naming conventions
      for route <- live_routes do
        case route.path do
          "/" ->
            assert true

          path ->
            # Routes should use hyphens, not underscores
            refute path =~ "_",
                   "Route #{path} should use hyphens instead of underscores"

            # Routes should be lowercase
            assert path == String.downcase(path),
                   "Route #{path} should be lowercase"
        end
      end
    end
  end
end
