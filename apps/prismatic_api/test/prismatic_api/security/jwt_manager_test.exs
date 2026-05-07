defmodule PrismaticApi.Security.JWTManagerTest do
  @moduledoc """
  Tests for JWT token management.
  """

  use ExUnit.Case, async: true

  alias PrismaticApi.Security.JWTManager

  setup do
    # Start the JWTManager if not running
    case GenServer.whereis(JWTManager) do
      nil ->
        start_supervised!({JWTManager, secret: "test_secret_key_for_testing"})

      _pid ->
        :ok
    end

    :ok
  end

  describe "generate_token/2" do
    test "generates a valid JWT token" do
      claims = %{"sub" => "user123", "role" => "admin"}

      assert {:ok, token} = JWTManager.generate_token(claims)
      assert is_binary(token)
      assert String.contains?(token, ".")
    end

    test "generates token with custom TTL" do
      claims = %{"sub" => "user123"}

      assert {:ok, token} = JWTManager.generate_token(claims, ttl: 7200)
      assert {:ok, decoded} = JWTManager.verify_token(token)
      assert decoded["exp"] - decoded["iat"] == 7200
    end

    test "includes standard claims" do
      claims = %{"sub" => "user123"}

      assert {:ok, token} = JWTManager.generate_token(claims)
      assert {:ok, decoded} = JWTManager.verify_token(token)

      assert decoded["sub"] == "user123"
      assert decoded["iss"] != nil
      assert decoded["aud"] != nil
      assert decoded["iat"] != nil
      assert decoded["exp"] != nil
      assert decoded["jti"] != nil
    end
  end

  describe "verify_token/2" do
    test "verifies a valid token" do
      claims = %{"sub" => "user123", "custom" => "value"}

      {:ok, token} = JWTManager.generate_token(claims)
      assert {:ok, decoded} = JWTManager.verify_token(token)

      assert decoded["sub"] == "user123"
      assert decoded["custom"] == "value"
    end

    test "rejects expired tokens" do
      claims = %{"sub" => "user123"}

      # Generate token with 1 second TTL
      {:ok, token} = JWTManager.generate_token(claims, ttl: 1)

      # Wait for expiration
      Process.sleep(1500)

      assert {:error, :token_expired} = JWTManager.verify_token(token)
    end

    test "rejects invalid tokens" do
      assert {:error, _} = JWTManager.verify_token("invalid.token.here")
    end

    test "rejects tampered tokens" do
      {:ok, token} = JWTManager.generate_token(%{"sub" => "user123"})

      # Tamper with the token
      [header, payload, _sig] = String.split(token, ".")
      tampered = "#{header}.#{payload}.invalid_signature"

      assert {:error, :invalid_signature} = JWTManager.verify_token(tampered)
    end
  end

  describe "refresh_token/1" do
    test "refreshes a valid token" do
      {:ok, original} = JWTManager.generate_token(%{"sub" => "user123"})
      {:ok, original_claims} = JWTManager.verify_token(original)

      assert {:ok, new_token} = JWTManager.refresh_token(original)
      assert new_token != original

      {:ok, new_claims} = JWTManager.verify_token(new_token)
      assert new_claims["sub"] == original_claims["sub"]
      assert new_claims["jti"] != original_claims["jti"]
    end

    test "revokes the old token on refresh" do
      {:ok, original} = JWTManager.generate_token(%{"sub" => "user123"})
      {:ok, _new_token} = JWTManager.refresh_token(original)

      # Old token should be revoked
      assert JWTManager.revoked?(original)
    end
  end

  describe "revoke_token/1" do
    test "revokes a token" do
      {:ok, token} = JWTManager.generate_token(%{"sub" => "user123"})

      refute JWTManager.revoked?(token)

      assert :ok = JWTManager.revoke_token(token)
      assert JWTManager.revoked?(token)
    end

    test "revoked tokens fail verification" do
      {:ok, token} = JWTManager.generate_token(%{"sub" => "user123"})
      JWTManager.revoke_token(token)

      assert {:error, :token_revoked} = JWTManager.verify_token(token)
    end
  end

  describe "decode_token/1" do
    test "decodes token without verification" do
      {:ok, token} = JWTManager.generate_token(%{"sub" => "user123"})
      assert {:ok, %{header: header, payload: payload}} = JWTManager.decode_token(token)

      assert header["alg"] != nil
      assert header["typ"] == "JWT"
      assert payload["sub"] == "user123"
    end

    test "decodes invalid tokens for inspection" do
      # Even tampered tokens can be decoded (just not verified)
      {:ok, token} = JWTManager.generate_token(%{"sub" => "user123"})
      [header, payload, _sig] = String.split(token, ".")
      tampered = "#{header}.#{payload}.bad_sig"

      assert {:ok, %{header: _, payload: _}} = JWTManager.decode_token(tampered)
    end
  end

  describe "current_key_id/0" do
    test "returns current signing key ID" do
      key_id = JWTManager.current_key_id()
      assert is_binary(key_id)
      assert String.starts_with?(key_id, "key_")
    end
  end

  describe "jwks/0" do
    test "returns JWKS with keys" do
      jwks = JWTManager.jwks()

      assert is_map(jwks)
      assert Map.has_key?(jwks, "keys")
      assert is_list(jwks["keys"])
      assert not Enum.empty?(jwks["keys"])

      [key | _] = jwks["keys"]
      assert Map.has_key?(key, "kid")
      assert Map.has_key?(key, "alg")
    end
  end
end
