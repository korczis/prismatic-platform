defmodule Sparkline.Billing.ProductMappingSeederEnvVarTest do
  use ExUnit.Case, async: false

  alias Sparkline.Billing.ProductMappingSeeder
  alias Sparkline.Billing.ProviderProductMapping

  @moduletag :capture_log

  setup do
    # Clear any existing mappings
    Application.put_env(:sparkline, :billing_provider_name, "dodo")
    Application.put_env(:sparkline, :dodo, environment: :test)

    # Temporarily store and clear original env vars
    original_starter = System.get_env("DODO_STARTER_PRODUCT_ID")
    original_pro = System.get_env("DODO_PRO_PRODUCT_ID")

    on_exit(fn ->
      # Restore original env vars
      if original_starter, do: System.put_env("DODO_STARTER_PRODUCT_ID", original_starter)
      if original_pro, do: System.put_env("DODO_PRO_PRODUCT_ID", original_pro)
    end)

    {:ok, original_starter: original_starter, original_pro: original_pro}
  end

  describe "generate_mappings/2 with environment variables" do
    test "uses real Dodo product IDs from environment variables" do
      # Set real Dodo product IDs
      System.put_env("DODO_STARTER_PRODUCT_ID", "pdt_0NVgfw3xekACXtEBDfnWf")
      System.put_env("DODO_PRO_PRODUCT_ID", "pdt_0NW0UkePdYk623AZeRwpZ")

      mappings = ProductMappingSeeder.generate_mappings("dodo", "test")

      # Should use the real product IDs from env vars
      starter = Enum.find(mappings, &(&1.package_id == "starter"))
      pro = Enum.find(mappings, &(&1.package_id == "pro"))

      assert starter.external_product_id == "pdt_0NVgfw3xekACXtEBDfnWf"
      assert pro.external_product_id == "pdt_0NW0UkePdYk623AZeRwpZ"
    end

    test "returns empty mappings when no env vars are set" do
      # Clear env vars
      System.delete_env("DODO_STARTER_PRODUCT_ID")
      System.delete_env("DODO_PRO_PRODUCT_ID")

      mappings = ProductMappingSeeder.generate_mappings("dodo", "test")

      # Should return empty list when no env vars
      assert mappings == []
    end

    test "validates product ID format starts with pdt_" do
      # Set invalid product ID (not starting with pdt_)
      System.put_env("DODO_STARTER_PRODUCT_ID", "invalid_id_format")
      System.put_env("DODO_PRO_PRODUCT_ID", "pdt_validformat123")

      mappings = ProductMappingSeeder.generate_mappings("dodo", "test")

      # Should only include the valid product
      assert length(mappings) == 1
      pro = Enum.find(mappings, &(&1.package_id == "pro"))
      assert pro.external_product_id == "pdt_validformat123"

      # Starter with invalid format should not be included
      starter = Enum.find(mappings, &(&1.package_id == "starter"))
      assert starter == nil || starter.external_product_id != "invalid_id_format"
    end

    test "accepts real Dodo product IDs with underscore format" do
      # Test real Dodo format: pdt_<alphanumeric>
      System.put_env("DODO_STARTER_PRODUCT_ID", "pdt_testABC123xyz")
      System.put_env("DODO_PRO_PRODUCT_ID", "pdt_0NW0UkePdYk623AZ")

      mappings = ProductMappingSeeder.generate_mappings("dodo", "test")

      starter = Enum.find(mappings, &(&1.package_id == "starter"))
      pro = Enum.find(mappings, &(&1.package_id == "pro"))

      assert starter.external_product_id == "pdt_testABC123xyz"
      assert pro.external_product_id == "pdt_0NW0UkePdYk623AZ"
    end
  end

  describe "seed_if_enabled/0 with env vars" do
    test "seeds database with product IDs from env vars when AUTO_SEED enabled" do
      System.put_env("AUTO_SEED_PRODUCT_MAPPINGS", "true")
      System.put_env("DODO_STARTER_PRODUCT_ID", "pdt_0NVgfw3xekACXtEBDfnWf")
      System.put_env("DODO_PRO_PRODUCT_ID", "pdt_0NW0UkePdYk623AZeRwpZ")

      # Run seeder
      ProductMappingSeeder.seed_if_enabled()

      # Verify mappings are in database
      mappings = ProviderProductMapping.list_mappings("dodo", "test")

      starter = Enum.find(mappings, &(&1.package_id == "starter"))
      pro = Enum.find(mappings, &(&1.package_id == "pro"))

      assert starter.external_product_id == "pdt_0NVgfw3xekACXtEBDfnWf"
      assert pro.external_product_id == "pdt_0NW0UkePdYk623AZeRwpZ"
    end
  end
end
