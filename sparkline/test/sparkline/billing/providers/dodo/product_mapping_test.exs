defmodule Sparkline.Billing.Providers.Dodo.ProductMappingTest do
  use ExUnit.Case, async: true

  alias Sparkline.Billing.Providers.Dodo.ProductMapping

  describe "get_product_id/1" do
    test "returns correct product ID for starter package" do
      assert ProductMapping.get_product_id("starter") == "pdt_0NVgfw3xekACXtEBDfnWf"
    end

    test "returns correct product ID for pro package" do
      assert ProductMapping.get_product_id("pro") == "pdt_0NW0UkePdYk623AZeRwpZ"
    end

    test "returns nil for invalid package" do
      assert ProductMapping.get_product_id("invalid") == nil
    end
  end

  describe "get_credits/1" do
    test "returns correct credits for starter package" do
      assert ProductMapping.get_credits("starter") == 6
    end

    test "returns correct credits for pro package" do
      assert ProductMapping.get_credits("pro") == 25
    end

    test "returns nil for invalid package" do
      assert ProductMapping.get_credits("invalid") == nil
    end
  end

  describe "get_price/1" do
    test "returns correct price for starter package" do
      assert ProductMapping.get_price("starter") == Decimal.new("10.00")
    end

    test "returns correct price for pro package" do
      assert ProductMapping.get_price("pro") == Decimal.new("30.00")
    end

    test "returns nil for invalid package" do
      assert ProductMapping.get_price("invalid") == nil
    end
  end

  describe "get_name/1" do
    test "returns correct name for starter package" do
      assert ProductMapping.get_name("starter") == "Starter Package"
    end

    test "returns correct name for pro package" do
      assert ProductMapping.get_name("pro") == "Pro Package"
    end

    test "returns nil for invalid package" do
      assert ProductMapping.get_name("invalid") == nil
    end
  end

  describe "get_package_details/1" do
    test "returns complete details for starter package" do
      details = ProductMapping.get_package_details("starter")

      assert details == %{
               product_id: "pdt_0NVgfw3xekACXtEBDfnWf",
               credits: 6,
               price: Decimal.new("10.00"),
               name: "Starter Package",
               currency: "USD"
             }
    end

    test "returns complete details for pro package" do
      details = ProductMapping.get_package_details("pro")

      assert details == %{
               product_id: "pdt_0NW0UkePdYk623AZeRwpZ",
               credits: 25,
               price: Decimal.new("30.00"),
               name: "Pro Package",
               currency: "USD"
             }
    end

    test "returns nil for invalid package" do
      assert ProductMapping.get_package_details("invalid") == nil
    end
  end

  describe "list_packages/0" do
    test "returns all available packages" do
      packages = ProductMapping.list_packages()

      assert length(packages) == 2

      starter = Enum.find(packages, &(&1.id == "starter"))
      assert starter.product_id == "pdt_0NVgfw3xekACXtEBDfnWf"
      assert starter.credits == 6
      assert starter.price == Decimal.new("10.00")

      pro = Enum.find(packages, &(&1.id == "pro"))
      assert pro.product_id == "pdt_0NW0UkePdYk623AZeRwpZ"
      assert pro.credits == 25
      assert pro.price == Decimal.new("30.00")
    end
  end

  describe "valid_package?/1" do
    test "returns true for valid packages" do
      assert ProductMapping.valid_package?("starter") == true
      assert ProductMapping.valid_package?("pro") == true
    end

    test "returns false for invalid packages" do
      assert ProductMapping.valid_package?("invalid") == false
      assert ProductMapping.valid_package?("") == false
    end
  end

  describe "get_package_by_product_id/1" do
    test "returns correct package for starter product ID" do
      assert ProductMapping.get_package_by_product_id("pdt_0NVgfw3xekACXtEBDfnWf") == "starter"
    end

    test "returns correct package for pro product ID" do
      assert ProductMapping.get_package_by_product_id("pdt_0NW0UkePdYk623AZeRwpZ") == "pro"
    end

    test "returns nil for invalid product ID" do
      assert ProductMapping.get_package_by_product_id("invalid") == nil
    end
  end
end
