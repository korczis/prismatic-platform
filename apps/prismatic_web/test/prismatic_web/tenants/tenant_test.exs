defmodule PrismaticWeb.Tenants.TenantTest do
  use PrismaticWeb.DataCase

  alias PrismaticWeb.Tenants.Tenant

  describe "create_changeset/2" do
    test "creates valid changeset with required fields" do
      attrs = %{
        name: "Acme Corporation",
        contact_email: "admin@acme.com",
        subscription_tier: :starter
      }

      changeset = Tenant.create_changeset(%Tenant{}, attrs)

      assert changeset.valid?
      assert changeset.changes.name == "Acme Corporation"
      assert changeset.changes.contact_email == "admin@acme.com"
      assert changeset.changes.subscription_tier == :starter
    end

    test "generates slug from name" do
      attrs = %{
        name: "Acme Corporation Inc.",
        contact_email: "admin@acme.com",
        subscription_tier: :starter
      }

      changeset = Tenant.create_changeset(%Tenant{}, attrs)

      assert changeset.changes.slug == "acme-corporation-inc"
    end

    test "generates schema_name from slug" do
      attrs = %{
        name: "Acme Corporation",
        contact_email: "admin@acme.com",
        subscription_tier: :starter
      }

      changeset = Tenant.create_changeset(%Tenant{}, attrs)

      assert changeset.changes.schema_name == "tenant_acme-corporation"
    end

    test "sets trial period with 14-day expiration" do
      attrs = %{
        name: "Test Tenant",
        contact_email: "test@example.com",
        subscription_tier: :starter
      }

      changeset = Tenant.create_changeset(%Tenant{}, attrs)

      assert changeset.changes.lifecycle_state == :trial
      assert changeset.changes.trial_started_at
      assert changeset.changes.trial_ends_at

      # Verify 14-day trial period
      days_diff =
        DateTime.diff(
          changeset.changes.trial_ends_at,
          changeset.changes.trial_started_at,
          :day
        )

      assert days_diff == 14
    end

    test "sets starter tier quotas" do
      attrs = %{
        name: "Starter Tenant",
        contact_email: "starter@example.com",
        subscription_tier: :starter
      }

      changeset = Tenant.create_changeset(%Tenant{}, attrs)

      assert changeset.changes.max_users == 5
      assert changeset.changes.max_cases == 100
      # 1 GB
      assert changeset.changes.max_storage_bytes == 1_073_741_824
      assert changeset.changes.api_rate_limit == 1000
    end

    test "sets professional tier quotas" do
      attrs = %{
        name: "Pro Tenant",
        contact_email: "pro@example.com",
        subscription_tier: :professional
      }

      changeset = Tenant.create_changeset(%Tenant{}, attrs)

      assert changeset.changes.max_users == 25
      assert changeset.changes.max_cases == 1000
      # 10 GB
      assert changeset.changes.max_storage_bytes == 10 * 1024 * 1024 * 1024
      assert changeset.changes.api_rate_limit == 10_000
    end

    test "sets enterprise tier quotas" do
      attrs = %{
        name: "Enterprise Tenant",
        contact_email: "enterprise@example.com",
        subscription_tier: :enterprise
      }

      changeset = Tenant.create_changeset(%Tenant{}, attrs)

      assert changeset.changes.max_users == 999_999
      assert changeset.changes.max_cases == 999_999
      # 100 GB
      assert changeset.changes.max_storage_bytes == 100 * 1024 * 1024 * 1024
      assert changeset.changes.api_rate_limit == 100_000
    end

    test "sets starter tier features" do
      attrs = %{
        name: "Starter Tenant",
        contact_email: "starter@example.com",
        subscription_tier: :starter
      }

      changeset = Tenant.create_changeset(%Tenant{}, attrs)

      features = changeset.changes.features

      assert features["investigations"] == true
      assert features["advanced_search"] == false
      assert features["api_access"] == false
      assert features["sso"] == false
      assert features["audit_logs"] == true
    end

    test "sets professional tier features" do
      attrs = %{
        name: "Pro Tenant",
        contact_email: "pro@example.com",
        subscription_tier: :professional
      }

      changeset = Tenant.create_changeset(%Tenant{}, attrs)

      features = changeset.changes.features

      assert features["investigations"] == true
      assert features["advanced_search"] == true
      assert features["api_access"] == true
      assert features["sso"] == false
      assert features["audit_logs"] == true
      assert features["webhooks"] == true
    end

    test "sets enterprise tier features" do
      attrs = %{
        name: "Enterprise Tenant",
        contact_email: "enterprise@example.com",
        subscription_tier: :enterprise
      }

      changeset = Tenant.create_changeset(%Tenant{}, attrs)

      features = changeset.changes.features

      assert features["investigations"] == true
      assert features["advanced_search"] == true
      assert features["api_access"] == true
      assert features["sso"] == true
      assert features["audit_logs"] == true
      assert features["custom_branding"] == true
      assert features["webhooks"] == true
      assert features["advanced_analytics"] == true
    end

    test "requires name" do
      attrs = %{
        contact_email: "test@example.com",
        subscription_tier: :starter
      }

      changeset = Tenant.create_changeset(%Tenant{}, attrs)

      refute changeset.valid?
      assert "can't be blank" in errors_on(changeset).name
    end

    test "requires contact_email" do
      attrs = %{
        name: "Test Tenant",
        subscription_tier: :starter
      }

      changeset = Tenant.create_changeset(%Tenant{}, attrs)

      refute changeset.valid?
      assert "can't be blank" in errors_on(changeset).contact_email
    end

    test "validates contact_email format" do
      attrs = %{
        name: "Test Tenant",
        contact_email: "invalid-email",
        subscription_tier: :starter
      }

      changeset = Tenant.create_changeset(%Tenant{}, attrs)

      refute changeset.valid?
      assert "must be a valid email address" in errors_on(changeset).contact_email
    end

    test "validates billing_email format" do
      attrs = %{
        name: "Test Tenant",
        contact_email: "test@example.com",
        billing_email: "invalid-email",
        subscription_tier: :starter
      }

      changeset = Tenant.create_changeset(%Tenant{}, attrs)

      refute changeset.valid?
      assert "must be a valid email address" in errors_on(changeset).billing_email
    end
  end

  describe "update_changeset/2" do
    setup do
      tenant = build_tenant()
      {:ok, tenant: tenant}
    end

    test "updates tenant details", %{tenant: tenant} do
      attrs = %{
        company_name: "Updated Corp",
        contact_email: "updated@example.com",
        website: "https://example.com"
      }

      changeset = Tenant.update_changeset(tenant, attrs)

      assert changeset.valid?
      assert changeset.changes.company_name == "Updated Corp"
      assert changeset.changes.contact_email == "updated@example.com"
      assert changeset.changes.website == "https://example.com"
    end

    test "does not allow updating slug", %{tenant: tenant} do
      attrs = %{slug: "new-slug"}

      changeset = Tenant.update_changeset(tenant, attrs)

      # Slug should not be in changes
      refute Map.has_key?(changeset.changes, :slug)
    end

    test "does not allow updating schema_name", %{tenant: tenant} do
      attrs = %{schema_name: "new_schema"}

      changeset = Tenant.update_changeset(tenant, attrs)

      # schema_name should not be in changes
      refute Map.has_key?(changeset.changes, :schema_name)
    end
  end

  describe "tier_changeset/2" do
    setup do
      tenant = build_tenant(subscription_tier: :starter)
      {:ok, tenant: tenant}
    end

    test "upgrades tier and updates quotas", %{tenant: tenant} do
      changeset = Tenant.tier_changeset(tenant, :professional)

      assert changeset.valid?
      assert changeset.changes.subscription_tier == :professional
      assert changeset.changes.max_users == 25
      assert changeset.changes.max_cases == 1000
    end

    test "upgrades tier and updates features", %{tenant: tenant} do
      changeset = Tenant.tier_changeset(tenant, :professional)

      features = changeset.changes.features

      assert features["advanced_search"] == true
      assert features["api_access"] == true
    end

    test "downgrades tier and updates quotas", %{tenant: tenant} do
      tenant = %{tenant | subscription_tier: :professional}
      changeset = Tenant.tier_changeset(tenant, :starter)

      assert changeset.valid?
      assert changeset.changes.subscription_tier == :starter
      assert changeset.changes.max_users == 5
      assert changeset.changes.max_cases == 100
    end
  end

  describe "lifecycle_changeset/3" do
    setup do
      tenant = build_tenant(lifecycle_state: :trial)
      {:ok, tenant: tenant}
    end

    test "transitions to active state", %{tenant: tenant} do
      changeset = Tenant.lifecycle_changeset(tenant, :active)

      assert changeset.valid?
      assert changeset.changes.lifecycle_state == :active
      assert changeset.changes.activated_at
    end

    test "transitions to suspended state", %{tenant: tenant} do
      tenant = %{tenant | lifecycle_state: :active}
      changeset = Tenant.lifecycle_changeset(tenant, :suspended)

      assert changeset.valid?
      assert changeset.changes.lifecycle_state == :suspended
      assert changeset.changes.suspended_at
    end

    test "transitions to cancelled state", %{tenant: tenant} do
      tenant = %{tenant | lifecycle_state: :active}
      changeset = Tenant.lifecycle_changeset(tenant, :cancelled)

      assert changeset.valid?
      assert changeset.changes.lifecycle_state == :cancelled
      assert changeset.changes.cancelled_at
    end

    test "transitions to deleted state", %{tenant: tenant} do
      tenant = %{tenant | lifecycle_state: :cancelled}
      changeset = Tenant.lifecycle_changeset(tenant, :deleted)

      assert changeset.valid?
      assert changeset.changes.lifecycle_state == :deleted
      assert changeset.changes.deleted_at
    end
  end

  describe "usage_changeset/2" do
    setup do
      tenant = build_tenant()
      {:ok, tenant: tenant}
    end

    test "updates usage metrics", %{tenant: tenant} do
      attrs = %{
        current_users: 3,
        current_cases: 50,
        current_storage_bytes: 500_000_000
      }

      changeset = Tenant.usage_changeset(tenant, attrs)

      assert changeset.valid?
      assert changeset.changes.current_users == 3
      assert changeset.changes.current_cases == 50
      assert changeset.changes.current_storage_bytes == 500_000_000
    end

    test "validates non-negative usage values", %{tenant: tenant} do
      attrs = %{current_users: -1}

      changeset = Tenant.usage_changeset(tenant, attrs)

      refute changeset.valid?
      assert "must be greater than or equal to 0" in errors_on(changeset).current_users
    end
  end

  describe "check_quotas/1" do
    test "returns :ok when within limits" do
      tenant = %Tenant{
        max_users: 10,
        current_users: 5,
        max_cases: 100,
        current_cases: 50,
        max_storage_bytes: 1_000_000_000,
        current_storage_bytes: 500_000_000
      }

      assert Tenant.check_quotas(tenant) == {:ok, :within_limits}
    end

    test "returns error when users quota exceeded" do
      tenant = %Tenant{
        max_users: 10,
        current_users: 11,
        max_cases: 100,
        current_cases: 50,
        max_storage_bytes: 1_000_000_000,
        current_storage_bytes: 500_000_000
      }

      assert Tenant.check_quotas(tenant) == {:error, :quota_exceeded, :users}
    end

    test "returns error when cases quota exceeded" do
      tenant = %Tenant{
        max_users: 10,
        current_users: 5,
        max_cases: 100,
        current_cases: 101,
        max_storage_bytes: 1_000_000_000,
        current_storage_bytes: 500_000_000
      }

      assert Tenant.check_quotas(tenant) == {:error, :quota_exceeded, :cases}
    end

    test "returns error when storage quota exceeded" do
      tenant = %Tenant{
        max_users: 10,
        current_users: 5,
        max_cases: 100,
        current_cases: 50,
        max_storage_bytes: 1_000_000_000,
        current_storage_bytes: 1_000_000_001
      }

      assert Tenant.check_quotas(tenant) == {:error, :quota_exceeded, :storage}
    end
  end

  describe "feature_enabled?/2" do
    test "returns true for enabled feature" do
      tenant = %Tenant{
        features: %{
          "investigations" => true,
          "api_access" => false
        }
      }

      assert Tenant.feature_enabled?(tenant, "investigations")
    end

    test "returns false for disabled feature" do
      tenant = %Tenant{
        features: %{
          "investigations" => true,
          "api_access" => false
        }
      }

      refute Tenant.feature_enabled?(tenant, "api_access")
    end

    test "returns false for non-existent feature" do
      tenant = %Tenant{features: %{}}

      refute Tenant.feature_enabled?(tenant, "non_existent_feature")
    end
  end

  describe "active?/1" do
    test "returns true for trial state" do
      tenant = %Tenant{lifecycle_state: :trial}

      assert Tenant.active?(tenant)
    end

    test "returns true for active state" do
      tenant = %Tenant{lifecycle_state: :active}

      assert Tenant.active?(tenant)
    end

    test "returns false for suspended state" do
      tenant = %Tenant{lifecycle_state: :suspended}

      refute Tenant.active?(tenant)
    end

    test "returns false for cancelled state" do
      tenant = %Tenant{lifecycle_state: :cancelled}

      refute Tenant.active?(tenant)
    end

    test "returns false for deleted state" do
      tenant = %Tenant{lifecycle_state: :deleted}

      refute Tenant.active?(tenant)
    end
  end

  describe "trial_expired?/1" do
    test "returns true when trial has expired" do
      tenant = %Tenant{
        lifecycle_state: :trial,
        trial_ends_at: DateTime.add(DateTime.utc_now(), -1, :day)
      }

      assert Tenant.trial_expired?(tenant)
    end

    test "returns false when trial has not expired" do
      tenant = %Tenant{
        lifecycle_state: :trial,
        trial_ends_at: DateTime.add(DateTime.utc_now(), 7, :day)
      }

      refute Tenant.trial_expired?(tenant)
    end

    test "returns false for non-trial tenant" do
      tenant = %Tenant{
        lifecycle_state: :active,
        trial_ends_at: DateTime.add(DateTime.utc_now(), -1, :day)
      }

      refute Tenant.trial_expired?(tenant)
    end
  end

  # Helper to build a Tenant struct with defaults (replaces ExMachina insert/1,2)
  defp build_tenant(overrides \\ []) do
    overrides = Map.new(overrides)
    unique = System.unique_integer([:positive])

    now = DateTime.utc_now() |> DateTime.truncate(:second)

    defaults = %{
      id: Ecto.UUID.generate(),
      name: Map.get(overrides, :name, "Test Tenant #{unique}"),
      slug: Map.get(overrides, :slug, "test-tenant-#{unique}"),
      schema_name: Map.get(overrides, :schema_name, "tenant_test-tenant-#{unique}"),
      contact_email: Map.get(overrides, :contact_email, "tenant#{unique}@example.com"),
      subscription_tier: Map.get(overrides, :subscription_tier, :starter),
      lifecycle_state: Map.get(overrides, :lifecycle_state, :trial),
      trial_started_at: Map.get(overrides, :trial_started_at, now),
      trial_ends_at: Map.get(overrides, :trial_ends_at, DateTime.add(now, 14, :day)),
      max_users: Map.get(overrides, :max_users, 5),
      max_cases: Map.get(overrides, :max_cases, 100),
      max_storage_bytes: Map.get(overrides, :max_storage_bytes, 1_073_741_824),
      api_rate_limit: Map.get(overrides, :api_rate_limit, 1000),
      current_users: Map.get(overrides, :current_users, 0),
      current_cases: Map.get(overrides, :current_cases, 0),
      current_storage_bytes: Map.get(overrides, :current_storage_bytes, 0),
      features: Map.get(overrides, :features, %{"investigations" => true, "audit_logs" => true}),
      inserted_at: now,
      updated_at: now
    }

    struct(Tenant, defaults)
  end
end
