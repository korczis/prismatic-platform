defmodule PrismaticWeb.Routes.AuthRedirectRoutesTest do
  @moduledoc """
  Tests that protected routes properly redirect unauthenticated users.

  Verifies that routes behind authentication middleware return 302 redirects
  (typically to /login or /auth/login) when accessed without a valid session.

  Samples routes from each major protected scope:
  - /hub/* (main authenticated hub)
  - /admin/* (admin console)
  - /system/* (system monitoring)
  - /monitoring/* (monitoring dashboards)

  ## Test Strategy

  Each test verifies:
  1. The route EXISTS (does not return 404)
  2. The route REDIRECTS unauthenticated requests (returns 302)
  3. The redirect target is an auth-related path
  """

  use PrismaticWeb.ConnCase, async: false

  @moduletag :route_test
  @moduletag :auth_redirect

  # ============================================
  # SETUP
  # ============================================

  setup %{conn: conn} do
    conn =
      conn
      |> put_req_header("accept", "text/html")
      |> put_req_header("user-agent", "PrismaticRouteTest/1.0")

    {:ok, conn: conn}
  end

  # ============================================
  # HUB ROUTES (authenticated hub scope)
  # ============================================

  @hub_routes [
    "/hub/dashboard",
    "/hub/agents",
    "/hub/dd",
    "/hub/dd/cases",
    "/hub/dd/entities",
    "/hub/dd/graph",
    "/hub/dd/pipeline",
    "/hub/dd/decisions",
    "/hub/osint/tools",
    "/hub/academy",
    "/hub/blackboard",
    "/hub/kernel",
    "/hub/llm",
    "/hub/perimeter",
    "/hub/intelligence",
    "/hub/analytics/dashboard",
    "/hub/observability",
    "/hub/system/cpu",
    "/hub/system/memory",
    "/hub/system/storage",
    "/hub/system/health",
    "/hub/system/command-center",
    "/hub/system/mirror",
    "/hub/billing",
    "/hub/settings/system",
    "/hub/settings/users",
    "/hub/settings/security",
    "/hub/apps",
    "/hub/commits",
    "/hub/autocrawler",
    "/hub/health-dashboard"
  ]

  describe "hub routes redirect unauthenticated users" do
    test "all hub routes return 302 redirect without auth", %{conn: conn} do
      for path <- @hub_routes do
        result = get(conn, path)

        assert result.status == 302,
               "Expected 302 redirect for #{path}, got #{result.status}"
      end
    end

    test "hub redirects point to login-related path", %{conn: conn} do
      # Test a representative sample to verify redirect target
      sample_paths = ["/hub/dashboard", "/hub/dd", "/hub/agents"]

      for path <- sample_paths do
        result = get(conn, path)

        if result.status == 302 do
          [location] = get_resp_header(result, "location")

          assert location =~ ~r/log_in|login|auth/i,
                 "Expected auth redirect for #{path}, got location: #{location}"
        end
      end
    end
  end

  # ============================================
  # ADMIN ROUTES
  # ============================================

  @admin_routes [
    "/admin",
    "/admin/console",
    "/admin/deploy",
    "/admin/traits",
    "/admin/modalities",
    "/admin/quality-gates",
    "/admin/hygiene",
    "/admin/rollout",
    "/admin/chaos",
    "/admin/observability",
    "/admin/error-feed",
    "/admin/error-intelligence",
    "/admin/supervision-tree",
    "/admin/safety-proofs",
    "/admin/llm-pvm-repl",
    "/admin/llm/costs",
    "/admin/ops",
    "/admin/intelligence-export"
  ]

  describe "admin routes redirect unauthenticated users" do
    test "all admin routes return 302 redirect without auth", %{conn: conn} do
      for path <- @admin_routes do
        result = get(conn, path)

        assert result.status == 302,
               "Expected 302 redirect for #{path}, got #{result.status}"
      end
    end

    test "admin redirects point to login-related path", %{conn: conn} do
      result = get(conn, "/admin")

      if result.status == 302 do
        [location] = get_resp_header(result, "location")

        assert location =~ ~r/log_in|login|auth/i,
               "Expected auth redirect for /admin, got location: #{location}"
      end
    end
  end

  # ============================================
  # SYSTEM ROUTES
  # ============================================

  @system_routes [
    "/system/monitoring"
  ]

  describe "system routes redirect unauthenticated users" do
    test "all system routes return 302 redirect without auth", %{conn: conn} do
      for path <- @system_routes do
        result = get(conn, path)

        assert result.status == 302,
               "Expected 302 redirect for #{path}, got #{result.status}"
      end
    end
  end

  # ============================================
  # MONITORING ROUTES
  # ============================================

  @monitoring_routes [
    "/monitoring/dashboard",
    "/monitoring/performance"
  ]

  describe "monitoring routes redirect unauthenticated users" do
    test "all monitoring routes return 302 redirect without auth", %{conn: conn} do
      for path <- @monitoring_routes do
        result = get(conn, path)

        assert result.status == 302,
               "Expected 302 redirect for #{path}, got #{result.status}"
      end
    end
  end

  # ============================================
  # CROSS-CUTTING: ALL PROTECTED ROUTES
  # ============================================

  @all_protected_routes @hub_routes ++ @admin_routes ++ @system_routes ++ @monitoring_routes

  describe "all protected routes" do
    test "none return 200 without authentication", %{conn: conn} do
      for path <- @all_protected_routes do
        result = get(conn, path)

        refute result.status == 200,
               "Protected route #{path} returned 200 without auth - security issue"
      end
    end

    test "none return 500 Internal Server Error", %{conn: conn} do
      for path <- @all_protected_routes do
        result = get(conn, path)

        refute result.status == 500,
               "Protected route #{path} returned 500 Internal Server Error"
      end
    end

    test "protected route count matches expectations" do
      # Sanity check that we are testing a significant number of routes
      assert length(@all_protected_routes) >= 50,
             "Expected at least 50 protected routes, got #{length(@all_protected_routes)}"
    end
  end
end
