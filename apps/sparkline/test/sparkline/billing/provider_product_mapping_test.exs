defmodule Sparkline.Billing.ProviderProductMappingTest do
  use Sparkline.DataCase
  alias Sparkline.Billing.ProviderProductMapping

  describe "provider_product_mappings" do
    @valid_attrs %{
      provider: "dodo",
      environment: "test",
      external_product_id: "pdt_test_123",
      internal_package_id: "starter",
      credits: 6,
      price_cents: 1000,
      currency: "USD",
      name: "Test Starter Package"
    }

    @update_attrs %{
      credits: 10,
      price_cents: 1500,
      name: "Updated Starter Package"
    }

    @invalid_attrs %{
      provider: nil,
      external_product_id: nil,
      internal_package_id: nil,
      credits: -1
    }

    def mapping_fixture(attrs \\ %{}) do
      {:ok, mapping} =
        attrs
        |> Enum.into(@valid_attrs)
        |> ProviderProductMapping.upsert_mapping()

      mapping
    end

    test "upsert_mapping/1 with valid data creates a mapping" do
      assert {:ok, %ProviderProductMapping{} = mapping} =
               ProviderProductMapping.upsert_mapping(@valid_attrs)

      assert mapping.provider == "dodo"
      assert mapping.environment == "test"
      assert mapping.external_product_id == "pdt_test_123"
      assert mapping.internal_package_id == "starter"
      assert mapping.credits == 6
      assert mapping.price_cents == 1000
      assert mapping.currency == "USD"
      assert mapping.enabled == true
    end

    test "upsert_mapping/1 with invalid data returns error changeset" do
      assert {:error, %Ecto.Changeset{}} = ProviderProductMapping.upsert_mapping(@invalid_attrs)
    end

    test "upsert_mapping/1 updates existing mapping" do
      mapping = mapping_fixture()

      update_data = Map.merge(@valid_attrs, @update_attrs)

      assert {:ok, %ProviderProductMapping{} = updated} =
               ProviderProductMapping.upsert_mapping(update_data)

      assert updated.id == mapping.id
      assert updated.credits == 10
      assert updated.price_cents == 1500
      assert updated.name == "Updated Starter Package"
    end

    test "get_by_product_id/4 returns mapping for valid product" do
      mapping = mapping_fixture()

      result =
        ProviderProductMapping.get_by_product_id(
          "pdt_test_123",
          "dodo",
          "test"
        )

      assert result.id == mapping.id
      assert result.internal_package_id == "starter"
    end

    test "get_by_product_id/4 returns nil for unknown product" do
      assert nil ==
               ProviderProductMapping.get_by_product_id(
                 "unknown_product",
                 "dodo",
                 "test"
               )
    end

    test "get_by_product_id/4 respects enabled flag" do
      mapping = mapping_fixture(%{enabled: false})

      # Should not return disabled mapping by default
      assert nil ==
               ProviderProductMapping.get_by_product_id(
                 mapping.external_product_id,
                 "dodo",
                 "test"
               )

      # Should return when include_disabled is true
      result =
        ProviderProductMapping.get_by_product_id(
          mapping.external_product_id,
          "dodo",
          "test",
          include_disabled: true
        )

      assert result.id == mapping.id
    end

    test "workspace-specific mappings take precedence" do
      workspace_id = Ecto.UUID.generate()

      # Create global mapping
      global_mapping =
        mapping_fixture(%{
          credits: 6,
          name: "Global Starter"
        })

      # Create workspace-specific mapping
      workspace_mapping =
        mapping_fixture(%{
          workspace_id: workspace_id,
          credits: 10,
          name: "Workspace Starter"
        })

      # Without workspace_id, should get global
      result =
        ProviderProductMapping.get_by_product_id(
          "pdt_test_123",
          "dodo",
          "test"
        )

      assert result.id == global_mapping.id
      assert result.credits == 6

      # With workspace_id, should get workspace-specific
      result =
        ProviderProductMapping.get_by_product_id(
          "pdt_test_123",
          "dodo",
          "test",
          workspace_id: workspace_id
        )

      assert result.id == workspace_mapping.id
      assert result.credits == 10
    end

    test "priority ordering works correctly" do
      # Create low priority mapping
      low_priority =
        mapping_fixture(%{
          external_product_id: "pdt_priority_test",
          priority: 50,
          credits: 5
        })

      # Create high priority mapping
      high_priority =
        mapping_fixture(%{
          external_product_id: "pdt_priority_test",
          priority: 150,
          credits: 15
        })

      # Should get high priority mapping
      result =
        ProviderProductMapping.get_by_product_id(
          "pdt_priority_test",
          "dodo",
          "test"
        )

      assert result.id == high_priority.id
      assert result.credits == 15
    end

    test "list_mappings/3 returns all mappings for provider/environment" do
      mapping1 = mapping_fixture()

      mapping2 =
        mapping_fixture(%{
          external_product_id: "pdt_test_456",
          internal_package_id: "pro",
          credits: 25,
          price_cents: 3000
        })

      # Different provider - should not be included
      _other =
        mapping_fixture(%{
          provider: "stripe",
          external_product_id: "price_stripe_123"
        })

      mappings = ProviderProductMapping.list_mappings("dodo", "test")

      assert length(mappings) == 2
      assert Enum.any?(mappings, &(&1.id == mapping1.id))
      assert Enum.any?(mappings, &(&1.id == mapping2.id))
    end

    test "get_package_id/4 returns just the package ID string" do
      mapping_fixture()

      package_id =
        ProviderProductMapping.get_package_id(
          "pdt_test_123",
          "dodo",
          "test"
        )

      assert package_id == "starter"
    end

    test "get_product_details/4 returns full product information" do
      mapping_fixture(%{
        description: "Perfect for getting started"
      })

      details =
        ProviderProductMapping.get_product_details(
          "pdt_test_123",
          "dodo",
          "test"
        )

      assert details.package_id == "starter"
      assert details.product_id == "pdt_test_123"
      assert details.credits == 6
      assert details.price == Decimal.new("10.00")
      assert details.price_cents == 1000
      assert details.currency == "USD"
      assert details.name == "Test Starter Package"
      assert details.description == "Perfect for getting started"
    end

    test "upsert_mappings/1 bulk inserts multiple mappings" do
      mappings_data = [
        %{
          provider: "dodo",
          environment: "test",
          external_product_id: "pdt_bulk_1",
          internal_package_id: "starter",
          credits: 6,
          price_cents: 1000
        },
        %{
          provider: "dodo",
          environment: "test",
          external_product_id: "pdt_bulk_2",
          internal_package_id: "pro",
          credits: 25,
          price_cents: 3000
        }
      ]

      assert {:ok, mappings} = ProviderProductMapping.upsert_mappings(mappings_data)
      assert length(mappings) == 2

      # Verify they were created
      assert ProviderProductMapping.get_by_product_id("pdt_bulk_1", "dodo", "test")
      assert ProviderProductMapping.get_by_product_id("pdt_bulk_2", "dodo", "test")
    end

    test "seed_from_config/0 creates default mappings" do
      # Set up test environment variables
      System.put_env("DODO_STARTER_PRODUCT_ID", "pdt_config_starter")
      System.put_env("DODO_PRO_PRODUCT_ID", "pdt_config_pro")

      assert {:ok, mappings} = ProviderProductMapping.seed_from_config()

      # Should create at least 2 mappings
      assert length(mappings) >= 2

      # Verify starter mapping
      starter =
        ProviderProductMapping.get_by_product_id(
          "pdt_config_starter",
          "dodo",
          "test"
        )

      assert starter.internal_package_id == "starter"
      assert starter.credits == 6

      # Clean up env vars
      System.delete_env("DODO_STARTER_PRODUCT_ID")
      System.delete_env("DODO_PRO_PRODUCT_ID")
    end

    test "toggle_mapping/2 enables and disables mappings" do
      mapping = mapping_fixture(%{enabled: true})

      # Disable mapping
      assert {:ok, disabled} = ProviderProductMapping.toggle_mapping(mapping.id, false)
      assert disabled.enabled == false

      # Re-enable mapping
      assert {:ok, enabled} = ProviderProductMapping.toggle_mapping(mapping.id, true)
      assert enabled.enabled == true
    end

    test "delete_mapping/1 removes mapping from database" do
      mapping = mapping_fixture()

      assert {:ok, _} = ProviderProductMapping.delete_mapping(mapping.id)

      # Should not find after deletion
      assert nil ==
               ProviderProductMapping.get_by_product_id(
                 mapping.external_product_id,
                 mapping.provider,
                 mapping.environment
               )
    end

    test "metadata field stores arbitrary data" do
      metadata = %{
        "features" => ["Analysis", "Support"],
        "trial_days" => 14,
        "popular" => true
      }

      mapping = mapping_fixture(%{metadata: metadata})

      assert mapping.metadata == metadata
      assert mapping.metadata["features"] == ["Analysis", "Support"]
      assert mapping.metadata["trial_days"] == 14
    end
  end
end
