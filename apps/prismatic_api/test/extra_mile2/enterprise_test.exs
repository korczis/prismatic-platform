defmodule PrismaticApi.ExtraMile2.EnterpriseTest do
  @moduledoc """
  Tests for Extra Mile 2 Enterprise Features.

  Tests multi-tenancy, API key management, and rate limit tiers.
  """

  use ExUnit.Case, async: false

  alias PrismaticApi.Enterprise.{MultiTenant, ApiKeyManager, RateLimitTiers}

  describe "RateLimitTiers.get_tier/1" do
    test "returns free tier config" do
      tier = RateLimitTiers.get_tier(:free)

      assert tier.name == :free
      assert tier.requests_per_minute == 60
      assert tier.burst_capacity == 10
      assert tier.daily_quota == 10_000
      assert :rest_api in tier.features
    end

    test "returns pro tier config" do
      tier = RateLimitTiers.get_tier(:pro)

      assert tier.name == :pro
      assert tier.requests_per_minute == 600
      assert tier.burst_capacity == 100
      assert :graphql in tier.features
      assert :webhooks in tier.features
    end

    test "returns enterprise tier config" do
      tier = RateLimitTiers.get_tier(:enterprise)

      assert tier.name == :enterprise
      assert tier.requests_per_minute == 6_000
      assert tier.daily_quota == :unlimited
      assert :realtime in tier.features
      assert :sla in tier.features
    end

    test "returns unlimited tier config" do
      tier = RateLimitTiers.get_tier(:unlimited)

      assert tier.requests_per_minute == :unlimited
      assert tier.daily_quota == :unlimited
    end
  end

  describe "RateLimitTiers.all_tiers/0" do
    test "returns all tier configurations" do
      tiers = RateLimitTiers.all_tiers()

      assert Map.has_key?(tiers, :free)
      assert Map.has_key?(tiers, :pro)
      assert Map.has_key?(tiers, :enterprise)
      assert Map.has_key?(tiers, :unlimited)
    end
  end

  describe "ApiKeyManager scope validation" do
    test "valid_scopes returns all valid scopes" do
      scopes = ApiKeyManager.valid_scopes()

      assert :read in scopes
      assert :write in scopes
      assert :admin in scopes
      assert :graphql in scopes
      assert :realtime in scopes
    end
  end

  describe "ApiKeyManager.has_scope?/2" do
    test "checks direct scope" do
      key_data = %{scopes: [:read, :write]}

      assert ApiKeyManager.has_scope?(key_data, :read)
      assert ApiKeyManager.has_scope?(key_data, :write)
      refute ApiKeyManager.has_scope?(key_data, :admin)
    end

    test "admin scope grants all permissions" do
      key_data = %{scopes: [:admin]}

      assert ApiKeyManager.has_scope?(key_data, :read)
      assert ApiKeyManager.has_scope?(key_data, :write)
      assert ApiKeyManager.has_scope?(key_data, :graphql)
    end
  end

  describe "MultiTenant.default_tenant/0" do
    test "returns default tenant id" do
      default = MultiTenant.default_tenant()
      assert is_binary(default)
      assert default == "default"
    end
  end

  describe "MultiTenant.with_tenant/2" do
    test "sets tenant context during execution" do
      result =
        MultiTenant.with_tenant("test_tenant", fn ->
          MultiTenant.get_current_tenant()
        end)

      assert result == "test_tenant"
    end

    test "restores previous tenant after execution" do
      MultiTenant.set_current_tenant("original")

      MultiTenant.with_tenant("nested", fn ->
        assert MultiTenant.get_current_tenant() == "nested"
      end)

      assert MultiTenant.get_current_tenant() == "original"
    end

    test "clears tenant if there was none before" do
      Process.delete(:prismatic_api_current_tenant)

      MultiTenant.with_tenant("temporary", fn ->
        assert MultiTenant.get_current_tenant() == "temporary"
      end)

      assert MultiTenant.get_current_tenant() == nil
    end
  end

  describe "MultiTenant.set_current_tenant/1 and get_current_tenant/0" do
    test "sets and gets tenant" do
      :ok = MultiTenant.set_current_tenant("my_tenant")
      assert MultiTenant.get_current_tenant() == "my_tenant"
    end

    test "returns nil when not set" do
      Process.delete(:prismatic_api_current_tenant)
      assert MultiTenant.get_current_tenant() == nil
    end
  end

  describe "MultiTenant.pattern_matches?/2" do
    # Pattern matching is used internally, test via SubscriptionManager
  end
end
