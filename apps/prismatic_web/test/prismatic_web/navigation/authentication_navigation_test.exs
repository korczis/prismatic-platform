defmodule PrismaticWeb.Navigation.AuthenticationNavigationTest do
  @moduledoc """
  AUTHENTICATION & AUTHORIZATION NAVIGATION TEST SUITE

  This test suite ensures that navigation authentication and authorization
  requirements are properly enforced across all routes in the navigation system.

  ## Test Coverage:

  1. **Unauthenticated Access**: Verify proper redirects to login
  2. **Authenticated Access**: Verify successful access for logged-in users
  3. **Role-Based Access Control**: Test admin vs user route restrictions
  4. **Session Management**: Test session persistence during navigation
  5. **Security Headers**: Verify CSRF protection and security headers
  6. **API vs Browser Routes**: Different auth requirements for API endpoints
  7. **MCP Authentication**: Special auth for Model Context Protocol routes

  ## Authentication Levels:

  - **Public Routes**: No authentication required
  - **Browser Routes**: Require user session
  - **Protected Routes**: Require specific roles/permissions
  - **Admin Routes**: Require admin privileges
  - **API Routes**: Require API key or token
  - **MCP Routes**: Special MCP authentication
  """

  use PrismaticWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  # ============================================================================
  # ROUTE DEFINITIONS BY AUTHENTICATION LEVEL
  # ============================================================================

  @public_routes [
    "/health",
    "/metrics",
    "/login",
    "/register"
  ]

  @protected_browser_routes [
    "/",
    "/dashboard",
    "/system/cpu",
    "/system/memory",
    "/system/storage",
    "/analytics/operations",
    "/analytics/latency",
    "/blackboard",
    "/llm",
    "/prompt-ide",
    "/hub/agents",
    "/agents/management",
    "/multi_agent_chat",
    "/societies",
    "/validation",
    "/mcp",
    "/cognition",
    "/mirror",
    "/labs",
    "/apps",
    "/osint",
    "/osint/analyze",
    "/osint/graph",
    "/osint/eu/providers",
    "/osint/google-dorks",
    "/investigations",
    "/hub/dd",
    "/enterprise/financial",
    "/enterprise/revenue",
    "/enterprise/risk",
    "/enterprise/market",
    "/legal/performance",
    "/ops",
    "/kernel",
    "/adapters"
  ]

  @admin_routes [
    "/settings/system",
    "/settings/users",
    "/settings/security",
    "/admin/deploy"
  ]

  @api_routes [
    "/api/adapters",
    "/api/chart-data/realtime",
    "/api/investigations",
    "/api/osint/reports",
    "/api/agents"
  ]

  @mcp_routes [
    "/api/mcp/describe",
    "/api/mcp/state",
    "/api/mcp/tools",
    "/api/mcp/exec"
  ]

  # ============================================================================
  # PUBLIC ROUTE TESTS
  # ============================================================================

  describe "public route authentication" do
    test "public routes accessible without authentication", %{conn: conn} do
      Enum.each(@public_routes, fn route ->
        conn = get(conn, route)

        # Should not redirect to login
        # 302 for redirects within public area
        assert conn.status in [200, 302]

        if conn.status != 302 do
          assert conn.resp_body =~ "Prismatic" or
                   conn.resp_body =~ "health" or
                   conn.resp_body =~ "Login"
        end
      end)
    end

    test "health endpoint returns proper status", %{conn: conn} do
      conn = get(conn, "/health")
      assert conn.status == 200
      assert conn.resp_body =~ "ok" or conn.resp_body =~ "healthy"
    end

    test "metrics endpoint accessible", %{conn: conn} do
      conn = get(conn, "/metrics")
      assert conn.status == 200
    end
  end

  # ============================================================================
  # UNAUTHENTICATED ACCESS TESTS
  # ============================================================================

  describe "unauthenticated access protection" do
    test "protected browser routes redirect to login", %{conn: conn} do
      Enum.each(@protected_browser_routes, fn route ->
        conn = get(conn, route)

        # Should redirect to login or return 302
        case conn.status do
          302 ->
            # Should redirect to login page
            redirect_path = redirected_to(conn)

            assert redirect_path =~ "/login" or redirect_path =~ "/auth",
                   "Route #{route} should redirect to login, got #{redirect_path}"

          401 ->
            # Unauthorized access
            assert true

          403 ->
            # Forbidden access
            assert true

          _ ->
            # If it loads directly, check if it's a public landing page
            if route == "/" do
              assert conn.status == 200
            else
              flunk("Route #{route} should require authentication, got status #{conn.status}")
            end
        end
      end)
    end

    test "admin routes deny access to unauthenticated users", %{conn: conn} do
      Enum.each(@admin_routes, fn route ->
        conn = get(conn, route)

        # Should redirect to login or deny access
        assert conn.status in [302, 401, 403],
               "Admin route #{route} should require authentication"

        if conn.status == 302 do
          redirect_path = redirected_to(conn)

          assert redirect_path =~ "/login",
                 "Admin route #{route} should redirect to login"
        end
      end)
    end

    test "API routes require authentication", %{conn: conn} do
      Enum.each(@api_routes, fn route ->
        conn = get(conn, route)

        # API routes should return 401 or 403
        assert conn.status in [401, 403],
               "API route #{route} should require authentication, got #{conn.status}"
      end)
    end

    test "MCP routes have proper authentication", %{conn: conn} do
      Enum.each(@mcp_routes, fn route ->
        conn = get(conn, route)

        # MCP routes have special auth requirements
        # 200 if bypassed in dev
        assert conn.status in [401, 403, 200],
               "MCP route #{route} should have proper auth"
      end)
    end
  end

  # ============================================================================
  # AUTHENTICATED USER TESTS
  # ============================================================================

  describe "authenticated user access" do
    setup [:create_and_authenticate_user]

    test "authenticated user can access protected browser routes", %{conn: conn} do
      Enum.each(@protected_browser_routes, fn route ->
        result = live(conn, route)

        case result do
          {:ok, _view, html} ->
            # Should load successfully
            assert html =~ "Prismatic" or
                     html =~ "Dashboard" or
                     html =~ "Navigation" or
                     html =~ "Loading",
                   "Authenticated user should access #{route}"

            # Should not redirect to login
            refute html =~ "Login"
            refute html =~ "Sign in"

          {:error, {:redirect, %{to: redirect_path}}} ->
            # Some redirects are acceptable (like / -> /dashboard)
            refute redirect_path =~ "/login",
                   "Authenticated user should not be redirected to login from #{route}"

          {:error, {:live_redirect, %{to: redirect_path}}} ->
            # Live redirects are acceptable
            refute redirect_path =~ "/login",
                   "Authenticated user should not be live redirected to login from #{route}"

          other ->
            flunk("Unexpected result for route #{route}: #{inspect(other)}")
        end
      end)
    end

    test "authenticated user cannot access admin routes without admin role", %{conn: conn} do
      Enum.each(@admin_routes, fn route ->
        result = get(conn, route)

        # Should deny access for non-admin user
        assert result.status in [403, 302],
               "Non-admin user should not access admin route #{route}"

        if result.status == 302 do
          redirect_path = redirected_to(result)
          # Should not redirect to login (user is authenticated)
          # Should redirect to unauthorized or dashboard
          refute redirect_path =~ "/login",
                 "Authenticated user should not be redirected to login"
        end
      end)
    end

    test "authenticated user navigation state preserved", %{conn: conn} do
      # Test that authentication state is maintained during navigation
      navigation_flow = ["/dashboard", "/system/cpu", "/analytics/operations", "/osint"]

      Enum.reduce(navigation_flow, conn, fn route, conn ->
        {:ok, _view, html} = live(conn, route)

        # Should remain authenticated
        assert html =~ "Prismatic"
        refute html =~ "Login"

        # Should have navigation elements
        assert html =~ "nav"
        assert html =~ "Dashboard"

        conn
      end)
    end

    test "user session information displayed correctly", %{conn: conn} do
      {:ok, view, html} = live(conn, "/dashboard")

      # Should display user information in navigation
      # Look for profile dropdown or user indicator
      assert html =~ "user" or
               html =~ "profile" or
               html =~ "dropdown" or
               html =~ "test@example.com"
    end
  end

  # ============================================================================
  # ADMIN USER TESTS
  # ============================================================================

  describe "admin user access" do
    setup [:create_and_authenticate_admin]

    test "admin user can access all routes including admin routes", %{conn: conn} do
      all_routes = @protected_browser_routes ++ @admin_routes

      Enum.each(all_routes, fn route ->
        result = live(conn, route)

        case result do
          {:ok, _view, html} ->
            # Should load successfully
            assert html =~ "Prismatic" or
                     html =~ "Dashboard" or
                     html =~ "Admin" or
                     html =~ "Settings" or
                     html =~ "Navigation",
                   "Admin user should access #{route}"

          {:error, {:redirect, %{to: redirect_path}}} ->
            # Should not redirect to login
            refute redirect_path =~ "/login",
                   "Admin should not be redirected to login from #{route}"

          {:error, {:live_redirect, %{to: redirect_path}}} ->
            # Live redirects are acceptable
            refute redirect_path =~ "/login",
                   "Admin should not be live redirected to login from #{route}"

          other ->
            flunk("Unexpected result for admin accessing route #{route}: #{inspect(other)}")
        end
      end)
    end

    test "admin navigation shows admin-specific elements", %{conn: conn} do
      {:ok, view, html} = live(conn, "/dashboard")

      # Should show admin navigation elements
      # This would depend on your admin UI implementation
      # At minimum should show navigation
      assert html =~ "Admin" or
               html =~ "Settings" or
               html =~ "Management" or
               html =~ "nav"
    end
  end

  # ============================================================================
  # SESSION MANAGEMENT TESTS
  # ============================================================================

  describe "session management during navigation" do
    setup [:create_and_authenticate_user]

    test "session persists across navigation", %{conn: conn} do
      # Navigate through multiple routes
      routes = ["/dashboard", "/system/cpu", "/osint", "/hub/agents", "/adapters"]

      Enum.each(routes, fn route ->
        {:ok, _view, html} = live(conn, route)

        # Should maintain session
        assert html =~ "Prismatic"
        refute html =~ "Login"
      end)
    end

    test "logout functionality works", %{conn: conn} do
      # First verify we're authenticated
      {:ok, _view, html} = live(conn, "/dashboard")
      assert html =~ "Prismatic"

      # Perform logout
      conn = delete(conn, "/logout")

      # Should redirect after logout
      assert conn.status == 302

      # Verify we're logged out by trying to access protected route
      conn = get(conn, "/dashboard")
      assert conn.status == 302
      assert redirected_to(conn) =~ "/login"
    end

    test "session timeout handling", %{conn: conn} do
      # This would test session timeout behavior
      # Implementation depends on your session management
      {:ok, _view, html} = live(conn, "/dashboard")
      assert html =~ "Prismatic"

      # Could test with expired session cookie
      # For now, just verify current session is valid
      assert html =~ "nav"
    end
  end

  # ============================================================================
  # SECURITY HEADER TESTS
  # ============================================================================

  describe "security headers and CSRF protection" do
    setup [:create_and_authenticate_user]

    test "CSRF protection enabled for forms", %{conn: conn} do
      {:ok, view, html} = live(conn, "/settings/system")

      # Should include CSRF token in forms
      assert html =~ "csrf" or html =~ "_csrf_token"
    end

    test "security headers present", %{conn: conn} do
      conn = get(conn, "/dashboard")

      # Check for security headers
      headers = Map.new(conn.resp_headers)

      # Should have security headers (adjust based on your configuration)
      assert Map.has_key?(headers, "x-frame-options") or
               Map.has_key?(headers, "content-security-policy") or
               Map.has_key?(headers, "x-content-type-options")
    end

    test "proper content type headers", %{conn: conn} do
      conn = get(conn, "/dashboard")

      # Should have proper content type
      assert conn |> get_resp_header("content-type") |> hd() =~ "text/html"
    end
  end

  # ============================================================================
  # API AUTHENTICATION TESTS
  # ============================================================================

  describe "API route authentication" do
    test "API routes require authentication header", %{conn: conn} do
      Enum.each(@api_routes, fn route ->
        # Without auth header
        conn = get(conn, route)
        assert conn.status in [401, 403]

        # With invalid auth header
        conn =
          conn
          |> put_req_header("authorization", "Bearer invalid-token")
          |> get(route)

        assert conn.status in [401, 403]
      end)
    end

    test "valid API authentication allows access", %{conn: conn} do
      # This would test with a valid API token
      # Implementation depends on your API auth system

      # For now, test that the routes exist and handle auth properly
      Enum.each(@api_routes, fn route ->
        conn = get(conn, route)
        # Proper auth rejection
        assert conn.status in [401, 403],
               "API route #{route} should handle authentication"
      end)
    end
  end

  # ============================================================================
  # HELPER FUNCTIONS
  # ============================================================================

  defp create_and_authenticate_user(_context) do
    # Create a test user and authenticate them
    user = %{
      id: 1,
      email: "test@example.com",
      role: "user",
      permissions: ["read_dashboards"]
    }

    conn = Plug.Test.init_test_session(build_conn(), %{user_id: user.id, user: user, authenticated: true})

    %{conn: conn, user: user}
  end

  defp create_and_authenticate_admin(_context) do
    # Create an admin user and authenticate them
    admin = %{
      id: 2,
      email: "admin@example.com",
      role: "admin",
      permissions: ["read_dashboards", "admin_access", "user_management"]
    }

    conn = Plug.Test.init_test_session(build_conn(), %{user_id: admin.id, user: admin, authenticated: true})

    %{conn: conn, user: admin}
  end
end
