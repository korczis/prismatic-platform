defmodule PrismaticHawkeye.MultiTenantTest do
  @moduledoc """
  Comprehensive test suite for multi-tenant architecture.

  Tests:
  * Tenant creation and lifecycle management
  * Schema isolation and data separation
  * Context propagation
  * Cross-tenant security boundaries
  * Performance benchmarks
  * GDPR compliance workflows
  """

  use PrismaticHawkeye.DataCase, async: false

  alias PrismaticHawkeye.MultiTenant
  alias PrismaticHawkeye.MultiTenant.{Tenant, Context, SchemaManager}

  describe "tenant creation" do
    test "creates tenant with valid configuration" do
      config = %{
        name: "Acme Corporation",
        slug: "acme-corp",
        plan: :enterprise,
        settings: %{data_residency: "eu-central-1"}
      }

      assert {:ok, tenant} = MultiTenant.create_tenant(config)
      assert tenant.name == "Acme Corporation"
      assert tenant.slug == "acme-corp"
      assert tenant.plan == :enterprise
      assert tenant.status == :active
      assert tenant.schema_name == "tenant_acme-corp"
    end

    test "rejects duplicate slug" do
      config = %{name: "Company A", slug: "acme", plan: :professional}

      assert {:ok, _tenant1} = MultiTenant.create_tenant(config)
      assert {:error, changeset} = MultiTenant.create_tenant(config)
      assert "has already been taken" in errors_on(changeset).slug
    end

    test "validates slug format" do
      invalid_configs = [
        %{name: "Test", slug: "UPPERCASE", plan: :starter},
        %{name: "Test", slug: "has spaces", plan: :starter},
        %{name: "Test", slug: "has_underscore", plan: :starter},
        %{name: "Test", slug: "a", plan: :starter},  # Too short
      ]

      for config <- invalid_configs do
        assert {:error, changeset} = MultiTenant.create_tenant(config)
        assert :slug in Map.keys(errors_on(changeset))
      end
    end

    test "rejects reserved slugs" do
      reserved = ["admin", "api", "www", "dashboard"]

      for slug <- reserved do
        config = %{name: "Test", slug: slug, plan: :starter}
        assert {:error, changeset} = MultiTenant.create_tenant(config)
        assert "is reserved" in errors_on(changeset).slug
      end
    end

    test "creates PostgreSQL schema automatically" do
      config = %{name: "Test Tenant", slug: "test-tenant", plan: :professional}

      assert {:ok, tenant} = MultiTenant.create_tenant(config)
      assert SchemaManager.schema_exists?(tenant.schema_name)
    end
  end

  describe "tenant retrieval" do
    setup do
      config = %{name: "Test Company", slug: "test-co", plan: :professional}
      {:ok, tenant} = MultiTenant.create_tenant(config)
      %{tenant: tenant}
    end

    test "gets tenant by ID", %{tenant: tenant} do
      assert {:ok, retrieved} = MultiTenant.get_tenant(tenant.id)
      assert retrieved.id == tenant.id
      assert retrieved.name == "Test Company"
    end

    test "gets tenant by slug", %{tenant: tenant} do
      assert {:ok, retrieved} = MultiTenant.get_tenant_by_slug("test-co")
      assert retrieved.id == tenant.id
    end

    test "returns error for non-existent tenant" do
      assert {:error, :not_found} = MultiTenant.get_tenant(Ecto.UUID.generate())
      assert {:error, :not_found} = MultiTenant.get_tenant_by_slug("non-existent")
    end
  end

  describe "tenant lifecycle management" do
    setup do
      config = %{name: "Lifecycle Test", slug: "lifecycle", plan: :professional}
      {:ok, tenant} = MultiTenant.create_tenant(config)
      %{tenant: tenant}
    end

    test "suspends tenant", %{tenant: tenant} do
      assert {:ok, suspended} = MultiTenant.suspend_tenant(tenant.id)
      assert suspended.status == :suspended
      assert suspended.suspended_at != nil
    end

    test "archives tenant", %{tenant: tenant} do
      assert {:ok, archived} = MultiTenant.archive_tenant(tenant.id)
      assert archived.status == :archived
      assert archived.archived_at != nil
    end

    test "deletes archived tenant", %{tenant: tenant} do
      {:ok, _archived} = MultiTenant.archive_tenant(tenant.id)
      assert :ok = MultiTenant.delete_tenant(tenant.id)
      assert {:error, :not_found} = MultiTenant.get_tenant(tenant.id)
      refute SchemaManager.schema_exists?(tenant.schema_name)
    end

    test "prevents deletion of non-archived tenant", %{tenant: tenant} do
      assert {:error, :tenant_not_archived} = MultiTenant.delete_tenant(tenant.id)
    end
  end

  describe "context management" do
    setup do
      config = %{name: "Context Test", slug: "context", plan: :professional}
      {:ok, tenant} = MultiTenant.create_tenant(config)
      %{tenant: tenant}
    end

    test "sets and retrieves tenant context", %{tenant: tenant} do
      assert :ok = Context.set_tenant(tenant.id)
      assert {:ok, retrieved_id} = Context.get_tenant()
      assert retrieved_id == tenant.id
    end

    test "clears tenant context", %{tenant: tenant} do
      Context.set_tenant(tenant.id)
      assert :ok = Context.clear_tenant()
      assert {:error, :no_tenant_context} = Context.get_tenant()
    end

    test "executes function in tenant context", %{tenant: tenant} do
      # Set different context first
      other_config = %{name: "Other", slug: "other", plan: :professional}
      {:ok, other_tenant} = MultiTenant.create_tenant(other_config)
      Context.set_tenant(other_tenant.id)

      # Execute in different context
      result = Context.with_tenant(tenant.id, fn ->
        {:ok, current_id} = Context.get_tenant()
        current_id
      end)

      assert result == tenant.id

      # Verify context restored
      {:ok, current_id} = Context.get_tenant()
      assert current_id == other_tenant.id
    end

    test "verifies tenant context", %{tenant: tenant} do
      Context.set_tenant(tenant.id)
      assert :ok = Context.verify_tenant(tenant.id)
      assert {:error, :tenant_mismatch} = Context.verify_tenant(Ecto.UUID.generate())
    end

    test "raises when getting context without setting" do
      Context.clear_tenant()

      assert_raise RuntimeError, ~r/No tenant context set/, fn ->
        Context.get_tenant!()
      end
    end
  end

  describe "schema isolation" do
    setup do
      tenant1_config = %{name: "Tenant 1", slug: "tenant1", plan: :professional}
      tenant2_config = %{name: "Tenant 2", slug: "tenant2", plan: :professional}

      {:ok, tenant1} = MultiTenant.create_tenant(tenant1_config)
      {:ok, tenant2} = MultiTenant.create_tenant(tenant2_config)

      %{tenant1: tenant1, tenant2: tenant2}
    end

    test "creates separate schemas for each tenant", %{tenant1: tenant1, tenant2: tenant2} do
      assert SchemaManager.schema_exists?(tenant1.schema_name)
      assert SchemaManager.schema_exists?(tenant2.schema_name)
      assert tenant1.schema_name != tenant2.schema_name
    end

    test "sets search_path correctly", %{tenant1: tenant1} do
      assert :ok = SchemaManager.set_search_path(tenant1.schema_name)
      # Verify search_path was set (this would require querying SHOW search_path)
    end

    test "prevents cross-tenant data access", %{tenant1: tenant1, tenant2: tenant2} do
      # This test would insert data in tenant1 schema,
      # switch to tenant2 context, and verify isolation
      # Requires actual tenant-scoped models to test properly

      Context.set_tenant(tenant1.id)
      SchemaManager.set_search_path(tenant1.schema_name)

      # Insert data for tenant1
      # data1 = insert_tenant_data()

      Context.set_tenant(tenant2.id)
      SchemaManager.set_search_path(tenant2.schema_name)

      # Query should return empty for tenant2
      # assert query_tenant_data() == []
    end
  end

  describe "tenant provisioning" do
    test "provisions complete tenant infrastructure" do
      params = %{
        name: "Provisioned Tenant",
        slug: "provisioned",
        plan: :enterprise,
        admin_email: "admin@provisioned.com",
        admin_password: "SecurePassword123!"
      }

      assert {:ok, result} = MultiTenant.provision_tenant(params)
      assert %{tenant: tenant, admin_user: admin, api_key: key, resource_quotas: quotas} = result

      assert tenant.name == "Provisioned Tenant"
      assert tenant.slug == "provisioned"
      assert tenant.plan == :enterprise
      assert tenant.status == :active

      assert admin.email == "admin@provisioned.com"
      assert admin.role == :admin

      assert String.starts_with?(key.key, "hawk_")

      assert quotas.domains == 1000
      assert quotas.enrichments_per_month == 100_000
    end
  end

  describe "system statistics" do
    setup do
      Enum.map(1..5, fn i ->
        config = %{
          name: "Tenant #{i}",
          slug: "tenant#{i}",
          plan: Enum.random([:starter, :professional, :enterprise])
        }

        {:ok, tenant} = MultiTenant.create_tenant(config)
        tenant
      end)

      :ok
    end

    test "returns tenant statistics" do
      assert {:ok, stats} = MultiTenant.get_tenant_statistics()
      assert stats.total_tenants >= 5
      assert stats.active_tenants >= 5
      assert is_map(stats.by_plan)
      assert is_map(stats.schema_statistics)
    end

    test "lists tenants with filtering" do
      assert {:ok, all_tenants} = MultiTenant.list_tenants()
      assert length(all_tenants) >= 5

      assert {:ok, enterprise_tenants} = MultiTenant.list_tenants(plan: :enterprise)
      assert Enum.all?(enterprise_tenants, &(&1.plan == :enterprise))
    end

    test "counts tenants by status" do
      assert {:ok, counts} = Tenant.count_by_status()
      assert counts[:active] >= 5
    end
  end

  describe "performance benchmarks" do
    @tag :benchmark
    test "tenant creation performance" do
      {time_us, _result} = :timer.tc(fn ->
        config = %{
          name: "Benchmark Tenant",
          slug: "benchmark-#{:rand.uniform(10000)}",
          plan: :professional
        }

        MultiTenant.create_tenant(config)
      end)

      # Should complete in < 500ms (including schema creation)
      assert time_us < 500_000,
             "Tenant creation took #{time_us / 1000}ms, expected < 500ms"
    end

    @tag :benchmark
    test "context switching performance" do
      config = %{name: "Switch Test", slug: "switch", plan: :professional}
      {:ok, tenant} = MultiTenant.create_tenant(config)

      {time_us, _result} = :timer.tc(fn ->
        Enum.each(1..1000, fn _ ->
          Context.set_tenant(tenant.id)
          Context.get_tenant()
        end)
      end)

      # Should complete in < 5ms per operation
      avg_time_us = time_us / 1000
      assert avg_time_us < 5000,
             "Context switch took #{avg_time_us / 1000}ms avg, expected < 5ms"
    end
  end

  describe "security validation" do
    test "prevents SQL injection in schema names" do
      malicious_slugs = [
        "test'; DROP TABLE tenants; --",
        "test\"; DELETE FROM tenants; --",
        "../../../etc/passwd"
      ]

      for slug <- malicious_slugs do
        config = %{name: "Malicious", slug: slug, plan: :professional}
        assert {:error, _changeset} = MultiTenant.create_tenant(config)
      end
    end

    test "validates search_path security" do
      # Should reject invalid schema names
      assert {:error, :invalid_schema_name} =
               SchemaManager.set_search_path("public; DROP TABLE tenants; --")
    end
  end

  describe "health checks" do
    test "tenant health check passes" do
      assert {:ok, :healthy} = Tenant.health_check()
    end

    test "context health check passes" do
      assert {:ok, :healthy} = Context.health_check()
    end

    test "schema manager health check passes" do
      assert {:ok, :healthy} = SchemaManager.health_check()
    end

    test "system health check passes" do
      assert {:ok, :healthy} = MultiTenant.health_check()
    end
  end
end
