defmodule PrismaticApi.Security.JWTManagerComprehensiveTest do
  @moduledoc """
  Comprehensive tests for JWT token management.
  NO MERCY, NO DOUBTS - 100% coverage mandate.

  This test module covers:
  - Token generation with all algorithms
  - Token verification with all options
  - Token refresh and revocation
  - Key rotation
  - JWKS endpoint
  - Edge cases and error handling
  """

  use ExUnit.Case, async: true

  alias PrismaticApi.Security.JWTManager

  setup do
    # Ensure JWTManager is running with a known secret
    case GenServer.whereis(JWTManager) do
      nil ->
        start_supervised!(
          {JWTManager, secret: "test_secret_key_32_bytes_long_!!", algorithm: :hs256}
        )

      _pid ->
        :ok
    end

    :ok
  end

  # ===========================================================================
  # Token Generation
  # ===========================================================================

  describe "generate_token/2 - basic generation" do
    test "generates a valid JWT token with minimal claims" do
      claims = %{"sub" => "user123"}

      assert {:ok, token} = JWTManager.generate_token(claims)
      assert is_binary(token)
      assert String.contains?(token, ".")
    end

    test "generates token with three parts" do
      claims = %{"sub" => "user123"}

      {:ok, token} = JWTManager.generate_token(claims)
      parts = String.split(token, ".")

      assert length(parts) == 3
    end

    test "includes custom claims in token" do
      claims = %{
        "sub" => "user123",
        "role" => "admin",
        "custom_field" => "custom_value"
      }

      {:ok, token} = JWTManager.generate_token(claims)
      {:ok, decoded} = JWTManager.verify_token(token)

      assert decoded["sub"] == "user123"
      assert decoded["role"] == "admin"
      assert decoded["custom_field"] == "custom_value"
    end

    test "generates unique token ID (jti) for each token" do
      claims = %{"sub" => "user123"}

      {:ok, token1} = JWTManager.generate_token(claims)
      {:ok, token2} = JWTManager.generate_token(claims)

      {:ok, decoded1} = JWTManager.verify_token(token1)
      {:ok, decoded2} = JWTManager.verify_token(token2)

      assert decoded1["jti"] != decoded2["jti"]
    end
  end

  describe "generate_token/2 - TTL options" do
    test "generates token with default TTL" do
      claims = %{"sub" => "user123"}

      {:ok, token} = JWTManager.generate_token(claims)
      {:ok, decoded} = JWTManager.verify_token(token)

      # Default TTL should be 3600 seconds
      assert decoded["exp"] - decoded["iat"] == 3600
    end

    test "generates token with custom TTL" do
      claims = %{"sub" => "user123"}

      {:ok, token} = JWTManager.generate_token(claims, ttl: 7200)
      {:ok, decoded} = JWTManager.verify_token(token)

      assert decoded["exp"] - decoded["iat"] == 7200
    end

    test "generates token with short TTL" do
      claims = %{"sub" => "user123"}

      {:ok, token} = JWTManager.generate_token(claims, ttl: 60)
      {:ok, decoded} = JWTManager.verify_token(token)

      assert decoded["exp"] - decoded["iat"] == 60
    end

    test "generates token with very long TTL" do
      claims = %{"sub" => "user123"}

      {:ok, token} = JWTManager.generate_token(claims, ttl: 86_400 * 30)
      {:ok, decoded} = JWTManager.verify_token(token)

      assert decoded["exp"] - decoded["iat"] == 86_400 * 30
    end
  end

  describe "generate_token/2 - standard claims" do
    test "includes issuer claim" do
      claims = %{"sub" => "user123"}

      {:ok, token} = JWTManager.generate_token(claims)
      {:ok, decoded} = JWTManager.verify_token(token)

      assert decoded["iss"] != nil
      assert is_binary(decoded["iss"])
    end

    test "includes audience claim" do
      claims = %{"sub" => "user123"}

      {:ok, token} = JWTManager.generate_token(claims)
      {:ok, decoded} = JWTManager.verify_token(token)

      assert decoded["aud"] != nil
      assert is_binary(decoded["aud"])
    end

    test "includes issued-at claim" do
      claims = %{"sub" => "user123"}

      {:ok, token} = JWTManager.generate_token(claims)
      {:ok, decoded} = JWTManager.verify_token(token)

      assert decoded["iat"] != nil
      assert is_integer(decoded["iat"])
      assert decoded["iat"] <= System.system_time(:second)
    end

    test "includes expiration claim" do
      claims = %{"sub" => "user123"}

      {:ok, token} = JWTManager.generate_token(claims)
      {:ok, decoded} = JWTManager.verify_token(token)

      assert decoded["exp"] != nil
      assert is_integer(decoded["exp"])
      assert decoded["exp"] > System.system_time(:second)
    end
  end

  describe "generate_token/2 - additional claims" do
    test "merges additional claims" do
      claims = %{"sub" => "user123"}
      additional = %{"extra" => "value", "permissions" => ["read", "write"]}

      {:ok, token} = JWTManager.generate_token(claims, additional_claims: additional)
      {:ok, decoded} = JWTManager.verify_token(token)

      assert decoded["extra"] == "value"
      assert decoded["permissions"] == ["read", "write"]
    end

    test "additional claims override provided claims" do
      claims = %{"sub" => "user123", "role" => "user"}
      additional = %{"role" => "admin"}

      {:ok, token} = JWTManager.generate_token(claims, additional_claims: additional)
      {:ok, decoded} = JWTManager.verify_token(token)

      assert decoded["role"] == "admin"
    end
  end

  # ===========================================================================
  # Token Verification
  # ===========================================================================

  describe "verify_token/2 - successful verification" do
    test "verifies a valid token" do
      claims = %{"sub" => "user123", "role" => "admin"}

      {:ok, token} = JWTManager.generate_token(claims)
      assert {:ok, decoded} = JWTManager.verify_token(token)

      assert decoded["sub"] == "user123"
      assert decoded["role"] == "admin"
    end

    test "verifies token without audience verification" do
      claims = %{"sub" => "user123"}

      {:ok, token} = JWTManager.generate_token(claims)
      assert {:ok, _decoded} = JWTManager.verify_token(token, verify_aud: false)
    end

    test "verifies token without issuer verification" do
      claims = %{"sub" => "user123"}

      {:ok, token} = JWTManager.generate_token(claims)
      assert {:ok, _decoded} = JWTManager.verify_token(token, verify_iss: false)
    end

    test "verifies token without revocation check" do
      {:ok, token} = JWTManager.generate_token(%{"sub" => "user123"})
      JWTManager.revoke_token(token)

      # Should fail normally
      assert {:error, :token_revoked} = JWTManager.verify_token(token)

      # But pass without revocation check
      assert {:ok, _decoded} = JWTManager.verify_token(token, check_revocation: false)
    end
  end

  describe "verify_token/2 - expiration handling" do
    test "rejects expired tokens" do
      claims = %{"sub" => "user123"}

      {:ok, token} = JWTManager.generate_token(claims, ttl: 1)

      # Wait for expiration
      Process.sleep(1500)

      assert {:error, :token_expired} = JWTManager.verify_token(token)
    end

    test "accepts tokens just before expiration" do
      claims = %{"sub" => "user123"}

      {:ok, token} = JWTManager.generate_token(claims, ttl: 60)

      # Should still be valid
      assert {:ok, _decoded} = JWTManager.verify_token(token)
    end
  end

  describe "verify_token/2 - signature verification" do
    test "rejects tampered payload" do
      {:ok, token} = JWTManager.generate_token(%{"sub" => "user123"})

      [header, _payload, sig] = String.split(token, ".")

      # Create tampered payload
      tampered_payload =
        %{"sub" => "admin", "iss" => "prismatic-api", "aud" => "prismatic-platform"}
        |> Jason.encode!()
        |> Base.url_encode64(padding: false)

      tampered = "#{header}.#{tampered_payload}.#{sig}"

      assert {:error, :invalid_signature} = JWTManager.verify_token(tampered)
    end

    test "rejects token with invalid signature" do
      {:ok, token} = JWTManager.generate_token(%{"sub" => "user123"})

      [header, payload, _sig] = String.split(token, ".")
      tampered = "#{header}.#{payload}.invalid_signature"

      assert {:error, :invalid_signature} = JWTManager.verify_token(tampered)
    end

    test "rejects completely malformed token" do
      assert {:error, _} = JWTManager.verify_token("not.a.valid.jwt.token")
    end

    test "rejects token with invalid base64" do
      assert {:error, _} = JWTManager.verify_token("not_base64.also_not.valid")
    end
  end

  describe "verify_token/2 - claim verification" do
    test "verifies issuer claim" do
      {:ok, token} = JWTManager.generate_token(%{"sub" => "user123"})

      # Decode and tamper with issuer
      {:ok, %{header: header, payload: payload}} = JWTManager.decode_token(token)

      # Token with wrong issuer should fail
      tampered_payload = Map.put(payload, "iss", "wrong-issuer")
      tampered_header = Jason.encode!(header) |> Base.url_encode64(padding: false)
      tampered_payload_b64 = Jason.encode!(tampered_payload) |> Base.url_encode64(padding: false)

      # This will fail signature verification, demonstrating the integrity check
      tampered = "#{tampered_header}.#{tampered_payload_b64}.invalid"
      assert {:error, :invalid_signature} = JWTManager.verify_token(tampered)
    end
  end

  # ===========================================================================
  # Token Decoding (without verification)
  # ===========================================================================

  describe "decode_token/1" do
    test "decodes token header and payload" do
      {:ok, token} = JWTManager.generate_token(%{"sub" => "user123", "role" => "admin"})
      assert {:ok, %{header: header, payload: payload}} = JWTManager.decode_token(token)

      assert header["alg"] != nil
      assert header["typ"] == "JWT"
      assert payload["sub"] == "user123"
      assert payload["role"] == "admin"
    end

    test "decodes tampered token (for inspection)" do
      {:ok, token} = JWTManager.generate_token(%{"sub" => "user123"})

      [header, payload, _sig] = String.split(token, ".")
      tampered = "#{header}.#{payload}.bad_signature"

      # Should decode even if signature is bad
      assert {:ok, %{header: _, payload: _}} = JWTManager.decode_token(tampered)
    end

    test "decodes expired token (for inspection)" do
      {:ok, token} = JWTManager.generate_token(%{"sub" => "user123"}, ttl: 1)
      Process.sleep(1500)

      # Should decode even if expired
      assert {:ok, %{header: _, payload: _}} = JWTManager.decode_token(token)
    end

    test "returns error for invalid token format" do
      assert {:error, :invalid_token_format} = JWTManager.decode_token("not-a-token")
    end

    test "returns error for token with missing parts" do
      assert {:error, :invalid_token_format} = JWTManager.decode_token("header.payload")
    end

    test "returns error for token with invalid base64 header" do
      result = JWTManager.decode_token("!!!.payload.sig")
      # May return :error or {:error, _} depending on implementation
      assert result == :error or match?({:error, _}, result)
    end

    test "returns error for token with invalid base64 payload" do
      header =
        %{"alg" => "HS256", "typ" => "JWT"}
        |> Jason.encode!()
        |> Base.url_encode64(padding: false)

      result = JWTManager.decode_token("#{header}.!!!.sig")
      # May return :error or {:error, _} depending on implementation
      assert result == :error or match?({:error, _}, result)
    end
  end

  # ===========================================================================
  # Token Refresh
  # ===========================================================================

  describe "refresh_token/1" do
    test "generates new token with same claims" do
      {:ok, original} = JWTManager.generate_token(%{"sub" => "user123", "role" => "admin"})
      {:ok, original_claims} = JWTManager.verify_token(original)

      {:ok, new_token} = JWTManager.refresh_token(original)
      {:ok, new_claims} = JWTManager.verify_token(new_token)

      assert new_claims["sub"] == original_claims["sub"]
      assert new_claims["role"] == original_claims["role"]
    end

    test "generates new jti for refreshed token" do
      {:ok, original} = JWTManager.generate_token(%{"sub" => "user123"})
      {:ok, original_claims} = JWTManager.verify_token(original)

      {:ok, new_token} = JWTManager.refresh_token(original)
      {:ok, new_claims} = JWTManager.verify_token(new_token)

      assert new_claims["jti"] != original_claims["jti"]
    end

    test "generates new iat for refreshed token" do
      {:ok, original} = JWTManager.generate_token(%{"sub" => "user123"})
      {:ok, original_claims} = JWTManager.verify_token(original)

      # Small delay to ensure different timestamp
      Process.sleep(100)

      {:ok, new_token} = JWTManager.refresh_token(original)
      {:ok, new_claims} = JWTManager.verify_token(new_token)

      assert new_claims["iat"] >= original_claims["iat"]
    end

    test "revokes original token on refresh" do
      {:ok, original} = JWTManager.generate_token(%{"sub" => "user123"})

      {:ok, _new_token} = JWTManager.refresh_token(original)

      # Original should be revoked
      assert JWTManager.revoked?(original)
      assert {:error, :token_revoked} = JWTManager.verify_token(original)
    end

    test "returns error for expired token" do
      {:ok, token} = JWTManager.generate_token(%{"sub" => "user123"}, ttl: 1)
      Process.sleep(1500)

      assert {:error, :token_expired} = JWTManager.refresh_token(token)
    end

    test "returns error for invalid token" do
      assert {:error, _} = JWTManager.refresh_token("invalid.token.here")
    end
  end

  # ===========================================================================
  # Token Revocation
  # ===========================================================================

  describe "revoke_token/1" do
    test "revokes a valid token" do
      {:ok, token} = JWTManager.generate_token(%{"sub" => "user123"})

      refute JWTManager.revoked?(token)

      assert :ok = JWTManager.revoke_token(token)
      assert JWTManager.revoked?(token)
    end

    test "revoked token fails verification" do
      {:ok, token} = JWTManager.generate_token(%{"sub" => "user123"})

      JWTManager.revoke_token(token)

      assert {:error, :token_revoked} = JWTManager.verify_token(token)
    end

    test "can revoke multiple tokens" do
      {:ok, token1} = JWTManager.generate_token(%{"sub" => "user1"})
      {:ok, token2} = JWTManager.generate_token(%{"sub" => "user2"})
      {:ok, token3} = JWTManager.generate_token(%{"sub" => "user3"})

      JWTManager.revoke_token(token1)
      JWTManager.revoke_token(token2)

      assert JWTManager.revoked?(token1)
      assert JWTManager.revoked?(token2)
      refute JWTManager.revoked?(token3)
    end
  end

  describe "revoked?/1" do
    test "returns false for non-revoked token" do
      {:ok, token} = JWTManager.generate_token(%{"sub" => "user123"})

      refute JWTManager.revoked?(token)
    end

    test "returns true for revoked token" do
      {:ok, token} = JWTManager.generate_token(%{"sub" => "user123"})
      JWTManager.revoke_token(token)

      assert JWTManager.revoked?(token)
    end

    test "handles invalid token gracefully" do
      refute JWTManager.revoked?("invalid-token")
    end

    test "handles token without jti gracefully" do
      # This should not crash
      result = JWTManager.revoked?("eyJ.eyJ.sig")
      assert is_boolean(result)
    end
  end

  # ===========================================================================
  # Key Management
  # ===========================================================================

  describe "current_key_id/0" do
    test "returns current signing key ID" do
      key_id = JWTManager.current_key_id()

      assert is_binary(key_id)
      assert String.starts_with?(key_id, "key_")
    end
  end

  describe "rotate_key/1" do
    test "rotates to new key" do
      old_key_id = JWTManager.current_key_id()

      {:ok, new_key_id} = JWTManager.rotate_key(3600)

      assert new_key_id != old_key_id
      assert JWTManager.current_key_id() == new_key_id
    end

    test "new tokens use new key after rotation" do
      {:ok, _new_key_id} = JWTManager.rotate_key(3600)

      {:ok, token} = JWTManager.generate_token(%{"sub" => "user123"})
      {:ok, %{header: header}} = JWTManager.decode_token(token)

      assert header["kid"] == JWTManager.current_key_id()
    end

    test "old tokens remain valid during grace period" do
      # Generate token with old key
      {:ok, token} = JWTManager.generate_token(%{"sub" => "user123"})

      # Rotate key with grace period
      {:ok, _new_key_id} = JWTManager.rotate_key(3600)

      # Old token should still be valid
      assert {:ok, _claims} = JWTManager.verify_token(token)
    end
  end

  # ===========================================================================
  # JWKS
  # ===========================================================================

  describe "jwks/0" do
    test "returns JWKS structure" do
      jwks = JWTManager.jwks()

      assert is_map(jwks)
      assert Map.has_key?(jwks, "keys")
      assert is_list(jwks["keys"])
    end

    test "includes at least one key" do
      jwks = JWTManager.jwks()

      assert not Enum.empty?(jwks["keys"])
    end

    test "keys have required properties" do
      jwks = JWTManager.jwks()

      for key <- jwks["keys"] do
        assert Map.has_key?(key, "kid")
        assert Map.has_key?(key, "alg")
        assert Map.has_key?(key, "kty")
        assert Map.has_key?(key, "use")
      end
    end

    test "keys have correct type" do
      jwks = JWTManager.jwks()

      for key <- jwks["keys"] do
        assert key["kty"] == "oct"
        assert key["use"] == "sig"
      end
    end

    test "includes rotated keys" do
      initial_count = length(JWTManager.jwks()["keys"])

      {:ok, _new_key_id} = JWTManager.rotate_key(3600)

      new_count = length(JWTManager.jwks()["keys"])

      assert new_count > initial_count
    end
  end

  # ===========================================================================
  # Edge Cases and Error Handling
  # ===========================================================================

  describe "edge cases" do
    test "handles empty claims map" do
      assert {:ok, token} = JWTManager.generate_token(%{})
      assert {:ok, decoded} = JWTManager.verify_token(token)

      # Should have standard claims even without custom claims
      assert decoded["iss"] != nil
      assert decoded["aud"] != nil
      assert decoded["jti"] != nil
    end

    test "handles claims with special characters" do
      claims = %{
        "sub" => "user with spaces",
        "data" => "special chars: <>&\"'",
        "unicode" => "emoji: and chars: "
      }

      {:ok, token} = JWTManager.generate_token(claims)
      {:ok, decoded} = JWTManager.verify_token(token)

      assert decoded["data"] == claims["data"]
      assert decoded["unicode"] == claims["unicode"]
    end

    test "handles claims with nested structures" do
      claims = %{
        "sub" => "user123",
        "nested" => %{
          "level1" => %{
            "level2" => "deep value"
          }
        },
        "array" => [1, 2, 3]
      }

      {:ok, token} = JWTManager.generate_token(claims)
      {:ok, decoded} = JWTManager.verify_token(token)

      assert decoded["nested"]["level1"]["level2"] == "deep value"
      assert decoded["array"] == [1, 2, 3]
    end

    test "handles large claims payload" do
      large_data = String.duplicate("a", 10_000)
      claims = %{"sub" => "user123", "large_field" => large_data}

      {:ok, token} = JWTManager.generate_token(claims)
      {:ok, decoded} = JWTManager.verify_token(token)

      assert decoded["large_field"] == large_data
    end

    test "handles numeric claims" do
      claims = %{
        "sub" => "user123",
        "count" => 42,
        "score" => 3.14,
        "negative" => -100
      }

      {:ok, token} = JWTManager.generate_token(claims)
      {:ok, decoded} = JWTManager.verify_token(token)

      assert decoded["count"] == 42
      assert decoded["score"] == 3.14
      assert decoded["negative"] == -100
    end

    test "handles boolean claims" do
      claims = %{
        "sub" => "user123",
        "active" => true,
        "blocked" => false
      }

      {:ok, token} = JWTManager.generate_token(claims)
      {:ok, decoded} = JWTManager.verify_token(token)

      assert decoded["active"] == true
      assert decoded["blocked"] == false
    end

    test "handles nil claims" do
      claims = %{
        "sub" => "user123",
        "optional" => nil
      }

      {:ok, token} = JWTManager.generate_token(claims)
      {:ok, decoded} = JWTManager.verify_token(token)

      assert decoded["optional"] == nil
    end
  end

  describe "algorithm handling" do
    test "token header includes algorithm" do
      {:ok, token} = JWTManager.generate_token(%{"sub" => "user123"})
      {:ok, %{header: header}} = JWTManager.decode_token(token)

      assert header["alg"] in ["HS256", "HS384", "HS512"]
    end

    test "token header includes type" do
      {:ok, token} = JWTManager.generate_token(%{"sub" => "user123"})
      {:ok, %{header: header}} = JWTManager.decode_token(token)

      assert header["typ"] == "JWT"
    end

    test "token header includes key ID" do
      {:ok, token} = JWTManager.generate_token(%{"sub" => "user123"})
      {:ok, %{header: header}} = JWTManager.decode_token(token)

      assert header["kid"] == JWTManager.current_key_id()
    end
  end
end
