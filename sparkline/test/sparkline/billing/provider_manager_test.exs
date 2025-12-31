defmodule Sparkline.Billing.ProviderManagerTest do
  use ExUnit.Case, async: true

  alias Sparkline.Billing.ProviderManager

  defmodule Workspace do
    defstruct [:id, :metadata, :external_customer_id]
  end

  describe "get_provider/1" do
    test "returns stripe as default provider" do
      workspace = %Workspace{id: "test-id", metadata: %{}}

      assert {:ok, provider} = ProviderManager.get_provider(workspace)
      assert provider == Sparkline.Billing.Providers.Stripe
    end

    test "returns workspace-specific provider when configured" do
      workspace = %Workspace{
        id: "test-id",
        metadata: %{"billing_provider" => "lemon_squeezy"}
      }

      assert {:ok, provider} = ProviderManager.get_provider(workspace)
      assert provider == Sparkline.Billing.Providers.LemonSqueezy
    end

    test "returns dodo provider when configured" do
      workspace = %Workspace{
        id: "test-id",
        metadata: %{"billing_provider" => "dodo"}
      }

      assert {:ok, provider} = ProviderManager.get_provider(workspace)
      assert provider == Sparkline.Billing.Providers.Dodo
    end

    test "falls back to default for invalid provider" do
      workspace = %Workspace{
        id: "test-id",
        metadata: %{"billing_provider" => "nonexistent"}
      }

      assert {:ok, provider} = ProviderManager.get_provider(workspace)
      assert provider == Sparkline.Billing.Providers.Stripe
    end
  end

  describe "get_provider_by_key/1" do
    test "returns correct provider for valid key" do
      assert {:ok, Sparkline.Billing.Providers.Stripe} =
               ProviderManager.get_provider_by_key(:stripe)

      assert {:ok, Sparkline.Billing.Providers.LemonSqueezy} =
               ProviderManager.get_provider_by_key(:lemon_squeezy)

      assert {:ok, Sparkline.Billing.Providers.Dodo} = ProviderManager.get_provider_by_key(:dodo)
    end

    test "returns error for invalid key" do
      assert {:error, :provider_not_found} = ProviderManager.get_provider_by_key(:invalid)
    end
  end

  describe "list_providers/0" do
    test "returns all available providers with status" do
      providers = ProviderManager.list_providers()

      assert length(providers) == 3
      assert Enum.find(providers, &(&1.key == :stripe))
      assert Enum.find(providers, &(&1.key == :lemon_squeezy))
      assert Enum.find(providers, &(&1.key == :dodo))

      Enum.each(providers, fn provider ->
        assert provider.module
        assert is_boolean(provider.available)
        assert is_boolean(provider.configured)
      end)
    end
  end

  describe "provider_available_in_region?/2" do
    test "stripe is globally available" do
      assert ProviderManager.provider_available_in_region?(:stripe, "US")
      assert ProviderManager.provider_available_in_region?(:stripe, "EU")
      assert ProviderManager.provider_available_in_region?(:stripe, "JP")
    end

    test "lemon_squeezy is globally available" do
      assert ProviderManager.provider_available_in_region?(:lemon_squeezy, "US")
      assert ProviderManager.provider_available_in_region?(:lemon_squeezy, "BR")
      assert ProviderManager.provider_available_in_region?(:lemon_squeezy, "IN")
    end

    test "dodo has regional restrictions" do
      assert ProviderManager.provider_available_in_region?(:dodo, "US")
      assert ProviderManager.provider_available_in_region?(:dodo, "UK")
      assert ProviderManager.provider_available_in_region?(:dodo, "CA")
      refute ProviderManager.provider_available_in_region?(:dodo, "CN")
      refute ProviderManager.provider_available_in_region?(:dodo, "RU")
    end
  end

  describe "route_webhook/2" do
    test "identifies stripe webhook from headers" do
      headers = %{"stripe-signature" => "whsec_test"}
      payload = %{"type" => "invoice.paid"}

      assert {:ok, :stripe, Sparkline.Billing.Providers.Stripe} =
               ProviderManager.route_webhook(headers, payload)
    end

    test "identifies lemon squeezy webhook from headers" do
      headers = %{"x-signature" => "ls_signature"}
      payload = %{"meta" => %{"event_name" => "subscription_created"}}

      assert {:ok, :lemon_squeezy, Sparkline.Billing.Providers.LemonSqueezy} =
               ProviderManager.route_webhook(headers, payload)
    end

    test "identifies lemon squeezy webhook from payload" do
      headers = %{}
      payload = %{"meta" => %{"event_name" => "order_created"}}

      assert {:ok, :lemon_squeezy, Sparkline.Billing.Providers.LemonSqueezy} =
               ProviderManager.route_webhook(headers, payload)
    end

    test "identifies dodo webhook" do
      headers = %{"x-dodo-signature" => "dodo_sig"}
      payload = %{}

      assert {:ok, :dodo, Sparkline.Billing.Providers.Dodo} =
               ProviderManager.route_webhook(headers, payload)
    end

    test "returns error when unable to determine provider" do
      headers = %{}
      payload = %{}

      assert {:error, :unable_to_determine_provider} =
               ProviderManager.route_webhook(headers, payload)
    end
  end

  describe "provider_supports?/2" do
    test "checks stripe capabilities" do
      assert ProviderManager.provider_supports?(:stripe, :subscriptions)
      assert ProviderManager.provider_supports?(:stripe, :usage_based_billing)
      assert ProviderManager.provider_supports?(:stripe, :customer_portal)
      assert ProviderManager.provider_supports?(:stripe, :tax_calculation)
    end

    test "checks lemon squeezy capabilities" do
      assert ProviderManager.provider_supports?(:lemon_squeezy, :subscriptions)
      assert ProviderManager.provider_supports?(:lemon_squeezy, :merchant_of_record)
      assert ProviderManager.provider_supports?(:lemon_squeezy, :global_tax_compliance)
      refute ProviderManager.provider_supports?(:lemon_squeezy, :usage_based_billing)
    end

    test "checks dodo capabilities" do
      assert ProviderManager.provider_supports?(:dodo, :subscriptions)
      assert ProviderManager.provider_supports?(:dodo, :basic_payments)
      refute ProviderManager.provider_supports?(:dodo, :customer_portal)
      refute ProviderManager.provider_supports?(:dodo, :tax_calculation)
    end
  end

  describe "provider_health/1" do
    test "returns health status for provider" do
      health = ProviderManager.provider_health(:stripe)

      assert health.provider == :stripe
      assert health.status in [:healthy, :unconfigured]
      assert is_boolean(health.configured)
      assert is_boolean(health.available)
      assert %DateTime{} = health.last_webhook
      assert is_float(health.error_rate)
      assert health.error_rate >= 0 and health.error_rate <= 1
    end
  end

  describe "validate_provider_config/1" do
    test "validates stripe configuration" do
      # Without config
      Application.delete_env(:sparkline, :stripe)

      assert {:error, :missing_stripe_credentials} =
               ProviderManager.validate_provider_config(:stripe)

      # With partial config
      Application.put_env(:sparkline, :stripe, %{api_key: "sk_test"})

      assert {:error, :missing_stripe_credentials} =
               ProviderManager.validate_provider_config(:stripe)

      # With full config
      Application.put_env(:sparkline, :stripe, %{
        api_key: "sk_test",
        webhook_secret: "whsec_test"
      })

      assert :ok = ProviderManager.validate_provider_config(:stripe)
    end

    test "validates lemon squeezy configuration" do
      Application.delete_env(:sparkline, :lemon_squeezy)

      assert {:error, :missing_lemon_squeezy_credentials} =
               ProviderManager.validate_provider_config(:lemon_squeezy)

      Application.put_env(:sparkline, :lemon_squeezy, %{
        api_key: "ls_test",
        store_id: "store_123"
      })

      assert :ok = ProviderManager.validate_provider_config(:lemon_squeezy)
    end

    test "validates dodo configuration" do
      Application.delete_env(:sparkline, :dodo)
      assert {:error, :missing_dodo_credentials} = ProviderManager.validate_provider_config(:dodo)

      Application.put_env(:sparkline, :dodo, %{api_key: "dodo_test"})
      assert :ok = ProviderManager.validate_provider_config(:dodo)
    end

    test "returns error for unknown provider" do
      assert {:error, :unknown_provider} = ProviderManager.validate_provider_config(:unknown)
    end
  end
end
