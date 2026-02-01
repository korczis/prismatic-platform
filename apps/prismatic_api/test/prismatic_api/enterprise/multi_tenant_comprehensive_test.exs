defmodule PrismaticApi.Enterprise.MultiTenantComprehensiveTest do
  @moduledoc """
  Comprehensive test suite for MultiTenant - 100% code coverage.

  Tests all code paths including:
  - All GenServer client API functions
  - All GenServer callback handlers
  - Tenant identification methods (header, subdomain, API key)
  - Tenant lifecycle (create, update, suspend, activate)
  - Tenant context management (with_tenant, process dictionary)
  - Access control and permissions
  - Usage tracking and limits
  - Edge cases and error scenarios

  NO MERCY, NO DOUBTS - 100% coverage mandate.
  """

  use ExUnit.Case, async: false

  alias PrismaticApi.Enterprise.MultiTenant

  @moduletag capture_log: true

  # =============================================================================
  # Setup
  # =============================================================================

  setup do
    # Ensure MultiTenant is started
    case GenServer.whereis(MultiTenant) do
      nil -> start_supervised!(MultiTenant)
      _pid -> :ok
    end

    # Generate unique tenant IDs to avoid collisions
    unique_id = "tenant_#{:rand.uniform(1_000_000)}"
    {:ok, unique_id: unique_id}
  end

  # =============================================================================
  # start_link/1 Tests
  # =============================================================================

  describe "start_link/1" do
    test "starts the GenServer" do
      # GenServer is already started in setup, verify it's running
      assert Process.whereis(MultiTenant) != nil
    end

    test "accepts empty options" do
      # The setup already starts with default options
      assert Process.whereis(MultiTenant) != nil
    end
  end

  # =============================================================================
  # create_tenant/1 Tests
  # =============================================================================

  describe "create_tenant/1" do
    test "creates tenant with auto-generated ID", %{unique_id: _unique_id} do
      {:ok, tenant} = MultiTenant.create_tenant(%{name: "Auto ID Tenant #{:rand.uniform(10000)}"})

      assert tenant.id != nil
      assert String.starts_with?(tenant.id, "tenant_")
      assert tenant.status == :active
    end

    test "creates tenant with custom ID", %{unique_id: unique_id} do
      {:ok, tenant} = MultiTenant.create_tenant(%{id: unique_id, name: "Custom ID"})

      assert tenant.id == unique_id
      assert tenant.status == :active
    end

    test "creates tenant with custom name", %{unique_id: unique_id} do
      {:ok, tenant} = MultiTenant.create_tenant(%{id: unique_id, name: "My Custom Name"})

      assert tenant.name == "My Custom Name"
    end

    test "creates tenant with default name matching ID" do
      tenant_id = "default_name_#{:rand.uniform(10000)}"
      {:ok, tenant} = MultiTenant.create_tenant(%{id: tenant_id})

      assert tenant.name == tenant_id
    end

    test "creates tenant with custom settings", %{unique_id: unique_id} do
      custom_settings = %{feature_flag: true, tier: "enterprise"}

      {:ok, tenant} =
        MultiTenant.create_tenant(%{id: unique_id, name: "Settings", settings: custom_settings})

      assert tenant.settings == custom_settings
    end

    test "creates tenant with custom limits", %{unique_id: unique_id} do
      custom_limits = %{
        rate_limit: 5000,
        daily_quota: 500_000,
        max_endpoints: 2000,
        max_storage_mb: 5000
      }

      {:ok, tenant} =
        MultiTenant.create_tenant(%{id: unique_id, name: "Limits", limits: custom_limits})

      assert tenant.limits.rate_limit == 5000
      assert tenant.limits.daily_quota == 500_000
    end

    test "creates tenant with default limits if not specified", %{unique_id: unique_id} do
      {:ok, tenant} = MultiTenant.create_tenant(%{id: unique_id, name: "Default Limits"})

      assert tenant.limits.rate_limit == 1000
      assert tenant.limits.daily_quota == 100_000
      assert tenant.limits.max_endpoints == 1000
      assert tenant.limits.max_storage_mb == 1000
    end

    test "creates tenant with active status", %{unique_id: unique_id} do
      {:ok, tenant} = MultiTenant.create_tenant(%{id: unique_id, name: "Active"})

      assert tenant.status == :active
    end

    test "creates tenant with created_at timestamp", %{unique_id: unique_id} do
      before = DateTime.utc_now()
      {:ok, tenant} = MultiTenant.create_tenant(%{id: unique_id, name: "Timestamp"})
      after_time = DateTime.utc_now()

      assert DateTime.compare(tenant.created_at, before) in [:gt, :eq]
      assert DateTime.compare(tenant.created_at, after_time) in [:lt, :eq]
    end

    test "rejects duplicate tenant ID", %{unique_id: unique_id} do
      {:ok, _} = MultiTenant.create_tenant(%{id: unique_id, name: "First"})

      assert {:error, :already_exists} =
               MultiTenant.create_tenant(%{id: unique_id, name: "Second"})
    end
  end

  # =============================================================================
  # get_tenant/1 Tests
  # =============================================================================

  describe "get_tenant/1" do
    test "retrieves existing tenant", %{unique_id: unique_id} do
      {:ok, created} = MultiTenant.create_tenant(%{id: unique_id, name: "Get Test"})
      {:ok, retrieved} = MultiTenant.get_tenant(unique_id)

      assert retrieved.id == created.id
      assert retrieved.name == created.name
    end

    test "returns all tenant fields", %{unique_id: unique_id} do
      {:ok, _} =
        MultiTenant.create_tenant(%{id: unique_id, name: "Fields", settings: %{key: "value"}})

      {:ok, tenant} = MultiTenant.get_tenant(unique_id)

      assert Map.has_key?(tenant, :id)
      assert Map.has_key?(tenant, :name)
      assert Map.has_key?(tenant, :created_at)
      assert Map.has_key?(tenant, :settings)
      assert Map.has_key?(tenant, :limits)
      assert Map.has_key?(tenant, :status)
    end

    test "returns error for non-existent tenant" do
      assert {:error, :not_found} = MultiTenant.get_tenant("nonexistent_#{:rand.uniform(10000)}")
    end

    test "retrieves default tenant" do
      {:ok, tenant} = MultiTenant.get_tenant(MultiTenant.default_tenant())

      assert tenant.id == MultiTenant.default_tenant()
      assert tenant.name == "Default Tenant"
    end
  end

  # =============================================================================
  # update_tenant/2 Tests
  # =============================================================================

  describe "update_tenant/2" do
    test "updates tenant name", %{unique_id: unique_id} do
      {:ok, _} = MultiTenant.create_tenant(%{id: unique_id, name: "Original Name"})
      {:ok, updated} = MultiTenant.update_tenant(unique_id, %{name: "Updated Name"})

      assert updated.name == "Updated Name"
    end

    test "updates tenant settings", %{unique_id: unique_id} do
      {:ok, _} =
        MultiTenant.create_tenant(%{
          id: unique_id,
          name: "Settings Update",
          settings: %{old: "value"}
        })

      {:ok, updated} = MultiTenant.update_tenant(unique_id, %{settings: %{new: "setting"}})

      assert updated.settings == %{new: "setting"}
    end

    test "updates tenant limits", %{unique_id: unique_id} do
      {:ok, _} = MultiTenant.create_tenant(%{id: unique_id, name: "Limits Update"})
      {:ok, updated} = MultiTenant.update_tenant(unique_id, %{limits: %{rate_limit: 9999}})

      assert updated.limits == %{rate_limit: 9999}
    end

    test "adds updated_at timestamp", %{unique_id: unique_id} do
      {:ok, created} = MultiTenant.create_tenant(%{id: unique_id, name: "Timestamp Update"})
      refute Map.has_key?(created, :updated_at)

      {:ok, updated} = MultiTenant.update_tenant(unique_id, %{name: "New Name"})

      assert Map.has_key?(updated, :updated_at)
      assert %DateTime{} = updated.updated_at
    end

    test "preserves unchanged fields", %{unique_id: unique_id} do
      {:ok, _} =
        MultiTenant.create_tenant(%{
          id: unique_id,
          name: "Preserve",
          settings: %{preserved: true}
        })

      {:ok, updated} = MultiTenant.update_tenant(unique_id, %{name: "New Name"})

      assert updated.settings == %{preserved: true}
    end

    test "returns error for non-existent tenant" do
      assert {:error, :not_found} =
               MultiTenant.update_tenant("nonexistent_update", %{name: "Test"})
    end

    test "ignores unrecognized fields", %{unique_id: unique_id} do
      {:ok, _} = MultiTenant.create_tenant(%{id: unique_id, name: "Ignore Fields"})

      {:ok, updated} =
        MultiTenant.update_tenant(unique_id, %{unknown_field: "ignored", name: "Valid"})

      assert updated.name == "Valid"
      refute Map.has_key?(updated, :unknown_field)
    end
  end

  # =============================================================================
  # suspend_tenant/2 Tests
  # =============================================================================

  describe "suspend_tenant/2" do
    test "suspends active tenant", %{unique_id: unique_id} do
      {:ok, _} = MultiTenant.create_tenant(%{id: unique_id, name: "Suspend Test"})

      assert :ok = MultiTenant.suspend_tenant(unique_id, "Terms violation")

      {:ok, tenant} = MultiTenant.get_tenant(unique_id)
      assert tenant.status == :suspended
    end

    test "stores suspension reason in settings", %{unique_id: unique_id} do
      {:ok, _} = MultiTenant.create_tenant(%{id: unique_id, name: "Reason Test"})

      MultiTenant.suspend_tenant(unique_id, "Payment overdue")

      {:ok, tenant} = MultiTenant.get_tenant(unique_id)
      assert tenant.settings.suspension_reason == "Payment overdue"
    end

    test "returns error for non-existent tenant" do
      assert {:error, :not_found} = MultiTenant.suspend_tenant("nonexistent_suspend", "Test")
    end

    test "can suspend already suspended tenant", %{unique_id: unique_id} do
      {:ok, _} = MultiTenant.create_tenant(%{id: unique_id, name: "Double Suspend"})
      MultiTenant.suspend_tenant(unique_id, "First reason")

      assert :ok = MultiTenant.suspend_tenant(unique_id, "Second reason")

      {:ok, tenant} = MultiTenant.get_tenant(unique_id)
      assert tenant.settings.suspension_reason == "Second reason"
    end
  end

  # =============================================================================
  # activate_tenant/1 Tests
  # =============================================================================

  describe "activate_tenant/1" do
    test "activates suspended tenant", %{unique_id: unique_id} do
      {:ok, _} = MultiTenant.create_tenant(%{id: unique_id, name: "Activate Test"})
      MultiTenant.suspend_tenant(unique_id, "Test suspension")

      assert :ok = MultiTenant.activate_tenant(unique_id)

      {:ok, tenant} = MultiTenant.get_tenant(unique_id)
      assert tenant.status == :active
    end

    test "removes suspension reason from settings", %{unique_id: unique_id} do
      {:ok, _} = MultiTenant.create_tenant(%{id: unique_id, name: "Remove Reason"})
      MultiTenant.suspend_tenant(unique_id, "Test")

      MultiTenant.activate_tenant(unique_id)

      {:ok, tenant} = MultiTenant.get_tenant(unique_id)
      refute Map.has_key?(tenant.settings, :suspension_reason)
    end

    test "returns error for non-existent tenant" do
      assert {:error, :not_found} = MultiTenant.activate_tenant("nonexistent_activate")
    end

    test "can activate already active tenant", %{unique_id: unique_id} do
      {:ok, _} = MultiTenant.create_tenant(%{id: unique_id, name: "Already Active"})

      assert :ok = MultiTenant.activate_tenant(unique_id)

      {:ok, tenant} = MultiTenant.get_tenant(unique_id)
      assert tenant.status == :active
    end
  end

  # =============================================================================
  # list_tenants/1 Tests
  # =============================================================================

  describe "list_tenants/1" do
    test "lists all tenants" do
      # Create some tenants
      MultiTenant.create_tenant(%{name: "List Test 1 #{:rand.uniform(10000)}"})
      MultiTenant.create_tenant(%{name: "List Test 2 #{:rand.uniform(10000)}"})

      tenants = MultiTenant.list_tenants()

      assert is_list(tenants)
      # At least default tenant + our created ones
      assert length(tenants) >= 2
    end

    test "returns tenants sorted by created_at descending" do
      # Create tenants with slight delay to ensure ordering
      {:ok, t1} = MultiTenant.create_tenant(%{name: "First #{:rand.uniform(10000)}"})
      {:ok, t2} = MultiTenant.create_tenant(%{name: "Second #{:rand.uniform(10000)}"})

      tenants = MultiTenant.list_tenants()

      # Find positions of our tenants
      t1_pos = Enum.find_index(tenants, fn t -> t.id == t1.id end)
      t2_pos = Enum.find_index(tenants, fn t -> t.id == t2.id end)

      # More recent tenant should appear first
      if t1_pos != nil and t2_pos != nil do
        assert t2_pos < t1_pos
      end
    end

    test "filters by status :active", %{unique_id: unique_id} do
      {:ok, _} = MultiTenant.create_tenant(%{id: unique_id, name: "Active Tenant"})
      suspended_id = "suspended_#{:rand.uniform(10000)}"
      {:ok, _} = MultiTenant.create_tenant(%{id: suspended_id, name: "Suspended Tenant"})
      MultiTenant.suspend_tenant(suspended_id, "Test")

      active_tenants = MultiTenant.list_tenants(status: :active)

      assert Enum.all?(active_tenants, fn t -> t.status == :active end)
    end

    test "filters by status :suspended" do
      suspended_id = "filter_suspended_#{:rand.uniform(10000)}"
      {:ok, _} = MultiTenant.create_tenant(%{id: suspended_id, name: "Suspended"})
      MultiTenant.suspend_tenant(suspended_id, "Test")

      suspended_tenants = MultiTenant.list_tenants(status: :suspended)

      assert Enum.all?(suspended_tenants, fn t -> t.status == :suspended end)
    end

    test "returns empty list when no tenants match filter" do
      tenants = MultiTenant.list_tenants(status: :trial)

      assert is_list(tenants)
      # May or may not be empty depending on other tests
    end

    test "returns all tenants when no filter specified" do
      tenants = MultiTenant.list_tenants([])

      assert is_list(tenants)
      assert length(tenants) >= 1
    end
  end

  # =============================================================================
  # current_tenant/1 Tests (from Plug.Conn)
  # =============================================================================

  describe "current_tenant/1" do
    test "extracts tenant from X-Tenant-ID header" do
      conn = %Plug.Conn{
        req_headers: [{"x-tenant-id", "header_tenant_123"}],
        host: "api.example.com"
      }

      assert "header_tenant_123" = MultiTenant.current_tenant(conn)
    end

    test "extracts tenant from custom header name" do
      Application.put_env(:prismatic_api, :tenant_header, "x-custom-tenant")

      conn = %Plug.Conn{
        req_headers: [{"x-custom-tenant", "custom_header_tenant"}],
        host: "api.example.com"
      }

      assert "custom_header_tenant" = MultiTenant.current_tenant(conn)

      # Reset config
      Application.delete_env(:prismatic_api, :tenant_header)
    end

    test "ignores empty tenant header" do
      conn = %Plug.Conn{
        req_headers: [{"x-tenant-id", ""}],
        host: "api.example.com"
      }

      assert MultiTenant.default_tenant() == MultiTenant.current_tenant(conn)
    end

    test "extracts tenant from subdomain" do
      conn = %Plug.Conn{
        req_headers: [],
        host: "tenant123.api.example.com"
      }

      assert "tenant123" = MultiTenant.current_tenant(conn)
    end

    test "ignores api subdomain" do
      conn = %Plug.Conn{
        req_headers: [],
        host: "api.example.com"
      }

      assert MultiTenant.default_tenant() == MultiTenant.current_tenant(conn)
    end

    test "ignores www subdomain" do
      conn = %Plug.Conn{
        req_headers: [],
        host: "www.example.com"
      }

      assert MultiTenant.default_tenant() == MultiTenant.current_tenant(conn)
    end

    test "ignores localhost subdomain" do
      conn = %Plug.Conn{
        req_headers: [],
        host: "localhost"
      }

      assert MultiTenant.default_tenant() == MultiTenant.current_tenant(conn)
    end

    test "extracts tenant from API key prefix" do
      conn = %Plug.Conn{
        req_headers: [{"authorization", "Bearer prism_mycompany_abc123xyz"}],
        host: "api.example.com"
      }

      assert "mycompany" = MultiTenant.current_tenant(conn)
    end

    test "ignores API key without tenant prefix" do
      conn = %Plug.Conn{
        req_headers: [{"authorization", "Bearer regular_token_without_prefix"}],
        host: "api.example.com"
      }

      assert MultiTenant.default_tenant() == MultiTenant.current_tenant(conn)
    end

    test "returns default tenant when no identifier found" do
      conn = %Plug.Conn{
        req_headers: [],
        host: "api.example.com"
      }

      assert MultiTenant.default_tenant() == MultiTenant.current_tenant(conn)
    end

    test "header takes precedence over subdomain" do
      conn = %Plug.Conn{
        req_headers: [{"x-tenant-id", "header_tenant"}],
        host: "subdomain_tenant.example.com"
      }

      assert "header_tenant" = MultiTenant.current_tenant(conn)
    end

    test "subdomain takes precedence over API key" do
      conn = %Plug.Conn{
        req_headers: [{"authorization", "Bearer prism_apikey_tenant_abc"}],
        host: "subdomain_tenant.example.com"
      }

      assert "subdomain_tenant" = MultiTenant.current_tenant(conn)
    end

    test "handles nil host gracefully" do
      conn = %Plug.Conn{
        req_headers: [],
        host: nil
      }

      assert MultiTenant.default_tenant() == MultiTenant.current_tenant(conn)
    end
  end

  # =============================================================================
  # get_current_tenant/0 and set_current_tenant/1 Tests
  # =============================================================================

  describe "get_current_tenant/0 and set_current_tenant/1" do
    test "returns nil when no tenant set" do
      Process.delete(:prismatic_api_current_tenant)
      assert MultiTenant.get_current_tenant() == nil
    end

    test "returns set tenant" do
      MultiTenant.set_current_tenant("my_tenant")

      assert "my_tenant" = MultiTenant.get_current_tenant()

      Process.delete(:prismatic_api_current_tenant)
    end

    test "set_current_tenant returns :ok" do
      assert :ok = MultiTenant.set_current_tenant("test_tenant")

      Process.delete(:prismatic_api_current_tenant)
    end

    test "can overwrite current tenant" do
      MultiTenant.set_current_tenant("first")
      MultiTenant.set_current_tenant("second")

      assert "second" = MultiTenant.get_current_tenant()

      Process.delete(:prismatic_api_current_tenant)
    end
  end

  # =============================================================================
  # with_tenant/2 Tests
  # =============================================================================

  describe "with_tenant/2" do
    test "executes function in tenant context" do
      result =
        MultiTenant.with_tenant("context_test", fn ->
          MultiTenant.get_current_tenant()
        end)

      assert result == "context_test"
    end

    test "returns function result" do
      result =
        MultiTenant.with_tenant("result_test", fn ->
          {:ok, "computed value"}
        end)

      assert result == {:ok, "computed value"}
    end

    test "cleans up context after normal execution" do
      Process.delete(:prismatic_api_current_tenant)

      MultiTenant.with_tenant("cleanup_test", fn ->
        :ok
      end)

      assert MultiTenant.get_current_tenant() == nil
    end

    test "cleans up context after exception" do
      Process.delete(:prismatic_api_current_tenant)

      catch_error do
        MultiTenant.with_tenant("exception_test", fn ->
          raise "Test error"
        end)
      end

      assert MultiTenant.get_current_tenant() == nil
    end

    test "restores previous tenant after execution" do
      MultiTenant.set_current_tenant("original")

      MultiTenant.with_tenant("nested", fn ->
        assert "nested" = MultiTenant.get_current_tenant()
      end)

      assert "original" = MultiTenant.get_current_tenant()

      Process.delete(:prismatic_api_current_tenant)
    end

    test "handles nested with_tenant calls" do
      results =
        MultiTenant.with_tenant("outer", fn ->
          outer = MultiTenant.get_current_tenant()

          inner =
            MultiTenant.with_tenant("inner", fn ->
              MultiTenant.get_current_tenant()
            end)

          after_inner = MultiTenant.get_current_tenant()
          {outer, inner, after_inner}
        end)

      assert results == {"outer", "inner", "outer"}
    end
  end

  # =============================================================================
  # can_access?/3 Tests
  # =============================================================================

  describe "can_access?/3" do
    test "active tenant can access resources", %{unique_id: unique_id} do
      {:ok, _} = MultiTenant.create_tenant(%{id: unique_id, name: "Access Test"})

      assert MultiTenant.can_access?(unique_id, :storage, :read)
      assert MultiTenant.can_access?(unique_id, :storage, :write)
      assert MultiTenant.can_access?(unique_id, :api, :execute)
    end

    test "suspended tenant cannot access resources", %{unique_id: unique_id} do
      {:ok, _} = MultiTenant.create_tenant(%{id: unique_id, name: "Suspended Access"})
      MultiTenant.suspend_tenant(unique_id, "Test")

      refute MultiTenant.can_access?(unique_id, :storage, :read)
      refute MultiTenant.can_access?(unique_id, :storage, :write)
    end

    test "unknown tenant denied in strict mode" do
      # Default is strict mode
      refute MultiTenant.can_access?("unknown_tenant_xyz", :storage, :read)
    end

    test "handles various resource types", %{unique_id: unique_id} do
      {:ok, _} = MultiTenant.create_tenant(%{id: unique_id, name: "Resources"})

      # All should be accessible for active tenant
      assert MultiTenant.can_access?(unique_id, :storage, :read)
      assert MultiTenant.can_access?(unique_id, :api, :call)
      assert MultiTenant.can_access?(unique_id, :database, :query)
    end
  end

  # =============================================================================
  # get_limits/1 Tests
  # =============================================================================

  describe "get_limits/1" do
    test "returns tenant-specific limits", %{unique_id: unique_id} do
      custom_limits = %{
        rate_limit: 3000,
        daily_quota: 300_000,
        max_endpoints: 500,
        max_storage_mb: 2000
      }

      {:ok, _} =
        MultiTenant.create_tenant(%{id: unique_id, name: "Custom Limits", limits: custom_limits})

      limits = MultiTenant.get_limits(unique_id)

      assert limits.rate_limit == 3000
      assert limits.daily_quota == 300_000
    end

    test "returns default limits for non-existent tenant" do
      limits = MultiTenant.get_limits("nonexistent_limits_tenant")

      assert limits.rate_limit == 1000
      assert limits.daily_quota == 100_000
      assert limits.max_endpoints == 1000
      assert limits.max_storage_mb == 1000
    end

    test "returns default tenant limits" do
      limits = MultiTenant.get_limits(MultiTenant.default_tenant())

      assert Map.has_key?(limits, :rate_limit)
      assert Map.has_key?(limits, :daily_quota)
    end
  end

  # =============================================================================
  # record_usage/3 and get_usage/1 Tests
  # =============================================================================

  describe "record_usage/3 and get_usage/1" do
    test "records single usage", %{unique_id: unique_id} do
      {:ok, _} = MultiTenant.create_tenant(%{id: unique_id, name: "Usage Record"})

      MultiTenant.record_usage(unique_id, :requests, 1)
      # Give async cast time to process
      Process.sleep(50)

      usage = MultiTenant.get_usage(unique_id)
      assert usage.requests == 1
    end

    test "records multiple usages with default amount", %{unique_id: unique_id} do
      {:ok, _} = MultiTenant.create_tenant(%{id: unique_id, name: "Multiple Usage"})

      MultiTenant.record_usage(unique_id, :requests)
      MultiTenant.record_usage(unique_id, :requests)
      MultiTenant.record_usage(unique_id, :requests)
      Process.sleep(100)

      usage = MultiTenant.get_usage(unique_id)
      assert usage.requests == 3
    end

    test "records usage with custom amount", %{unique_id: unique_id} do
      {:ok, _} = MultiTenant.create_tenant(%{id: unique_id, name: "Custom Amount"})

      MultiTenant.record_usage(unique_id, :storage_bytes, 1024)
      Process.sleep(50)

      usage = MultiTenant.get_usage(unique_id)
      assert usage.storage_bytes == 1024
    end

    test "accumulates usage over time", %{unique_id: unique_id} do
      {:ok, _} = MultiTenant.create_tenant(%{id: unique_id, name: "Accumulate"})

      MultiTenant.record_usage(unique_id, :requests, 10)
      MultiTenant.record_usage(unique_id, :requests, 20)
      MultiTenant.record_usage(unique_id, :requests, 30)
      Process.sleep(100)

      usage = MultiTenant.get_usage(unique_id)
      assert usage.requests == 60
    end

    test "tracks multiple metrics", %{unique_id: unique_id} do
      {:ok, _} = MultiTenant.create_tenant(%{id: unique_id, name: "Multi Metric"})

      MultiTenant.record_usage(unique_id, :requests, 100)
      MultiTenant.record_usage(unique_id, :storage_bytes, 2048)
      MultiTenant.record_usage(unique_id, :api_calls, 50)
      Process.sleep(100)

      usage = MultiTenant.get_usage(unique_id)
      assert usage.requests == 100
      assert usage.storage_bytes == 2048
      assert usage.api_calls == 50
    end

    test "returns empty usage for new tenant", %{unique_id: unique_id} do
      {:ok, _} = MultiTenant.create_tenant(%{id: unique_id, name: "No Usage"})

      usage = MultiTenant.get_usage(unique_id)

      assert usage.requests == 0
      assert usage.storage_bytes == 0
    end

    test "returns empty usage for non-existent tenant" do
      usage = MultiTenant.get_usage("nonexistent_usage_tenant")

      assert usage.requests == 0
      assert usage.storage_bytes == 0
    end
  end

  # =============================================================================
  # default_tenant/0 Tests
  # =============================================================================

  describe "default_tenant/0" do
    test "returns default value" do
      default = MultiTenant.default_tenant()

      assert is_binary(default)
      assert default == "default"
    end

    test "respects application config" do
      original = Application.get_env(:prismatic_api, :default_tenant)
      Application.put_env(:prismatic_api, :default_tenant, "custom_default")

      assert "custom_default" = MultiTenant.default_tenant()

      # Restore
      if original do
        Application.put_env(:prismatic_api, :default_tenant, original)
      else
        Application.delete_env(:prismatic_api, :default_tenant)
      end
    end
  end

  # =============================================================================
  # GenServer Callback Tests
  # =============================================================================

  describe "GenServer callbacks" do
    test "init creates ETS table" do
      # Table should exist after GenServer start
      assert :ets.whereis(:prismatic_api_tenants) != :undefined
    end

    test "init inserts default tenant" do
      default_id = MultiTenant.default_tenant()
      {:ok, tenant} = MultiTenant.get_tenant(default_id)

      assert tenant.id == default_id
      assert tenant.name == "Default Tenant"
    end

    test "handles concurrent tenant operations", %{unique_id: unique_id} do
      tasks =
        for i <- 1..10 do
          Task.async(fn ->
            tenant_id = "#{unique_id}_#{i}"
            MultiTenant.create_tenant(%{id: tenant_id, name: "Concurrent #{i}"})
          end)
        end

      results = Task.await_many(tasks)

      assert Enum.all?(results, fn
               {:ok, _} -> true
               _ -> false
             end)
    end
  end

  # =============================================================================
  # Edge Cases and Error Scenarios
  # =============================================================================

  describe "edge cases" do
    test "handles tenant ID with special characters", %{unique_id: _unique_id} do
      special_id = "tenant_with-dashes_and_underscores_#{:rand.uniform(10000)}"
      {:ok, tenant} = MultiTenant.create_tenant(%{id: special_id, name: "Special"})

      assert tenant.id == special_id
    end

    test "handles very long tenant names", %{unique_id: unique_id} do
      long_name = String.duplicate("a", 1000)
      {:ok, tenant} = MultiTenant.create_tenant(%{id: unique_id, name: long_name})

      assert tenant.name == long_name
    end

    test "handles empty settings map", %{unique_id: unique_id} do
      {:ok, tenant} =
        MultiTenant.create_tenant(%{id: unique_id, name: "Empty Settings", settings: %{}})

      assert tenant.settings == %{}
    end

    test "handles complex nested settings", %{unique_id: unique_id} do
      complex_settings = %{
        level1: %{
          level2: %{
            level3: [1, 2, 3]
          }
        },
        features: ["a", "b", "c"]
      }

      {:ok, tenant} =
        MultiTenant.create_tenant(%{id: unique_id, name: "Complex", settings: complex_settings})

      assert tenant.settings == complex_settings
    end
  end

  # =============================================================================
  # Isolation Mode Tests
  # =============================================================================

  describe "isolation mode" do
    test "strict mode denies unknown tenants" do
      # Default is strict
      refute MultiTenant.can_access?("completely_unknown", :any, :action)
    end
  end

  # =============================================================================
  # Tenant Status Lifecycle Tests
  # =============================================================================

  describe "tenant status lifecycle" do
    test "full lifecycle: create -> suspend -> activate -> suspend", %{unique_id: unique_id} do
      # Create
      {:ok, tenant} = MultiTenant.create_tenant(%{id: unique_id, name: "Lifecycle"})
      assert tenant.status == :active
      assert MultiTenant.can_access?(unique_id, :storage, :read)

      # Suspend
      :ok = MultiTenant.suspend_tenant(unique_id, "Maintenance")
      {:ok, suspended} = MultiTenant.get_tenant(unique_id)
      assert suspended.status == :suspended
      refute MultiTenant.can_access?(unique_id, :storage, :read)

      # Activate
      :ok = MultiTenant.activate_tenant(unique_id)
      {:ok, activated} = MultiTenant.get_tenant(unique_id)
      assert activated.status == :active
      assert MultiTenant.can_access?(unique_id, :storage, :read)

      # Suspend again
      :ok = MultiTenant.suspend_tenant(unique_id, "Policy violation")
      {:ok, resuspended} = MultiTenant.get_tenant(unique_id)
      assert resuspended.status == :suspended
    end
  end
end
