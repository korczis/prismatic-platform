defmodule Prismatic.MCP.AuthTest do
  use ExUnit.Case, async: true

  alias Prismatic.MCP.Auth

  describe "validate_token/1" do
    test "accepts valid dev token" do
      assert {:ok, user_info} = Auth.validate_token("dev_token_change_me")
      assert user_info.user == "dev_user"
      assert is_list(user_info.roles)
      assert "mcp.read" in user_info.roles
    end

    test "rejects invalid token" do
      assert {:error, :invalid_token} = Auth.validate_token("invalid_token_123")
    end

    test "returned user info has required fields" do
      {:ok, user_info} = Auth.validate_token("dev_token_change_me")

      assert is_binary(user_info.user)
      assert is_list(user_info.roles)
      assert is_binary(user_info.token)
    end
  end

  describe "has_permission?/2" do
    setup do
      {:ok, user_info} = Auth.validate_token("dev_token_change_me")
      %{user_info: user_info}
    end

    test "returns true for permissions user has", %{user_info: user_info} do
      assert Auth.has_permission?(user_info, "mcp.read") == true
      assert Auth.has_permission?(user_info, "mcp.exec") == true
    end

    test "admin permission grants all permissions", %{user_info: user_info} do
      # Dev user has admin permission
      assert "mcp.admin" in user_info.roles
      assert Auth.has_permission?(user_info, "any.permission") == true
    end

    test "returns false for permission user doesn't have" do
      user_info = %{
        user: "limited_user",
        roles: ["mcp.read"],
        token: "test"
      }

      assert Auth.has_permission?(user_info, "mcp.read") == true
      assert Auth.has_permission?(user_info, "mcp.exec") == false
      assert Auth.has_permission?(user_info, "mcp.admin") == false
    end
  end

  describe "authorize_exec/1" do
    test "allows user with exec permission" do
      user_info = %{
        user: "exec_user",
        roles: ["mcp.read", "mcp.exec"],
        token: "test"
      }

      assert :ok = Auth.authorize_exec(user_info)
    end

    test "allows user with admin permission" do
      user_info = %{
        user: "admin_user",
        roles: ["mcp.admin"],
        token: "test"
      }

      assert :ok = Auth.authorize_exec(user_info)
    end

    test "denies user without exec permission" do
      user_info = %{
        user: "readonly_user",
        roles: ["mcp.read"],
        token: "test"
      }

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
