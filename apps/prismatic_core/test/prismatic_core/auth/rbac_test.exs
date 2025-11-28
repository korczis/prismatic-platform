defmodule PrismaticCore.Auth.RBACTest do
  use ExUnit.Case, async: false
  # Doctests removed - RBAC examples require GenServer and feature flags configuration

  alias PrismaticCore.Auth.RBAC
  alias PrismaticCore.FeatureFlags

  setup do
    # Ensure MCP is enabled for testing
    FeatureFlags.reset()
    FeatureFlags.enable(:mcp)

    # Reset RBAC to clean state
    RBAC.reset()

    :ok
  end

  describe "start_link/1" do
    test "starts with default configuration" do
      # Start a new instance with unique name for testing
      {:ok, pid} = start_supervised({RBAC, name: :test_rbac, ets_table: :test_rbac_data})
      assert Process.alive?(pid)
    end
  end

  describe "role hierarchy" do
    test "lists all default roles" do
      roles = RBAC.list_roles()

      expected_roles = [
        :guest, :mcp_admin, :mcp_operator, :mcp_viewer,
        :super_admin, :system_admin, :system_operator,
        :system_viewer, :user
      ]

      assert Enum.sort(roles) == Enum.sort(expected_roles)
    end

    test "gets role configuration" do
      assert {:ok, config} = RBAC.get_role(:mcp_operator)

      assert config.name == :mcp_operator
      assert config.parent == :mcp_admin
      assert "mcp:read" in config.permissions
      assert "mcp:write" in config.permissions
      assert "mcp:exec" in config.permissions
    end

    test "returns error for non-existent role" do
      assert {:error, :not_found} = RBAC.get_role(:nonexistent_role)
    end
  end

  describe "role assignment" do
    test "assigns role to user" do
      assert :ok = RBAC.assign_role("user-123", :mcp_operator)

      roles = RBAC.get_user_roles("user-123")
      assert :mcp_operator in roles
    end

    test "assigns multiple roles to user" do
      assert :ok = RBAC.assign_role("user-123", :mcp_operator)
      assert :ok = RBAC.assign_role("user-123", :system_viewer)

      roles = RBAC.get_user_roles("user-123")
      assert :mcp_operator in roles
      assert :system_viewer in roles
    end

    test "fails to assign non-existent role" do
      assert {:error, :role_not_found} = RBAC.assign_role("user-123", :invalid_role)
    end

    test "revokes role from user" do
      RBAC.assign_role("user-123", :mcp_operator)
      assert :mcp_operator in RBAC.get_user_roles("user-123")

      assert :ok = RBAC.revoke_role("user-123", :mcp_operator)
      refute :mcp_operator in RBAC.get_user_roles("user-123")
    end

    test "returns default role for users without assignments" do
      # User with no assigned roles should get default role
      roles = RBAC.get_user_roles("new-user")
      assert roles == [:guest]
    end
  end

  describe "permission management" do
    test "grants direct permission to user" do
      assert :ok = RBAC.grant_permission("user-123", "custom:action")

      permissions = RBAC.get_user_permissions("user-123")
      assert "custom:action" in permissions
    end

    test "revokes direct permission from user" do
      RBAC.grant_permission("user-123", "custom:action")
      assert "custom:action" in RBAC.get_user_permissions("user-123")

      assert :ok = RBAC.revoke_permission("user-123", "custom:action")
      refute "custom:action" in RBAC.get_user_permissions("user-123")
    end

    test "gets permissions from assigned roles" do
      RBAC.assign_role("user-123", :mcp_viewer)

      permissions = RBAC.get_user_permissions("user-123")
      assert "mcp:read" in permissions
      assert "agents:read" in permissions
    end

    test "inherits permissions from parent roles" do
      # mcp_viewer inherits from mcp_operator which inherits from mcp_admin
      RBAC.assign_role("user-123", :mcp_viewer)

      permissions = RBAC.get_user_permissions("user-123")

      # Should have own permissions
      assert "mcp:read" in permissions

      # Should inherit from mcp_operator parent
      assert "mcp:write" in permissions
      assert "mcp:exec" in permissions

      # Should inherit from mcp_admin grandparent
      assert "mcp:*" in permissions
      assert "agents:*" in permissions
    end

    test "combines role permissions with direct permissions" do
      RBAC.assign_role("user-123", :mcp_viewer)
      RBAC.grant_permission("user-123", "custom:action")

      permissions = RBAC.get_user_permissions("user-123")
      assert "mcp:read" in permissions
      assert "custom:action" in permissions
    end
  end

  describe "authorization checks" do
    test "authorizes with exact permission match" do
      RBAC.assign_role("user-123", :guest)

      # Guest has no permissions
      refute RBAC.authorized?("user-123", "mcp:read")
      refute RBAC.authorized?("user-123", "agents:read")
      refute RBAC.authorized?("user-123", "mcp:write")
    end

    test "authorizes with wildcard permissions" do
      RBAC.assign_role("user-123", :super_admin)

      # super_admin has "*" permission
      assert RBAC.authorized?("user-123", "mcp:read")
      assert RBAC.authorized?("user-123", "mcp:write")
      assert RBAC.authorized?("user-123", "system:admin")
      assert RBAC.authorized?("user-123", "custom:anything")
    end

    test "authorizes with resource wildcards" do
      RBAC.assign_role("user-123", :mcp_admin)

      # mcp_admin has "mcp:*" permission
      assert RBAC.authorized?("user-123", "mcp:read")
      assert RBAC.authorized?("user-123", "mcp:write")
      assert RBAC.authorized?("user-123", "mcp:exec")
      assert RBAC.authorized?("user-123", "mcp:custom_action")

      # But not for other resources
      refute RBAC.authorized?("user-123", "system:read")
    end

    test "authorizes through role inheritance" do
      RBAC.assign_role("user-123", :mcp_viewer)

      # mcp_viewer should inherit mcp_admin permissions through hierarchy
      assert RBAC.authorized?("user-123", "mcp:read")
      assert RBAC.authorized?("user-123", "mcp:write")
      assert RBAC.authorized?("user-123", "mcp:exec")
    end

    test "denies unauthorized access" do
      RBAC.assign_role("user-123", :guest)

      refute RBAC.authorized?("user-123", "mcp:read")
      refute RBAC.authorized?("user-123", "mcp:write")
      refute RBAC.authorized?("user-123", "system:read")
    end

    test "handles authorization with context" do
      RBAC.assign_role("user-123", :mcp_operator)

      # With context (for future context-based permissions)
      context = %{tool: "agent.list", resource: "agents"}
      assert RBAC.authorized?("user-123", "mcp:exec", context)
    end

    test "denies access when MCP is disabled" do
      RBAC.assign_role("user-123", :super_admin)

      # Should work when MCP is enabled
      assert RBAC.authorized?("user-123", "mcp:read")

      # Disable MCP
      FeatureFlags.disable(:mcp)

      # Should now deny access
      refute RBAC.authorized?("user-123", "mcp:read")
    end
  end

  describe "custom role management" do
    test "creates custom role" do
      permissions = ["custom:read", "custom:write"]
      description = "Custom role for testing"

      assert :ok = RBAC.create_role(:custom_role, permissions, :user, description)

      assert {:ok, config} = RBAC.get_role(:custom_role)
      assert config.name == :custom_role
      assert config.permissions == permissions
      assert config.parent == :user
      assert config.description == description
    end

    test "fails to create role that already exists" do
      assert {:error, :role_exists} = RBAC.create_role(:mcp_admin, [], nil, "")
    end

    test "deletes unused custom role" do
      RBAC.create_role(:temp_role, ["temp:read"], nil, "Temporary role")
      assert {:ok, _config} = RBAC.get_role(:temp_role)

      assert :ok = RBAC.delete_role(:temp_role)
      assert {:error, :not_found} = RBAC.get_role(:temp_role)
    end

    test "fails to delete role in use" do
      RBAC.create_role(:used_role, ["used:read"], nil, "Role in use")
      RBAC.assign_role("user-123", :used_role)

      assert {:error, :role_in_use} = RBAC.delete_role(:used_role)
      assert {:ok, _config} = RBAC.get_role(:used_role)
    end

    test "custom role inherits from parent" do
      # Create custom role with parent
      RBAC.create_role(:custom_child, ["custom:read"], :mcp_viewer, "Custom child role")
      RBAC.assign_role("user-123", :custom_child)

      permissions = RBAC.get_user_permissions("user-123")

      # Should have own permission
      assert "custom:read" in permissions

      # Should inherit from mcp_viewer parent
      assert "mcp:read" in permissions
      assert "agents:read" in permissions
    end
  end

  describe "reset functionality" do
    test "resets to default configuration" do
      # Make some changes
      RBAC.assign_role("user-123", :mcp_admin)
      RBAC.grant_permission("user-456", "custom:action")
      RBAC.create_role(:temp_role, ["temp:read"], nil, "Temp")

      # Verify changes exist
      assert :mcp_admin in RBAC.get_user_roles("user-123")
      assert "custom:action" in RBAC.get_user_permissions("user-456")
      assert {:ok, _config} = RBAC.get_role(:temp_role)

      # Reset
      assert :ok = RBAC.reset()

      # Verify reset worked
      assert RBAC.get_user_roles("user-123") == [:guest]
      refute "custom:action" in RBAC.get_user_permissions("user-456")
      assert {:error, :not_found} = RBAC.get_role(:temp_role)

      # But default roles should still exist
      assert {:ok, _config} = RBAC.get_role(:mcp_admin)
      assert {:ok, _config} = RBAC.get_role(:super_admin)
    end
  end

  describe "concurrent access" do
    test "handles concurrent role assignments safely" do
      tasks =
        Enum.map(1..50, fn i ->
          Task.async(fn ->
            user_id = "user-#{i}"
            role = if rem(i, 2) == 0, do: :mcp_operator, else: :mcp_viewer
            RBAC.assign_role(user_id, role)
          end)
        end)

      results = Task.await_many(tasks)

      # All should succeed
      assert Enum.all?(results, &(&1 == :ok))

      # Verify assignments
      Enum.each(1..50, fn i ->
        user_id = "user-#{i}"
        expected_role = if rem(i, 2) == 0, do: :mcp_operator, else: :mcp_viewer
        assert expected_role in RBAC.get_user_roles(user_id)
      end)
    end

    test "handles concurrent authorization checks safely" do
      RBAC.assign_role("concurrent-user", :mcp_admin)

      tasks =
        Enum.map(1..100, fn _i ->
          Task.async(fn ->
            RBAC.authorized?("concurrent-user", "mcp:read")
          end)
        end)

      results = Task.await_many(tasks)

      # All should succeed and return true
      assert Enum.all?(results, &(&1 == true))
    end

    test "handles concurrent permission operations safely" do
      # Grant permissions concurrently
      grant_tasks =
        Enum.map(1..25, fn i ->
          Task.async(fn ->
            RBAC.grant_permission("test-user", "perm:#{i}")
          end)
        end)

      # Assign roles concurrently
      role_tasks =
        Enum.map(1..25, fn i ->
          Task.async(fn ->
            role = if rem(i, 3) == 0, do: :mcp_viewer, else: :system_viewer
            RBAC.assign_role("test-user", role)
          end)
        end)

      grant_results = Task.await_many(grant_tasks)
      role_results = Task.await_many(role_tasks)

      # All should succeed
      assert Enum.all?(grant_results, &(&1 == :ok))
      assert Enum.all?(role_results, &(&1 == :ok))

      # Verify final state
      permissions = RBAC.get_user_permissions("test-user")
      roles = RBAC.get_user_roles("test-user")

      # Should have all granted permissions
      Enum.each(1..25, fn i ->
        assert "perm:#{i}" in permissions
      end)

      # Should have assigned roles
      assert length(roles) >= 1
    end
  end

  describe "performance" do
    test "fast authorization checks" do
      RBAC.assign_role("perf-user", :mcp_admin)

      {time, results} =
        :timer.tc(fn ->
          Enum.map(1..1000, fn _i ->
            RBAC.authorized?("perf-user", "mcp:read")
          end)
        end)

      # Should complete 1000 authorization checks in reasonable time (< 1 second)
      assert time < 1_000_000

      # All should return true
      assert Enum.all?(results, &(&1 == true))
    end

    test "fast permission lookups" do
      # Assign multiple roles and permissions
      RBAC.assign_role("perf-user", :mcp_admin)
      RBAC.assign_role("perf-user", :system_viewer)

      Enum.each(1..100, fn i ->
        RBAC.grant_permission("perf-user", "custom:#{i}")
      end)

      {time, results} =
        :timer.tc(fn ->
          Enum.map(1..100, fn _i ->
            RBAC.get_user_permissions("perf-user")
          end)
        end)

      # Should complete 100 permission lookups in reasonable time (< 500ms)
      assert time < 500_000

      # All should return same permission list
      first_result = hd(results)
      assert Enum.all?(results, &(&1 == first_result))
      assert length(first_result) > 100  # Should have many permissions
    end
  end

  describe "edge cases" do
    test "handles user with many roles" do
      roles = [:mcp_viewer, :system_viewer, :user]

      Enum.each(roles, fn role ->
        RBAC.assign_role("multi-role-user", role)
      end)

      user_roles = RBAC.get_user_roles("multi-role-user")
      assert Enum.sort(user_roles) == Enum.sort(roles)

      # Should have permissions from all roles
      permissions = RBAC.get_user_permissions("multi-role-user")
      assert "mcp:read" in permissions  # from mcp_viewer
      assert "system:read" in permissions  # from system_viewer
    end

    test "handles special characters in user IDs" do
      unicode_user = "user-üñíçødé-🔐"

      assert :ok = RBAC.assign_role(unicode_user, :mcp_operator)
      assert :mcp_operator in RBAC.get_user_roles(unicode_user)
      assert RBAC.authorized?(unicode_user, "mcp:read")
    end

    test "handles empty permissions and roles" do
      # User with no roles or permissions
      empty_user = "empty-user"

      # Should get default role
      assert RBAC.get_user_roles(empty_user) == [:guest]

      # Guest has no permissions by default
      assert RBAC.get_user_permissions(empty_user) == []

      # Should not be authorized for anything
      refute RBAC.authorized?(empty_user, "mcp:read")
    end

    test "handles very long permission names" do
      long_permission = "very:" <> String.duplicate("long", 1000) <> ":permission"

      assert :ok = RBAC.grant_permission("user-123", long_permission)
      assert long_permission in RBAC.get_user_permissions("user-123")
      assert RBAC.authorized?("user-123", long_permission)
    end
  end
end
