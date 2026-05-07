defmodule Sparkline.Billing.Providers.Dodo.ProductMappingStrictTest do
  @moduledoc """
  Test suite to PROVE that product mapping has NO fallbacks and properly fails
  when mappings are missing from the database.
  """
  use Sparkline.DataCase

  alias Sparkline.Billing.ProviderProductMapping
  alias Sparkline.Billing.Providers.Dodo.ProductMapping
  alias Sparkline.Repo

  describe "strict enforcement - NO FALLBACKS" do
    setup do
      # Clear all existing mappings to test strict failures
      Repo.delete_all(ProviderProductMapping)
      :ok
    end

    test "get_product_id/1 returns error when mapping is missing" do
      assert {:error, :product_mapping_not_found} = ProductMapping.get_product_id("starter")
      assert {:error, :product_mapping_not_found} = ProductMapping.get_product_id("pro")
      assert {:error, :product_mapping_not_found} = ProductMapping.get_product_id("unknown")
    end

    test "get_credits/1 returns error when mapping is missing" do
      assert {:error, _} = ProductMapping.get_credits("starter")
      assert {:error, _} = ProductMapping.get_credits("pro")
      assert {:error, _} = ProductMapping.get_credits("unknown")
    end

    test "get_price/1 returns error when mapping is missing" do
      assert {:error, _} = ProductMapping.get_price("starter")
      assert {:error, _} = ProductMapping.get_price("pro")
      assert {:error, _} = ProductMapping.get_price("unknown")
    end

    test "get_package_details/1 returns error when mapping is missing" do
      assert {:error, _} = ProductMapping.get_package_details("starter")
      assert {:error, _} = ProductMapping.get_package_details("pro")
      assert {:error, _} = ProductMapping.get_package_details("unknown")
    end

    test "get_package_by_product_id/1 returns error when mapping is missing" do
      assert {:error, :product_mapping_not_found} =
               ProductMapping.get_package_by_product_id("pdt_unknown")

      assert {:error, :product_mapping_not_found} =
               ProductMapping.get_package_by_product_id("pdt_test_123")
    end

    test "list_packages/0 returns empty when no mappings exist" do
      assert [] = ProductMapping.list_packages()
    end
  end

  describe "with database mappings" do
    setup do
      # Clear existing and create test mappings
      Repo.delete_all(ProviderProductMapping)

      # Create test mappings
      {:ok, starter} =
        %ProviderProductMapping{}
        |> ProviderProductMapping.changeset(%{
          provider: "dodo",
          environment: "test",
          internal_package_id: "starter",
          external_product_id: "pdt_test_starter",
          credits: 6,
          price_cents: 1000,
          currency: "USD",
          enabled: true
        })
        |> Repo.insert()

      {:ok, pro} =
        %ProviderProductMapping{}
        |> ProviderProductMapping.changeset(%{
          provider: "dodo",
          environment: "test",
          internal_package_id: "pro",
          external_product_id: "pdt_test_pro",
          credits: 25,
          price_cents: 3000,
          currency: "USD",
          enabled: true
        })
        |> Repo.insert()

      {:ok, starter: starter, pro: pro}
    end

    test "get_product_id/1 returns product_id from database", %{starter: starter, pro: pro} do
      assert {:ok, "pdt_test_starter"} = ProductMapping.get_product_id("starter")
      assert {:ok, "pdt_test_pro"} = ProductMapping.get_product_id("pro")

      # Still fails for unmapped packages
      assert {:error, :product_mapping_not_found} = ProductMapping.get_product_id("unknown")
    end

    test "get_credits/1 returns credits from database", %{starter: starter, pro: pro} do
      assert {:ok, 6} = ProductMapping.get_credits("starter")
      assert {:ok, 25} = ProductMapping.get_credits("pro")

      # Still fails for unmapped packages
      assert {:error, _} = ProductMapping.get_credits("unknown")
    end

    test "get_price/1 returns price from database", %{starter: starter, pro: pro} do
      assert {:ok, price} = ProductMapping.get_price("starter")
      assert Decimal.equal?(price, Decimal.new("10"))

      assert {:ok, price} = ProductMapping.get_price("pro")
      assert Decimal.equal?(price, Decimal.new("30"))

      # Still fails for unmapped packages
      assert {:error, _} = ProductMapping.get_price("unknown")
    end

    test "get_package_by_product_id/1 returns package from database" do
      assert {:ok, "starter"} = ProductMapping.get_package_by_product_id("pdt_test_starter")
      assert {:ok, "pro"} = ProductMapping.get_package_by_product_id("pdt_test_pro")

      # Still fails for unmapped products
      assert {:error, :product_mapping_not_found} =
               ProductMapping.get_package_by_product_id("pdt_unknown")
    end
  end

  describe "environment-aware validation" do
    setup do
      # Clear and create production-like mapping
      Repo.delete_all(ProviderProductMapping)

      {:ok, _} =
        %ProviderProductMapping{}
        |> ProviderProductMapping.changeset(%{
          provider: "dodo",
          environment: "test",
          internal_package_id: "starter",
          external_product_id: "pdt_test_starter",
          credits: 6,
          price_cents: 1000,
          currency: "USD",
          enabled: true
        })
        |> Repo.insert()

      :ok
    end

    test "get_package_details validates product_id format" do
      # Should succeed with valid pdt_ prefix
      result = ProductMapping.get_package_details("starter")

      assert {:ok, details} = result
      assert details.product_id == "pdt_test_starter"
      assert details.credits == 6
    end
  end
end
