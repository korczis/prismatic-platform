defmodule PrismaticApi.Enterprise.MultiTenantTest do
  @moduledoc """
  Comprehensive tests for MultiTenant support.
  NO MERCY, NO DOUBTS - 100% coverage mandate.
  """

  use ExUnit.Case, async: false

  alias PrismaticApi.Enterprise.MultiTenant

  setup do
    case GenServer.whereis(MultiTenant) do
      nil -> start_supervised!(MultiTenant)
      _pid -> :ok
    end

    :ok
  end

  describe "create_tenant/1" do
    test "creates a tenant with default settings" do
      {:ok, tenant} =
        MultiTenant.create_tenant(%{name: "Test Tenant #{:rand.uniform(10000)}"})

      assert tenant.id != nil
      assert tenant.status == :active
    end

    test "creates a tenant with custom ID" do
      custom_id = "custom_#{:rand.uniform(10000)}"
      {:ok, tenant} = MultiTenant.create_tenant(%{id: custom_id, name: "Custom ID Tenant"})
      assert tenant.id == custom_id
    end

    test "rejects duplicate tenant ID" do
      tenant_id = "duplicate_#{:rand.uniform(10000)}"
      {:ok, _} = MultiTenant.create_tenant(%{id: tenant_id, name: "First"})

      assert {:error, :already_exists} =
               MultiTenant.create_tenant(%{id: tenant_id, name: "Second"})
    end
  end

  describe "get_tenant/1" do
    test "retrieves an existing tenant" do
      tenant_id = "get_#{:rand.uniform(10000)}"
      {:ok, created} = MultiTenant.create_tenant(%{id: tenant_id, name: "Get Test"})
      {:ok, retrieved} = MultiTenant.get_tenant(tenant_id)
      assert retrieved.id == created.id
    end

    test "returns error for non-existent tenant" do
      assert {:error, :not_found} = MultiTenant.get_tenant("nonexistent_xyz")
    end
  end

  describe "update_tenant/2" do
    test "updates tenant name" do
      tenant_id = "update_#{:rand.uniform(10000)}"
      {:ok, _} = MultiTenant.create_tenant(%{id: tenant_id, name: "Original"})
      {:ok, updated} = MultiTenant.update_tenant(tenant_id, %{name: "Updated"})
      assert updated.name == "Updated"
    end
  end

  describe "suspend_tenant/2" do
    test "suspends an active tenant" do
      tenant_id = "suspend_#{:rand.uniform(10000)}"
      {:ok, _} = MultiTenant.create_tenant(%{id: tenant_id, name: "Suspend Test"})
      assert :ok = MultiTenant.suspend_tenant(tenant_id, "Terms violation")
      {:ok, suspended} = MultiTenant.get_tenant(tenant_id)
      assert suspended.status == :suspended
    end
  end

  describe "activate_tenant/1" do
    test "activates a suspended tenant" do
      tenant_id = "activate_#{:rand.uniform(10000)}"
      {:ok, _} = MultiTenant.create_tenant(%{id: tenant_id, name: "Activate Test"})
      MultiTenant.suspend_tenant(tenant_id, "Test")
      assert :ok = MultiTenant.activate_tenant(tenant_id)
      {:ok, activated} = MultiTenant.get_tenant(tenant_id)
      assert activated.status == :active
    end
  end

  describe "list_tenants/1" do
    test "lists all tenants" do
      MultiTenant.create_tenant(%{name: "List #{:rand.uniform(10000)}"})
      tenants = MultiTenant.list_tenants()
      assert is_list(tenants)
      assert length(tenants) >= 1
    end
  end

  describe "with_tenant/2" do
    test "executes function in tenant context" do
      result =
        MultiTenant.with_tenant("context_tenant", fn ->
          MultiTenant.get_current_tenant()
        end)

      assert result == "context_tenant"
    end

    test "cleans up context after execution" do
      MultiTenant.with_tenant("temp", fn -> :ok end)
      assert MultiTenant.get_current_tenant() == nil
    end
  end

  describe "current_tenant/1" do
    test "extracts tenant from X-Tenant-ID header" do
      conn = %Plug.Conn{req_headers: [{"x-tenant-id", "header_tenant"}], host: "api.prismatic.io"}
      assert "header_tenant" = MultiTenant.current_tenant(conn)
    end

    test "returns default tenant when no identifier found" do
      conn = %Plug.Conn{req_headers: [], host: "api.prismatic.io"}
      assert MultiTenant.default_tenant() == MultiTenant.current_tenant(conn)
    end
  end

  describe "can_access?/3" do
    test "active tenants can access resources" do
      tenant_id = "access_#{:rand.uniform(10000)}"
      {:ok, _} = MultiTenant.create_tenant(%{id: tenant_id, name: "Access Test"})
      assert MultiTenant.can_access?(tenant_id, :storage, :write)
    end

    test "suspended tenants cannot access resources" do
      tenant_id = "suspended_access_#{:rand.uniform(10000)}"
      {:ok, _} = MultiTenant.create_tenant(%{id: tenant_id, name: "Suspended"})
      MultiTenant.suspend_tenant(tenant_id, "Test")
      refute MultiTenant.can_access?(tenant_id, :storage, :write)
    end
  end

  describe "get_limits/1" do
    test "returns tenant-specific limits" do
      tenant_id = "limits_#{:rand.uniform(10000)}"

      {:ok, _} =
        MultiTenant.create_tenant(%{id: tenant_id, name: "Limits", limits: %{rate_limit: 2000}})

      limits = MultiTenant.get_limits(tenant_id)
      assert limits.rate_limit == 2000
    end
  end

  describe "record_usage/3 and get_usage/1" do
    test "records and retrieves usage" do
      tenant_id = "usage_#{:rand.uniform(10000)}"
      {:ok, _} = MultiTenant.create_tenant(%{id: tenant_id, name: "Usage"})
      MultiTenant.record_usage(tenant_id, :requests, 10)
      usage = MultiTenant.get_usage(tenant_id)
      assert usage.requests == 10
    end
  end
end
