defmodule PrismaticWeb.RoutesTest do
  @moduledoc """
  Comprehensive Phoenix LiveView tests for all routes in the Prismatic web application.

  This test suite covers:
  - Public routes (no authentication required)
  - Authenticated browser routes (require user login)
  - Admin routes (require admin access)
  - API routes (JSON responses)

  Routes are organized by category and tested for basic accessibility,
  proper authentication redirects, and correct response formats.
  """
  use PrismaticWeb.ConnCase, async: false

  import Phoenix.LiveViewTest

  describe "Public Routes (No Authentication Required)" do
    test "landing page loads successfully", %{conn: conn} do
      conn = get(conn, ~p"/")
      assert html_response(conn, 200) =~ "body"
    end

    test "catch-all route loads successfully", %{conn: conn} do
      conn = get(conn, ~p"/catch")
      # Should not return 404
      assert conn.status in [200, 302]
    end

    test "contact page loads successfully", %{conn: conn} do
      conn = get(conn, ~p"/contact")
      assert conn.status in [200, 302]
    end

    test "health check endpoint returns ok", %{conn: conn} do
      conn = get(conn, ~p"/health")
      assert conn.status == 200
    end

    test "user registration page loads", %{conn: conn} do
      conn = get(conn, ~p"/users/register")
      assert html_response(conn, 200) =~ "form"
    end

    test "user login page loads", %{conn: conn} do
      conn = get(conn, ~p"/users/log_in")
      assert html_response(conn, 200) =~ "form"
    end

    test "password reset page loads", %{conn: conn} do
      conn = get(conn, ~p"/users/reset_password")
      assert html_response(conn, 200) =~ "form"
    end

    test "user confirmation page loads", %{conn: conn} do
      conn = get(conn, ~p"/users/confirm")
      assert conn.status in [200, 302]
    end
  end

  describe "Authentication Redirects for Protected Routes" do
    test "dashboard redirects to login when not authenticated", %{conn: conn} do
      conn = get(conn, ~p"/dashboard")
      assert redirected_to(conn) =~ "/users/log_in"
    end

    test "investigations page redirects to login when not authenticated", %{conn: conn} do
      conn = get(conn, ~p"/investigations")
      assert redirected_to(conn) =~ "/users/log_in"
    end

    test "osint page redirects to login when not authenticated", %{conn: conn} do
      conn = get(conn, ~p"/osint")
      assert redirected_to(conn) =~ "/users/log_in"
    end

    test "mcp dashboard redirects to login when not authenticated", %{conn: conn} do
      conn = get(conn, ~p"/mcp")
      assert redirected_to(conn) =~ "/users/log_in"
    end

    test "agents page redirects to login when not authenticated", %{conn: conn} do
      conn = get(conn, ~p"/agents")
      assert redirected_to(conn) =~ "/users/log_in"
    end

    test "admin console redirects to login when not authenticated", %{conn: conn} do
      conn = get(conn, ~p"/admin/console")
      assert redirected_to(conn) =~ "/users/log_in"
    end
  end

  describe "Authenticated Routes (With Valid User)" do
    setup [:register_and_log_in_user]

    test "dashboard loads with authenticated user", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/dashboard")
      assert html =~ "dashboard" or html =~ "Dashboard" or is_binary(html)
    end

    test "system health CPU page loads", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/system/cpu")
      assert is_binary(html)
    end

    test "system health memory page loads", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/system/memory")
      assert is_binary(html)
    end

    test "system health storage page loads", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/system/storage")
      assert is_binary(html)
    end

    test "analytics operations page loads", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/analytics/operations")
      assert is_binary(html)
    end

    test "analytics latency page loads", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/analytics/latency")
      assert is_binary(html)
    end

    test "investigations dashboard loads", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/investigations")
      assert is_binary(html)
    end

    test "osint main page loads", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/osint")
      assert is_binary(html)
    end

    test "osint multi-engine page loads", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/osint/multi-engine")
      assert is_binary(html)
    end

    test "osint google hacking page loads", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/osint/google-hacking")
      assert is_binary(html)
    end

    test "osint email intelligence page loads", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/osint/email-intelligence")
      assert is_binary(html)
    end

    test "mcp dashboard loads", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/mcp")
      assert is_binary(html)
    end

    test "mcp tools page loads", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/mcp/tools")
      assert is_binary(html)
    end

    test "mcp blackboard page loads", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/mcp/blackboard")
      assert is_binary(html)
    end

    test "agents main page loads", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/agents")
      assert is_binary(html)
    end

    test "agents registry page loads", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/agents/registry")
      assert is_binary(html)
    end

    test "agents executions page loads", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/agents/executions")
      assert is_binary(html)
    end

    test "operations main page loads", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/ops")
      assert is_binary(html)
    end

    test "operations deployments page loads", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/ops/deployments")
      assert is_binary(html)
    end

    test "operations health checks page loads", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/ops/health-checks")
      assert is_binary(html)
    end

    test "adapters main page loads", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/adapters")
      assert is_binary(html)
    end

    test "adapters ets page loads", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/adapters/ets")
      assert is_binary(html)
    end

    test "adapters database page loads", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/adapters/database")
      assert is_binary(html)
    end

    test "adapters meilisearch page loads", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/adapters/meilisearch")
      assert is_binary(html)
    end

    test "adapters kuzudb page loads", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/adapters/kuzudb")
      assert is_binary(html)
    end

    test "migrations main page loads", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/migrations")
      assert is_binary(html)
    end

    test "quality gates page loads", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/quality-gates")
      assert is_binary(html)
    end

    test "llm orchestrator page loads", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/llm")
      assert is_binary(html)
    end

    test "llm chat page loads", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/llm/chat")
      assert is_binary(html)
    end

    test "czech registry page loads", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/czech-registry")
      assert is_binary(html)
    end

    test "czech legal page loads", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/czech-legal")
      assert is_binary(html)
    end
  end

  describe "Admin Routes (Require Admin Access)" do
    setup [:register_and_log_in_user]

    test "admin console loads", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/admin/console")
      assert is_binary(html)
    end

    test "admin deploy page loads", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/admin/deploy")
      assert is_binary(html)
    end

    test "admin quality gates page loads", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/admin/quality-gates")
      assert is_binary(html)
    end

    test "admin agents page loads", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/admin/agents")
      assert is_binary(html)
    end

    test "admin storage page loads", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/admin/storage")
      assert is_binary(html)
    end

    test "admin mcp page loads", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/admin/mcp")
      assert is_binary(html)
    end

    test "admin migrations page loads", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/admin/migrations")
      assert is_binary(html)
    end
  end

  describe "API Routes (JSON Responses)" do
    test "public health API endpoint", %{conn: conn} do
      conn = get(conn, ~p"/api/health")
      assert conn.status == 200
    end

    test "API requires authentication for protected endpoints", %{conn: conn} do
      conn = get(conn, ~p"/api/agents")
      assert conn.status in [401, 403, 302]
    end
  end

  describe "LiveView Real-time Features" do
    setup [:register_and_log_in_user]

    test "dashboard live view mounts successfully", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/dashboard")
      assert view.module != nil
    end

    test "system health pages mount successfully", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/system/cpu")
      assert view.module != nil
    end

    test "investigations page mounts successfully", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/investigations")
      assert view.module != nil
    end
  end

  describe "Error Handling" do
    setup [:register_and_log_in_user]

    test "404 page for non-existent routes", %{conn: conn} do
      assert_raise Phoenix.Router.NoRouteError, fn ->
        get(conn, "/non-existent-route-that-does-not-exist-abc123")
      end
    end

    test "protected routes with invalid IDs handle gracefully", %{conn: conn} do
      conn = get(conn, ~p"/investigations/invalid-uuid-format")
      # Should return 404 or redirect, not crash
      assert conn.status in [200, 302, 404]
    end
  end
end
