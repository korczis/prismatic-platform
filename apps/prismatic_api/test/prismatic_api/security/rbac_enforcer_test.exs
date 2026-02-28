defmodule PrismaticApi.Security.RBACEnforcerTest do
  @moduledoc """
  Tests for Role-Based Access Control enforcement.
  """

  use ExUnit.Case, async: false

  alias PrismaticApi.Security.RBACEnforcer
  alias PrismaticApi.Security.AuthorizationError

  setup do
    case GenServer.whereis(RBACEnforcer) do
      nil -> start_supervised!(RBACEnforcer)
      _pid -> :ok
    end

    :ok
  end

  describe "authorized?/3" do
    test "admin role has access to all resources" do
      context = %{
        user_id: "admin_user",
        roles: [:admin],
        scopes: [],
        ip_address: "127.0.0.1",
        request_path: "/api/v1/storage/list"
      }

      assert RBACEnforcer.authorized?(context, :storage, :read)
      assert RBACEnforcer.authorized?(context, :storage, :write)
      assert RBACEnforcer.authorized?(context, :storage, :delete)
      assert RBACEnforcer.authorized?(context, :storage, :admin)
    end

    test "developer role has read/write access" do
      context = %{
        user_id: "dev_user",
        roles: [:developer],
        scopes: [],
        ip_address: "127.0.0.1",
        request_path: "/api/v1/storage/create"
      }

      assert RBACEnforcer.authorized?(context, :storage, :read)
      assert RBACEnforcer.authorized?(context, :storage, :write)
    end

    test "analyst role has read-only access" do
      context = %{
        user_id: "analyst_user",
        roles: [:analyst],
        scopes: [],
        ip_address: "127.0.0.1",
        request_path: "/api/v1/storage/list"
      }

      assert RBACEnforcer.authorized?(context, :storage, :read)
      refute RBACEnforcer.authorized?(context, :storage, :write)
      refute RBACEnforcer.authorized?(context, :storage, :delete)
    end

    test "viewer role has limited access" do
      context = %{
        user_id: "viewer_user",
        roles: [:viewer],
        scopes: [],
        ip_address: "127.0.0.1",
        request_path: "/api/v1/api/list"
      }

      assert RBACEnforcer.authorized?(context, :api, :read)
      refute RBACEnforcer.authorized?(context, :storage, :read)
    end

    test "multiple roles combine permissions" do
      context = %{
        user_id: "multi_role_user",
        roles: [:analyst, :developer],
        scopes: [],
        ip_address: "127.0.0.1",
        request_path: "/api/v1/storage/write"
      }

      assert RBACEnforcer.authorized?(context, :storage, :read)
      assert RBACEnforcer.authorized?(context, :storage, :write)
    end

    test "unknown role has no permissions" do
      context = %{
        user_id: "unknown_user",
        roles: [:unknown_role],
        scopes: [],
        ip_address: "127.0.0.1",
        request_path: "/api/v1/storage/list"
      }

      refute RBACEnforcer.authorized?(context, :storage, :read)
    end
  end

  describe "check_authorization/3" do
    test "returns :allow for authorized access" do
      context = %{
        user_id: "admin_user",
        roles: [:admin],
        scopes: [],
        ip_address: "127.0.0.1",
        request_path: nil
      }

      assert :allow = RBACEnforcer.check_authorization(context, :storage, :read)
    end

    test "returns deny tuple for unauthorized access" do
      context = %{
        user_id: "viewer_user",
        roles: [:viewer],
        scopes: [],
        ip_address: "127.0.0.1",
        request_path: nil
      }

      assert {:deny, reason} = RBACEnforcer.check_authorization(context, :storage, :write)
      assert is_binary(reason)
    end
  end

  describe "enforce!/2" do
    test "returns :ok for authorized access" do
      context = %{
        user_id: "admin_user",
        roles: [:admin],
        scopes: [],
        ip_address: "127.0.0.1",
        request_path: nil
      }

      assert :ok = RBACEnforcer.enforce!(context, :storage, :read)
    end

    test "raises AuthorizationError for unauthorized access" do
      context = %{
        user_id: "viewer_user",
        roles: [:viewer],
        scopes: [],
        ip_address: "127.0.0.1",
        request_path: nil
      }

      assert_raise AuthorizationError, fn ->
        RBACEnforcer.enforce!(context, :storage, :write)
      end
    end
  end

  describe "add_role/2" do
    test "adds a custom role" do
      role_def = %{
        description: "Custom role for testing",
        permissions: [{:custom_resource, :read}, {:custom_resource, :write}],
        parent: nil
      }

      assert :ok = RBACEnforcer.add_role(:custom_tester, role_def)

      assert [{:custom_resource, :read}, {:custom_resource, :write}] =
               RBACEnforcer.get_role_permissions(:custom_tester)
    end
  end

  describe "add_permission_to_role/2" do
    test "adds permission to existing role" do
      RBACEnforcer.add_role(:test_role, %{
        description: "Test role",
        permissions: [{:test, :read}],
        parent: nil
      })

      assert :ok = RBACEnforcer.add_permission_to_role(:test_role, {:test, :write})

      permissions = RBACEnforcer.get_role_permissions(:test_role)
      assert {:test, :write} in permissions
      assert {:test, :read} in permissions
    end

    test "returns error for non-existent role" do
      assert {:error, :role_not_found} =
               RBACEnforcer.add_permission_to_role(:nonexistent, {:test, :read})
    end
  end

  describe "list_roles/0" do
    test "lists all defined roles" do
      roles = RBACEnforcer.list_roles()

      assert is_list(roles)
      assert :admin in roles
      assert :developer in roles
      assert :analyst in roles
      assert :viewer in roles
    end
  end

  describe "permission_for_endpoint/2" do
    test "infers read action for get_ prefix" do
      assert {:storage, :read} = RBACEnforcer.permission_for_endpoint("storage", "get_item")
    end

    test "infers write action for create_ prefix" do
      assert {:storage, :write} = RBACEnforcer.permission_for_endpoint("storage", "create_item")
    end

    test "infers delete action for delete_ prefix" do
      assert {:storage, :delete} = RBACEnforcer.permission_for_endpoint("storage", "delete_item")
    end

    test "infers execute action for execute_ prefix" do
      assert {:labs, :execute} = RBACEnforcer.permission_for_endpoint("labs", "execute_code")
    end
  end
end
