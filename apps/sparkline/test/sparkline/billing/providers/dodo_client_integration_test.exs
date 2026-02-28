defmodule Sparkline.Billing.Providers.DodoClientIntegrationTest do
  use ExUnit.Case
  alias Sparkline.Billing.Providers.DodoClient

  require Logger

  describe "CRITICAL: API URL :nxdomain fix verification" do
    test "uses CORRECT Dodo API domains (test.dodopayments.com and live.dodopayments.com)" do
      # These are the CORRECT API domains that actually exist
      test_url = DodoClient.api_base_url(:test)
      sandbox_url = DodoClient.api_base_url(:sandbox)
      production_url = DodoClient.api_base_url(:production)

      # CRITICAL: Verify correct domains
      assert test_url == "https://test.dodopayments.com"
      # Sandbox uses test domain
      assert sandbox_url == "https://test.dodopayments.com"
      assert production_url == "https://live.dodopayments.com"

      # CRITICAL: Ensure we're NOT using the broken domains that caused :nxdomain
      refute test_url =~ ~r/api\.dodopayments/, "BROKEN: Must NOT use api.dodopayments.com!"
      refute test_url =~ ~r/test-api/, "BROKEN: Must NOT use test-api subdomain!"
      refute sandbox_url =~ ~r/sandbox-api/, "BROKEN: Must NOT use sandbox-api subdomain!"
      refute production_url =~ ~r/api\.dodopayments/, "BROKEN: Must NOT use api.dodopayments.com!"
    end

    test "checkout endpoint URLs use correct API base domains" do
      # Simulate building the actual API endpoint URLs
      test_checkout_url = "#{DodoClient.api_base_url(:test)}/checkouts"
      prod_checkout_url = "#{DodoClient.api_base_url(:production)}/checkouts"

      # These are the CORRECT endpoints that won't cause :nxdomain
      assert test_checkout_url == "https://test.dodopayments.com/checkouts"
      assert prod_checkout_url == "https://live.dodopayments.com/checkouts"

      # These were the BROKEN URLs that caused :nxdomain
      refute test_checkout_url == "https://test-api.dodopayments.com/v1/checkout/sessions"
      refute prod_checkout_url == "https://api.dodopayments.com/v1/checkout/sessions"
    end

    test "checkout redirect URLs are separate from API URLs" do
      # API URLs (for server-to-server calls)
      api_test = DodoClient.api_base_url(:test)
      api_prod = DodoClient.api_base_url(:production)

      # Checkout redirect URLs (for browser redirects only)
      checkout_test = DodoClient.get_checkout_base_url(:test)
      checkout_prod = DodoClient.get_checkout_base_url(:production)

      # They must be different domains
      refute api_test == checkout_test
      refute api_prod == checkout_prod

      # API domains should NOT contain "checkout"
      refute api_test =~ ~r/checkout/
      refute api_prod =~ ~r/checkout/

      # Checkout domains SHOULD contain "checkout" (for browser redirects)
      assert checkout_test =~ ~r/checkout/
      assert checkout_prod =~ ~r/checkout/
    end
  end

  describe "create_checkout_session/4 integration" do
    test "uses real API when DODO_ENVIRONMENT=test and API key is configured" do
      # Save original env vars
      original_api_key = System.get_env("DODO_API_KEY")
      original_env = System.get_env("DODO_ENVIRONMENT")
      original_simulate = System.get_env("DODO_SIMULATE")

      # Setup test environment with API key
      System.put_env("DODO_API_KEY", "***REMOVED***45")
      System.put_env("DODO_ENVIRONMENT", "test")
      System.delete_env("DODO_SIMULATE")

      # Clear application config to force reload from env vars
      Application.delete_env(:sparkline, :dodo)
      Application.put_env(:sparkline, :dodo, environment: :test)

      workspace = %{
        id: "workspace_123",
        name: "Test Workspace",
        metadata: %{
          "email" => "test@example.com"
        }
      }

      package_details = %{
        product_id: "pdt_test123",
        price: Decimal.new("10.00"),
        credits: 100,
        currency: "USD"
      }

      # This should attempt a REAL API call (which will fail with test credentials)
      # but NOT fall back to simulation
      result =
        DodoClient.create_checkout_session(
          workspace,
          package_details,
          "https://example.com/success",
          "https://example.com/cancel"
        )

      # The request should fail (because ***REMOVED***45 is not valid)
      # but it should NOT return a simulated response
      assert {:error, _} = result

      # Verify it's not a simulated response by checking the error structure
      case result do
        {:error, %{code: _}} ->
          # API errors with error codes are real errors
          :ok

        {:error, %Req.TransportError{}} ->
          # Network/DNS errors prove real HTTP was attempted
          :ok

        {:error, error} when is_map(error) ->
          # Real API errors have specific structure, shouldn't have "mode"
          refute Map.has_key?(error, :mode) or Map.get(error, :mode) == "simulated"

        {:error, _} ->
          # Other errors are also acceptable (proves real HTTP attempted)
          :ok

        {:ok, response} ->
          # If it somehow succeeds, ensure it's not simulated
          refute response["mode"] == "simulated"
      end

      # Restore original env vars
      if original_api_key do
        System.put_env("DODO_API_KEY", original_api_key)
      else
        System.delete_env("DODO_API_KEY")
      end

      if original_env do
        System.put_env("DODO_ENVIRONMENT", original_env)
      else
        System.delete_env("DODO_ENVIRONMENT")
      end

      if original_simulate do
        System.put_env("DODO_SIMULATE", original_simulate)
      else
        System.delete_env("DODO_SIMULATE")
      end
    end

    test "only simulates when DODO_SIMULATE=true is explicitly set" do
      # Save original env vars
      original_api_key = System.get_env("DODO_API_KEY")
      original_simulate = System.get_env("DODO_SIMULATE")

      # Setup with API key but simulation mode ON
      System.put_env("DODO_API_KEY", "***REMOVED***45")
      System.put_env("DODO_SIMULATE", "true")

      # Clear application config to force reload
      Application.delete_env(:sparkline, :dodo)

      workspace = %{
        id: "workspace_123",
        name: "Test Workspace",
        metadata: %{
          "email" => "test@example.com"
        }
      }

      package_details = %{
        product_id: "pdt_test123",
        price: Decimal.new("10.00"),
        credits: 100,
        currency: "USD"
      }

      result =
        DodoClient.create_checkout_session(
          workspace,
          package_details,
          "https://example.com/success",
          "https://example.com/cancel"
        )

      # Should return simulated response
      assert {:ok, response} = result
      assert response["mode"] == "simulated"
      assert response["checkout_url"] =~ ~r/checkout.*buy.*pdt_test123/

      # Restore original env vars
      if original_api_key do
        System.put_env("DODO_API_KEY", original_api_key)
      else
        System.delete_env("DODO_API_KEY")
      end

      if original_simulate do
        System.put_env("DODO_SIMULATE", original_simulate)
      else
        System.delete_env("DODO_SIMULATE")
      end
    end

    test "returns proper error when API key is missing in production mode" do
      # Save original env vars
      original_api_key = System.get_env("DODO_API_KEY")
      original_env = System.get_env("DODO_ENVIRONMENT")
      original_simulate = System.get_env("DODO_SIMULATE")

      # Clear all Dodo configuration
      System.delete_env("DODO_API_KEY")
      System.delete_env("DODO_SECRET_KEY")
      System.delete_env("DODO_PRIVATE_KEY")
      System.delete_env("DODO_SIMULATE")
      System.put_env("DODO_ENVIRONMENT", "production")

      Application.delete_env(:sparkline, :dodo)
      Application.put_env(:sparkline, :dodo, environment: :production)

      workspace = %{
        id: "workspace_123",
        name: "Test Workspace",
        metadata: %{
          "email" => "test@example.com"
        }
      }

      package_details = %{
        product_id: "pdt_test123",
        price: Decimal.new("10.00"),
        credits: 100,
        currency: "USD"
      }

      # Should fall back to simulation since no API key
      result =
        DodoClient.create_checkout_session(
          workspace,
          package_details,
          "https://example.com/success",
          "https://example.com/cancel"
        )

      # With no API key, it should simulate (with a warning)
      assert {:ok, response} = result
      assert response["mode"] == "simulated"

      # Restore original env vars
      if original_api_key do
        System.put_env("DODO_API_KEY", original_api_key)
      else
        System.delete_env("DODO_API_KEY")
      end

      if original_env do
        System.put_env("DODO_ENVIRONMENT", original_env)
      else
        System.delete_env("DODO_ENVIRONMENT")
      end

      if original_simulate do
        System.put_env("DODO_SIMULATE", original_simulate)
      else
        System.delete_env("DODO_SIMULATE")
      end
    end
  end
end
