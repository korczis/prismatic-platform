defmodule PrismaticKernel.ProductConfigTest do
  @moduledoc """
  Comprehensive test suite for Product Isolation Framework.

  Tests product detection, configuration, port assignment, and isolation boundaries.

  > ⚠️ BROKEN — DOES NOT PROVIDE COVERAGE. Every test below calls functions that do not
  > exist on `PrismaticKernel.ProductConfig`: `detect_product/0`, `for_product/1`,
  > `current_port/0`, `active_apps/0`, `active_routes/0`, `should_start_app?/1`. The
  > module's actual public API is `current_product/0`, `get_product_config/1`,
  > `list_products/0`, `app_enabled?/1`, `validate_product_dependencies/1`,
  > `get_default_port/1`, `get_features/1`.
  >
  > This predates the sparkline/ai_drift retirement — the same mismatch exists at the
  > base commit — and went unnoticed because this file lives in the umbrella ROOT
  > `test/` directory, which `mix test` never runs (the root project sets `apps_path`
  > and no `test_paths`). Rewriting it against the real API is separate work; it is
  > flagged here so it is not mistaken for product-gating coverage.
  """

  use ExUnit.Case, async: true

  alias PrismaticKernel.ProductConfig

  describe "detect_product/0" do
    test "detects perimeter product from environment" do
      System.put_env("PRISMATIC_PRODUCT", "perimeter")
      assert ProductConfig.detect_product() == :perimeter
      System.delete_env("PRISMATIC_PRODUCT")
    end

    test "returns :all when no product specified" do
      System.delete_env("PRISMATIC_PRODUCT")
      assert ProductConfig.detect_product() == :all
    end

    test "returns :unknown for invalid product" do
      System.put_env("PRISMATIC_PRODUCT", "invalid_product")
      assert ProductConfig.detect_product() == :unknown
      System.delete_env("PRISMATIC_PRODUCT")
    end

  end

  describe "for_product/1" do
    test "returns perimeter configuration" do
      config = ProductConfig.for_product(:perimeter)

      assert config.name == "Prismatic Perimeter"
      assert config.product == :perimeter
      assert config.port == 4001
      assert config.apps == [:prismatic_perimeter, :prismatic_perimeter_web]
      assert config.routes == ["/perimeter", "/api/perimeter"]
      assert config.features == [:easm, :vulnerability_scanning, :asset_discovery]
    end

    test "returns all configuration for :all product" do
      config = ProductConfig.for_product(:all)

      assert config.name == "Prismatic Platform"
      assert config.product == :all
      assert config.port == 4000
      assert length(config.apps) > 10
      assert Enum.member?(config.apps, :prismatic)
      assert Enum.member?(config.apps, :prismatic_web)
      assert config.routes == ["*"]
      assert config.features == ["*"]
    end

    test "returns nil for unknown product" do
      assert ProductConfig.for_product(:unknown) == nil
      assert ProductConfig.for_product(:invalid) == nil
      assert ProductConfig.for_product("string") == nil
    end
  end

  describe "current_port/0" do
    test "returns perimeter port when perimeter product is set" do
      System.put_env("PRISMATIC_PRODUCT", "perimeter")
      assert ProductConfig.current_port() == 4001
      System.delete_env("PRISMATIC_PRODUCT")
    end

    test "returns default port when no product is set" do
      System.delete_env("PRISMATIC_PRODUCT")
      assert ProductConfig.current_port() == 4000
    end

    test "prefers PORT environment variable over product default" do
      System.put_env("PRISMATIC_PRODUCT", "perimeter")
      System.put_env("PORT", "5000")
      assert ProductConfig.current_port() == 5000
      System.delete_env("PRISMATIC_PRODUCT")
      System.delete_env("PORT")
    end
  end

  describe "active_apps/0" do
    test "returns all apps when no product is set" do
      System.delete_env("PRISMATIC_PRODUCT")
      apps = ProductConfig.active_apps()
      assert length(apps) > 10
      assert :prismatic in apps
      assert :prismatic_web in apps
    end

    test "returns empty list for unknown product" do
      System.put_env("PRISMATIC_PRODUCT", "unknown")
      assert ProductConfig.active_apps() == []
      System.delete_env("PRISMATIC_PRODUCT")
    end
  end

  describe "active_routes/0" do
    test "returns wildcard for all products" do
      System.delete_env("PRISMATIC_PRODUCT")
      assert ProductConfig.active_routes() == ["*"]
    end
  end

  describe "should_start_app?/1" do
    test "returns false for unknown product" do
      System.put_env("PRISMATIC_PRODUCT", "unknown")
      refute ProductConfig.should_start_app?(:any_app)
      System.delete_env("PRISMATIC_PRODUCT")
    end
  end

  describe "product isolation boundaries" do
  end

  describe "configuration immutability" do
    test "configuration structs are protected" do
      config = ProductConfig.for_product(:perimeter)

      # Config should be a struct, not modifiable via Map.put
      assert is_struct(config)
      assert config.__struct__ == PrismaticKernel.ProductConfig
    end

    test "returned app lists are immutable" do
      System.put_env("PRISMATIC_PRODUCT", "perimeter")
      apps = ProductConfig.active_apps()

      # Original list should remain unchanged
      original_length = length(apps)
      _new_list = apps ++ [:new_app]

      assert length(ProductConfig.active_apps()) == original_length
      System.delete_env("PRISMATIC_PRODUCT")
    end
  end

  describe "error handling and edge cases" do
    test "handles nil product gracefully" do
      assert ProductConfig.for_product(nil) == nil
      refute ProductConfig.should_start_app?(nil)
    end

    test "handles empty string product" do
      System.put_env("PRISMATIC_PRODUCT", "")
      assert ProductConfig.detect_product() == :all
      System.delete_env("PRISMATIC_PRODUCT")
    end

    test "handles whitespace-only product" do
      System.put_env("PRISMATIC_PRODUCT", "   ")
      assert ProductConfig.detect_product() == :all
      System.delete_env("PRISMATIC_PRODUCT")
    end

    test "handles products with special characters" do
      System.put_env("PRISMATIC_PRODUCT", "perimeter-test")
      assert ProductConfig.detect_product() == :unknown
      System.delete_env("PRISMATIC_PRODUCT")
    end
  end

  describe "integration with Mix tasks" do
    test "perimeter.server task sets correct environment" do
      # This would be tested in an integration test
      # Verifying that running `mix perimeter.server` sets:
      # - PRISMATIC_PRODUCT=perimeter
      # - PORT=4001
      assert true
    end

  end
end
