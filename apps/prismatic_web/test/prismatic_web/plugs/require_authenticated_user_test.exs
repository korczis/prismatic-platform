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
        |> RequireAuthenticatedUser.call(
          RequireAuthenticatedUser.init(redirect_to: "/auth/signin")
        )

      assert conn.halted
      assert redirected_to(conn) == "/auth/signin"
    end

    test "can skip halt with halt_on_missing: false", %{conn: conn} do
      conn =
        conn
        |> assign(:current_user, nil)
        |> RequireAuthenticatedUser.call(
          RequireAuthenticatedUser.init(halt_on_missing: false)
        )

      refute conn.halted
      assert conn.status == 401
      assert conn.assigns.unauthorized == true
    end
  end
end
