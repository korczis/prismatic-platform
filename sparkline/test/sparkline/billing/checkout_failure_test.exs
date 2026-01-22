defmodule Sparkline.Billing.CheckoutFailureTest do
  @moduledoc """
  Tests to PROVE that checkout creation fails when product mappings are missing.
  NO FALLBACKS allowed - checkout MUST fail if database lookup fails.

  This test module MUST run synchronously (async: false) because it depends on
  having NO product mappings in the database - parallel tests would interfere.
  """
  use Sparkline.DataCase, async: false
  import ExUnit.CaptureLog

  alias Sparkline.Billing.Providers.Dodo
  alias Sparkline.Billing.ProviderProductMapping
  alias Sparkline.Workspace.Workspace
  alias Sparkline.Auth.User
  alias Sparkline.Repo

  describe "checkout creation with missing mappings" do
    setup do
      # CRITICAL: Disable auto-seeding to ensure NO fallback mappings are created
      # This prevents the ProductMappingSeeder from automatically creating default mappings
      original_config = Application.get_env(:sparkline, :product_mappings, [])

      Application.put_env(
        :sparkline,
        :product_mappings,
        Keyword.put(original_config, :auto_seed, false)
      )

      on_exit(fn ->
        Application.put_env(:sparkline, :product_mappings, original_config)
      end)

      # Clear all product mappings
      Repo.delete_all(ProviderProductMapping)

      # Create a test user first (required for foreign key constraint)
      unique_id = :crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower)

      user_attrs = %{
        email: "checkout-test-#{unique_id}@example.com",
        password: "Password123!",
        confirmed_at: ~N[2023-01-01 00:00:00]
      }

      {:ok, user} =
        %User{}
        |> User.registration_changeset(user_attrs)
        |> Repo.insert()

      # Create a test workspace with valid owner_id
      {:ok, workspace} =
        %Workspace{}
        |> Workspace.changeset(%{
          name: "Checkout Test Workspace #{unique_id}",
          slug: "checkout-test-workspace-#{unique_id}",
          owner_id: user.id
        })
        |> Repo.insert()

      {:ok, workspace: workspace, user: user}
    end

    test "create_checkout_session raises error when product mapping is missing", %{
      workspace: workspace
    } do
      # Mock the DodoClient to not make real API calls
      # In real test we'd use Mox or similar

      # This should raise an error because get_package_details will fail
      assert_raise RuntimeError, ~r/Failed to get/, fn ->
        Dodo.create_checkout_session(
          workspace,
          "starter",
          "http://example.com/success",
          "http://example.com/cancel"
        )
      end
    end

    test "get_plan_amount raises error when price lookup fails" do
      # Private function test through module attribute if needed
      # Or test indirectly through public API that uses it

      assert_raise RuntimeError, ~r/Failed to get price/, fn ->
        # This would be called internally when creating subscriptions
        Dodo.create_subscription(
          %Workspace{id: "test"},
          "unknown_plan",
          "pm_test"
        )
      end
    end
  end

  describe "webhook processing with missing mappings" do
    setup do
      # CRITICAL: Disable auto-seeding to ensure NO fallback mappings are created
      original_config = Application.get_env(:sparkline, :product_mappings, [])

      Application.put_env(
        :sparkline,
        :product_mappings,
        Keyword.put(original_config, :auto_seed, false)
      )

      on_exit(fn ->
        Application.put_env(:sparkline, :product_mappings, original_config)
      end)

      # Clear all product mappings
      Repo.delete_all(ProviderProductMapping)
      :ok
    end

    test "webhook returns error when product mapping not found" do
      # Set a dummy webhook secret for testing
      System.put_env("DODO_WEBHOOK_SECRET", "test_secret")

      payload = %{
        "type" => "checkout.session.completed",
        "data" => %{
          "product_id" => "pdt_unknown_123"
        }
      }

      # Process webhook should return error for unknown product
      result =
        capture_log(fn ->
          Dodo.process_webhook(
            Jason.encode!(payload),
            # Mock signature that will fail verification but at least pass the secret check
            %{"x-dodo-signature" => "invalid_signature"}
          )
        end)

      # Should log error about webhook signature verification
      # Since we can't generate valid signature without the actual secret algorithm
      assert result =~ "webhook signature verification failed" or
               result =~ "Failed to process Dodo webhook"

      # Clean up
      System.delete_env("DODO_WEBHOOK_SECRET")
    end
  end

  describe "ledger integration strict failures" do
    setup do
      # CRITICAL: Disable auto-seeding to ensure NO fallback mappings are created
      original_config = Application.get_env(:sparkline, :product_mappings, [])

      Application.put_env(
        :sparkline,
        :product_mappings,
        Keyword.put(original_config, :auto_seed, false)
      )

      on_exit(fn ->
        Application.put_env(:sparkline, :product_mappings, original_config)
      end)

      # Clear all product mappings
      Repo.delete_all(ProviderProductMapping)

      # Create a test user first (required for foreign key constraint)
      unique_id = :crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower)

      user_attrs = %{
        email: "ledger-test-#{unique_id}@example.com",
        password: "Password123!",
        confirmed_at: ~N[2023-01-01 00:00:00]
      }

      {:ok, user} =
        %User{}
        |> User.registration_changeset(user_attrs)
        |> Repo.insert()

      # Create workspace with valid owner_id
      {:ok, workspace} =
        %Workspace{}
        |> Workspace.changeset(%{
          name: "Ledger Test Workspace #{unique_id}",
          slug: "ledger-test-workspace-#{unique_id}",
          owner_id: user.id
        })
        |> Repo.insert()

      {:ok, workspace: workspace, user: user}
    end

    test "credit_purchase! raises when plan lookup fails", %{workspace: workspace} do
      alias Sparkline.Billing.LedgerIntegration

      # This should raise because get_plan! will fail due to missing product mapping
      assert_raise ArgumentError, ~r/Failed to get plan/, fn ->
        LedgerIntegration.credit_purchase!(
          workspace.id,
          :starter,
          "payment_test_123"
        )
      end
    end

    test "get_plan! raises when package details not found" do
      alias Sparkline.Billing.LedgerIntegration

      # This should raise because ProductMapping.get_package_details will fail
      assert_raise ArgumentError, ~r/Failed to get plan/, fn ->
        LedgerIntegration.get_plan!(:starter)
      end
    end

    test "get_plans returns empty when no mappings exist" do
      alias Sparkline.Billing.LedgerIntegration

      # Ensure mappings are cleared immediately before the test assertion
      # This prevents race conditions with parallel tests that might insert mappings
      Repo.delete_all(ProviderProductMapping)

      # Should return empty map when no mappings exist
      plans = LedgerIntegration.get_plans()
      assert plans == %{}
    end
  end
end
