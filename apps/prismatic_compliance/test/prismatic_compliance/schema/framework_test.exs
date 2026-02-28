defmodule PrismaticCompliance.Schema.FrameworkTest do
  use ExUnit.Case, async: true

  alias PrismaticCompliance.Schema.Framework
  alias PrismaticCompliance.TestFixtures

  describe "new/1" do
    test "creates framework with required fields" do
      framework =
        Framework.new(
          id: :test,
          name: "Test Framework",
          version: "1.0.0",
          requirements: []
        )

      assert framework.id == :test
      assert framework.name == "Test Framework"
      assert framework.version == "1.0.0"
      assert framework.requirements == []
      assert framework.metadata == %{}
    end

    test "creates framework with optional fields" do
      framework =
        Framework.new(
          id: :test,
          name: "Test",
          version: "1.0.0",
          description: "Test description",
          authority: "Test Authority",
          effective_date: ~D[2025-01-01],
          requirements: [],
          metadata: %{custom: "value"}
        )

      assert framework.description == "Test description"
      assert framework.authority == "Test Authority"
      assert framework.effective_date == ~D[2025-01-01]
      assert framework.metadata == %{custom: "value"}
    end
  end

  describe "list_all/0" do
    test "returns available framework IDs" do
      frameworks = Framework.list_all()

      assert is_list(frameworks)
      assert :nis2 in frameworks
      assert :zkb in frameworks
    end
  end

  describe "load/1" do
    test "loads NIS2 framework" do
      assert {:ok, framework} = Framework.load(:nis2)

      assert framework.id == :nis2
      assert framework.name == "NIS2 Directive"
      assert is_list(framework.requirements)
      assert !Enum.empty?(framework.requirements)
    end

    test "loads ZKB framework" do
      assert {:ok, framework} = Framework.load(:zkb)

      assert framework.id == :zkb
      assert is_list(framework.requirements)
    end

    test "returns error for unknown framework" do
      assert {:error, :not_found} = Framework.load(:nonexistent)
    end
  end

  describe "requirement_count/1" do
    test "returns count of requirements" do
      framework = TestFixtures.minimal_framework()

      assert Framework.requirement_count(framework) == 1
    end

    test "returns zero for empty framework" do
      framework = Framework.new(id: :empty, name: "Empty", version: "1.0", requirements: [])

      assert Framework.requirement_count(framework) == 0
    end
  end

  describe "find_requirement/2" do
    test "finds existing requirement" do
      framework = TestFixtures.minimal_framework()

      assert {:ok, req} = Framework.find_requirement(framework, "TEST-001")
      assert req.id == "TEST-001"
    end

    test "returns error for non-existing requirement" do
      framework = TestFixtures.minimal_framework()

      assert {:error, :not_found} = Framework.find_requirement(framework, "INVALID")
    end
  end

  describe "group_by_category/1" do
    test "groups requirements by category" do
      {:ok, framework} = Framework.load(:nis2)

      groups = Framework.group_by_category(framework)

      assert is_map(groups)
      # NIS2 should have multiple categories
      assert map_size(groups) > 1

      # Each group should have requirements
      Enum.each(groups, fn {category, reqs} ->
        assert is_binary(category)
        assert is_list(reqs)
        assert !Enum.empty?(reqs)
      end)
    end
  end
end
