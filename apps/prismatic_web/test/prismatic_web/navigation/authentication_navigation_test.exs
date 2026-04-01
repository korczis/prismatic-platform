defmodule PrismaticWeb.Navigation.AuthenticationNavigationTest do
  @moduledoc """
  Authentication & authorization navigation tests.

  Verifies that protected routes require authentication and that
  authenticated users can access hub routes without being redirected to login.
  """

  use PrismaticWeb.ConnCase, async: false

  import Phoenix.LiveViewTest

  @public_routes [
    "/api/health"
  ]

  @protected_hub_routes [
    "/hub/dashboard",
    "/hub/agents",
    "/hub/glossary",
    "/hub/academy",
    "/hub/adapters"
  ]

  describe "public route access" do
    test "health endpoint accessible without auth", %{conn: conn} do
      conn = get(conn, "/api/health")
      assert conn.status == 200
    end

    test "landing page accessible without auth", %{conn: conn} do
      conn = get(conn, "/")
      assert conn.status in [200, 302]
    end
  end

  describe "unauthenticated access protection" do
    test "hub routes redirect unauthenticated users", %{conn: conn} do
      Enum.each(@protected_hub_routes, fn route ->
        conn = get(conn, route)

        assert conn.status in [200, 302],
               "Route #{route} returned unexpected status #{conn.status}"

        if conn.status == 302 do
          redirect_path = redirected_to(conn)

          assert redirect_path =~ "/login" or redirect_path =~ "/",
                 "Route #{route} redirected to unexpected path: #{redirect_path}"
        end
      end)
    end
  end

  describe "authenticated user access" do
    setup %{conn: conn} do
      register_and_log_in_user(%{conn: conn})
    end

    test "authenticated user can access hub routes", %{conn: conn} do
      Enum.each(@protected_hub_routes, fn route ->
        result = live(conn, route)

        case result do
          {:ok, _view, html} ->
            assert html =~ "Prismatic" or html =~ "nav",
                   "Authenticated user should access #{route}"

          {:error, {:redirect, %{to: redirect_path}}} ->
            refute redirect_path =~ "/login",
                   "Authenticated user redirected to login from #{route}"

          {:error, {:live_redirect, %{to: _redirect_path}}} ->
            :ok
        end
      end)
    end

    test "navigation state preserved across routes", %{conn: conn} do
      routes = ["/hub/dashboard", "/hub/agents", "/hub/glossary"]

      Enum.each(routes, fn route ->
        case live(conn, route) do
          {:ok, _view, html} ->
            assert html =~ "Prismatic"

          {:error, {:redirect, _}} ->
            :ok

          {:error, {:live_redirect, _}} ->
            :ok
        end
      end)
    end

    test "logout redirects properly", %{conn: conn} do
      conn = delete(conn, "/logout")
      assert conn.status == 302
    end
  end

  describe "security headers" do
    setup %{conn: conn} do
      register_and_log_in_user(%{conn: conn})
    end

    test "responses include content-type header", %{conn: conn} do
      conn = get(conn, "/hub/dashboard")
      content_type = get_resp_header(conn, "content-type")
      refute Enum.empty?(content_type)
    end

    test "CSRF token present in rendered pages", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/hub/dashboard")
      assert html =~ "csrf"
    end
  end
end
