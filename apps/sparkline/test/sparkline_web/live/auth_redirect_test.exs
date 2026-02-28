defmodule SparklineWeb.AuthRedirectTest do
  use SparklineWeb.ConnCase
  import Phoenix.LiveViewTest

  describe "authentication redirects" do
    test "redirects unauthenticated users from /app to login page", %{conn: conn} do
      {:error, {:redirect, %{to: path}}} = live(conn, "/app")
      assert path == "/auth/log-in"

      conn = get(conn, "/app")
      assert redirected_to(conn) == "/auth/log-in"

      assert Phoenix.Flash.get(conn.assigns.flash, :error) ==
               "You must be logged in to access this page"
    end

    test "redirects unauthenticated users from /app/usage to login page", %{conn: conn} do
      {:error, {:redirect, %{to: path}}} = live(conn, "/app/usage")
      assert path == "/auth/log-in"
    end

    test "redirects unauthenticated users from /app/subscription to login page", %{conn: conn} do
      {:error, {:redirect, %{to: path}}} = live(conn, "/app/subscription")
      assert path == "/auth/log-in"
    end

    test "redirects unauthenticated users from /app/settings to login page", %{conn: conn} do
      {:error, {:redirect, %{to: path}}} = live(conn, "/app/settings")
      assert path == "/auth/log-in"
    end

    test "allows authenticated users to access /app", %{conn: conn} do
      # Create a user and log them in
      user = create_user()
      token = Sparkline.Auth.generate_user_session_token(user)

      conn =
        conn
        |> init_test_session(%{})
        |> put_session(:user_token, token)
        |> get("/app")

      # Should not redirect - expect 200 OK
      assert html_response(conn, 200) =~ "Image Analysis"
    end

    test "allows unauthenticated users to access auth pages", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/auth/sign-up")
      assert html =~ "Create Account"

      {:ok, _view, html} = live(conn, "/auth/log-in")
      assert html =~ "Welcome Back"
    end

    test "logout clears session and redirects to home", %{conn: conn} do
      user = create_user()
      token = Sparkline.Auth.generate_user_session_token(user)

      conn =
        conn
        |> init_test_session(%{})
        |> put_session(:user_token, token)
        |> delete("/auth/session")

      assert redirected_to(conn) == "/"
      assert Phoenix.Flash.get(conn.assigns.flash, :info) == "Logged out successfully"
      assert get_session(conn, :user_token) == nil
    end
  end

  defp create_user(attrs \\ %{}) do
    unique_id =
      "#{System.unique_integer()}-#{:rand.uniform(999_999)}-#{System.system_time(:millisecond)}"

    {:ok, user} =
      attrs
      |> Enum.into(%{
        email: "test-#{unique_id}@example.com",
        password: "TestPassword123!"
      })
      |> Sparkline.Auth.register_user()

    user
  end
end
