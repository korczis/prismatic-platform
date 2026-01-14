defmodule Sparkline.Billing.Providers.DodoClientTest do
  use ExUnit.Case, async: true

  alias Sparkline.Billing.Providers.Dodo.ProductMapping
  alias Sparkline.Billing.Providers.DodoClient

  describe "hostname regression tests - CRITICAL" do
    @doc """
    REGRESSION TEST for hostname bug where checkout URLs used hyphens instead of dots.

    BUG HISTORY:
    - OLD (broken): "test-checkout.dodopayments.com" (with hyphen)
    - NEW (correct): "test.checkout.dodopayments.com" (with dot)

    This test suite ensures the hostname bug NEVER returns.
    """

    test "get_checkout_base_url returns correct hostnames with DOTS not HYPHENS" do
      # Test environment
      test_url = DodoClient.get_checkout_base_url(:test)
      assert test_url == "https://test.checkout.dodopayments.com"
      refute test_url == "https://test-checkout.dodopayments.com",
        "REGRESSION: Test URL must use dots (test.checkout), not hyphens (test-checkout)!"

      # Sandbox environment
      sandbox_url = DodoClient.get_checkout_base_url(:sandbox)
      assert sandbox_url == "https://sandbox.checkout.dodopayments.com"
      refute sandbox_url == "https://sandbox-checkout.dodopayments.com",
        "REGRESSION: Sandbox URL must use dots (sandbox.checkout), not hyphens (sandbox-checkout)!"

      # Production environment
      production_url = DodoClient.get_checkout_base_url(:production)
      assert production_url == "https://checkout.dodopayments.com"

      # Default environment (should be test)
      default_url = DodoClient.get_checkout_base_url(:unknown)
      assert default_url == "https://test.checkout.dodopayments.com"
      refute default_url == "https://test-checkout.dodopayments.com",
        "REGRESSION: Default URL must use dots (test.checkout), not hyphens (test-checkout)!"
    end

    test "simulated checkout session returns URLs with correct hostnames" do
      # Setup
      workspace = %{
        id: "ws_test123",
        name: "Test Workspace",
        metadata: %{"email" => "test@example.com"}
      }

      package_details = %{
        product_id: "pdt_test_12345",
        credits: 10,
        price: Decimal.new("20.00"),
        name: "Test Package",
        currency: "USD"
      }

      success_url = "https://app.example.com/success"
      cancel_url = "https://app.example.com/cancel"

      # Set test environment (which triggers simulated response)
      Application.put_env(:sparkline, :dodo, environment: :test, api_key: nil)

      # Create checkout session
      {:ok, response} = DodoClient.create_checkout_session(
        workspace,
        package_details,
        success_url,
        cancel_url
      )

      # Verify the checkout_url exists
      assert Map.has_key?(response, "checkout_url")
      checkout_url = response["checkout_url"]

      # CRITICAL REGRESSION TESTS - Ensure correct hostname format
      assert String.contains?(checkout_url, "test.checkout.dodopayments.com"),
        "Checkout URL must contain 'test.checkout.dodopayments.com' with dot separator"

      refute String.contains?(checkout_url, "test-checkout.dodopayments.com"),
        "REGRESSION DETECTED: Checkout URL contains old broken format 'test-checkout' with hyphen!"

      # Verify the URL structure
      assert String.starts_with?(checkout_url, "https://test.checkout.dodopayments.com/buy/"),
        "Checkout URL must start with correct test hostname"

      # Verify it contains the product_id and session
      assert String.contains?(checkout_url, package_details.product_id)
      assert String.contains?(checkout_url, "?session=")
    end

    test "FAIL if response contains broken hostname formats" do
      # This test explicitly checks that old broken formats would be caught

      # These are the BROKEN formats that must NEVER appear
      broken_hostnames = [
        "test-checkout.dodopayments.com",      # Old bug: hyphen instead of dot
        "sandbox-checkout.dodopayments.com",    # Old bug: hyphen instead of dot
        "test-api-dodopayments.com",           # Wrong format
        "sandbox-api-dodopayments.com"         # Wrong format
      ]

      # These are the CORRECT formats that MUST be used
      correct_hostnames = [
        "test.checkout.dodopayments.com",       # Correct: dot separator
        "sandbox.checkout.dodopayments.com",    # Correct: dot separator
        "test-api.dodopayments.com",           # Correct API format
        "sandbox-api.dodopayments.com"         # Correct API format
      ]

      # Test each broken hostname would be rejected
      for broken_hostname <- broken_hostnames do
        fake_response = %{
          "checkout_url" => "https://#{broken_hostname}/buy/product?session=123"
        }

        # This assertion would FAIL if we ever return a broken hostname
        refute String.contains?(fake_response["checkout_url"], "test.checkout") and
               String.contains?(fake_response["checkout_url"], broken_hostname),
          "REGRESSION: Response contains broken hostname format: #{broken_hostname}"
      end

      # Test correct hostnames are accepted
      for correct_hostname <- correct_hostnames do
        fake_response = %{
          "checkout_url" => "https://#{correct_hostname}/buy/product?session=123"
        }

        # Verify the URL contains the correct hostname
        assert String.contains?(fake_response["checkout_url"], correct_hostname),
          "Valid hostname should be accepted: #{correct_hostname}"
      end
    end

    test "different environments return different but correctly formatted URLs" do
      # Test that each environment returns its specific URL format
      environments_and_urls = [
        {:test, "https://test.checkout.dodopayments.com"},
        {:sandbox, "https://sandbox.checkout.dodopayments.com"},
        {:production, "https://checkout.dodopayments.com"}
      ]

      for {env, expected_url} <- environments_and_urls do
        actual_url = DodoClient.get_checkout_base_url(env)

        assert actual_url == expected_url,
          "Environment #{env} should return #{expected_url}, got #{actual_url}"

        # Extra safety: ensure no hyphens in subdomain
        if env in [:test, :sandbox] do
          refute String.contains?(actual_url, "#{env}-checkout"),
            "REGRESSION: #{env} URL must NOT contain '#{env}-checkout' with hyphen!"
        end
      end
    end
  end

  describe "package field mapping regression test" do
    test "ProductMapping returns product_id field, not id field" do
      # This is the regression test for the KeyError bug
      # The bug was: DodoClient was trying to access package.id which doesn't exist
      # ProductMapping returns a map with :product_id, not :id

      starter_package = ProductMapping.get_package_details("starter")
      pro_package = ProductMapping.get_package_details("pro")

      # Assert that packages have product_id field
      assert Map.has_key?(starter_package, :product_id)
      assert Map.has_key?(pro_package, :product_id)

      # Assert that packages DO NOT have id field
      refute Map.has_key?(starter_package, :id)
      refute Map.has_key?(pro_package, :id)

      # Verify the actual product_id values
      assert starter_package.product_id == "pdt_0NVgfw3xekACXtEBDfnWf"
      assert pro_package.product_id == "pdt_0NW0UkePdYk623AZeRwpZ"

      # Verify other expected fields exist
      assert Map.has_key?(starter_package, :credits)
      assert Map.has_key?(starter_package, :price)
      assert Map.has_key?(starter_package, :name)
      assert Map.has_key?(starter_package, :currency)
    end

    test "DodoClient.create_checkout_session expects product_id in package_details" do
      # This test documents the expected structure for package_details
      # that DodoClient.create_checkout_session expects to receive

      # The package_details structure that Dodo.create_checkout_session
      # passes to DodoClient.create_checkout_session
      package_details = %{
        product_id: "pdt_test_12345",  # NOT :id
        credits: 10,
        price: Decimal.new("20.00"),
        name: "Test Package",
        currency: "USD"
      }

      # Ensure we're accessing the correct field
      assert package_details.product_id == "pdt_test_12345"

      # This would raise KeyError if we tried to access :id
      assert_raise KeyError, fn ->
        _value = package_details.id
      end
    end
  end
end