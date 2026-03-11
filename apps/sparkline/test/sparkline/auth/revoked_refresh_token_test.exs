defmodule Sparkline.Auth.RevokedRefreshTokenTest do
  use Sparkline.DataCase, async: true

  alias Sparkline.Auth.RevokedRefreshToken

  describe "revoked?/1" do
    test "returns false for a token that has not been revoked" do
      refute RevokedRefreshToken.revoked?("not-revoked-token-abc123")
    end

    test "returns true for a token that has been revoked" do
      user = insert_user()
      token = "revoked-token-#{System.unique_integer()}"
      expires_at = DateTime.add(DateTime.utc_now(), 7, :day)

      {:ok, _} = RevokedRefreshToken.revoke(token, user.id, expires_at)

      assert RevokedRefreshToken.revoked?(token)
    end

    test "different tokens have independent revocation status" do
      user = insert_user()
      token_a = "token-a-#{System.unique_integer()}"
      token_b = "token-b-#{System.unique_integer()}"
      expires_at = DateTime.add(DateTime.utc_now(), 7, :day)

      {:ok, _} = RevokedRefreshToken.revoke(token_a, user.id, expires_at)

      assert RevokedRefreshToken.revoked?(token_a)
      refute RevokedRefreshToken.revoked?(token_b)
    end
  end

  describe "revoke/3" do
    test "creates a revocation entry" do
      user = insert_user()
      token = "revoke-test-#{System.unique_integer()}"
      expires_at = DateTime.add(DateTime.utc_now(), 7, :day)

      assert {:ok, revoked} = RevokedRefreshToken.revoke(token, user.id, expires_at)
      assert revoked.user_id == user.id
      assert revoked.expires_at == expires_at
      assert revoked.revoked_at != nil
    end

    test "is idempotent - revoking same token twice does not error" do
      user = insert_user()
      token = "idempotent-test-#{System.unique_integer()}"
      expires_at = DateTime.add(DateTime.utc_now(), 7, :day)

      assert {:ok, _} = RevokedRefreshToken.revoke(token, user.id, expires_at)
      assert {:ok, _} = RevokedRefreshToken.revoke(token, user.id, expires_at)
    end
  end

  describe "cleanup_expired/0" do
    test "removes entries with expired timestamps" do
      user = insert_user()
      expired_token = "expired-#{System.unique_integer()}"
      valid_token = "valid-#{System.unique_integer()}"

      # Create an expired entry (in the past)
      past = DateTime.add(DateTime.utc_now(), -1, :day)
      {:ok, _} = RevokedRefreshToken.revoke(expired_token, user.id, past)

      # Create a still-valid entry (in the future)
      future = DateTime.add(DateTime.utc_now(), 7, :day)
      {:ok, _} = RevokedRefreshToken.revoke(valid_token, user.id, future)

      # Cleanup should remove the expired one
      {count, _} = RevokedRefreshToken.cleanup_expired()
      assert count >= 1

      # Expired token should no longer be in the table
      refute RevokedRefreshToken.revoked?(expired_token)
      # Valid token should still be revoked
      assert RevokedRefreshToken.revoked?(valid_token)
    end
  end

  describe "revoke_all_for_user/1" do
    test "removes all revocation entries for a specific user" do
      user = insert_user()
      token1 = "user-token-1-#{System.unique_integer()}"
      token2 = "user-token-2-#{System.unique_integer()}"
      expires_at = DateTime.add(DateTime.utc_now(), 7, :day)

      {:ok, _} = RevokedRefreshToken.revoke(token1, user.id, expires_at)
      {:ok, _} = RevokedRefreshToken.revoke(token2, user.id, expires_at)

      assert RevokedRefreshToken.revoked?(token1)
      assert RevokedRefreshToken.revoked?(token2)

      {count, _} = RevokedRefreshToken.revoke_all_for_user(user.id)
      assert count == 2

      refute RevokedRefreshToken.revoked?(token1)
      refute RevokedRefreshToken.revoked?(token2)
    end
  end

  # Helper to create a test user
  defp insert_user do
    {:ok, user} =
      Sparkline.Auth.register_user(%{
        email: "test-#{System.unique_integer()}@example.com",
        password: "ValidPassword123!",
        password_confirmation: "ValidPassword123!"
      })

    user
  end
end
