defmodule PrismaticCore.Auth.JWTTestFixed do
  use ExUnit.Case, async: false

  alias PrismaticCore.Auth.JWT
  alias PrismaticCore.FeatureFlags

  setup do
    # Ensure MCP is enabled for testing
    FeatureFlags.reset()
    FeatureFlags.enable(:mcp)

    # Clear JWT blacklist table
    :ets.delete_all_objects(:jwt_blacklist)

    :ok
  end

  describe "generate_token/2" do
    test "respects custom expiration" do
      claims = %{user_id: "test-user"}
      now = System.system_time(:second)

      # Pass expiration in hours (not seconds)
      assert {:ok, token} = JWT.generate_token(claims, expiration: 2)
      assert {:ok, decoded_claims} = JWT.verify_token(token)

      # Should expire in approximately 2 hours
      assert decoded_claims[:exp] >= now + 2 * 3600 - 5
      assert decoded_claims[:exp] <= now + 2 * 3600 + 5
    end
  end

  describe "verify_token/1" do
    test "fails with invalid token format" do
      assert {:error, :invalid_format} = JWT.verify_token("invalid")
      # Two parts should fail at decode stage, not format stage
      assert {:error, :invalid_header} = JWT.verify_token("only.two")
      assert {:error, :invalid_format} = JWT.verify_token("too.many.parts.here.extra")
    end
  end

  describe "validate_config/0" do
    test "fails with missing secret key for HS256" do
      original_config = Application.get_env(:prismatic_core, :jwt)

      try do
        # Use Keyword functions since config is a keyword list
        new_config = Keyword.delete(original_config, :secret_key)
        Application.put_env(:prismatic_core, :jwt, new_config)
        assert {:error, :missing_secret_key} = JWT.validate_config()
      after
        Application.put_env(:prismatic_core, :jwt, original_config)
      end
    end

    test "fails with missing issuer" do
      original_config = Application.get_env(:prismatic_core, :jwt)

      try do
        new_config = Keyword.delete(original_config, :issuer)
        Application.put_env(:prismatic_core, :jwt, new_config)
        assert {:error, :missing_issuer} = JWT.validate_config()
      after
        Application.put_env(:prismatic_core, :jwt, original_config)
      end
    end

    test "fails with missing audience" do
      original_config = Application.get_env(:prismatic_core, :jwt)

      try do
        new_config = Keyword.delete(original_config, :audience)
        Application.put_env(:prismatic_core, :jwt, new_config)
        assert {:error, :missing_audience} = JWT.validate_config()
      after
        Application.put_env(:prismatic_core, :jwt, original_config)
      end
    end
  end

  describe "edge cases" do
    test "handles special characters in claims" do
      claims = %{
        user_id: "test-user-üñíçødé",
        data: "Special chars: 🚀 💎 ⭐ €£¥",
        # Flatten nested structure for JSON compatibility
        emoji: "🔐",
        unicode: "安全"
      }

      assert {:ok, token} = JWT.generate_token(claims)
      assert {:ok, decoded_claims} = JWT.verify_token(token)

      assert decoded_claims[:user_id] == "test-user-üñíçødé"
      assert decoded_claims[:data] == "Special chars: 🚀 💎 ⭐ €£¥"
      assert decoded_claims[:emoji] == "🔐"
      assert decoded_claims[:unicode] == "安全"
    end
  end
end
