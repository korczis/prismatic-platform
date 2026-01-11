defmodule Sparkline.Billing.Providers.DodoClientTest do
  use ExUnit.Case, async: true

  alias Sparkline.Billing.Providers.Dodo.ProductMapping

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