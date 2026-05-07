defmodule Sparkline.Billing.StagingPackageConfigurationTest do
  use Sparkline.DataCase, async: true

  alias Sparkline.Billing.ProductMappingSeeder
  alias Sparkline.Billing.ProviderProductMapping
  alias Sparkline.Repo

  describe "staging environment package configuration" do
    setup do
      # Simulate staging environment
      System.put_env("ENVIRONMENT", "staging")
      System.put_env("FLY_APP_NAME", "sparkline-staging")

      on_exit(fn ->
        System.delete_env("ENVIRONMENT")
        System.delete_env("FLY_APP_NAME")
      end)

      :ok
    end

    test "seeder creates correct pricing for staging environment" do
      # Clear existing mappings
      Repo.delete_all(ProviderProductMapping)

      # Run the seeder
      assert :ok = ProductMappingSeeder.seed!()

      # Check starter package
      starter_mappings =
        ProviderProductMapping.list_mappings("dodo", "test", package_id: "starter")

      assert [starter | _] = starter_mappings
      assert starter.credits == 49
      assert starter.price_cents == 1900
      assert starter.internal_package_id == "starter"

      # Check pro package
      pro_mappings = ProviderProductMapping.list_mappings("dodo", "test", package_id: "pro")
      assert [pro | _] = pro_mappings
      assert pro.credits == 119
      assert pro.price_cents == 3900
      assert pro.internal_package_id == "pro"
    end

    test "production environment keeps original pricing" do
      # Clear staging env vars
      System.delete_env("ENVIRONMENT")
      System.delete_env("FLY_APP_NAME")

      # Simulate production
      System.put_env("FLY_APP_NAME", "sparkline")

      # Clear existing mappings
      Repo.delete_all(ProviderProductMapping)

      # Run the seeder
      assert :ok = ProductMappingSeeder.seed!()

      # Check starter package (should have original pricing)
      starter_mappings =
        ProviderProductMapping.list_mappings("dodo", "test", package_id: "starter")

      assert [starter | _] = starter_mappings
      # Original credits
      assert starter.credits == 6
      # Original price
      assert starter.price_cents == 1000
      assert starter.internal_package_id == "starter"

      # Check pro package (should have original pricing)
      pro_mappings = ProviderProductMapping.list_mappings("dodo", "test", package_id: "pro")
      assert [pro | _] = pro_mappings
      # Original credits
      assert pro.credits == 25
      # Original price
      assert pro.price_cents == 3000
      assert pro.internal_package_id == "pro"

      # Cleanup
      System.delete_env("FLY_APP_NAME")
    end
  end

  describe "package details API" do
    setup do
      # Seed test data
      Repo.delete_all(ProviderProductMapping)

      # Create test mappings with staging prices
      {:ok, _starter} =
        ProviderProductMapping.upsert_mapping(%{
          provider: "dodo",
          environment: "test",
          external_product_id: "pdt_test_starter",
          internal_package_id: "starter",
          credits: 49,
          price_cents: 1900,
          currency: "USD",
          name: "Starter Package"
        })

      {:ok, _pro} =
        ProviderProductMapping.upsert_mapping(%{
          provider: "dodo",
          environment: "test",
          external_product_id: "pdt_test_pro",
          internal_package_id: "pro",
          credits: 119,
          price_cents: 3900,
          currency: "USD",
          name: "Pro Package"
        })

      :ok
    end

    test "get_product_details returns correct staging pricing" do
      details = ProviderProductMapping.get_product_details("pdt_test_starter", "dodo", "test")

      assert details.package_id == "starter"
      assert details.credits == 49
      assert details.price_cents == 1900
      assert details.price == Decimal.new("19.00")
      assert details.currency == "USD"
    end

    test "get_product_details returns correct pro package pricing" do
      details = ProviderProductMapping.get_product_details("pdt_test_pro", "dodo", "test")

      assert details.package_id == "pro"
      assert details.credits == 119
      assert details.price_cents == 3900
      assert details.price == Decimal.new("39.00")
      assert details.currency == "USD"
    end
  end
end
