defmodule PrismaticHawkeyeWeb.AuthTest do
  @moduledoc """
  Tests for Hawkeye authentication plugs.
  """
  use PrismaticHawkeyeWeb.ConnCase

  alias PrismaticHawkeye.Accounts
  alias PrismaticHawkeyeWeb.Auth

  describe "fetch_current_hawkeye_user/2" do
    test "assigns nil when no session", %{conn: conn} do
      conn = Auth.fetch_current_hawkeye_user(conn, [])
      assert conn.assigns.current_user == nil
    end

    test "assigns nil when user not found", %{conn: conn} do
      conn =
        conn
        |> init_test_session(%{})
        |> put_session(:hawkeye_user_id, 999_999)
        |> Auth.fetch_current_hawkeye_user([])

      assert conn.assigns.current_user == nil
    end

    test "assigns user when valid session", %{conn: conn} do
      user = create_test_user()

      conn =
        conn
        |> init_test_session(%{})
        |> put_session(:hawkeye_user_id, user.id)
        |> Auth.fetch_current_hawkeye_user([])

      assert conn.assigns.current_user.id == user.id
    end
  end

  describe "require_hawkeye_user/2" do
    test "redirects to login when no user", %{conn: conn} do
      conn =
        conn
        |> fetch_flash()
        |> assign(:current_user, nil)
        |> Auth.require_hawkeye_user([])

      assert redirected_to(conn) == "/login"
      assert get_flash(conn, :error) == "You must be logged in to access this page."
    end

    test "allows request when user present", %{conn: conn} do
      user = create_test_user()

      conn =
        conn
        |> assign(:current_user, user)
        |> Auth.require_hawkeye_user([])

      refute conn.halted
      assert conn.assigns.current_user.id == user.id
    end
  end

  describe "redirect_if_hawkeye_authenticated/2" do
    test "allows request when no user", %{conn: conn} do
      conn =
        conn
        |> assign(:current_user, nil)
        |> Auth.redirect_if_hawkeye_authenticated([])

      refute conn.halted
    end

    test "redirects to dashboard when user present", %{conn: conn} do
      user = create_test_user()

      conn =
        conn
        |> assign(:current_user, user)
        |> Auth.redirect_if_hawkeye_authenticated([])

      assert redirected_to(conn) == "/dashboard"
    end
  end

  describe "log_in_hawkeye_user/2" do
    test "stores user id in session and assigns user", %{conn: conn} do
      user = create_test_user()

      conn =
        conn
        |> init_test_session(%{})
        |> Auth.log_in_hawkeye_user(user)

      assert get_session(conn, :hawkeye_user_id) == user.id
      assert conn.assigns.current_user.id == user.id
    end
  end

  describe "log_out_hawkeye_user/1" do
    test "clears session and current_user", %{conn: conn} do
      user = create_test_user()

      conn =
        conn
        |> init_test_session(%{})
        |> put_session(:hawkeye_user_id, user.id)
        |> assign(:current_user, user)
        |> Auth.log_out_hawkeye_user()

      assert get_session(conn, :hawkeye_user_id) == nil
      assert conn.assigns.current_user == nil
    end
  end

  # Helper to create a test user
  defp create_test_user do
    {:ok, user} =
      Accounts.register_user(%{
        email: "test#{System.unique_integer()}@example.com",
        password: "password123456"
      })

    user
  end
end
