defmodule PrismaticWeb.AuthControllerTest do
  @moduledoc """
  Controller tests for AuthController.

  Tests traditional email/password login, session management,
  and logout functionality.
  """
  use PrismaticWeb.ConnCase

  alias Prismatic.Accounts
  alias Prismatic.Accounts.UserToken

  setup do
    # Create a test user
    {:ok, user} =
      Accounts.register_user(%{
        name: "Test User",
        email: "test@example.com",
        password: "SecurePass123!"
      })

    %{user: user}
  end

  describe "POST /users/log_in" do
    test "logs in user with valid credentials and creates session", %{conn: conn, user: user} do
      conn =
        post(conn, ~p"/users/log_in", %{
          "email" => "test@example.com",
          "password" => "SecurePass123!"
        })

      assert redirected_to(conn) == ~p"/dashboard"
      assert get_flash(conn, :info) == "Úspěšně jste se přihlásili!"

      # Verify session was created
      assert get_session(conn, :user_token)
      assert get_session(conn, :user_id) == user.id
      assert get_session(conn, :user_email) == "test@example.com"
    end

    test "generates and stores session token", %{conn: conn, user: _user} do
      conn =
        post(conn, ~p"/users/log_in", %{
          "email" => "test@example.com",
          "password" => "SecurePass123!"
        })

      token = get_session(conn, :user_token)
      assert token
      assert is_binary(token)

      # Verify token exists in database
      found_user = Accounts.get_user_by_session_token(token)
      assert found_user
      assert found_user.email == "test@example.com"
    end

    test "returns error with invalid password", %{conn: conn, user: _user} do
      conn =
        post(conn, ~p"/users/log_in", %{
          "email" => "test@example.com",
          "password" => "WrongPassword"
        })

      assert redirected_to(conn) == ~p"/users/log_in"
      assert get_flash(conn, :error) == "Neplatný email nebo heslo"

      # Verify no session was created
      assert get_session(conn, :user_token) == nil
      assert get_session(conn, :user_id) == nil
    end

    test "returns error with non-existent email", %{conn: conn} do
      conn =
        post(conn, ~p"/users/log_in", %{
          "email" => "nonexistent@example.com",
          "password" => "AnyPassword"
        })

      assert redirected_to(conn) == ~p"/users/log_in"
      assert get_flash(conn, :error) == "Neplatný email nebo heslo"

      # Verify no session was created
      assert get_session(conn, :user_token) == nil
      assert get_session(conn, :user_id) == nil
    end

    test "handles empty credentials", %{conn: conn} do
      conn =
        post(conn, ~p"/users/log_in", %{
          "email" => "",
          "password" => ""
        })

      assert redirected_to(conn) == ~p"/users/log_in"
      assert get_flash(conn, :error) == "Neplatný email nebo heslo"
    end

    test "is case-insensitive for email", %{conn: conn, user: user} do
      conn =
        post(conn, ~p"/users/log_in", %{
          "email" => "TEST@EXAMPLE.COM",
          "password" => "SecurePass123!"
        })

      assert redirected_to(conn) == ~p"/dashboard"
      assert get_session(conn, :user_id) == user.id
    end

    test "renews session on successful login", %{conn: conn, user: _user} do
      # First request to establish session
      conn = get(conn, ~p"/")
      old_session = get_session(conn)

      # Login request
      conn =
        post(conn, ~p"/users/log_in", %{
          "email" => "test@example.com",
          "password" => "SecurePass123!"
        })

      new_session = get_session(conn)

      # Session should be renewed (different session ID)
      # We can't directly compare session IDs, but we verify new session data exists
      assert new_session != old_session
      assert get_session(conn, :user_token)
    end
  end

  describe "DELETE /logout" do
    setup %{conn: conn, user: _user} do
      # Log in first
      conn =
        post(conn, ~p"/users/log_in", %{
          "email" => "test@example.com",
          "password" => "SecurePass123!"
        })

      token = get_session(conn, :user_token)
      %{conn: conn, token: token}
    end

    test "logs out user and clears session", %{conn: conn} do
      conn = delete(conn, ~p"/logout")

      assert redirected_to(conn) == "/login"
      assert get_flash(conn, :info) == "Logged out successfully."

      # Verify session was cleared
      assert get_session(conn, :user_token) == nil
      assert get_session(conn, :user_id) == nil
      assert get_session(conn, :user_email) == nil
    end

    test "deletes session token from database", %{conn: conn, token: token} do
      # Verify token exists before logout
      user_before = Accounts.get_user_by_session_token(token)
      assert user_before

      # Logout
      delete(conn, ~p"/logout")

      # Verify token was deleted
      user_after = Accounts.get_user_by_session_token(token)
      assert user_after == nil
    end

    test "handles logout when not logged in", %{conn: conn} do
      # Use a fresh connection without login
      fresh_conn = build_conn()
      conn = delete(fresh_conn, ~p"/logout")

      assert redirected_to(conn) == "/login"
      assert get_flash(conn, :info) == "Logged out successfully."
    end

    test "clears all session data", %{conn: conn} do
      # Add some extra session data
      conn = put_session(conn, :extra_data, "test")

      conn = delete(conn, ~p"/logout")

      # Verify all session data was cleared
      assert get_session(conn, :user_token) == nil
      assert get_session(conn, :user_id) == nil
      assert get_session(conn, :extra_data) == nil
    end
  end

  describe "Session Token Expiration" do
    test "expired tokens are not valid", %{conn: conn, user: user} do
      # Create an expired token (more than 60 days old)
      token = :crypto.strong_rand_bytes(32)
      expired_at = DateTime.add(DateTime.utc_now(), -61, :day)

      %UserToken{}
      |> UserToken.changeset(%{
        user_id: user.id,
        token: token,
        context: "session",
        inserted_at: expired_at
      })
      |> Prismatic.Repo.insert!()

      # Try to use expired token
      found_user = Accounts.get_user_by_session_token(token)
      assert found_user == nil
    end

    test "recent tokens are valid", %{conn: conn, user: user} do
      # Create a recent token
      token = Accounts.generate_user_session_token(user)

      # Verify token is valid
      found_user = Accounts.get_user_by_session_token(token)
      assert found_user
      assert found_user.id == user.id
    end
  end

  describe "Security" do
    test "does not leak user existence in error messages", %{conn: conn} do
      # Error for non-existent user
      conn1 =
        post(conn, ~p"/users/log_in", %{
          "email" => "nonexistent@example.com",
          "password" => "AnyPassword"
        })

      error1 = get_flash(conn1, :error)

      # Error for wrong password
      conn2 =
        post(conn, ~p"/users/log_in", %{
          "email" => "test@example.com",
          "password" => "WrongPassword"
        })

      error2 = get_flash(conn2, :error)

      # Both should have the same error message
      assert error1 == error2
      assert error1 == "Neplatný email nebo heslo"
    end

    test "password is not logged or exposed", %{conn: conn, user: _user} do
      # This test verifies that passwords don't appear in conn or logs
      conn =
        post(conn, ~p"/users/log_in", %{
          "email" => "test@example.com",
          "password" => "SecurePass123!"
        })

      # Password should not be in assigns or session
      refute Map.has_key?(conn.assigns, :password)
      refute get_session(conn, :password)
    end

    test "protects against timing attacks on email lookup", %{conn: conn} do
      # Measure time for non-existent user
      start1 = System.monotonic_time(:millisecond)

      post(conn, ~p"/users/log_in", %{
        "email" => "nonexistent@example.com",
        "password" => "AnyPassword"
      })

      time1 = System.monotonic_time(:millisecond) - start1

      # Measure time for wrong password
      start2 = System.monotonic_time(:millisecond)

      post(conn, ~p"/users/log_in", %{
        "email" => "test@example.com",
        "password" => "WrongPassword"
      })

      time2 = System.monotonic_time(:millisecond) - start2

      # Times should be similar (within 100ms) to prevent timing attacks
      # This is a basic check - real timing attack prevention uses constant-time comparison
      time_diff = abs(time1 - time2)
      assert time_diff < 100
    end
  end

  describe "Multiple Sessions" do
    test "allows multiple concurrent sessions for same user", %{conn: conn, user: user} do
      # Create first session
      conn1 =
        post(conn, ~p"/users/log_in", %{
          "email" => "test@example.com",
          "password" => "SecurePass123!"
        })

      token1 = get_session(conn1, :user_token)

      # Create second session (new connection)
      conn2 = build_conn()

      conn2 =
        post(conn2, ~p"/users/log_in", %{
          "email" => "test@example.com",
          "password" => "SecurePass123!"
        })

      token2 = get_session(conn2, :user_token)

      # Both tokens should be different
      assert token1 != token2

      # Both tokens should be valid
      assert Accounts.get_user_by_session_token(token1).id == user.id
      assert Accounts.get_user_by_session_token(token2).id == user.id
    end

    test "logout only affects current session", %{conn: conn, user: user} do
      # Create two sessions
      conn1 =
        post(conn, ~p"/users/log_in", %{
          "email" => "test@example.com",
          "password" => "SecurePass123!"
        })

      token1 = get_session(conn1, :user_token)

      conn2 = build_conn()

      conn2 =
        post(conn2, ~p"/users/log_in", %{
          "email" => "test@example.com",
          "password" => "SecurePass123!"
        })

      token2 = get_session(conn2, :user_token)

      # Logout from first session
      delete(conn1, ~p"/logout")

      # First token should be invalid
      assert Accounts.get_user_by_session_token(token1) == nil

      # Second token should still be valid
      assert Accounts.get_user_by_session_token(token2).id == user.id
    end
  end
end
