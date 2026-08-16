defmodule PrismaticWeb.Plugs.RequireAuthenticatedUserTest do
  use PrismaticWeb.ConnCase, async: true

  alias PrismaticWeb.Plugs.RequireAuthenticatedUser

  describe "require_authenticated_user plug" do
    test "allows request when user is authenticated", %{conn: conn} do
      user = %{id: 1, email: "test@example.com"}

      conn =
        conn
        |> Plug.Test.init_test_session(%{})
        |> Phoenix.Controller.fetch_flash()
        |> assign(:current_user, user)
        |> RequireAuthenticatedUser.call(RequireAuthenticatedUser.init([]))

      refute conn.halted
      assert conn.assigns.current_user == user
    end

    test "redirects to /login when user is not authenticated", %{conn: conn} do
      conn =
        conn
        |> Plug.Test.init_test_session(%{})
        |> Phoenix.Controller.fetch_flash()
        |> assign(:current_user, nil)
        |> RequireAuthenticatedUser.call(RequireAuthenticatedUser.init([]))

      assert conn.halted
      assert redirected_to(conn) == "/login"

      assert Phoenix.Flash.get(conn.assigns.flash, :error) =~
               "You must be logged in"
    end

    test "supports custom redirect path", %{conn: conn} do
      conn =
        conn
        |> Plug.Test.init_test_session(%{})
        |> Phoenix.Controller.fetch_flash()
        |> assign(:current_user, nil)
        |> RequireAuthenticatedUser.call(RequireAuthenticatedUser.init(redirect_to: "/auth/signin"))

      assert conn.halted
      assert redirected_to(conn) == "/auth/signin"
    end

    test "can skip halt with halt_on_missing: false", %{conn: conn} do
      conn =
        conn
        |> assign(:current_user, nil)
        |> RequireAuthenticatedUser.call(RequireAuthenticatedUser.init(halt_on_missing: false))

      refute conn.halted
      assert conn.status == 401
      assert conn.assigns.unauthorized == true
    end

    # REGRESSION (AUTH BYPASS): `PrismaticWeb.Plugs.Auth` never leaves
    # `current_user` as `nil` — an unauthenticated request gets a synthetic
    # guest user instead (`assigns[:guest?] == true`). The old
    # `case current_user do nil -> ...; _user -> conn end` check therefore
    # let every guest request through the `:secure_authenticated_browser`
    # and `:authenticated_browser` pipelines. This must halt/redirect just
    # like a `nil` current_user does.
    test "redirects to /login for a guest session even though current_user is non-nil", %{
      conn: conn
    } do
      guest_user = %PrismaticWeb.Accounts.User{
        id: "00000000-0000-0000-0000-000000000001",
        email: "guest@prismatic.local"
      }

      conn =
        conn
        |> Plug.Test.init_test_session(%{})
        |> Phoenix.Controller.fetch_flash()
        |> assign(:current_user, guest_user)
        |> assign(:guest?, true)
        |> RequireAuthenticatedUser.call(RequireAuthenticatedUser.init([]))

      assert conn.halted
      assert redirected_to(conn) == "/login"
    end

    test "does not halt when guest? is explicitly false alongside a real user", %{conn: conn} do
      user = %{id: 1, email: "real-user@example.com"}

      conn =
        conn
        |> Plug.Test.init_test_session(%{})
        |> Phoenix.Controller.fetch_flash()
        |> assign(:current_user, user)
        |> assign(:guest?, false)
        |> RequireAuthenticatedUser.call(RequireAuthenticatedUser.init([]))

      refute conn.halted
      assert conn.assigns.current_user == user
    end
  end
end
