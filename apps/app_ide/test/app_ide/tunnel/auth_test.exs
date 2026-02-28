defmodule AppIde.Tunnel.AuthTest do
  use ExUnit.Case, async: false

  alias AppIde.Tunnel.Auth

  # Use a consistent test secret
  @test_secret "test_secret_key_for_unit_testing_only_not_production"

  setup do
    # Set test secret
    prev = Application.get_env(:app_ide, :tunnel_auth_secret)
    Application.put_env(:app_ide, :tunnel_auth_secret, @test_secret)

    on_exit(fn ->
      if prev do
        Application.put_env(:app_ide, :tunnel_auth_secret, prev)
      else
        Application.delete_env(:app_ide, :tunnel_auth_secret)
      end

      # Clean up revocation table
      try do
        :ets.delete_all_objects(:app_ide_token_revocations)
      rescue
        ArgumentError -> :ok
      end
    end)

    :ok
  end

  describe "generate_token/2" do
    test "generates a valid token string" do
      assert {:ok, token} = Auth.generate_token("session_123")
      assert is_binary(token)
      assert String.starts_with?(token, "aide_")
      assert String.contains?(token, ".")
    end

    test "generates different tokens for different sessions" do
      {:ok, token1} = Auth.generate_token("session_1")
      {:ok, token2} = Auth.generate_token("session_2")
      assert token1 != token2
    end

    test "respects custom TTL" do
      {:ok, token} = Auth.generate_token("session_ttl", ttl_seconds: 60)
      assert {:ok, claims} = Auth.validate_token(token)
      assert claims["exp"] - claims["iat"] == 60
    end

    test "includes metadata in token" do
      {:ok, token} = Auth.generate_token("session_meta", metadata: %{"role" => "admin"})
      assert {:ok, claims} = Auth.validate_token(token)
      assert claims["meta"]["role"] == "admin"
    end

    test "returns error when no secret configured" do
      Application.delete_env(:app_ide, :tunnel_auth_secret)

      # Also ensure no endpoint secret fallback
      prev_endpoint = Application.get_env(:app_ide, AppIdeWeb.Endpoint)

      Application.put_env(
        :app_ide,
        AppIdeWeb.Endpoint,
        Keyword.delete(prev_endpoint || [], :secret_key_base)
      )

      result = Auth.generate_token("session_no_secret")

      # Restore
      if prev_endpoint do
        Application.put_env(:app_ide, AppIdeWeb.Endpoint, prev_endpoint)
      end

      Application.put_env(:app_ide, :tunnel_auth_secret, @test_secret)

      assert {:error, msg} = result
      assert msg =~ "secret not configured"
    end
  end

  describe "validate_token/1" do
    test "validates a correctly signed token" do
      {:ok, token} = Auth.generate_token("session_valid")
      assert {:ok, claims} = Auth.validate_token(token)
      assert claims["sid"] == "session_valid"
    end

    test "rejects tampered token" do
      {:ok, token} = Auth.generate_token("session_tamper")
      # Corrupt the signature by flipping the last character
      [payload_part, sig_part] = String.split(token, ".")
      corrupted_sig = String.slice(sig_part, 0..-2//1) <> "X"
      tampered = payload_part <> "." <> corrupted_sig
      assert {:error, :invalid_signature} = Auth.validate_token(tampered)
    end

    test "rejects expired token" do
      {:ok, token} = Auth.generate_token("session_expired", ttl_seconds: -1)
      assert {:error, :token_expired} = Auth.validate_token(token)
    end

    test "rejects invalid format" do
      assert {:error, :invalid_format} = Auth.validate_token("not_a_valid_token")
    end

    test "rejects revoked token" do
      {:ok, token} = Auth.generate_token("session_revoke")
      Auth.revoke_token(token)
      assert {:error, :token_revoked} = Auth.validate_token(token)
    end
  end

  describe "revoke_token/1" do
    test "revokes a token" do
      {:ok, token} = Auth.generate_token("session_to_revoke")

      # Starts as valid
      assert {:ok, _} = Auth.validate_token(token)

      # Revoke
      assert :ok = Auth.revoke_token(token)

      # Now invalid
      assert {:error, :token_revoked} = Auth.validate_token(token)
    end
  end

  describe "revoked?/1" do
    test "returns false for non-revoked token" do
      {:ok, token} = Auth.generate_token("session_check")
      refute Auth.revoked?(token)
    end

    test "returns true for revoked token" do
      {:ok, token} = Auth.generate_token("session_revoked_check")
      Auth.revoke_token(token)
      assert Auth.revoked?(token)
    end
  end

  describe "session_from_token/1" do
    test "extracts session ID from valid token" do
      {:ok, token} = Auth.generate_token("session_extract")
      assert {:ok, "session_extract"} = Auth.session_from_token(token)
    end

    test "returns error for invalid token" do
      assert {:error, _} = Auth.session_from_token("bad_token")
    end
  end

  describe "generate_api_key/2" do
    test "generates an API key with metadata" do
      assert {:ok, api_key} = Auth.generate_api_key("test-automation")

      assert is_binary(api_key.key_id)
      assert api_key.name == "test-automation"
      assert is_binary(api_key.token)
      assert %DateTime{} = api_key.expires_at

      # Token should be valid
      assert {:ok, claims} = Auth.validate_token(api_key.token)
      assert String.starts_with?(claims["sid"], "api:")
    end

    test "respects custom TTL for API keys" do
      {:ok, api_key} = Auth.generate_api_key("short-lived", ttl_seconds: 3600)

      {:ok, claims} = Auth.validate_token(api_key.token)
      assert claims["exp"] - claims["iat"] == 3600
    end
  end

  describe "cleanup_revocations/0" do
    test "returns count of cleaned entries" do
      count = Auth.cleanup_revocations()
      assert is_integer(count)
      assert count >= 0
    end
  end
end
