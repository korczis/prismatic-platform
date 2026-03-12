defmodule Sparkline.Billing.ProductMappingSeederBadMapRegressionTest do
  @moduledoc """
  Regression tests for BadMapError fix in ProductMappingSeeder.

  Tests the ARCHER SUPREME fix for empty mapping lists that previously
  caused BadMapError when trying to access `hd([])`.
  """

  use ExUnit.Case, async: true
  import ExUnit.CaptureLog

  alias Sparkline.Billing.ProductMappingSeeder

  describe "BadMapError regression protection" do
    test "seed_mappings handles empty list gracefully" do
      # This used to throw BadMapError{term: []} when trying to access hd([])
      log =
        capture_log(fn ->
          # Call the private seed_mappings function with empty list
          result = ProductMappingSeeder.send(:seed_mappings, [])
          assert result == :ok
        end)

      # Should log the expected message about empty configuration
      assert log =~ "🔍 No product mappings to seed (empty configuration)"
      refute log =~ "BadMapError"
    end

    test "generate_mappings returns empty list when no env vars set" do
      # Clear all environment variables
      System.delete_env("DODO_STARTER_PRODUCT_ID")
      System.delete_env("DODO_PRO_PRODUCT_ID")
      System.delete_env("DODO_ENTERPRISE_PRODUCT_ID")

      mappings = ProductMappingSeeder.generate_mappings("dodo", "test")

      # Should return empty list gracefully
      assert mappings == []
    end

    test "seed() handles empty mappings without BadMapError" do
      # Clear environment variables to force empty mappings
      System.delete_env("DODO_STARTER_PRODUCT_ID")
      System.delete_env("DODO_PRO_PRODUCT_ID")
      System.delete_env("DODO_ENTERPRISE_PRODUCT_ID")

      log =
        capture_log(fn ->
          result = ProductMappingSeeder.seed()
          # Should return :ok, not error
          assert result == :ok
        end)

      # Should log debug messages, not errors
      assert log =~ "No product mappings configured"
      refute log =~ "BadMapError"
      refute log =~ "❌ Failed"
    end

    test "build_environment_specific_mappings handles empty gracefully" do
      # Clear environment variables
      System.delete_env("DODO_STARTER_PRODUCT_ID")
      System.delete_env("DODO_PRO_PRODUCT_ID")

      log =
        capture_log(fn ->
          # This calls build_environment_specific_mappings internally
          result = ProductMappingSeeder.generate_mappings("dodo", "test")
          assert result == []
        end)

      # Should handle empty mappings gracefully
      refute log =~ "BadMapError"
    end
  end

  describe "non-empty mappings still work correctly" do
    test "mappings with valid env vars work as expected" do
      # Set valid environment variables
      System.put_env("DODO_STARTER_PRODUCT_ID", "pdt_test123")
      System.put_env("DODO_PRO_PRODUCT_ID", "pdt_test456")

      mappings = ProductMappingSeeder.generate_mappings("dodo", "test")

      # Should return 2 mappings
      assert length(mappings) == 2

      starter = Enum.find(mappings, &(&1.internal_package_id == "starter"))
      pro = Enum.find(mappings, &(&1.internal_package_id == "pro"))

      assert starter != nil
      assert pro != nil
      assert starter.external_product_id == "pdt_test123"
      assert pro.external_product_id == "pdt_test456"

      # Clean up
      System.delete_env("DODO_STARTER_PRODUCT_ID")
      System.delete_env("DODO_PRO_PRODUCT_ID")
    end
  end
end
