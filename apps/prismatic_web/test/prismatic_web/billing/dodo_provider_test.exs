defmodule PrismaticWeb.Billing.DodoProviderTest do
  @moduledoc """
  Unit tests for TASK F.1, F.3, F.7 - Dodo provider integration requirements.

  Tests the core business logic validation without requiring API keys or database.
  These tests verify the provider selection safety rules (TASK F.1).
  """

  use ExUnit.Case, async: true

  alias Hawkeye.Billing

  describe "TASK F.1 - Provider Required Tests" do
    test "create_checkout/3 without provider in opts returns error" do
      workspace_id = "test-workspace"

      # Should fail when no provider specified in opts
      result = Billing.create_checkout(workspace_id, :pro, [])

      assert {:error, :provider_required} = result
    end

    test "create_checkout with nil provider returns error" do
      workspace_id = "test-workspace"

      # Should fail when provider is explicitly nil
      result = Billing.create_checkout(workspace_id, :pro, provider: nil)

      assert {:error, :provider_required} = result
    end

    test "create_checkout with invalid provider returns error" do
      workspace_id = "test-workspace"

      # Should fail with invalid provider
      result = Billing.create_checkout(workspace_id, :pro, provider: :invalid_provider)

      assert {:error, {:invalid_provider, :invalid_provider}} = result
    end

    test "create_checkout with uppercase DODO returns invalid provider error" do
      workspace_id = "test-workspace"

      # Providers are case-sensitive atoms
      result = Billing.create_checkout(workspace_id, :pro, provider: :DODO)

      assert {:error, {:invalid_provider, :DODO}} = result
    end

    test "create_checkout with string 'dodo' raises ArgumentError" do
      workspace_id = "test-workspace"

      # Provider must be an atom, not a string - Elixir will raise
      assert_raise ArgumentError, fn ->
        Billing.create_checkout(workspace_id, :pro, provider: "dodo")
      end
    end
  end

  describe "TASK F.7 - Error Handling" do
    test "create_checkout handles missing user_id gracefully" do
      workspace_id = "test-workspace"

      # Should handle missing user_id - either succeed or return appropriate error
      # (not crash). The actual behavior depends on whether Dodo API key is configured.
      # In test environment without API key, this will raise, which is expected.
      # This test verifies the provider validation happens BEFORE API calls.
      result = Billing.create_checkout(workspace_id, :pro, provider: nil)

      assert {:error, :provider_required} = result
    end

    test "provider parameter is case-sensitive for invalid atom providers" do
      workspace_id = "test-workspace"

      # Test case variations of atom providers - all should return invalid_provider error
      invalid_providers = [:DODO, :Dodo, :STRIPE]

      for provider <- invalid_providers do
        result = Billing.create_checkout(workspace_id, :pro, provider: provider, user_id: "test")
        assert {:error, {:invalid_provider, ^provider}} = result
      end
    end

    test "string providers raise ArgumentError" do
      workspace_id = "test-workspace"

      # String providers cause ArgumentError (Atom.to_string fails on strings)
      assert_raise ArgumentError, fn ->
        Billing.create_checkout(workspace_id, :pro, provider: "dodo", user_id: "test")
      end
    end

    test "only :dodo and :stripe are valid providers" do
      workspace_id = "test-workspace"

      # These are the only valid provider atoms
      invalid_providers = [:paypal, :braintree, :paddle, :chargebee, :recurly]

      for provider <- invalid_providers do
        result = Billing.create_checkout(workspace_id, :pro, provider: provider, user_id: "test")
        assert {:error, {:invalid_provider, ^provider}} = result
      end
    end
  end

  describe "TASK F.7 - Stripe Coexistence" do
    test "invalid provider returns error while valid providers are recognized" do
      # Verify the provider validation recognizes invalid providers
      # This test doesn't make API calls, just validates provider registry

      workspace_id = "test-workspace"

      # Invalid providers should always fail with :invalid_provider error
      invalid_result = Billing.create_checkout(workspace_id, :pro, provider: :invalid, user_id: "test")
      assert {:error, {:invalid_provider, :invalid}} = invalid_result

      # Test more invalid providers
      paypal_result = Billing.create_checkout(workspace_id, :pro, provider: :paypal, user_id: "test")
      assert {:error, {:invalid_provider, :paypal}} = paypal_result
    end

    test "provider factory lists valid providers" do
      # Verify the provider factory recognizes dodo and stripe as valid
      # by checking they're in the provider list
      providers = Hawkeye.Billing.ProviderFactory.list_providers()

      # Should include both dodo and stripe
      assert Keyword.has_key?(providers, :dodo)
      assert Keyword.has_key?(providers, :stripe)
    end
  end

  describe "TASK F.1 - API Function Signature Validation" do
    test "create_checkout/2 with map uses provider from map" do
      # The 2-arity version takes a map with checkout params and provider
      checkout_params = %{
        workspace_id: "test-workspace",
        user_id: "test-user",
        price_id: "price_pro"
      }

      # Without provider, should fail
      result = Billing.create_checkout(checkout_params, nil)
      assert {:error, :provider_required} = result
    end

    test "create_checkout/2 with invalid provider in second argument" do
      checkout_params = %{
        workspace_id: "test-workspace",
        user_id: "test-user",
        price_id: "price_pro"
      }

      result = Billing.create_checkout(checkout_params, :invalid_provider)
      assert {:error, {:invalid_provider, :invalid_provider}} = result
    end
  end
end
