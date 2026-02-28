defmodule PrismaticHawkeyeWeb.RouterInvariantsTest do
  @moduledoc """
  Router Invariants Test for Hawkeye Web

  Tests all routes that exist in the Hawkeye router:
  - GET / (PageController.index)
  - GET /api/health (HealthController.check)
  - GET /login (HawkeyeAuthController.login)
  - GET /register (HawkeyeAuthController.register)
  - GET /dashboard (HawkeyeDashboardController.index) - requires auth
  - POST /logout (HawkeyeAuthController.logout) - requires auth

  Tests both public and protected route behavior.
  """

  use ExUnit.Case, async: false
  use PrismaticHawkeyeWeb.ConnCase

  @moduletag :router_invariants

  describe "public routes" do
    test "GET / returns 200" do
      conn = get(build_conn(), "/")
      assert conn.status == 200
    end

    test "GET /api/health returns 200" do
      conn = get(build_conn(), "/api/health")
      assert conn.status == 200
    end
  end

  describe "auth routes (unauthenticated)" do
    test "GET /login returns 200 for unauthenticated users" do
      conn = get(build_conn(), "/login")
      assert conn.status == 200
    end

    test "GET /register returns 200 for unauthenticated users" do
      conn = get(build_conn(), "/register")
      assert conn.status == 200
    end
  end

  describe "protected routes (unauthenticated)" do
    test "GET /dashboard redirects to login when not authenticated" do
      conn = get(build_conn(), "/dashboard")
      assert conn.status == 302
      assert get_resp_header(conn, "location") == ["/login"]
    end

    test "POST /logout redirects to login when not authenticated" do
      conn = post(build_conn(), "/logout")
      assert conn.status == 302
      assert get_resp_header(conn, "location") == ["/login"]
    end
  end
end
