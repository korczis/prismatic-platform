defmodule PrismaticHydra.Bridge.AdapterSpecTest do
  use ExUnit.Case, async: true

  alias PrismaticHydra.Bridge.AdapterSpec

  describe "new/2" do
    test "creates spec with required fields" do
      assert {:ok, spec} = AdapterSpec.new(SomeModule, category: :czech)
      assert spec.module == SomeModule
      assert spec.category == :czech
      assert is_binary(spec.name)
    end

    test "derives name from module" do
      assert {:ok, spec} = AdapterSpec.new(Foo.Bar.Baz, category: :global)
      assert spec.name == "Baz"
    end

    test "accepts custom name" do
      assert {:ok, spec} = AdapterSpec.new(SomeModule, category: :czech, name: "Czech ARES")
      assert spec.name == "Czech ARES"
    end

    test "sets default priority by category" do
      assert {:ok, czech} = AdapterSpec.new(M, category: :czech)
      assert czech.priority == 2

      assert {:ok, sanctions} = AdapterSpec.new(M, category: :sanctions)
      assert sanctions.priority == 1

      assert {:ok, global} = AdapterSpec.new(M, category: :global)
      assert global.priority == 5

      assert {:ok, eu} = AdapterSpec.new(M, category: :eu)
      assert eu.priority == 3
    end

    test "accepts custom priority" do
      assert {:ok, spec} = AdapterSpec.new(M, category: :czech, priority: 1)
      assert spec.priority == 1
    end

    test "sets default rate_limit to 60" do
      assert {:ok, spec} = AdapterSpec.new(M, category: :global)
      assert spec.rate_limit == 60
    end

    test "accepts custom rate_limit" do
      assert {:ok, spec} = AdapterSpec.new(M, category: :global, rate_limit: 120)
      assert spec.rate_limit == 120
    end

    test "accepts capabilities" do
      assert {:ok, spec} =
               AdapterSpec.new(M, category: :czech, capabilities: [:search, :health_check])

      assert :search in spec.capabilities
      assert :health_check in spec.capabilities
    end

    test "accepts entity_types" do
      assert {:ok, spec} =
               AdapterSpec.new(M, category: :czech, entity_types: [:company, :person])

      assert :company in spec.entity_types
      assert :person in spec.entity_types
    end

    test "accepts metadata" do
      assert {:ok, spec} =
               AdapterSpec.new(M, category: :global, metadata: %{api_version: "v2"})

      assert spec.metadata == %{api_version: "v2"}
    end

    test "rejects invalid category" do
      assert {:error, {:invalid_category, :invalid}} =
               AdapterSpec.new(M, category: :invalid)
    end

    test "creates specs for all supported categories" do
      for category <- AdapterSpec.supported_categories() do
        assert {:ok, spec} = AdapterSpec.new(M, category: category)
        assert spec.category == category
      end
    end
  end

  describe "supported_categories/0" do
    test "returns all categories" do
      categories = AdapterSpec.supported_categories()
      assert is_list(categories)
      assert :czech in categories
      assert :global in categories
      assert :sanctions in categories
      assert :eu in categories
      assert :uk in categories
      assert :us in categories
      assert :universal in categories
      assert length(categories) == 7
    end
  end

  describe "has_capability?/2" do
    test "returns true when capability present" do
      {:ok, spec} = AdapterSpec.new(M, category: :czech, capabilities: [:search, :details])
      assert AdapterSpec.has_capability?(spec, :search)
      assert AdapterSpec.has_capability?(spec, :details)
    end

    test "returns false when capability absent" do
      {:ok, spec} = AdapterSpec.new(M, category: :czech, capabilities: [:search])
      refute AdapterSpec.has_capability?(spec, :health_check)
      refute AdapterSpec.has_capability?(spec, :bulk_search)
    end
  end

  describe "to_map/1" do
    test "converts to serializable map" do
      {:ok, spec} =
        AdapterSpec.new(TestModule,
          category: :czech,
          capabilities: [:search],
          entity_types: [:company]
        )

      map = AdapterSpec.to_map(spec)
      assert map.category == "czech"
      assert map.capabilities == ["search"]
      assert map.entity_types == ["company"]
      assert is_binary(map.module)
      assert is_binary(map.name)
      assert is_integer(map.rate_limit)
      assert is_integer(map.priority)
    end
  end
end
