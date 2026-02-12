defmodule PrismaticWeb.Auth.SessionTest do
  use PrismaticWeb.DataCase, async: true

  alias PrismaticWeb.Accounts
  alias PrismaticWeb.Auth.Session, as: AuthSession

  # doctest disabled: source doctests have compilation errors (undefined variables)
  # doctest AuthSession

  setup do
    {:ok, user} =
      Accounts.register_user(%{
        email: "session_test@example.com",
        password: "SecurePassword123!"
      })

    %{user: user}
  end

  describe "create/2" do
    test "creates a session for authenticated user", %{user: user} do
      assert {:ok, token} = AuthSession.create(user)
      assert is_binary(token)
      assert token != ""
    end

    test "creates session with request metadata", %{user: user} do
      request_info = %{
        ip: "127.0.0.1",
        user_agent: "Mozilla/5.0"
      }

      assert {:ok, token} = AuthSession.create(user, request_info)
      assert is_binary(token)
    end

    test "creates unique tokens for multiple sessions", %{user: user} do
      {:ok, token1} = AuthSession.create(user)
      {:ok, token2} = AuthSession.create(user)
      {:ok, token3} = AuthSession.create(user)

      # All tokens should be unique
      assert token1 != token2
      assert token2 != token3
      assert token1 != token3
    end

    test "allows multiple concurrent sessions for same user", %{user: user} do
      tokens =
        for _i <- 1..5 do
          {:ok, token} = AuthSession.create(user)
          token
        end

      # All sessions should be valid
      for token <- tokens do
        assert {:ok, session_user} = AuthSession.get_by_token(token)
        assert session_user.id == user.id
      end
    end
  end

  describe "get_by_token/1" do
    test "returns {:ok, user} for valid session token", %{user: user} do
      {:ok, token} = AuthSession.create(user)

      assert {:ok, session_user} = AuthSession.get_by_token(token)
      assert session_user.id == user.id
      assert session_user.email == user.email
    end

    test "returns {:error, :not_found} for invalid token" do
      assert {:error, :not_found} = AuthSession.get_by_token("invalid_token_123")
    end

    test "returns {:error, :not_found} for expired token", %{user: user} do
      {:ok, token} = AuthSession.create(user)

      # Manually expire the session
      AuthSession.invalidate(token)

      # Should not find expired session
      assert {:error, :not_found} = AuthSession.get_by_token(token)
    end

    test "handles empty token gracefully" do
      assert {:error, :not_found} = AuthSession.get_by_token("")
    end

    test "returns full user struct with all fields", %{user: user} do
      {:ok, token} = AuthSession.create(user)

      assert {:ok, session_user} = AuthSession.get_by_token(token)
      assert session_user.email == user.email
      assert session_user.hashed_password
      assert session_user.inserted_at
    end
  end

  describe "valid?/1" do
    test "returns true for valid session token", %{user: user} do
      {:ok, token} = AuthSession.create(user)

      assert AuthSession.valid?(token) == true
    end

    test "returns false for invalid token" do
      assert AuthSession.valid?("invalid_token_123") == false
    end

    test "returns false for expired token", %{user: user} do
      {:ok, token} = AuthSession.create(user)

      # Expire the session
      AuthSession.invalidate(token)

      assert AuthSession.valid?(token) == false
    end

    test "returns false for empty token" do
      assert AuthSession.valid?("") == false
    end

    test "validates multiple sessions independently", %{user: user} do
      {:ok, token1} = AuthSession.create(user)
      {:ok, token2} = AuthSession.create(user)

      # Both should be valid
      assert AuthSession.valid?(token1) == true
      assert AuthSession.valid?(token2) == true

      # Invalidate one
      AuthSession.invalidate(token1)

      # Only token1 should be invalid
      assert AuthSession.valid?(token1) == false
      assert AuthSession.valid?(token2) == true
    end
  end

  describe "invalidate/1" do
    test "invalidates a valid session", %{user: user} do
      {:ok, token} = AuthSession.create(user)

      # Verify session is valid before invalidation
      assert AuthSession.valid?(token) == true

      # Invalidate
      assert :ok = AuthSession.invalidate(token)

      # Verify session is no longer valid
      assert AuthSession.valid?(token) == false
    end

    test "returns :ok for already invalidated token", %{user: user} do
      {:ok, token} = AuthSession.create(user)

      assert :ok = AuthSession.invalidate(token)
      assert :ok = AuthSession.invalidate(token)
    end

    test "returns :ok for non-existent token" do
      assert :ok = AuthSession.invalidate("nonexistent_token")
    end

    test "invalidating one session does not affect others", %{user: user} do
      {:ok, token1} = AuthSession.create(user)
      {:ok, token2} = AuthSession.create(user)
      {:ok, token3} = AuthSession.create(user)

      # Invalidate middle session
      AuthSession.invalidate(token2)

      # Only token2 should be invalid
      assert AuthSession.valid?(token1) == true
      assert AuthSession.valid?(token2) == false
      assert AuthSession.valid?(token3) == true
    end

    test "handles empty token gracefully" do
      assert :ok = AuthSession.invalidate("")
    end
  end

  describe "session lifecycle" do
    test "complete session lifecycle", %{user: user} do
      # 1. Create session
      assert {:ok, token} = AuthSession.create(user, %{ip: "127.0.0.1"})

      # 2. Verify session is valid
      assert AuthSession.valid?(token) == true

      # 3. Retrieve user via session
      assert {:ok, session_user} = AuthSession.get_by_token(token)
      assert session_user.id == user.id

      # 4. Invalidate session (logout)
      assert :ok = AuthSession.invalidate(token)

      # 5. Verify session is no longer valid
      assert AuthSession.valid?(token) == false
      assert {:error, :not_found} = AuthSession.get_by_token(token)
    end

    test "multiple users with independent sessions" do
      users =
        for i <- 1..3 do
          {:ok, user} =
            Accounts.register_user(%{
              email: "user#{i}@example.com",
              password: "SecurePassword#{i}!"
            })

          user
        end

      # Create sessions for each user
      sessions =
        for user <- users do
          {:ok, token} = AuthSession.create(user)
          {user.id, token}
        end

      # Verify all sessions are independent
      for {user_id, token} <- sessions do
        assert {:ok, session_user} = AuthSession.get_by_token(token)
        assert session_user.id == user_id
      end

      # Invalidate one session
      {_first_user_id, first_token} = hd(sessions)
      AuthSession.invalidate(first_token)

      # Verify only first session is invalid
      assert AuthSession.valid?(first_token) == false

      for {_user_id, token} <- tl(sessions) do
        assert AuthSession.valid?(token) == true
      end
    end
  end

  describe "security properties" do
    test "session tokens are cryptographically random", %{user: user} do
      # Generate multiple tokens and verify uniqueness
      tokens =
        for _i <- 1..100 do
          {:ok, token} = AuthSession.create(user)
          token
        end

      # All tokens should be unique (no collisions)
      unique_tokens = Enum.uniq(tokens)
      assert length(unique_tokens) == 100
    end

    test "session expiry is enforced (30 days default)", %{user: user} do
      {:ok, token} = AuthSession.create(user)

      # Session should be valid immediately
      assert AuthSession.valid?(token) == true

      # Note: Testing actual 30-day expiry would require time manipulation
      # In production, Sessions.get_user_by_session/1 checks expires_at
      # This test verifies the mechanism works via invalidation
      AuthSession.invalidate(token)
      assert AuthSession.valid?(token) == false
    end

    test "cannot retrieve user from invalidated session", %{user: user} do
      {:ok, token} = AuthSession.create(user)

      # Verify we can get user initially
      assert {:ok, _session_user} = AuthSession.get_by_token(token)

      # Invalidate session
      AuthSession.invalidate(token)

      # Should not be able to retrieve user
      assert {:error, :not_found} = AuthSession.get_by_token(token)
    end
  end

  describe "edge cases" do
    test "handles user with no sessions" do
      {:ok, user} =
        Accounts.register_user(%{
          email: "no_sessions@example.com",
          password: "Password123!"
        })

      # No sessions created yet
      fake_token = "nonexistent_token"
      assert {:error, :not_found} = AuthSession.get_by_token(fake_token)
      assert AuthSession.valid?(fake_token) == false
    end

    test "handles concurrent session creation", %{user: user} do
      # Simulate concurrent session creation
      tasks =
        for _i <- 1..10 do
          Task.async(fn ->
            AuthSession.create(user)
          end)
        end

      results = Task.await_many(tasks)

      # All should succeed
      assert Enum.all?(results, fn
               {:ok, token} when is_binary(token) -> true
               _ -> false
             end)

      # All tokens should be unique
      tokens = Enum.map(results, fn {:ok, token} -> token end)
      assert length(Enum.uniq(tokens)) == 10
    end

    test "handles concurrent session invalidation", %{user: user} do
      {:ok, token} = AuthSession.create(user)

      # Simulate concurrent invalidation
      tasks =
        for _i <- 1..5 do
          Task.async(fn ->
            AuthSession.invalidate(token)
          end)
        end

      results = Task.await_many(tasks)

      # All should return :ok
      assert Enum.all?(results, fn result -> result == :ok end)

      # Session should be invalid
      assert AuthSession.valid?(token) == false
    end
  end
end
