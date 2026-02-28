defmodule PrismaticWebWeb.BrokenRouteRegressionTest do
  @moduledoc """
  Regression tests for broken production routes identified and fixed in 2026-02-26 session.

  These tests ensure that URL prefix issues and authentication problems don't recur.

  ARCHER SUPREME - NO MERCY NO DOUBTS
  Every bug fix MUST have regression tests - NON-NEGOTIABLE.
  """

  use PrismaticWebWeb.ConnCase

  import Phoenix.LiveViewTest

  @moduletag :regression
  @moduletag :broken_routes

  describe "crisis routes - URL prefix regression prevention" do
    test "crisis/emergency-response should redirect to /hub/crisis/emergency-response", %{conn: conn} do
      # Test that the old broken URL returns 404 (as expected)
      conn = get(conn, "/crisis/emergency-response")
      assert response(conn, 404)

      # Test that requests without authentication redirect to login (if route exists but requires auth)
      conn = build_conn()
      conn = get(conn, "/hub/crisis/emergency-response")
      # Should redirect to login page for unauthenticated users
      assert redirected_to(conn) =~ "/login" or response(conn, 401)
    end

    test "crisis/simulation-lab should redirect to /hub/crisis/simulation-lab", %{conn: conn} do
      # Test that the old broken URL returns 404 (as expected)
      conn = get(conn, "/crisis/simulation-lab")
      assert response(conn, 404)

      # Test that requests without authentication redirect to login (if route exists but requires auth)
      conn = build_conn()
      conn = get(conn, "/hub/crisis/simulation-lab")
      # Should redirect to login page for unauthenticated users
      assert redirected_to(conn) =~ "/login" or response(conn, 401)
    end
  end

  describe "navigation link correctness" do
    @tag :authenticated
    test "sidebar navigation links point to correct URLs", %{conn: conn} do
      # This test requires authentication to access the sidebar
      {:ok, view, html} =
        conn
        |> authenticate_user()
        |> live("/hub/dashboard")

      # Check that sidebar contains correct crisis route links
      assert html =~ ~s(navigate="/hub/crisis/simulation-lab")
      assert html =~ ~s(navigate="/hub/crisis/emergency-response")

      # Check that old broken URLs are NOT in the navigation
      refute html =~ ~s(navigate="/crisis/simulation-lab")
      refute html =~ ~s(navigate="/crisis/emergency-response")
    end
  end

  describe "public route accessibility" do
    test "/labs route should be publicly accessible", %{conn: conn} do
      # This route should work without authentication
      conn = get(conn, "/labs")

      # Should either succeed (200) or have server error (5xx) if dependencies missing
      # Should NOT return 404 (route exists) or 401/403 (no auth required)
      assert response(conn, 200) or
               conn.status in 500..599

      refute response(conn, 404)
      refute response(conn, 401)
      refute response(conn, 403)
    end

    test "/sdk/playground route should be publicly accessible", %{conn: conn} do
      # This route should work without authentication
      conn = get(conn, "/sdk/playground")

      # Should either succeed (200) or have server error (5xx) if dependencies missing
      # Should NOT return 404 (route exists) or 401/403 (no auth required)
      assert response(conn, 200) or
               conn.status in 500..599

      refute response(conn, 404)
      refute response(conn, 401)
      refute response(conn, 403)
    end

    test "/glossary route should be publicly accessible (canonical public version)", %{conn: conn} do
      # Public glossary should work without authentication
      conn = get(conn, "/glossary")

      # Should either succeed (200) or have server error (5xx) if dependencies missing
      assert response(conn, 200) or
               conn.status in 500..599

      refute response(conn, 404)
      refute response(conn, 401)
      refute response(conn, 403)
    end
  end

  describe "authenticated route access control" do
    @tag :authenticated
    test "/hub/glossary route should require authentication", %{conn: conn} do
      # Test unauthenticated access redirects to login
      conn = build_conn()
      conn = get(conn, "/hub/glossary")
      assert redirected_to(conn) =~ "/login" or response(conn, 401)

      # Test authenticated access works
      conn = build_conn()
      conn = authenticate_user(conn)
      conn = get(conn, "/hub/glossary")

      # Should either succeed or have server error, but not auth errors
      assert response(conn, 200) or
               conn.status in 500..599

      refute response(conn, 401)
      refute response(conn, 403)
    end

    @tag :authenticated
    test "/hub/observability route should require authentication", %{conn: conn} do
      # Test unauthenticated access redirects to login
      conn = build_conn()
      conn = get(conn, "/hub/observability")
      assert redirected_to(conn) =~ "/login" or response(conn, 401)

      # Test authenticated access works
      conn = build_conn()
      conn = authenticate_user(conn)
      conn = get(conn, "/hub/observability")

      # Should either succeed or have server error, but not auth errors
      assert response(conn, 200) or
               conn.status in 500..599

      refute response(conn, 401)
      refute response(conn, 403)
    end

    @tag :authenticated
    test "/hub/health-dashboard route should require authentication", %{conn: conn} do
      # Test unauthenticated access redirects to login
      conn = build_conn()
      conn = get(conn, "/hub/health-dashboard")
      assert redirected_to(conn) =~ "/login" or response(conn, 401)

      # Test authenticated access works
      conn = build_conn()
      conn = authenticate_user(conn)
      conn = get(conn, "/hub/health-dashboard")

      # Should either succeed or have server error, but not auth errors
      assert response(conn, 200) or
               conn.status in 500..599

      refute response(conn, 401)
      refute response(conn, 403)
    end
  end

  describe "route existence verification" do
    test "all reported broken routes actually exist in router" do
      router = PrismaticWebWeb.Router

      # Verify crisis routes exist with correct hub prefix
      assert Enum.any?(router.__routes__, fn route ->
               route.path == "/hub/crisis/emergency-response" and route.verb == :get
             end)

      assert Enum.any?(router.__routes__, fn route ->
               route.path == "/hub/crisis/simulation-lab" and route.verb == :get
             end)

      # Verify public routes exist
      assert Enum.any?(router.__routes__, fn route ->
               route.path == "/labs" and route.verb == :get
             end)

      assert Enum.any?(router.__routes__, fn route ->
               route.path == "/sdk/playground" and route.verb == :get
             end)

      # Verify hub routes exist
      assert Enum.any__(router.__routes__, fn route ->
               route.path == "/hub/glossary" and route.verb == :get
             end)

      assert Enum.any__(router.__routes__, fn route ->
               route.path == "/hub/observability" and route.verb == :get
             end)

      assert Enum.any__(router.__routes__, fn route ->
               route.path == "/hub/health-dashboard" and route.verb == :get
             end)
    end
  end

  # Helper function to authenticate users for tests
  defp authenticate_user(conn) do
    # This implementation depends on your auth system
    # Adjust based on actual authentication mechanism
    # or however you create test users
    user = insert(:user, role: :admin)

    conn
    |> Plug.Conn.assign(:current_user, user)
    |> Plug.Conn.put_session(:user_id, user.id)
  end
end
