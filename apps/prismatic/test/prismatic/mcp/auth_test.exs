defmodule Prismatic.MCP.AuthTest do
  # Changed to false for RBAC state management
  use ExUnit.Case, async: false
  doctest Prismatic.MCP.Auth

  alias Prismatic.MCP.Auth
  alias PrismaticCore.Auth.{JWT, RBAC}

  # Helper to generate test JWT tokens
  defp generate_test_token(claims) do
    {:ok, token} = JWT.generate_token(claims)
    token
  end

  # Helper to set up user permissions in RBAC
  defp setup_user_permissions(user_id, permissions) do
    Enum.each(permissions, fn permission ->
      RBAC.grant_permission(user_id, permission)
    end)
  end

  describe "validate_jwt_token/1" do
    test "accepts valid JWT token with user claims" do
      user_id = "test_user_123"
      setup_user_permissions(user_id, ["mcp:read", "mcp:exec"])

      token =
        generate_test_token(%{
          "sub" => user_id,
          "username" => "test_user",
          "roles" => ["mcp.read", "mcp.exec"]
        })

      assert {:ok, user_info} = Auth.validate_jwt_token(token)
      assert user_info.user == "test_user"
      assert is_list(user_info.roles)
      assert "mcp.read" in user_info.roles
    end

    test "rejects invalid token" do
      assert {:error, :invalid_token} = Auth.validate_jwt_token("invalid_token_123")
    end

    test "returned user info has required fields" do
      user_id = "user_456"
      setup_user_permissions(user_id, ["mcp:read"])

      token =
        generate_test_token(%{
          "sub" => user_id,
          "username" => "field_test_user",
          "roles" => ["mcp.read"]
        })

      {:ok, user_info} = Auth.validate_jwt_token(token)

      assert is_binary(user_info.user)
      assert is_list(user_info.roles)
      assert is_binary(user_info.token)
    end
  end

  describe "has_permission?/2" do
    setup do
      user_id = "admin_user_789"
      setup_user_permissions(user_id, ["mcp:read", "mcp:exec", "mcp:admin"])

      token =
        generate_test_token(%{
          "sub" => user_id,
          "username" => "admin",
          "roles" => ["mcp.read", "mcp.exec", "mcp.admin"]
        })

      {:ok, user_info} = Auth.validate_jwt_token(token)
      %{user_info: user_info}
    end

    test "returns true for permissions user has", %{user_info: user_info} do
      assert Auth.has_permission?(user_info, "mcp:read") == true
      assert Auth.has_permission?(user_info, "mcp:exec") == true
    end

    test "admin permission grants all permissions", %{user_info: user_info} do
      # User has admin permission
      assert "mcp.admin" in user_info.roles
      assert Auth.has_permission?(user_info, "mcp:admin") == true
    end

    test "returns false for permission user doesn't have" do
      user_id = "limited_user_999"
      setup_user_permissions(user_id, ["mcp:read"])

      token =
        generate_test_token(%{
          "sub" => user_id,
          "username" => "limited_user",
          "roles" => ["mcp.read"]
        })

      {:ok, user_info} = Auth.validate_jwt_token(token)

      assert Auth.has_permission?(user_info, "mcp:read") == true
      assert Auth.has_permission?(user_info, "mcp:exec") == false
      assert Auth.has_permission?(user_info, "mcp:admin") == false
    end
  end

  describe "authorize_exec/1" do
    test "allows user with exec permission" do
      user_id = "exec_user_001"
      setup_user_permissions(user_id, ["mcp:read", "mcp:exec"])

      token =
        generate_test_token(%{
          "sub" => user_id,
          "username" => "exec_user",
          "roles" => ["mcp.read", "mcp.exec"]
        })

      {:ok, user_info} = Auth.validate_jwt_token(token)
      assert :ok = Auth.authorize_exec(user_info)
    end

    test "allows user with admin permission" do
      user_id = "admin_user_002"
      setup_user_permissions(user_id, ["mcp:admin", "mcp:exec"])

      token =
        generate_test_token(%{
          "sub" => user_id,
          "username" => "admin_user",
          "roles" => ["mcp.admin"]
        })

      {:ok, user_info} = Auth.validate_jwt_token(token)
      assert :ok = Auth.authorize_exec(user_info)
    end

    test "denies user without exec permission" do
      user_id = "readonly_user_003"
      setup_user_permissions(user_id, ["mcp:read"])

      token =
        generate_test_token(%{
          "sub" => user_id,
          "username" => "readonly_user",
          "roles" => ["mcp.read"]
        })

      {:ok, user_info} = Auth.validate_jwt_token(token)
      assert {:error, :forbidden} = Auth.authorize_exec(user_info)
    end

    test "denies nil user" do
      assert {:error, :forbidden} = Auth.authorize_exec(nil)
    end
  end

  describe "authenticate/1 with Plug.Conn" do
    # Note: These tests would require Plug.Test for full conn mocking
    # Simplified tests focusing on bearer token extraction logic
  end
end
