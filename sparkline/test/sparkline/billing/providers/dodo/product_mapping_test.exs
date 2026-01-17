defmodule Sparkline.Billing.Providers.Dodo.ProductMappingTest do
  use ExUnit.Case, async: true
  use Sparkline.DataCase

  alias Sparkline.Billing.Providers.Dodo.ProductMapping
  alias Sparkline.Billing.ProviderProductMapping

  setup do
    # Clean existing test data to ensure deterministic tests
    import Ecto.Query
    from(m in ProviderProductMapping,
      where: m.provider == "dodo" and m.environment == "test"
    )
    |> Sparkline.Repo.delete_all()

    # Explicitly seed test product mappings for deterministic tests
    {:ok, _starter} = ProviderProductMapping.upsert_mapping(%{
      provider: "dodo",
      environment: "test",
      external_product_id: "pdt_test_starter",
      internal_package_id: "starter",
      credits: 6,
      price_cents: 1000,
      currency: "USD",
      name: "Starter Package",
      description: "Perfect for trying out the platform",
      enabled: true,
      priority: 1000  # High priority to ensure this is selected
    })

    {:ok, _pro} = ProviderProductMapping.upsert_mapping(%{
      provider: "dodo",
      environment: "test",
      external_product_id: "pdt_test_pro",
      internal_package_id: "pro",
      credits: 25,
      price_cents: 3000,
      currency: "USD",
      name: "Pro Package",
      description: "Perfect for growing teams",
      enabled: true,
      priority: 1000  # High priority to ensure this is selected
    })

    :ok
  end

  describe "get_product_id/1" do
    test "returns correct product ID for starter package" do
      assert ProductMapping.get_product_id("starter") == {:ok, "pdt_test_starter"}
    end

    test "returns correct product ID for pro package" do
      assert ProductMapping.get_product_id("pro") == {:ok, "pdt_test_pro"}
    end

    test "returns error for invalid package" do
      assert ProductMapping.get_product_id("invalid") == {:error, :product_mapping_not_found}
    end
  end

  describe "get_credits/1" do
    test "returns correct credits for starter package" do
      assert ProductMapping.get_credits("starter") == {:ok, 6}
    end

    test "returns correct credits for pro package" do
      assert ProductMapping.get_credits("pro") == {:ok, 25}
    end

    test "returns error for invalid package" do
      assert ProductMapping.get_credits("invalid") == {:error, :not_found}
    end
  end

  describe "get_price/1" do
    test "returns correct price for starter package" do
      assert {:ok, price} = ProductMapping.get_price("starter")
      assert Decimal.equal?(price, Decimal.new("10.00"))
    end

    test "returns correct price for pro package" do
      assert {:ok, price} = ProductMapping.get_price("pro")
      assert Decimal.equal?(price, Decimal.new("30.00"))
    end

    test "returns error for invalid package" do
      assert ProductMapping.get_price("invalid") == {:error, :not_found}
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
      assert {:ok, details} = ProductMapping.get_package_details("starter")

      assert details == %{
               product_id: "pdt_test_starter",
               credits: 6,
               price: Decimal.new("10"),
               name: "Starter Package",
               currency: "USD"
             }
    end

    test "returns complete details for pro package" do
      assert {:ok, details} = ProductMapping.get_package_details("pro")

      assert details == %{
               product_id: "pdt_test_pro",
               credits: 25,
               price: Decimal.new("30"),
               name: "Pro Package",
               currency: "USD"
             }
    end

    test "returns error for invalid package" do
      assert ProductMapping.get_package_details("invalid") == {:error, :product_mapping_not_found}
    end
  end

  describe "list_packages/0" do
    test "returns all available packages" do
      packages = ProductMapping.list_packages()

      assert length(packages) == 2

      starter = Enum.find(packages, &(&1.id == "starter"))
      assert starter.product_id == "pdt_test_starter"
      assert starter.credits == 6
      assert starter.price == Decimal.new("10")

      pro = Enum.find(packages, &(&1.id == "pro"))
      assert pro.product_id == "pdt_test_pro"
      assert pro.credits == 25
      assert pro.price == Decimal.new("30")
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
      assert ProductMapping.get_package_by_product_id("pdt_test_starter") == {:ok, "starter"}
    end

    test "returns correct package for pro product ID" do
      assert ProductMapping.get_package_by_product_id("pdt_test_pro") == {:ok, "pro"}
    end

    test "returns error for invalid product ID" do
      assert ProductMapping.get_package_by_product_id("invalid") == {:error, :product_mapping_not_found}
    end
  end

  describe "environment contamination prevention" do
    test "rejects production product IDs in test environment" do
      # Try to create a mapping with production-style ID in test env
      # This should succeed in database but fail during validation
      {:ok, _mapping} = ProviderProductMapping.upsert_mapping(%{
        provider: "dodo",
        environment: "test",
        external_product_id: "pdt_prod_contamination",
        internal_package_id: "custom",
        credits: 1,
        price_cents: 100,
        currency: "USD",
        name: "Contamination Test",
        description: "Test contamination detection",
        enabled: true,
        priority: 100
      })

      # The system should reject this during validation
      assert {:error, :invalid_test_product_id} = ProductMapping.get_package_details("custom")
    end

    test "rejects test product IDs if environment were production" do
      # First create a production mapping with test-style ID (contamination scenario)
      {:ok, _mapping} = ProviderProductMapping.upsert_mapping(%{
        provider: "dodo",
        environment: "production",
        external_product_id: "pdt_test_contaminated",
        internal_package_id: "starter",
        credits: 6,
        price_cents: 1000,
        currency: "USD",
        name: "Contaminated Starter",
        description: "Test contamination in production",
        enabled: true,
        priority: 100
      })

      # Mock production environment
      original_env = Application.get_env(:sparkline, :dodo, [])
      Application.put_env(:sparkline, :dodo, Keyword.put(original_env, :environment, :production))

      try do
        # This should fail because test ID pattern doesn't match production patterns
        assert {:error, :invalid_production_product_id} = ProductMapping.get_package_details("starter")
      after
        # Restore original environment
        Application.put_env(:sparkline, :dodo, original_env)
      end
    end

    test "validates environment-specific product ID patterns" do
      # Create a production mapping with wrong pattern to test validation
      {:ok, _mapping} = ProviderProductMapping.upsert_mapping(%{
        provider: "dodo",
        environment: "production",
        external_product_id: "pdt_test_wrong",
        internal_package_id: "enterprise",
        credits: 1,
        price_cents: 100,
        currency: "USD",
        name: "Validation Test",
        description: "Test environment validation",
        enabled: true,
        priority: 100
      })

      # Test production environment with wrong pattern
      original_env = Application.get_env(:sparkline, :dodo, [])
      Application.put_env(:sparkline, :dodo, Keyword.put(original_env, :environment, :production))

      try do
        # Should fail - test ID pattern in production env
        assert {:error, :invalid_production_product_id} = ProductMapping.get_package_details("enterprise")
      after
        Application.put_env(:sparkline, :dodo, original_env)
      end

      # Test environment (current) should accept pdt_test_*
      assert {:ok, _details} = ProductMapping.get_package_details("starter")
    end
  end
end
