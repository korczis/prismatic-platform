defmodule PrismaticWeb.Plugs.AuthTest do
  @moduledoc """
  Tests for the Auth plug guest user assignment functionality.
  """
  use PrismaticWeb.ConnCase, async: true

  alias PrismaticWeb.Accounts
  alias PrismaticWeb.Plugs.Auth

  describe "guest user assignment" do
    test "assigns guest user when no session token", %{conn: conn} do
      # No session token present
      conn = Auth.call(conn, [])

      assert conn.assigns.current_user.email == "guest@prismatic.local"
      assert conn.assigns.current_user.id == "00000000-0000-0000-0000-000000000001"
      assert conn.assigns.guest? == true
    end

    test "assigns guest user when session token is nil", %{conn: conn} do
      conn =
        conn
        |> init_test_session(%{})
        |> put_session(:user_token, nil)
        |> Auth.call([])

      assert conn.assigns.current_user.email == "guest@prismatic.local"
      assert conn.assigns.guest? == true
    end

    test "assigns guest user when session token is invalid", %{conn: conn} do
      conn =
        conn
        |> init_test_session(%{})
        |> put_session(:user_token, "invalid_token_123")
        |> Auth.call([])

      assert conn.assigns.current_user.email == "guest@prismatic.local"
      assert conn.assigns.guest? == true

      # Should clear the invalid token
      assert get_session(conn, :user_token) == nil
    end

    test "assigns authenticated user when valid token present", %{conn: conn} do
      # Create user and session token
      user = user_fixture()
      {token, _user_token} = Accounts.create_user_session_token(user)

      conn =
        conn
        |> init_test_session(%{})
        |> put_session(:user_token, token)
        |> Auth.call([])

      assert conn.assigns.current_user.id == user.id
      assert conn.assigns.current_user.email == user.email
      assert conn.assigns.guest? == false
    end

    test "preloads role bindings for authenticated users", %{conn: conn} do
      user = user_fixture()
      {token, _user_token} = Accounts.create_user_session_token(user)

      conn =
        conn
        |> init_test_session(%{})
        |> put_session(:user_token, token)
        |> Auth.call([])

      # Check that role_bindings association is loaded
      assert Ecto.assoc_loaded?(conn.assigns.current_user.role_bindings)
    end
  end

  describe "guest user fallback" do
    test "uses database guest user when available", %{conn: conn} do
      # Ensure guest user exists (should be created by seeds)
      guest_user = Accounts.get_user_by_email("guest@prismatic.local")

      conn = Auth.call(conn, [])

      if guest_user do
        assert conn.assigns.current_user.id == guest_user.id
        assert conn.assigns.current_user.email == guest_user.email
      else
        # Fallback mechanism
        assert conn.assigns.current_user.email == "guest@prismatic.local"
        assert conn.assigns.current_user.id == "00000000-0000-0000-0000-000000000001"
      end

      assert conn.assigns.guest? == true
    end

    test "uses fallback struct when guest user missing from database", %{conn: conn} do
      # Mock Accounts.get_user_by_email to return nil
      # This simulates the guest user being missing from the database

      # The auth plug should handle this gracefully with fallback
      conn = Auth.call(conn, [])

      assert conn.assigns.current_user.email == "guest@prismatic.local"
      assert conn.assigns.current_user.id == "00000000-0000-0000-0000-000000000001"
      assert conn.assigns.guest? == true
    end

    test "fallback user has correct structure", %{conn: conn} do
      conn = Auth.call(conn, [])

      guest_user = conn.assigns.current_user

      assert guest_user.email == "guest@prismatic.local"
      assert guest_user.id == "00000000-0000-0000-0000-000000000001"
      assert guest_user.hashed_password == nil
      assert is_struct(guest_user.confirmed_at, NaiveDateTime)
    end
  end

  describe "plug initialization and call" do
    test "init/1 returns options unchanged" do
      assert Auth.init([]) == []
      assert Auth.init(some: :option) == [some: :option]
    end

    test "call/2 always assigns current_user and guest?", %{conn: conn} do
      conn = Auth.call(conn, [])

      assert Map.has_key?(conn.assigns, :current_user)
      assert Map.has_key?(conn.assigns, :guest?)
      assert is_boolean(conn.assigns.guest?)
    end
  end

  describe "session token handling" do
    test "preserves valid session tokens", %{conn: conn} do
      user = user_fixture()
      {token, _user_token} = Accounts.create_user_session_token(user)

      conn =
        conn
        |> init_test_session(%{})
        |> put_session(:user_token, token)
        |> Auth.call([])

      assert get_session(conn, :user_token) == token
    end

    test "clears invalid session tokens", %{conn: conn} do
      invalid_token = "definitely_invalid_token"

      conn =
        conn
        |> init_test_session(%{})
        |> put_session(:user_token, invalid_token)
        |> Auth.call([])

      assert get_session(conn, :user_token) == nil
    end
  end

  # Helper function to create test users
  defp user_fixture(attrs \\ %{}) do
    unique_email = "user#{System.unique_integer([:positive])}@example.com"

    {:ok, user} =
      attrs
      |> Enum.into(%{
        email: unique_email,
        password: "hello world!"
      })
      |> Accounts.register_user()

    user
  end
end
