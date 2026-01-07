defmodule Sparkline.Auth.TokenSafetyTest do
  @moduledoc """
  Tests for token type safety to prevent token confusion attacks.

  Verifies that:
  1. Access tokens cannot be used as refresh tokens
  2. Refresh tokens have proper "typ" claim
  3. Token type validation is enforced
  """

  use Sparkline.DataCase

  alias Sparkline.Auth.Guardian
  alias Sparkline.AuthFixtures

  describe "token type safety" do
    setup do
      # Use both timestamp and random UUID for uniqueness
      unique_id = "#{System.unique_integer([:positive, :monotonic])}_#{Ecto.UUID.generate()}"

      user =
        AuthFixtures.user_fixture(%{
          email: "test_#{unique_id}@example.com",
          confirmed_at: NaiveDateTime.utc_now() |> NaiveDateTime.truncate(:second)
        })

      {:ok, user: user}
    end

    test "refresh tokens include typ claim", %{user: user} do
      {:ok, _access_token, refresh_token} = Guardian.generate_tokens(user)

      # Decode and verify the refresh token has the typ claim
      {:ok, claims} = Guardian.decode_and_verify(refresh_token)
      assert claims["typ"] == "refresh"
    end

    test "access tokens do not include typ=refresh claim", %{user: user} do
      {:ok, access_token, _refresh_token} = Guardian.generate_tokens(user)

      # Decode and verify the access token does NOT have typ=refresh
      {:ok, claims} = Guardian.decode_and_verify(access_token)
      assert claims["typ"] != "refresh"
    end

    test "access token cannot be used as refresh token", %{user: user} do
      {:ok, access_token, _refresh_token} = Guardian.generate_tokens(user)

      # Try to use access token as refresh token - should fail
      result = Guardian.refresh_access_token(access_token)
      assert {:error, :invalid_token} = result
    end

    test "valid refresh token can be used to refresh", %{user: user} do
      {:ok, _access_token, refresh_token} = Guardian.generate_tokens(user)

      # Valid refresh token should work
      {:ok, new_access_token, new_refresh_token} = Guardian.refresh_access_token(refresh_token)
      assert is_binary(new_access_token)
      assert is_binary(new_refresh_token)
      assert new_access_token != refresh_token
      assert new_refresh_token != refresh_token
    end

    test "refresh token explicitly marked as refresh with typ claim works", %{user: user} do
      # Create a token with the typ claim set to refresh (new format)
      {:ok, valid_refresh, _claims} =
        Guardian.encode_and_sign(user, %{"typ" => "refresh"},
          token_type: "refresh",
          ttl: {7, :day}
        )

      # Should work since it has typ=refresh
      {:ok, new_access, new_refresh} = Guardian.refresh_access_token(valid_refresh)
      assert is_binary(new_access)
      assert is_binary(new_refresh)
    end

    test "token without typ=refresh claim is rejected as refresh token", %{user: user} do
      # Create a token without the typ claim (simulating access token or old token)
      {:ok, token_without_typ, _claims} =
        Guardian.encode_and_sign(user, %{}, token_type: "refresh", ttl: {7, :day})

      # Should be rejected because it lacks typ=refresh
      result = Guardian.refresh_access_token(token_without_typ)
      assert {:error, :invalid_token} = result
    end
  end
end
