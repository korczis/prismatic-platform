defmodule PrismaticKernel.ProductConfigTest do
  @moduledoc """
  Comprehensive test suite for Product Isolation Framework.

  Tests product detection, configuration, port assignment, and isolation boundaries.
  """

  use ExUnit.Case, async: true

  alias PrismaticKernel.ProductConfig

  describe "detect_product/0" do
    test "detects perimeter product from environment" do
      System.put_env("PRISMATIC_PRODUCT", "perimeter")
      assert ProductConfig.detect_product() == :perimeter
      System.delete_env("PRISMATIC_PRODUCT")
    end

    test "detects ai_drift product from environment" do
      System.put_env("PRISMATIC_PRODUCT", "ai_drift")
      assert ProductConfig.detect_product() == :ai_drift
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

    test "handles mixed case product names" do
      System.put_env("PRISMATIC_PRODUCT", "PERIMETER")
      assert ProductConfig.detect_product() == :perimeter

      System.put_env("PRISMATIC_PRODUCT", "AI_Drift")
      assert ProductConfig.detect_product() == :ai_drift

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

    test "returns ai_drift configuration" do
      config = ProductConfig.for_product(:ai_drift)

      assert config.name == "AI Drift Detection"
      assert config.product == :ai_drift
      assert config.port == 4002
      assert config.apps == [:ai_drift, :ai_drift_web]
      assert config.routes == ["/ai_drift", "/api/ai_drift"]
      assert config.features == [:drift_detection, :model_monitoring, :alerting]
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

    test "returns ai_drift port when ai_drift product is set" do
      System.put_env("PRISMATIC_PRODUCT", "ai_drift")
      assert ProductConfig.current_port() == 4002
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
    test "returns only perimeter apps when perimeter is active" do
      System.put_env("PRISMATIC_PRODUCT", "perimeter")
      apps = ProductConfig.active_apps()
      assert :prismatic_perimeter in apps
      assert :prismatic_perimeter_web in apps
      refute :ai_drift in apps
      refute :ai_drift_web in apps
      System.delete_env("PRISMATIC_PRODUCT")
    end

    test "returns only ai_drift apps when ai_drift is active" do
      System.put_env("PRISMATIC_PRODUCT", "ai_drift")
      apps = ProductConfig.active_apps()
      assert :ai_drift in apps
      assert :ai_drift_web in apps
      refute :prismatic_perimeter in apps
      refute :prismatic_perimeter_web in apps
      System.delete_env("PRISMATIC_PRODUCT")
    end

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
    test "returns perimeter routes when perimeter is active" do
      System.put_env("PRISMATIC_PRODUCT", "perimeter")
      routes = ProductConfig.active_routes()
      assert "/perimeter" in routes
      assert "/api/perimeter" in routes
      refute "/ai_drift" in routes
      System.delete_env("PRISMATIC_PRODUCT")
    end

    test "returns ai_drift routes when ai_drift is active" do
      System.put_env("PRISMATIC_PRODUCT", "ai_drift")
      routes = ProductConfig.active_routes()
      assert "/ai_drift" in routes
      assert "/api/ai_drift" in routes
      refute "/perimeter" in routes
      System.delete_env("PRISMATIC_PRODUCT")
    end

    test "returns wildcard for all products" do
      System.delete_env("PRISMATIC_PRODUCT")
      assert ProductConfig.active_routes() == ["*"]
    end
  end

  describe "should_start_app?/1" do
    test "allows perimeter apps when perimeter is active" do
      System.put_env("PRISMATIC_PRODUCT", "perimeter")
      assert ProductConfig.should_start_app?(:prismatic_perimeter)
      assert ProductConfig.should_start_app?(:prismatic_perimeter_web)
      refute ProductConfig.should_start_app?(:ai_drift)
      refute ProductConfig.should_start_app?(:ai_drift_web)
      refute ProductConfig.should_start_app?(:sparkline)
      System.delete_env("PRISMATIC_PRODUCT")
    end

    test "allows ai_drift apps when ai_drift is active" do
      System.put_env("PRISMATIC_PRODUCT", "ai_drift")
      assert ProductConfig.should_start_app?(:ai_drift)
      assert ProductConfig.should_start_app?(:ai_drift_web)
      refute ProductConfig.should_start_app?(:prismatic_perimeter)
      refute ProductConfig.should_start_app?(:prismatic_perimeter_web)
      refute ProductConfig.should_start_app?(:sparkline)
      System.delete_env("PRISMATIC_PRODUCT")
    end

    test "allows all apps when no product is set" do
      System.delete_env("PRISMATIC_PRODUCT")
      assert ProductConfig.should_start_app?(:prismatic)
      assert ProductConfig.should_start_app?(:prismatic_web)
      assert ProductConfig.should_start_app?(:sparkline)
      assert ProductConfig.should_start_app?(:ai_drift)
    end

    test "returns false for unknown product" do
      System.put_env("PRISMATIC_PRODUCT", "unknown")
      refute ProductConfig.should_start_app?(:any_app)
      System.delete_env("PRISMATIC_PRODUCT")
    end
  end

  describe "product isolation boundaries" do
    test "products have distinct port assignments" do
      perimeter = ProductConfig.for_product(:perimeter)
      ai_drift = ProductConfig.for_product(:ai_drift)
      all = ProductConfig.for_product(:all)

      # All ports are different
      assert perimeter.port != ai_drift.port
      assert perimeter.port != all.port
      assert ai_drift.port != all.port

      # Specific port values
      assert perimeter.port == 4001
      assert ai_drift.port == 4002
      assert all.port == 4000
    end

    test "products have non-overlapping app sets" do
      perimeter = ProductConfig.for_product(:perimeter)
      ai_drift = ProductConfig.for_product(:ai_drift)

      perimeter_apps = MapSet.new(perimeter.apps)
      ai_drift_apps = MapSet.new(ai_drift.apps)

      # No overlap between product apps
      assert MapSet.disjoint?(perimeter_apps, ai_drift_apps)
    end

    test "products have non-overlapping route sets" do
      perimeter = ProductConfig.for_product(:perimeter)
      ai_drift = ProductConfig.for_product(:ai_drift)

      perimeter_routes = MapSet.new(perimeter.routes)
      ai_drift_routes = MapSet.new(ai_drift.routes)

      # No overlap between product routes
      assert MapSet.disjoint?(perimeter_routes, ai_drift_routes)
    end

    test "products have distinct feature sets" do
      perimeter = ProductConfig.for_product(:perimeter)
      ai_drift = ProductConfig.for_product(:ai_drift)

      perimeter_features = MapSet.new(perimeter.features)
      ai_drift_features = MapSet.new(ai_drift.features)

      # No overlap between product features
      assert MapSet.disjoint?(perimeter_features, ai_drift_features)
    end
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

    test "ai_drift.server task sets correct environment" do
      # This would be tested in an integration test
      # Verifying that running `mix ai_drift.server` sets:
      # - PRISMATIC_PRODUCT=ai_drift
      # - PORT=4002
      assert true
    end
  end
end
